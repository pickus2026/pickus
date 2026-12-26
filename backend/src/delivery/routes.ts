import express, { Router, type Request, type RequestHandler } from 'express';
import type { PrismaClient } from '@prisma/client';
import { z } from 'zod';
import { rateLimit } from 'express-rate-limit';
import { HttpError } from '../errors.js';
import { apiEnvironment, bookingInput, quoteInput, captainInput, equal, hash, secret, sign, partnerConfig, type Environment } from './config.js';
import { book, cancel, captainOrder, createQuote, getOrder, listForCaptain, move, partnerOrder, partnerStatus } from './service.js';
import { dispatchInput, dispatchSettings } from './dispatch.js';
import { awsDeliverySettings, awsDeliverySettingsEnabled } from './settings-store.js';
import { claimBridgeNonce } from './bridge-nonce.js';
import { partnerRiderLocation } from './rider-location.js';
type PartnerRequest = Request & { environment?: Environment };
export function partnerRoutes(db: PrismaClient) {
  const r = Router();
  r.use(rateLimit({ windowMs: 60000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false }));
  r.use((req, _res, next) => { (req as PartnerRequest).environment = apiEnvironment(req.get('X-API-Key')); next(); });
  r.post('/quote', async (req, res) => {
    const { riderEarningsPaise: _earnings, incentivePaise: _incentive, ...quote } =
      await createQuote(db, (req as PartnerRequest).environment!, req.body, 2400);
    res.status(201).json(quote);
  });
  r.post('/orders', async (req, res) => { const result = await book(db, (req as PartnerRequest).environment!, req.body); res.status(result.created ? 201 : 200).json(partnerOrder(result.order)); });
  r.get('/orders/:id', async (req, res) => res.json(partnerOrder(await getOrder(db, (req as PartnerRequest).environment!, z.uuid().parse(req.params.id)))));
  r.get('/orders/:id/location', async (req, res) => res.json(await partnerRiderLocation(db, (req as PartnerRequest).environment!, z.uuid().parse(req.params.id))));
  r.post('/orders/:id/cancel', async (req, res) => {
    const { reason } = z.object({ reason: z.string().trim().min(1).max(250) }).strict().parse(req.body);
    res.json(partnerOrder(await cancel(db, (req as PartnerRequest).environment!, z.uuid().parse(req.params.id), reason)));
  });
  return r;
}
export function bridgeRoutes(db: PrismaClient) {
  const r = Router();
  r.use(express.json({ limit: '512kb', verify: (req, _res, buf) => { (req as Request & { rawBody?: string }).rawBody = buf.toString('utf8'); } }));
  r.post('/', async (req, res) => {
    const body = z.object({ environment: z.enum(['test', 'live']), operation: z.enum(['list', 'get', 'action']), captain: captainInput,
      id: z.uuid().optional(), data: z.record(z.string(), z.unknown()).optional() }).strict().parse(req.body);
    const timestamp = req.get('X-Delivery-Timestamp') ?? '', nonce = req.get('X-Delivery-Nonce') ?? '', signature = req.get('X-Delivery-Signature') ?? '';
    if (!/^\d{10}$/.test(timestamp) || Math.abs(Date.now() / 1000 - Number(timestamp)) > 60 || !/^[a-f0-9]{32}$/.test(nonce)) throw new HttpError(401, 'Invalid bridge timestamp or nonce');
    const raw = (req as Request & { rawBody: string }).rawBody;
    const expected = sign(secret(`DELIVERY_${body.environment.toUpperCase()}_BRIDGE_SECRET`), `${timestamp}.${nonce}.${hash(raw)}`);
    if (!equal(signature, expected)) throw new HttpError(401, 'Invalid bridge signature');
    if (body.environment === 'live' && (process.env.URPHARMACY_LIVE_ENABLED !== 'true' || process.env.DELIVERY_LIVE_BRIDGE_ENABLED !== 'true')) throw new HttpError(503, 'Live rider bridge is disabled');
    if (process.env.AWS_BRIDGE_NONCE_ENABLED === 'true') await claimBridgeNonce(body.environment, nonce);
    else {
      try { await db.deliveryBridgeNonce.create({ data: { id: `${body.environment}:${nonce}`, expiresAt: new Date(Date.now() + 120000) } }); }
      catch (error) {
        if ((error as { code?: string }).code === 'P2002') throw new HttpError(409, 'Bridge request replayed');
        throw error;
      }
    }
    if (body.operation === 'list') { res.json((await listForCaptain(db, body.environment, body.captain)).map(captainOrder)); return; }
    if (!body.id) throw new HttpError(400, 'Booking ID required');
    if (body.operation === 'action') { res.json(captainOrder(await move(db, body.environment, body.captain, body.id, body.data))); return; }
    const o = (await listForCaptain(db, body.environment, body.captain)).find(order => order.id === body.id);
    if (!o) throw new HttpError(404, 'Order not found');
    res.json(captainOrder(o));
  });
  return r;
}
export function deliveryPublicRoutes(db: PrismaClient) {
  const r = Router();
  r.use(rateLimit({ windowMs: 60000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false }));
  r.get('/photos/:id', async (req, res) => {
    const id = z.uuid().parse(req.params.id), expires = z.coerce.number().int().parse(req.query.expires), signature = z.string().parse(req.query.signature);
    if (expires < Date.now() / 1000 || !equal(signature, sign(secret('DELIVERY_LINK_SECRET'), `${id}.${expires}`))) throw new HttpError(403, 'Photo link expired or invalid');
    const photo = await db.deliveryPhoto.findUnique({ where: { id } });
    if (!photo) throw new HttpError(404, 'Photo not found');
    res.set({ 'Cache-Control': 'private, no-store', 'Content-Disposition': 'inline; filename="delivery-proof.jpg"' }).type('image/jpeg').send(Buffer.from(photo.content));
  });
  r.get('/track/:token', async (req, res) => {
    const token = z.string().regex(/^[a-f0-9]{64}$/).parse(req.params.token);
    const order = await db.deliveryOrder.findUnique({ where: { trackingToken: token }, select: { status: true, updatedAt: true, createdAt: true } });
    if (!order || Date.now() - order.createdAt.getTime() > 30 * 86400000) throw new HttpError(404, 'Tracking link expired or not found');
    const status = partnerStatus(order.status).replaceAll('_', ' ');
    res.set('Cache-Control', 'no-store').type('html').send(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="refresh" content="10"><title>Pickus delivery status</title><body><main><h1>Pickus delivery</h1><h2>${status}</h2><p>Updated ${order.updatedAt.toISOString()}</p><p>This page refreshes every 10 seconds. This is delivery status tracking, not a live rider map.</p></main></body></html>`);
  });
  return r;
}
const pricingInput = z.object({
  enabled: z.boolean(), baseFeePaise: z.number().int().min(0).max(1000000), includedMeters: z.number().int().min(0).max(100000),
  perKmPaise: z.number().int().min(0).max(100000), minimumFeePaise: z.number().int().min(0).max(1000000),
  commissionPercent: z.number().min(0).max(100), nightChargePaise: z.number().int().min(0).max(100000),
  incentivePaise: z.number().int().min(0).max(100000), taxIncluded: z.boolean(),
}).strict().refine(v => !v.enabled || v.taxIncluded, { message: 'Enabled rates must include tax' });
export function deliveryAdminRoutes(db: PrismaClient, permission: (p: string) => RequestHandler, environment: Environment = 'live') {
  const r = Router();
  r.patch('/orders/:id/status', permission('delivery.manage'), async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const body = z.object({
      captainId: z.uuid(), environment: z.enum(['test', 'live']),
      action: z.enum(['at_pickup', 'picked_up', 'at_delivery', 'delivered', 'failed', 'return_requested', 'returned']),
      expectedVersion: z.number().int().min(0),
      reason: z.string().trim().min(5).max(500),
      failureReason: z.enum(['rider_cancelled', 'customer_not_reachable']).optional(),
    }).strict().parse(req.body);
    const captain = await db.captainAccount.findUnique({ where: { id: body.captainId } });
    if (!captain) throw new HttpError(404, 'Rider not found');
    const result = await move(db, body.environment, {
      id: captain.id, name: captain.name, phone: captain.phone,
      online: captain.online, vehicleNumber: '', kycApproved: false,
    }, id, { action: body.action, ...(body.failureReason ? { reason: body.failureReason } : {}) }, {
      actorId: (req as Request & { identity: { id: string } }).identity.id,
      reason: body.reason, expectedVersion: body.expectedVersion,
    });
    res.json({ id: result.id, status: result.status, version: result.version });
  });
  // Admin bookings use the same pricing, validation and dispatch as partner orders.
  r.post('/quote', permission('delivery.manage'), async (req, res) => {
    res.status(201).json(await createQuote(db, environment, quoteInput.parse(req.body)));
  });
  r.post('/orders', permission('delivery.manage'), async (req, res) => {
    const result = await book(db, environment, bookingInput.parse(req.body));
    res.status(result.created ? 201 : 200).json({
      id: result.order.id, externalOrderId: result.order.externalOrderId,
      environment: result.order.environment, status: result.order.status,
      expiresAt: result.order.assignmentDeadline,
    });
  });
  r.get('/', permission('delivery.view'), async (_req, res) => {
    const [pricing, orders, pending, failed] = await Promise.all([
      awsDeliverySettingsEnabled() ? Promise.all(['test', 'live'].map(env => awsDeliverySettings().pricing(env))).then(rows => rows.filter(row => row !== null)) : db.deliveryPricing.findMany(), db.deliveryOrder.findMany({ orderBy: { createdAt: 'desc' }, take: 50, select: { id: true, externalOrderId: true, environment: true, captainId: true, captain: true, version: true, pickupAt: true, status: true, failureReason: true, createdAt: true, assignmentDeadline: true, quote: { select: { farePaise: true, captainFeePaise: true, incentivePaise: true } } } }),
      db.deliveryEvent.count({ where: { deliveredAt: null } }), db.deliveryEvent.count({ where: { deliveredAt: null, attempts: { gt: 0 } } }),
    ]);
    const readiness = ['test', 'live'].map(env => { let webhookReady = false; try { partnerConfig(env as Environment); webhookReady = true; } catch {} return { environment: env, webhookReady }; });
    const dispatch = await Promise.all(['test', 'live'].map(env => dispatchSettings(db, env)));
    res.json({ orderEnvironment: environment, pricing, orders, pendingWebhooks: pending, retryingWebhooks: failed, readiness, dispatch });
  });
  r.get('/orders/:id', permission('delivery.view'), async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const order = await db.deliveryOrder.findUnique({ where: { id }, include: {
      quote: { select: { distanceMeters: true, distanceSource: true, durationSeconds: true, farePaise: true, captainFeePaise: true, incentivePaise: true } },
      events: { orderBy: { version: 'asc' } },
      photos: { select: { id: true, stage: true, createdAt: true } },
    } });
    if (!order) throw new HttpError(404, 'Booking not found');
    res.json({ id: order.id, externalOrderId: order.externalOrderId, environment: order.environment,
      status: order.status, version: order.version, pickup: order.pickup, dropoff: order.dropoff,
      captain: order.captain, captainId: order.captainId, quote: order.quote,
      createdAt: order.createdAt, updatedAt: order.updatedAt, assignmentDeadline: order.assignmentDeadline,
      pickupAt: order.pickupAt, deliveredAt: order.deliveredAt, failureReason: order.failureReason,
      photos: order.photos.map(photo => ({ stage: photo.stage, createdAt: photo.createdAt })),
      events: order.events.filter(event => event.type !== 'rider_location').map(event => {
        const payload = event.payload as Record<string, unknown>;
        return { type: event.type, status: payload.internalStatus ?? payload.status,
          version: event.version, at: event.createdAt, arrivalStage: payload.arrivalStage ?? null,
          message: payload.message ?? null };
      }) });
  });
  r.put('/dispatch/:environment', permission('delivery.manage'), async (req, res) => {
    const environment = z.enum(['test', 'live']).parse(req.params.environment);
    const data = dispatchInput.parse(req.body);
    if (awsDeliverySettingsEnabled()) {
      res.json(await awsDeliverySettings().saveDispatch(environment, data,
        (req as Request & { identity: { id: string } }).identity.id));
      return;
    }
    const result = await db.$transaction(async tx => {
      const settings = await tx.deliveryDispatchSettings.upsert({ where: { environment },
        create: { environment, ...data }, update: data });
      await tx.auditLog.create({ data: {
        actorId: (req as Request & { identity: { id: string } }).identity.id,
        action: 'delivery.dispatch_updated', resourceId: environment, details: data,
      } });
      return settings;
    });
    res.json(result);
  });
  r.put('/pricing/:environment', permission('delivery.manage'), async (req, res) => {
    const environment = z.enum(['test', 'live']).parse(req.params.environment), data = pricingInput.parse(req.body);
    if (awsDeliverySettingsEnabled()) {
      res.json(await awsDeliverySettings().savePricing(environment, data,
        (req as Request & { identity: { id: string } }).identity.id));
      return;
    }
    const result = await db.$transaction(async tx => {
      const pricing = await tx.deliveryPricing.upsert({ where: { environment }, create: { environment, ...data }, update: { ...data, version: { increment: 1 } } });
      await tx.auditLog.create({ data: { actorId: (req as Request & { identity: { id: string } }).identity.id, action: 'delivery.pricing_updated', resourceId: environment, details: { ...data, version: pricing.version } } }); return pricing;
    }); res.json(result);
  });
  return r;
}
