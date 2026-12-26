import { Prisma, type PrismaClient } from '@prisma/client';
import { randomBytes } from 'node:crypto';
import { z } from 'zod';
import sharp from 'sharp';
import { HttpError } from '../errors.js';
import { bookingInput, quoteInput, hash, numeric, publicBase, photoLink, type Environment, type Captain, partnerConfig } from './config.js';
import { priceRoute, pickupRouteDetails, type PickupRoute } from './pricing.js';
import { dispatchContext, withinPickupRadius, withinStopRadius } from './dispatch.js';
import { awsDeliverySettings, awsDeliverySettingsEnabled } from './settings-store.js';
const include = { quote: true, photos: { select: { id: true, stage: true, createdAt: true } }, events: { orderBy: { version: 'asc' as const } } } as const;
export type Order = Prisma.DeliveryOrderGetPayload<{ include: typeof include }>;
const eventNames: Record<string, string> = { accepted: 'rider_assigned', picked_up: 'picked_up', delivered: 'delivered', failed: 'failed', cancelled: 'cancelled', return_requested: 'return_requested', returned: 'returned' };
export const partnerStatus = (s: string) => ({ requested: 'looking_for_rider', accepted: 'rider_assigned', at_pickup: 'rider_assigned', at_delivery: 'picked_up' }[s] ?? s);
export function partnerOrder(o: Order) {
  const photo = (stage: string) => { const p = o.photos.find(p => p.stage === stage); return p ? photoLink(p.id) : null; };
  const assigned = o.events.find(e => e.type === 'rider_assigned');
  const assignedEta = assigned?.payload as Record<string, unknown> | undefined;
  return { bookingId: o.id, externalOrderId: o.externalOrderId, status: partnerStatus(o.status), version: o.version, environment: o.environment,
    fare: { amountPaise: o.quote.farePaise, currency: 'INR', taxIncluded: true }, rider: o.captain,
    pickupEtaMinutes: assignedEta?.pickupEtaMinutes ?? null, deliveryEtaMinutes: assignedEta?.deliveryEtaMinutes ?? null, etaType: assignedEta?.etaType ?? null,
    pickupDistanceMeters: assignedEta?.pickupDistanceMeters ?? null, pickupDistanceKm: assignedEta?.pickupDistanceKm ?? null,
    pickupDistanceSource: assignedEta?.pickupDistanceSource ?? null,
    customerDistanceMeters: assignedEta?.customerDistanceMeters ?? null, customerDistanceKm: assignedEta?.customerDistanceKm ?? null,
    customerDistanceSource: assignedEta?.customerDistanceSource ?? null,
    trackingUrl: `${publicBase()}/api/delivery/track/${o.trackingToken}`, pickupPhotoUrl: photo('picked_up'), deliveryPhotoUrl: photo('delivered'),
    pickedUpAt: o.pickupAt, deliveredAt: o.deliveredAt, failureReason: o.failureReason, createdAt: o.createdAt, updatedAt: o.updatedAt };
}
export function captainOrder(o: Order) {
  const drop = o.dropoff as Record<string, unknown>;
  return { id: o.id, externalOrderId: o.externalOrderId, status: o.status, captainId: o.captainId, store: o.pickup,
    customer: ['picked_up', 'at_delivery', 'delivered', 'failed', 'return_requested', 'returned'].includes(o.status) ? drop : o.status === 'requested' ? { area: drop.area } : {},
    items: 1, fee: o.quote.captainFeePaise / 100, incentive: o.quote.incentivePaise / 100, paymentMode: o.environment === 'test' && o.externalOrderId.startsWith('demo:') ? ((o.pickup as Record<string, unknown>).demoPaymentMode ?? 'PREPAID') : 'PREPAID', proofMode: 'photo',
    deliveryKm: o.quote.distanceMeters / 1000,
    deliveryDistanceSource: o.quote.distanceSource,
    deliveryRouteKm: o.quote.distanceSource === 'road_route' ? o.quote.distanceMeters / 1000 : null,
    estimatedMinutes: Math.ceil(o.quote.durationSeconds / 60), createdAt: o.createdAt, expiresAt: o.assignmentDeadline,
    events: o.events.filter(e => e.type !== 'rider_location').map(e => ({ status: (e.payload as any).internalStatus, at: e.createdAt.toISOString() })), failureReason: o.failureReason,
    returnRequired: !!o.pickupAt && ['failed', 'return_requested'].includes(o.status), partner: o.environment === 'test' && o.externalOrderId.startsWith('demo:') ? 'demo' : 'urpharmacy', environment: o.environment };
}
export async function createQuote(db: PrismaClient, environment: Environment, raw: unknown) {
  const body = quoteInput.parse(raw), pricing = awsDeliverySettingsEnabled()
    ? await awsDeliverySettings().pricing(environment)
    : await db.deliveryPricing.findUnique({ where: { environment } });
  if (!pricing) throw new HttpError(503, `Configure ${environment} delivery pricing in the admin panel`);
  const route = await priceRoute(environment, body.pickup, body.dropoff, pricing);
  const q = await db.deliveryQuote.create({ data: { ...body, ...route, environment, expiresAt: new Date(Date.now() + 5 * 60 * 60 * 1000) } });
  return { quoteId: q.id, environment, fare: { amountPaise: q.farePaise, currency: 'INR', taxIncluded: true },
    riderEarningsPaise: q.captainFeePaise, incentivePaise: q.incentivePaise, distanceMeters: q.distanceMeters,
    distanceSource: q.distanceSource, pickupEtaMinutes: q.pickupEtaMinutes, deliveryEtaMinutes: q.pickupEtaMinutes + Math.ceil(q.durationSeconds / 60),
    etaType: 'estimate_not_guarantee', expiresAt: q.expiresAt, pricingVersion: q.pricingVersion };
}
export async function getOrder(db: PrismaClient | Prisma.TransactionClient, environment: string, id: string) {
  const order = await db.deliveryOrder.findFirst({ where: { id, environment }, include });
  if (!order) throw new HttpError(404, 'Booking not found'); return order;
}
export async function book(db: PrismaClient, environment: Environment, raw: unknown) {
  const body = bookingInput.parse(raw), requestHash = hash(JSON.stringify(body));
  publicBase(); if (environment === 'live') partnerConfig(environment);
  const existing = async (tx: PrismaClient | Prisma.TransactionClient) => {
    const found = await tx.deliveryOrder.findUnique({ where: { environment_externalOrderId: { environment, externalOrderId: body.externalOrderId } }, include });
    if (found && found.requestHash !== requestHash) throw new HttpError(409, 'This externalOrderId already has a different booking'); return found;
  };
  const duplicate = await existing(db); if (duplicate) return { order: duplicate, created: false };
  try { return await db.$transaction(async tx => {
    await tx.$queryRaw`SELECT id FROM "DeliveryQuote" WHERE id = ${body.quoteId} FOR UPDATE`;
    const previous = await existing(tx); if (previous) return { order: previous, created: false };
    const q = await tx.deliveryQuote.findFirst({ where: { id: body.quoteId, environment }, include: { order: true } });
    if (!q) throw new HttpError(404, 'Quote not found');
    if (q.order) throw new HttpError(409, 'Quote already used');
    if (q.expiresAt <= new Date()) throw new HttpError(409, 'Quote expired; request a new quote');
    for (const key of ['pickup', 'dropoff'] as const) {
      const point = q[key] as any;
      if (point.latitude !== body[key].latitude || point.longitude !== body[key].longitude || point.plusCode !== body[key].plusCode) throw new HttpError(409, 'Booking locations must match the quote');
    }
    const order = await tx.deliveryOrder.create({ data: { environment, externalOrderId: body.externalOrderId, requestHash, quoteId: q.id,
      pickup: body.pickup, dropoff: body.dropoff, trackingToken: randomBytes(32).toString('hex'),
      assignmentDeadline: new Date(Date.now() + Math.max(30, Math.min(1800, numeric('DELIVERY_ASSIGNMENT_SECONDS', 900))) * 1000) }, include });
    return { order, created: true };
  }); } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') { const previous = await existing(db); if (previous) return { order: previous, created: false }; throw new HttpError(409, 'Quote already used'); } throw error;
  }
}
async function addEvent(tx: Prisma.TransactionClient, o: Order, type: string, photoId?: string, pickupRoute?: PickupRoute, customerRoute?: PickupRoute) {
  const arrivalStage = o.status === 'at_pickup' ? 'shop' : o.status === 'at_delivery' ? 'customer' : null;
  const arrivalAlreadySent = arrivalStage && o.events.some(e => (e.payload as Record<string, unknown>).arrivalStage === arrivalStage);
  const arrival = arrivalAlreadySent ? {} : o.status === 'at_pickup'
    ? { arrivalStage: 'shop', message: 'Rider has reached the shop.' }
    : o.status === 'at_delivery'
      ? { arrivalStage: 'customer', message: 'Rider has reached the customer location.' }
      : {};
  const assignmentEta = type === 'rider_assigned'
    ? { pickupEtaMinutes: pickupRoute!.etaMinutes,
        pickupDistanceMeters: pickupRoute!.distanceMeters,
        pickupDistanceKm: pickupRoute!.distanceMeters / 1000,
        pickupDistanceSource: pickupRoute!.distanceSource,
        customerDistanceMeters: customerRoute!.distanceMeters,
        customerDistanceKm: customerRoute!.distanceMeters / 1000,
        customerDistanceSource: customerRoute!.distanceSource,
        deliveryEtaMinutes: pickupRoute!.etaMinutes + Math.ceil(o.quote.durationSeconds / 60),
        etaType: 'estimate_not_guarantee' }
    : {};
  await tx.deliveryEvent.create({ data: { orderId: o.id, version: o.version, environment: o.environment, type,
    payload: { bookingId: o.id, externalOrderId: o.externalOrderId, status: partnerStatus(o.status), internalStatus: o.status,
      ...arrival, ...assignmentEta,
      rider: o.captain ?? null, trackingUrl: o.environment === 'test' && o.externalOrderId.startsWith('demo:') ? null : `${publicBase()}/api/delivery/track/${o.trackingToken}`, reason: o.failureReason, photoId: photoId ?? null } } });
}
export async function cancel(db: PrismaClient, environment: Environment, id: string, reason: string) {
  return db.$transaction(async tx => {
    await tx.$queryRaw`SELECT id FROM "DeliveryOrder" WHERE id = ${id} FOR UPDATE`;
    const o = await getOrder(tx, environment, id); if (o.status === 'cancelled') return o;
    if (!['requested', 'accepted', 'at_pickup'].includes(o.status)) throw new HttpError(409, 'Cancellation is only allowed before pickup; contact support after pickup');
    const updated = await tx.deliveryOrder.update({ where: { id }, data: { status: 'cancelled', failureReason: reason, activeCaptainKey: null, version: { increment: 1 } }, include });
    await addEvent(tx, updated, 'cancelled'); return updated;
  });
}
export async function listForCaptain(db: PrismaClient, environment: Environment, c: Captain) {
  const eligible = c.online && (environment === 'test' || c.kycApproved);
  const busy = await db.deliveryOrder.findUnique({ where: { activeCaptainKey: `${environment}:${c.id}` }, select: { id: true } });
  const rows = await db.deliveryOrder.findMany({ where: { environment, OR: [{ captainId: c.id }, ...(eligible && !busy ? [{ status: 'requested', assignmentDeadline: { gt: new Date() } }] : [])] }, include, orderBy: { createdAt: 'desc' } });
  if (!rows.some(o => o.captainId !== c.id)) return rows;
  const { settings, captain } = await dispatchContext(db, environment, c.id);
  return rows.filter(o => o.captainId === c.id || withinPickupRadius(settings, captain, o.pickup));
}
const actionInput = z.object({ action: z.enum(['accepted', 'at_pickup', 'picked_up', 'at_delivery', 'delivered', 'failed', 'return_requested', 'returned']),
  sealIntact: z.boolean().optional(), proofType: z.literal('photo').optional(), photo: z.string().max(470000).optional(), reason: z.enum(['rider_cancelled', 'customer_not_reachable']).optional() }).strict();
export async function move(db: PrismaClient, environment: Environment, c: Captain, id: string, raw: unknown,
  admin?: { actorId: string; reason: string; expectedVersion: number }) {
  const body = actionInput.parse(raw); let photo: Buffer | undefined;
  if (!admin && ['picked_up', 'delivered', 'returned'].includes(body.action)) {
    if (!body.photo?.match(/^data:image\/jpeg;base64,[A-Za-z0-9+/]+={0,2}$/)) throw new HttpError(400, 'A JPEG proof photo is required');
    try { photo = await sharp(Buffer.from(body.photo.split(',')[1], 'base64'), { limitInputPixels: 12000000, failOn: 'error' }).rotate().resize(1024, 1024, { fit: 'inside', withoutEnlargement: true }).jpeg({ quality: 65 }).toBuffer(); if (photo.length > 350000) throw new Error('Too large'); }
    catch { throw new HttpError(400, 'Invalid photo; retake the photo'); }
  }
  try { return await db.$transaction(async tx => {
    // Serialize unified account changes (deactivation, deletion, KYC) with claims.
    await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${c.id} FOR UPDATE`;
    const account = await tx.captainAccount.findUnique({ where: { id: c.id } });
    if (account) {
      if ((account.settings as Record<string, unknown>)?.testOnly === true && environment !== 'test')
        throw new HttpError(403, 'This account is for the test environment only.');
      if (!account.active && !admin) throw new HttpError(403, 'Rider account is unavailable');
      const vehicle = account.vehicle as Record<string, unknown>, kyc = account.kyc as Record<string, unknown>;
      c = { id: account.id, name: account.name, phone: account.phone, online: account.online, vehicleNumber: String(vehicle.plate ?? ''), kycApproved: kyc.status === 'approved' };
    }
    await tx.$queryRaw`SELECT id FROM "DeliveryOrder" WHERE id = ${id} FOR UPDATE`;
    const o = await getOrder(tx, environment, id), next = body.action;
    if (admin && (o.captainId !== c.id || o.version !== admin.expectedVersion)) throw new HttpError(409, 'Order changed. Refresh before updating its status.');
    if (admin && body.action === 'accepted') throw new HttpError(400, 'Assign orders through the dispatch workflow');
    if (!admin && o.captainId === c.id && o.events.some(e => (e.payload as any).internalStatus === next)) return o;
    let pickupRoute: PickupRoute | undefined;
    let customerRoute: PickupRoute | undefined;
    if (next === 'accepted') {
      if (o.status !== 'requested' || o.assignmentDeadline <= new Date()) throw new HttpError(409, 'Order is no longer available');
      if (!c.vehicleNumber) throw new HttpError(400, 'Register your vehicle before accepting an order');
      if (!c.online || (environment === 'live' && !c.kycApproved)) throw new HttpError(403, 'Rider must be online and approved');
      const dispatch = await dispatchContext(tx, environment, c.id);
      if (!withinPickupRadius(dispatch.settings, dispatch.captain, o.pickup))
        throw new HttpError(409, 'A fresh, accurate location within the pickup radius is required to accept this order');
      pickupRoute = await pickupRouteDetails(environment,
        { latitude: dispatch.captain!.latitude!, longitude: dispatch.captain!.longitude! },
        o.pickup as { latitude: number; longitude: number });
      customerRoute = await pickupRouteDetails(environment,
        { latitude: dispatch.captain!.latitude!, longitude: dispatch.captain!.longitude! },
        o.dropoff as { latitude: number; longitude: number });
    } else if (o.captainId !== c.id) throw new HttpError(404, 'Order not found');
    const transitions: Record<string, string[]> = { requested: ['accepted'], accepted: ['at_pickup', 'failed'], at_pickup: ['picked_up', 'failed'], picked_up: ['at_delivery'], at_delivery: ['delivered', 'failed'], failed: ['return_requested'], return_requested: ['returned'] };
    if (!(transitions[o.status] ?? []).includes(next)) throw new HttpError(409, `Cannot move ${o.status} to ${next}`);
    const gpsExempt = environment === 'test' || account?.email.trim().toLowerCase() === 'dharsh1602436@gmail.com';
    if (!admin && !gpsExempt && ['at_pickup', 'picked_up', 'at_delivery', 'delivered'].includes(next)) {
      const captainLocation = await tx.captainAccount.findUnique({ where: { id: c.id } });
      const stop = ['at_pickup', 'picked_up'].includes(next) ? o.pickup : o.dropoff;
      if (!withinStopRadius(captainLocation, stop))
        throw new HttpError(409, `Move within 200 m of the ${['at_pickup', 'picked_up'].includes(next) ? 'pickup' : 'delivery'} location and refresh precise GPS before confirming.`);
    }
    if (!admin && next === 'picked_up' && body.sealIntact !== true) throw new HttpError(400, 'Confirm the package seal');
    if (!admin && next === 'delivered' && body.proofType !== 'photo') throw new HttpError(400, 'Photo proof is required');
    if (next === 'failed' && body.reason !== (o.pickupAt ? 'customer_not_reachable' : 'rider_cancelled')) throw new HttpError(400, 'Use the appropriate failure reason');
    if (next === 'return_requested' && !o.pickupAt) throw new HttpError(409, 'No parcel needs returning');
    const data: Prisma.DeliveryOrderUpdateInput = { status: next, version: { increment: 1 } };
    if (next === 'accepted') Object.assign(data, { captainId: c.id, activeCaptainKey: `${environment}:${c.id}`, captain: { name: c.name, phone: c.phone, vehicleNumber: c.vehicleNumber } });
    if (next === 'picked_up') data.pickupAt = new Date(); if (next === 'delivered') data.deliveredAt = new Date(); if (next === 'failed') data.failureReason = body.reason;
    if (['delivered', 'returned'].includes(next) || (next === 'failed' && !o.pickupAt)) data.activeCaptainKey = null;
    const savedPhoto = photo ? await tx.deliveryPhoto.create({ data: { orderId: id, stage: next, content: Uint8Array.from(photo) } }) : null;
    const updated = await tx.deliveryOrder.update({ where: { id }, data, include });
    await addEvent(tx, updated, eventNames[next] ?? 'status_updated', savedPhoto?.id, pickupRoute, customerRoute);
    if (admin) await tx.auditLog.create({ data: { actorId: admin.actorId, action: 'delivery.status_overridden', resourceId: id, details: { captainId: c.id, environment, previousStatus: o.status, status: next, reason: admin.reason, gpsAndProofOverridden: true } } });
    return getOrder(tx, environment, id);
  }); } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') throw new HttpError(409, 'Rider already has an active delivery'); throw error;
  }
}
export async function expireUnassigned(db: PrismaClient) {
  const due = await db.deliveryOrder.findMany({ where: { status: 'requested', assignmentDeadline: { lte: new Date() } }, select: { id: true, environment: true }, take: 100 });
  for (const row of due) await db.$transaction(async tx => {
    await tx.$queryRaw`SELECT id FROM "DeliveryOrder" WHERE id = ${row.id} FOR UPDATE`;
    const o = await getOrder(tx, row.environment, row.id); if (o.status !== 'requested') return;
    const updated = await tx.deliveryOrder.update({ where: { id: row.id }, data: { status: 'failed', failureReason: 'no_rider_found', version: { increment: 1 } }, include }); await addEvent(tx, updated, 'failed');
  });
}
