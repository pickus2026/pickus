import 'dotenv/config';
import { createServer } from 'node:http';
import { createHmac, randomUUID, timingSafeEqual } from 'node:crypto';
import { deliverEvent } from './webhooks.js';

const secret = process.env.URPHARMACY_TEST_WEBHOOK_SECRET;
if (!secret || secret.length < 32) throw new Error('Run npm run setup:partner first');
const oldUrl = process.env.URPHARMACY_TEST_WEBHOOK_URL;
process.env.URPHARMACY_TEST_WEBHOOK_URL = 'https://local-test-receiver.example/updates';

const received: string[] = [];
let failOnce = true;
const receiver = createServer(async (req, res) => {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(Buffer.from(chunk));
  const raw = Buffer.concat(chunks);
  const timestamp = req.headers['x-pickus-timestamp'];
  const signature = req.headers['x-pickus-signature'];
  const expected = `sha256=${createHmac('sha256', secret).update(`${timestamp}.${raw.toString('utf8')}`).digest('hex')}`;
  const valid = typeof signature === 'string' &&
    Buffer.byteLength(signature) === Buffer.byteLength(expected) &&
    timingSafeEqual(Buffer.from(signature), Buffer.from(expected)) &&
    typeof timestamp === 'string' && Math.abs(Date.now() / 1000 - Number(timestamp)) < 60;
  if (!valid) { res.writeHead(401).end(); return; }
  const body = JSON.parse(raw.toString('utf8')) as {
    eventId: string; type: string; version: number; environment: string; occurredAt: string;
    data: { bookingId: string; externalOrderId: string; status: string;
      rider: unknown; reason: string | null; trackingUrl?: string; photoUrl?: string };
  };
  if (req.headers['x-pickus-event-id'] !== body.eventId || !body.data.bookingId) {
    res.writeHead(400).end(); return;
  }
  if (body.type === 'picked_up' && !body.data.photoUrl) { res.writeHead(400).end(); return; }
  if (body.type === 'failed' && failOnce) {
    failOnce = false;
    console.log(`RECEIVED ${body.type}: signature valid, responding HTTP 500 to test retry`);
    res.writeHead(500).end();
    return;
  }
  received.push(body.type);
  console.log('RECEIVED', JSON.stringify({
    eventId: body.eventId, type: body.type, version: body.version,
    environment: body.environment, occurredAt: body.occurredAt,
    data: { ...body.data,
      trackingUrl: body.data.trackingUrl ? '<test tracking URL>' : null,
      ...(body.data.photoUrl ? { photoUrl: '<signed test photo URL>' } : {}),
    }, signatureVerified: true, response: 200,
  }));
  res.writeHead(200).end();
});

try {
  await new Promise<void>(resolve => receiver.listen(0, '127.0.0.1', resolve));
  const address = receiver.address();
  if (!address || typeof address === 'string') throw new Error('Receiver did not start');
  const localUrl = `http://127.0.0.1:${address.port}/updates`;
  const transport: typeof fetch = (_url, init) => fetch(localUrl, init);
  const saved = new Map<string, Record<string, unknown>>();
  const db: any = { deliveryEvent: {
    count: async () => 0,
    update: async ({ where, data }: { where: { id: string }; data: Record<string, unknown> }) => {
      saved.set(where.id, data);
    },
  } };
  for (const type of ['rider_assigned', 'picked_up', 'delivered', 'failed', 'cancelled']) {
    const event: any = {
      id: randomUUID(), orderId: randomUUID(), version: 1, environment: 'test',
      type, createdAt: new Date(), attempts: 0,
      payload: { bookingId: randomUUID(), externalOrderId: 'WEBHOOK-LOCAL-CHECK',
        status: type, internalStatus: type, rider: type === 'failed' ? null : {
          name: 'Test Rider', phone: '+12025550100', vehicleNumber: 'TEST-RIDER',
        },
        trackingUrl: 'https://pickus-production.up.railway.app/api/delivery/track/test',
        reason: type === 'failed' ? 'no_rider_found' : null,
        photoId: ['picked_up', 'delivered'].includes(type) ? randomUUID() : null },
    };
    await deliverEvent(db, event, transport);
    if (type === 'failed') {
      if (saved.get(event.id)?.lastError !== 'http_500') throw new Error('Webhook retry was not queued');
      await deliverEvent(db, event, transport);
    }
    if (!(saved.get(event.id)?.deliveredAt instanceof Date)) throw new Error(`${type} was not acknowledged`);
  }
  if (received.join(',') !== 'rider_assigned,picked_up,delivered,failed,cancelled')
    throw new Error('Receiver did not persist every event');
  console.log('Local webhook receiver verified: signature, five event types, photo links, HTTP 200 acknowledgment, and retry after HTTP 500.');
} finally {
  await new Promise<void>(resolve => receiver.close(() => resolve()));
  if (oldUrl === undefined) delete process.env.URPHARMACY_TEST_WEBHOOK_URL;
  else process.env.URPHARMACY_TEST_WEBHOOK_URL = oldUrl;
}
