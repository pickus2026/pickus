import { createHash, createHmac, timingSafeEqual } from 'node:crypto';
import { z } from 'zod';
import { HttpError } from '../errors.js';
export type Environment = 'test' | 'live';
export const hash = (value: string) => createHash('sha256').update(value).digest('hex');
export const equal = (a: string, b: string) => timingSafeEqual(Buffer.from(hash(a)), Buffer.from(hash(b)));
export const sign = (secret: string, value: string) => createHmac('sha256', secret).update(value).digest('hex');
export function secret(name: string) {
  const value = process.env[name];
  if (!value || value.length < 32) throw new HttpError(503, `Configure ${name} with at least 32 characters`);
  return value;
}
export function publicBase() {
  const value = process.env.DELIVERY_PUBLIC_URL || '';
  const url = new URL(value || 'https://not-configured.invalid');
  if (!value || url.protocol !== 'https:' || url.username || url.password || url.search || url.hash)
    throw new HttpError(503, 'Configure DELIVERY_PUBLIC_URL as the public HTTPS backend URL');
  return value.replace(/\/+$/, '');
}
export function partnerConfig(environment: Environment) {
  if (environment === 'live' && process.env.URPHARMACY_LIVE_ENABLED !== 'true')
    throw new HttpError(503, 'Live partner orders are not enabled');
  const prefix = `URPHARMACY_${environment.toUpperCase()}`;
  const webhookUrl = process.env[`${prefix}_WEBHOOK_URL`] ?? '';
  const url = new URL(webhookUrl || 'https://not-configured.invalid');
  if (!webhookUrl || url.protocol !== 'https:' || url.username || url.password || url.hash)
    throw new HttpError(503, `Configure ${prefix}_WEBHOOK_URL as an HTTPS endpoint`);
  return { webhookUrl, webhookSecret: secret(`${prefix}_WEBHOOK_SECRET`), base: publicBase() };
}
export function apiEnvironment(key: string | undefined): Environment {
  if (!key) throw new HttpError(401, 'X-API-Key required');
  const test = process.env.URPHARMACY_TEST_API_KEY;
  const live = process.env.URPHARMACY_LIVE_API_KEY;
  if (test && live && equal(test, live)) throw new HttpError(503, 'Test and live keys must be different');
  if (test && test.length >= 32 && equal(test, key)) return 'test';
  if (live && live.length >= 32 && equal(live, key) && process.env.URPHARMACY_LIVE_ENABLED === 'true') return 'live';
  throw new HttpError(401, 'Invalid or disabled partner API key');
}
export const pointInput = z.object({
  latitude: z.number().min(-90).max(90), longitude: z.number().min(-180).max(180),
  plusCode: z.string().trim().min(3).max(80),
}).strict();
export const addressInput = pointInput.extend({
  name: z.string().trim().min(1).max(120), phone: z.string().regex(/^\+?[0-9]{10,15}$/),
  address: z.string().trim().max(500).optional(), area: z.string().trim().min(1).max(120),
}).strict();
export const quoteInput = z.object({ pickup: pointInput, dropoff: pointInput }).strict();
export const bookingInput = z.object({
  quoteId: z.uuid(), externalOrderId: z.string().trim().min(1).max(100),
  pickup: addressInput, dropoff: addressInput,
  paymentMode: z.literal('PREPAID'),
}).strict();
export const captainInput = z.object({
  id: z.string().min(1).max(100), name: z.string().trim().min(1).max(120),
  phone: z.string().regex(/^\+?[0-9]{10,15}$/),
  vehicleNumber: z.string().trim().max(30),
  online: z.boolean(), kycApproved: z.boolean(),
}).strict();
export type Captain = z.infer<typeof captainInput>;
export function numeric(name: string, fallback?: number) {
  const raw = process.env[name];
  const value = raw === undefined || raw === '' ? fallback : Number(raw);
  if (value === undefined || !Number.isFinite(value) || value < 0)
    throw new HttpError(503, `Configure ${name}`);
  return value;
}
export function photoLink(id: string, expires = Math.floor(Date.now() / 1000) + 7 * 86400) {
  return `${publicBase()}/api/delivery/photos/${id}?expires=${expires}&signature=${sign(secret('DELIVERY_LINK_SECRET'), `${id}.${expires}`)}`;
}
