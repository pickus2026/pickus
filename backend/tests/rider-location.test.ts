import { test } from 'node:test';
import assert from 'node:assert/strict';
import { partnerRiderLocation, publishRiderLocation } from '../src/delivery/rider-location.js';

test('partner location events are ten-second-limited and stop after delivery', async () => {
  const events: any[] = [];
  let reads = 0;
  const captain: any = { latitude: 11.519647, longitude: 77.436162, locationAccuracy: 15, locationUpdatedAt: new Date() };
  const order: any = { id: 'order', externalOrderId: 'UR-123', captainId: 'rider', environment: 'test', status: 'accepted', activeCaptainKey: 'test:rider', version: 1 };
  const db: any = {
    $queryRaw: async () => [],
    captainAccount: { findUnique: async () => { reads++; return captain; } },
    deliveryOrder: {
      findFirst: async ({ where }: any) => where.environment !== order.environment ? null : order,
      update: async () => ({ version: ++order.version }),
    },
    deliveryEvent: {
      findFirst: async () => events.at(-1),
      create: async ({ data }: any) => { events.push({ ...data, createdAt: new Date() }); },
    },
  };
  db.$transaction = (fn: any) => fn(db);
  const location = await partnerRiderLocation(db, 'test', 'order');
  assert.equal(location.trackingActive, true);
  assert.equal(location.refreshIntervalSeconds, 10);
  assert.equal(location.location?.latitude, captain.latitude);
  await assert.rejects(partnerRiderLocation(db, 'live', 'order'), /not found/);
  await publishRiderLocation(db, 'rider', 'test');
  await publishRiderLocation(db, 'rider', 'test');
  assert.equal(events.length, 1);
  assert.equal(events[0].type, 'rider_location');
  assert.equal(events[0].payload.location.longitude, captain.longitude);
  events[0].createdAt = new Date(Date.now() - 11000);
  await publishRiderLocation(db, 'rider', 'test');
  assert.equal(events.length, 2);
  captain.locationUpdatedAt = new Date(Date.now() - 180000);
  assert.equal((await partnerRiderLocation(db, 'test', 'order')).locationState, 'unavailable');
  await publishRiderLocation(db, 'rider', 'test');
  assert.equal(events.length, 2);
  captain.locationUpdatedAt = new Date(); captain.locationAccuracy = 500;
  assert.equal((await partnerRiderLocation(db, 'test', 'order')).location, null);
  order.status = 'delivered'; order.activeCaptainKey = null;
  const before = reads;
  const finished = await partnerRiderLocation(db, 'test', 'order');
  assert.equal(finished.locationState, 'inactive');
  assert.equal(finished.location, null);
  assert.equal(reads, before);
  await publishRiderLocation(db, 'rider', 'test');
  assert.equal(events.length, 2);
});
