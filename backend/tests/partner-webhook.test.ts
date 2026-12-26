import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { deliverEvent, webhookBody } from '../src/delivery/webhooks.js';

test('shop and customer arrival messages appear in partner webhook bodies', () => {
  for (const [internalStatus, status, arrivalStage, message] of [
    ['at_pickup', 'rider_assigned', 'shop', 'Rider has reached the shop.'],
    ['at_delivery', 'picked_up', 'customer', 'Rider has reached the customer location.'],
  ]) {
    const body = JSON.parse(webhookBody({
      id: `event-${arrivalStage}`, version: 3, environment: 'test', type: 'status_updated',
      createdAt: new Date('2026-12-26T10:00:00Z'),
      payload: { bookingId: 'booking-1', externalOrderId: 'order-1', internalStatus, status, arrivalStage, message, photoId: null },
    } as any));
    assert.equal(body.type, 'status_updated');
    assert.equal(body.data.status, status);
    assert.equal(body.data.arrivalStage, arrivalStage);
    assert.equal(body.data.message, message);
    assert.equal(body.data.internalStatus, undefined);
  }
});

test('partner webhook is signed and acknowledged once', async () => {
  const oldUrl = process.env.URPHARMACY_TEST_WEBHOOK_URL;
  const oldSecret = process.env.URPHARMACY_TEST_WEBHOOK_SECRET;
  const oldPublic = process.env.DELIVERY_PUBLIC_URL;
  try {
    process.env.URPHARMACY_TEST_WEBHOOK_URL = 'https://partner.example/webhook';
    process.env.URPHARMACY_TEST_WEBHOOK_SECRET = 'a'.repeat(40);
    process.env.DELIVERY_PUBLIC_URL = 'https://api.example';
    const event: any = { id: 'event-1', orderId: 'order-1', version: 1,
      environment: 'test', type: 'rider_assigned', createdAt: new Date(), attempts: 0,
      payload: { bookingId: 'order-1', externalOrderId: 'partner-1', status: 'rider_assigned',
        internalStatus: 'accepted', rider: { name: 'Rider' }, trackingUrl: 'https://api.example/track', reason: null } };
    let updated: any;
    const db: any = { deliveryEvent: {
      count: async () => 0,
      update: async (value: any) => { updated = value; },
    } };
    await deliverEvent(db, event, async (url, init) => {
      assert.equal(url, 'https://partner.example/webhook');
      const headers = init?.headers as Record<string, string>;
      const raw = String(init?.body);
      assert.equal(headers['X-Pickus-Event-Id'], event.id);
      assert.equal(headers['X-Pickus-Signature'], `sha256=${createHmac('sha256', process.env.URPHARMACY_TEST_WEBHOOK_SECRET!).update(`${headers['X-Pickus-Timestamp']}.${raw}`).digest('hex')}`);
      assert.equal(JSON.parse(raw).data.status, 'rider_assigned');
      return new Response('', { status: 200 });
    });
    assert.equal(updated.where.id, event.id);
    assert.ok(updated.data.deliveredAt instanceof Date);
  } finally {
    if (oldUrl === undefined) delete process.env.URPHARMACY_TEST_WEBHOOK_URL;
    else process.env.URPHARMACY_TEST_WEBHOOK_URL = oldUrl;
    if (oldSecret === undefined) delete process.env.URPHARMACY_TEST_WEBHOOK_SECRET;
    else process.env.URPHARMACY_TEST_WEBHOOK_SECRET = oldSecret;
    if (oldPublic === undefined) delete process.env.DELIVERY_PUBLIC_URL;
    else process.env.DELIVERY_PUBLIC_URL = oldPublic;
  }
});
