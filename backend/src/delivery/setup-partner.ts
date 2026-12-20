import { randomBytes } from 'node:crypto';
import { readFileSync, appendFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Run from backend; generated values stay in the ignored local .env file.
const path = resolve('.env');
const existing = readFileSync(path, 'utf8');
const names = new Set([...existing.matchAll(/^([A-Z0-9_]+)=/gm)].map(match => match[1]));
const values: Record<string, string> = {
  DELIVERY_PUBLIC_URL: 'https://pickus-production.up.railway.app',
  DELIVERY_LINK_SECRET: randomBytes(32).toString('hex'),
  URPHARMACY_TEST_API_KEY: randomBytes(32).toString('hex'),
  URPHARMACY_LIVE_API_KEY: randomBytes(32).toString('hex'),
  URPHARMACY_TEST_WEBHOOK_SECRET: randomBytes(32).toString('hex'),
  URPHARMACY_LIVE_WEBHOOK_SECRET: randomBytes(32).toString('hex'),
  URPHARMACY_LIVE_ENABLED: 'false',
};
const additions = Object.entries(values).filter(([name]) => !names.has(name));
if (additions.length) {
  appendFileSync(path, `${existing.endsWith('\n') ? '' : '\n'}\n# UrPharmacy partner integration (server only)\n${additions.map(([name, value]) => `${name}=${value}`).join('\n')}\n`, { mode: 0o600 });
}
console.log(`Partner configuration prepared: ${additions.map(([name]) => name).join(', ') || 'already present'}.`);
console.log('Keep credentials private. Set webhook URLs and deployment environment separately. Live access remains disabled.');
