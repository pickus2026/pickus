import 'dotenv/config';
import { database } from '../dist/db.js';

// Read-only delivery audit. Never prints credentials, recipient URLs or rider data.
const db = database();
try {
  const configured = key => Boolean(process.env[key]);
  console.log(JSON.stringify({ datastore: process.env.DATASTORE || 'postgres', configuration: ['test', 'live'].map(environment => {
    const prefix = `URPHARMACY_${environment.toUpperCase()}`;
    return { environment, webhookUrlConfigured: configured(`${prefix}_WEBHOOK_URL`),
      signingSecretConfigured: (process.env[`${prefix}_WEBHOOK_SECRET`]?.length || 0) >= 32,
      enabled: environment === 'test' || process.env.URPHARMACY_LIVE_ENABLED === 'true' };
  }) }));
  const events = await db.deliveryEvent.findMany({ where: { type: 'status_updated' },
    orderBy: { createdAt: 'desc' }, take: 100,
    select: { id: true, orderId: true, version: true, environment: true, payload: true,
      createdAt: true, deliveredAt: true, attempts: true, lastError: true, nextAttemptAt: true } });
  const arrivals = events.filter(event => ['shop', 'customer'].includes(event.payload?.arrivalStage));
  console.log(JSON.stringify({ inspectedStatusEvents: events.length, arrivalsFound: arrivals.length }));
  for (const event of arrivals.slice(0, 20)) {
    const earlierPending = event.deliveredAt ? 0 : await db.deliveryEvent.count({
      where: { orderId: event.orderId, version: { lt: event.version }, deliveredAt: null },
    });
    console.log(JSON.stringify({ eventId: event.id, bookingId: event.orderId, environment: event.environment,
      stage: event.payload.arrivalStage, message: event.payload.message, internalStatus: event.payload.internalStatus,
      createdAt: event.createdAt, acknowledgedAt: event.deliveredAt,
      attempts: event.attempts, lastError: event.lastError, earlierPending, nextAttemptAt: event.nextAttemptAt }));
  }
  console.log(JSON.stringify({ pendingWebhooks: await db.deliveryEvent.count({ where: { deliveredAt: null } }) }));
} catch (error) {
  console.error(JSON.stringify({ auditFailed: error?.name || 'Error', code: error?.code || null }));
  process.exitCode = 1;
} finally { await db.$disconnect(); }
