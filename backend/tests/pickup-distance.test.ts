import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pickupRouteDetails } from '../src/delivery/pricing.js';
import { move, partnerOrder } from '../src/delivery/service.js';
import { deliverEvent } from '../src/delivery/webhooks.js';

test('pickup distance and ETA use the same Google road route as captain navigation', async t => {
  const previousOsrm = process.env.DELIVERY_OSRM_URL;
  const previousGoogle = process.env.GOOGLE_MAPS_API_KEY;
  const rider = { latitude: 13, longitude: 80 }, shop = { latitude: 13.01, longitude: 80 };
  try {
    process.env.DELIVERY_OSRM_URL = 'https://routing.example';
    process.env.GOOGLE_MAPS_API_KEY = 'test-only';
    t.mock.method(globalThis, 'fetch', async (_url: unknown, init: RequestInit) => {
      const request = JSON.parse(String(init.body));
      assert.deepEqual(request.origin.location.latLng, rider);
      assert.deepEqual(request.destination.location.latLng, shop);
      return new Response(JSON.stringify({ routes: [{ distanceMeters: 3250, duration: '450s', polyline: { encodedPolyline: 'test' } }] }));
    });
    assert.deepEqual(await pickupRouteDetails('live', rider, shop), { etaMinutes: 8, distanceMeters: 3250, distanceSource: 'road_route' });
    t.mock.restoreAll();
    t.mock.method(globalThis, 'fetch', async () => { throw new Error('offline'); });
    await assert.rejects(pickupRouteDetails('live', rider, shop), /Road route is temporarily unavailable/);
    await assert.rejects(pickupRouteDetails('test', rider, shop), /Road route is temporarily unavailable/);
    t.mock.restoreAll();
    delete process.env.DELIVERY_OSRM_URL;
    process.env.GOOGLE_MAPS_API_KEY = 'test-only';
    t.mock.method(globalThis, 'fetch', async (_url: unknown, init: RequestInit) => {
      const request = JSON.parse(String(init.body));
      assert.deepEqual(request.origin.location.latLng, rider);
      assert.deepEqual(request.destination.location.latLng, shop);
      return new Response(JSON.stringify({ routes: [{ distanceMeters: 4125, duration: '601s', polyline: { encodedPolyline: 'test' } }] }));
    });
    assert.deepEqual(await pickupRouteDetails('live', rider, shop), { etaMinutes: 11, distanceMeters: 4125, distanceSource: 'road_route' });
  } finally {
    t.mock.restoreAll();
    if (previousOsrm === undefined) delete process.env.DELIVERY_OSRM_URL; else process.env.DELIVERY_OSRM_URL = previousOsrm;
    if (previousGoogle === undefined) delete process.env.GOOGLE_MAPS_API_KEY; else process.env.GOOGLE_MAPS_API_KEY = previousGoogle;
  }
});

test('assignment persists rider-to-shop kilometres and sends them with ETA to the partner', async t => {
  const config = {
    DELIVERY_OSRM_URL: 'https://routing.example', GOOGLE_MAPS_API_KEY: 'test-only', DELIVERY_PUBLIC_URL: 'https://api.example',
    URPHARMACY_LIVE_ENABLED: 'true', URPHARMACY_LIVE_WEBHOOK_URL: 'https://partner.example/events',
    URPHARMACY_LIVE_WEBHOOK_SECRET: 'test-signing-secret-'.repeat(3),
  };
  const previous = Object.fromEntries(Object.keys(config).map(key => [key, process.env[key]]));
  Object.assign(process.env, config);
  try {
    const events: any[] = [];
    const captain: any = { id: 'rider', name: 'Test', phone: '9999999999', email: 'rider@example.com', active: true,
      online: true, kyc: { status: 'approved' }, vehicle: { plate: 'TEST' }, settings: {},
      latitude: 13, longitude: 80, locationAccuracy: 10, locationUpdatedAt: new Date() };
    const order: any = { id: 'order', externalOrderId: 'partner-order', environment: 'live', status: 'requested',
      version: 0, captainId: null, photos: [], events, trackingToken: 'tracking', failureReason: null,
      assignmentDeadline: new Date(Date.now() + 60000), pickup: { latitude: 13.01, longitude: 80 }, dropoff: { latitude: 13.02, longitude: 80 },
      quote: { farePaise: 10000, durationSeconds: 600, distanceMeters: 5000, distanceSource: 'road_route' } };
    const db: any = {
      $queryRaw: async () => [],
      captainAccount: { findUnique: async () => captain },
      deliveryDispatchSettings: { findUnique: async () => ({ radiusEnabled: true, radiusMeters: 5000 }) },
      deliveryOrder: {
        findFirst: async () => order,
        update: async ({ data }: any) => { const version = order.version + 1; Object.assign(order, data, { version }); return order; },
      },
      deliveryEvent: {
        create: async ({ data }: any) => { events.push({ ...data, id: 'event', createdAt: new Date(), attempts: 0 }); },
        count: async () => 0,
        update: async ({ data }: any) => Object.assign(events[0], data),
      },
    };
    db.$transaction = (fn: any) => fn(db);
    assert.equal(partnerOrder(order).pickupDistanceKm, null);
    t.mock.method(globalThis, 'fetch', async () => new Response(JSON.stringify({ routes: [{ distanceMeters: 3250, duration: '450s', polyline: { encodedPolyline: 'test' } }] })));
    await move(db, 'live', captain, order.id, { action: 'accepted' });
    const snapshot = partnerOrder(order);
    assert.equal(snapshot.deliveryKm, 5);
    assert.equal(snapshot.estimatedMinutes, 10);
    assert.equal(snapshot.deliveryDistanceSource, 'road_route');
    assert.equal(snapshot.pickupDistanceKm, 3.25);
    assert.equal(snapshot.pickupDistanceMeters, 3250);
    assert.equal(snapshot.pickupDistanceSource, 'road_route');
    assert.equal('customerDistanceKm' in snapshot, false);
    assert.equal(snapshot.pickupEtaMinutes, 8);
    assert.equal(snapshot.deliveryEtaMinutes, 18);
    let received = false;
    await deliverEvent(db, events[0], async (_url, init) => {
      const event = JSON.parse(String(init?.body));
      assert.equal(event.type, 'rider_assigned');
      assert.equal(event.data.pickupDistanceKm, 3.25);
      assert.equal(event.data.deliveryKm, 5);
      assert.equal(event.data.estimatedMinutes, 10);
      assert.equal(event.data.deliveryDistanceSource, 'road_route');
      assert.equal(event.data.pickupDistanceMeters, 3250);
      assert.equal(event.data.pickupDistanceSource, 'road_route');
      assert.equal('customerDistanceKm' in event.data, false);
      assert.equal(event.data.pickupEtaMinutes, 8);
      received = true;
      return new Response('', { status: 200 });
    });
    assert.equal(received, true);
    assert.ok(events[0].deliveredAt instanceof Date);
    await move(db, 'live', captain, order.id, { action: 'accepted' });
    assert.equal(events.length, 1);
  } finally {
    t.mock.restoreAll();
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key]; else process.env[key] = value;
    }
  }
});
