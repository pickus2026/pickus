import { test, type TestContext } from 'node:test';
import assert from 'node:assert/strict';
import { partnerRiderLocation, publishRiderLocation } from '../src/delivery/rider-location.js';

function mockRoadRoute(t: TestContext) {
  const oldKey = process.env.GOOGLE_MAPS_API_KEY;
  process.env.GOOGLE_MAPS_API_KEY = 'test-only';
  t.after(() => { if (oldKey === undefined) delete process.env.GOOGLE_MAPS_API_KEY; else process.env.GOOGLE_MAPS_API_KEY = oldKey; });
  t.mock.method(globalThis, 'fetch', async () => new Response(JSON.stringify({
    routes: [{ distanceMeters: 3250, duration: '450s', polyline: { encodedPolyline: 'test' } }]
  })));
}

test('partner location events are ten-second-limited and stop after delivery', async t => {
  mockRoadRoute(t);
  const events: any[] = [];
  let reads = 0;
  const captain: any = { latitude: 11.519647, longitude: 77.436162, locationAccuracy: 15, locationUpdatedAt: new Date() };
  const order: any = { id: 'order', externalOrderId: 'UR-123', captainId: 'rider', environment: 'test', status: 'accepted', activeCaptainKey: 'test:rider', version: 1,
    pickup: { latitude: 11.52, longitude: 77.44 }, dropoff: { latitude: 11.53, longitude: 77.45 },
    quote: { durationSeconds: 600, distanceMeters: 46800, distanceSource: 'road_route' }, events: [] };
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
  assert.equal(location.deliveryKm, 46.8);
  assert.equal(location.estimatedMinutes, 10);
  assert.equal(location.deliveryDistanceSource, 'road_route');
  assert.equal(location.location?.latitude, captain.latitude);
  assert.ok(location.pickupDistanceKm >= 0);
  assert.ok(location.pickupEtaMinutes >= 1);
  assert.equal(location.deliveryEtaMinutes, location.pickupEtaMinutes + 10);
  assert.equal('customerDistanceKm' in location, false);
  await assert.rejects(partnerRiderLocation(db, 'live', 'order'), /not found/);
  await publishRiderLocation(db, 'rider', 'test');
  await publishRiderLocation(db, 'rider', 'test');
  assert.equal(events.length, 1);
  assert.equal(events[0].type, 'rider_location');
  assert.equal(events[0].payload.deliveryKm, 46.8);
  assert.equal(events[0].payload.estimatedMinutes, 10);
  assert.equal(events[0].payload.location.longitude, captain.longitude);
  assert.ok(events[0].payload.pickupDistanceMeters >= 0);
  assert.equal(events[0].payload.pickupEtaMinutes + 10, events[0].payload.deliveryEtaMinutes);
  assert.equal('customerDistanceMeters' in events[0].payload, false);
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

test('GPS entering each stop queues one arrival before rider confirmation', async t => {
  mockRoadRoute(t);
  const oldPublic = process.env.DELIVERY_PUBLIC_URL;
  process.env.DELIVERY_PUBLIC_URL = 'https://api.example';
  try {
    const events: any[] = [];
    const captain: any = { latitude: 11.52, longitude: 77.44, locationAccuracy: 15, locationUpdatedAt: new Date() };
    const order: any = { id: 'order', externalOrderId: 'UR-123', captainId: 'rider', environment: 'test',
      status: 'accepted', activeCaptainKey: 'test:rider', version: 1, pickup: { latitude: 11.52, longitude: 77.44 },
      dropoff: { latitude: 11.53, longitude: 77.45 }, captain: { name: 'Rider' }, trackingToken: 'token',
      failureReason: null, quote: { durationSeconds: 600, distanceMeters: 46800, distanceSource: 'road_route' }, events };
    const db: any = {
      $queryRaw: async () => [],
      captainAccount: { findUnique: async () => captain },
      deliveryOrder: { findFirst: async () => order, update: async () => ({ version: ++order.version }) },
      deliveryEvent: {
        findFirst: async () => events.filter(e => e.type === 'rider_location').at(-1),
        create: async ({ data }: any) => { events.push({ ...data, createdAt: new Date() }); },
      },
    };
    db.$transaction = (fn: any) => fn(db);
    await publishRiderLocation(db, 'rider', 'test');
    await publishRiderLocation(db, 'rider', 'test');
    const beforePickup = events.find(e => e.type === 'rider_location');
    assert.ok(beforePickup.payload.pickupDistanceMeters >= 0);
    assert.ok(beforePickup.payload.pickupEtaMinutes >= 1);
    assert.equal(beforePickup.payload.deliveryEtaMinutes, beforePickup.payload.pickupEtaMinutes + 10);
    assert.equal('customerDistanceMeters' in beforePickup.payload, false);
    assert.deepEqual(events.filter(e => e.payload.arrivalStage).map(e => [e.payload.arrivalStage, e.payload.message]),
      [['shop', 'Rider has reached the shop.']]);
    order.status = 'picked_up';
    captain.latitude = 11.53; captain.longitude = 77.45; captain.locationUpdatedAt = new Date();
    events.find(e => e.type === 'rider_location')!.createdAt = new Date(Date.now() - 11000);
    await publishRiderLocation(db, 'rider', 'test');
    await publishRiderLocation(db, 'rider', 'test');
    const afterPickup = events.filter(e => e.type === 'rider_location').at(-1);
    assert.ok(afterPickup.payload.customerDistanceMeters >= 0);
    assert.equal(afterPickup.payload.deliveryKm, 46.8);
    assert.ok(afterPickup.payload.deliveryEtaMinutes >= 1);
    assert.equal('pickupEtaMinutes' in afterPickup.payload, false);
    assert.equal('pickupDistanceMeters' in afterPickup.payload, false);
    const customerLocation = await partnerRiderLocation(db, 'test', 'order');
    assert.equal(customerLocation.deliveryKm, 46.8);
    assert.ok(customerLocation.deliveryEtaMinutes >= 1);
    assert.equal('pickupEtaMinutes' in customerLocation, false);
    assert.deepEqual(events.filter(e => e.payload.arrivalStage).map(e => [e.payload.arrivalStage, e.payload.message]), [
      ['shop', 'Rider has reached the shop.'], ['customer', 'Rider has reached the customer location.'],
    ]);
  } finally {
    if (oldPublic === undefined) delete process.env.DELIVERY_PUBLIC_URL;
    else process.env.DELIVERY_PUBLIC_URL = oldPublic;
  }
});
