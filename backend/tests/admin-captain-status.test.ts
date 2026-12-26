import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { AddressInfo } from 'node:net';
import express from 'express';
import { captainAdminRoutes } from '../src/captain-routes.js';
import { deliveryAdminRoutes } from '../src/delivery/routes.js';

test('admin availability and delivery overrides enforce permission, ownership, version and audit', async () => {
  const captain: any = { id: randomUUID(), name: 'Test rider', phone: '9999999999', firebaseUid: 'test', active: true, online: false, vehicle: { plate: 'TN01TEST' }, kyc: {}, settings: {} };
  let order: any = { id: randomUUID(), externalOrderId: 'demo:admin-status', environment: 'test', captainId: captain.id,
    captain: { name: captain.name }, status: 'accepted', version: 1, pickupAt: null, activeCaptainKey: `test:${captain.id}`, events: [], photos: [], quote: {} };
  const audit: any[] = [], events: any[] = [];
  const mobile: any = {};
  const db: any = {
    $queryRaw: async () => [],
    captainAccount: { findUnique: async ({ where }: any) => ({ ...captain, id: where.id }), update: async ({ data }: any) => Object.assign(captain, data) },
    mobileAccount: { updateMany: async ({ data }: any) => Object.assign(mobile, data) },
    deliveryOrder: {
      findFirst: async ({ where }: any) => where.activeCaptainKey ? (order.activeCaptainKey ? order : null) : order,
      update: async ({ data }: any) => { order = { ...order, ...data, version: order.version + 1 }; return order; },
    },
    auditLog: { create: async ({ data }: any) => { audit.push(data); return data; } },
    deliveryEvent: { create: async ({ data }: any) => { events.push(data); return data; } },
  };
  db.$transaction = (fn: any) => fn(db);
  let allowed = false;
  const app = express(); app.use(express.json());
  const permission = () => (req: any, res: any, next: any) => {
    if (!allowed) return res.status(403).json({ error: 'Forbidden' });
    req.identity = { id: randomUUID() }; next();
  };
  app.use('/admin', captainAdminRoutes(db, permission));
  app.use('/admin/delivery', deliveryAdminRoutes(db, permission, 'test'));
  app.use((error: any, _req: express.Request, res: express.Response, _next: express.NextFunction) => res.status(error.status ?? 400).json({ error: error.message }));
  const server = app.listen(0, '127.0.0.1');
  await new Promise<void>(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const patch = (path: string, body: unknown) => fetch(base + path, { method: 'PATCH', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
  const availability = `/admin/captains/${captain.id}/availability`;
  const status = `/admin/delivery/orders/${order.id}/status`;
  const command = (action: string) => ({ captainId: captain.id, environment: 'test', expectedVersion: order.version, action, reason: 'Confirmed directly with rider' });
  try {
    assert.equal((await patch(availability, {})).status, 403);
    assert.equal((await patch(status, {})).status, 403);
    allowed = true;
    assert.equal((await patch(availability, { online: true, expectedOnline: false, reason: 'Verified rider availability' })).status, 200);
    assert.equal(captain.online, true); assert.equal(mobile.availability, 'ONLINE');
    assert.equal((await patch(availability, { online: false, expectedOnline: true, reason: 'Taking rider offline' })).status, 409);
    assert.equal((await patch(status, { ...command('at_pickup'), reason: '' })).status, 400);
    assert.equal((await patch(status, { ...command('at_pickup'), captainId: randomUUID() })).status, 409);
    assert.equal((await patch(status, { ...command('at_pickup'), expectedVersion: 0 })).status, 409);
    assert.equal((await patch(status, command('delivered'))).status, 409);
    // Test environment intentionally exempts rider arrival from the GPS gate.
    // The admin override checks below still require permission, reason and audit.
    for (const action of ['at_pickup', 'picked_up', 'at_delivery', 'delivered']) {
      const response = await patch(status, command(action));
      assert.equal(response.status, 200, JSON.stringify(await response.json()));
    }
    assert.ok(order.pickupAt); assert.ok(order.deliveredAt); assert.equal(order.activeCaptainKey, null);
    assert.equal(events.length, 4); assert.equal(audit.filter(a => a.action === 'delivery.status_overridden').length, 4);
    assert.equal((await patch(status, command('at_pickup'))).status, 409);
    assert.equal((await patch(availability, { online: false, expectedOnline: true, reason: 'Delivery completed; end shift' })).status, 200);
    assert.equal(mobile.availability, 'OFFLINE');
    assert.equal((await patch(availability, { online: true, expectedOnline: true, reason: 'Stale admin screen' })).status, 409);
  } finally { await new Promise<void>(resolve => server.close(() => resolve())); }
});
