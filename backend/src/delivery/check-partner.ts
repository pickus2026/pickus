import 'dotenv/config';
import { database } from '../db.js';

const configured = (name: string, minimum = 1) => (process.env[name]?.length ?? 0) >= minimum;
const db = database();
try {
  const pricing = await db.deliveryPricing.findMany({ select: { environment: true, enabled: true, taxIncluded: true } });
  for (const environment of ['test', 'live'] as const) {
    const prefix = `URPHARMACY_${environment.toUpperCase()}`;
    const row = pricing.find(value => value.environment === environment);
    const checks = {
      apiKey: configured(`${prefix}_API_KEY`, 32),
      pricing: !!row?.enabled && !!row.taxIncluded,
      publicUrl: configured('DELIVERY_PUBLIC_URL'),
      photoLinks: configured('DELIVERY_LINK_SECRET', 32),
      webhookUrl: configured(`${prefix}_WEBHOOK_URL`),
      webhookSecret: configured(`${prefix}_WEBHOOK_SECRET`, 32),
      roadRouting: environment === 'test' || configured('DELIVERY_OSRM_URL') || configured('GOOGLE_MAPS_API_KEY'),
      liveEnabled: environment === 'test' || process.env.URPHARMACY_LIVE_ENABLED === 'true',
    };
    console.log(`${environment}: ${Object.entries(checks).map(([key, ready]) => `${key}=${ready ? 'ready' : 'missing'}`).join(' ')}`);
  }
  console.log('Webhook worker runtime and remote deployment must be checked separately.');
} finally {
  await db.$disconnect();
}
