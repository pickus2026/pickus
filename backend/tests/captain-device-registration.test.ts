import { test } from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import jwt from 'jsonwebtoken';
import type { AddressInfo } from 'node:net';
import { captainRoutes } from '../src/captain-routes.js';

test('device registration repairs missing notification identity and respects saved opt-outs', async () => {
  const rider: any = { id: 'rider-1', firebaseUid: 'password:rider-1', active: true,
    sessionVersion: 0, city: 'Chennai', settings: { notifications: true }, kyc: {} };
  let mobile: any = null;
  const tokens = new Map<string, any>();
  const db: any = {
    captainAccount: { findUnique: async () => rider },
    mobileAccount: {
      findUnique: async () => mobile,
      create: async ({ data }: any) => mobile = { ...data, active: true, promotionalOptIn: false },
      update: async ({ data }: any) => mobile = { ...mobile, ...data },
    },
    deviceToken: {
      upsert: async ({ where, create, update }: any) => {
        const value = tokens.has(where.token) ? { ...tokens.get(where.token), ...update } : create;
        tokens.set(where.token, value);
        return value;
      },
    },
  };
  db.$transaction = (fn: any) => fn(db);
  const secret = 'device-registration-test-secret'.repeat(2);
  const app = express();
  app.use(express.json());
  app.use('/api/v1', captainRoutes(db, secret));
  app.use((error: any, _req: any, res: any, _next: any) => res.status(error.status ?? 400).json({ error: error.message }));
  const server = app.listen(0, '127.0.0.1');
  await new Promise<void>(resolve => server.once('listening', resolve));
  const token = jwt.sign({ v: 0 }, secret, { subject: rider.id,
    issuer: 'pickus-api', audience: 'pickus-captain', expiresIn: '1h' });
  const register = () => fetch(`http://127.0.0.1:${(server.address() as AddressInfo).port}/api/v1/captain/devices/register-token`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ token: 'test-device-registration-token', platform: 'ANDROID' }),
  });
  try {
    let response = await register();
    assert.equal(response.status, 200);
    assert.equal((await response.json()).notificationsEnabled, true);
    assert.equal(mobile.externalId, rider.id);
    assert.equal(tokens.size, 1);
    assert.equal(tokens.values().next().value.active, true);
    // A retry updates the same device, rather than losing it or duplicating it.
    assert.equal((await register()).status, 200);
    assert.equal(tokens.size, 1);
    rider.settings.notifications = false;
    response = await register();
    assert.equal((await response.json()).notificationsEnabled, false);
    assert.equal(mobile.promotionalOptIn, false);
    // Device sync must never reactivate a disabled or mismatched identity.
    mobile.active = false;
    assert.equal((await register()).status, 403);
    mobile.active = true;
    mobile.externalId = 'different-rider';
    assert.equal((await register()).status, 403);
  } finally { await new Promise<void>(resolve => server.close(() => resolve())); }
});
