import 'dotenv/config';
import { waitForWorkerLease, workerLease } from '../datastore/worker-lease.js';
import { setTimeout as delay } from 'node:timers/promises';
import { database } from '../db.js';
import { expireUnassigned } from './service.js';
import { deliverEvent } from './webhooks.js';
import { logEvent } from '../logger.js';
const db = database(), lock = workerLease('delivery', () => { logEvent('error', 'delivery.worker_lock_lost'); process.exit(1); });
let stopping = false;
for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => { stopping = true; });
try {
  const acquired = await waitForWorkerLease(lock, () => stopping, () =>
    logEvent('info', 'delivery.worker_standby'));
  if (acquired) logEvent('info', 'delivery.worker_ready');
  while (!stopping) {
    try {
      await lock.assertHeld();
      await expireUnassigned(db);
      if (process.env.AWS_BRIDGE_NONCE_ENABLED !== 'true')
        await db.deliveryBridgeNonce.deleteMany({ where: { expiresAt: { lt: new Date() } } });
      const events = await db.deliveryEvent.findMany({ where: { deliveredAt: null, nextAttemptAt: { lte: new Date() } }, orderBy: { createdAt: 'asc' }, take: 100 });
      for (const event of events) { if (stopping) break; await lock.assertHeld(); await deliverEvent(db, event); }
    } catch { logEvent('error', 'delivery.worker_iteration_failed'); }
    if (!stopping) await delay(2000);
  }
} finally { await lock.close(); await db.$disconnect(); }
