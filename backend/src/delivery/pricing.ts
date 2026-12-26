import type { DeliveryPricing } from '@prisma/client';
import { HttpError } from '../errors.js';
import { numeric, type Environment } from './config.js';
import { drivingRoute } from './navigation-route.js';
type Point = { latitude: number; longitude: number };
export function straightDistance(a: Point, b: Point) {
  const rad = Math.PI / 180;
  const dLat = (b.latitude - a.latitude) * rad, dLon = (b.longitude - a.longitude) * rad;
  const x = Math.sin(dLat / 2) ** 2 + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.sin(dLon / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(x), Math.sqrt(Math.max(0, 1 - x)));
}
export type PickupRoute = { etaMinutes: number; distanceMeters: number; distanceSource: 'road_route' | 'approximate' | 'sandbox_estimate' };
export async function pickupRouteDetails(environment: Environment, rider: Point, pickup: Point): Promise<PickupRoute> {
  const approximate = (): PickupRoute => {
    const distanceMeters = Math.ceil(straightDistance(rider, pickup) * 1.3);
    return { etaMinutes: Math.max(1, Math.ceil(distanceMeters / (20000 / 3600) / 60)), distanceMeters,
      distanceSource: environment === 'test' ? 'sandbox_estimate' : 'approximate' };
  };
  const roadRoute = (distance: number, seconds: number): PickupRoute => {
    if (!Number.isFinite(distance) || distance < 0 || !Number.isFinite(seconds) || seconds < 0) throw new Error('Invalid route');
    return { etaMinutes: Math.max(1, Math.ceil(seconds / 60)), distanceMeters: Math.ceil(distance), distanceSource: 'road_route' };
  };
  if (environment === 'test') return approximate();
  const routing = process.env.DELIVERY_OSRM_URL;
  if (routing) {
    const base = new URL(routing);
    if (base.protocol !== 'https:' || base.username || base.password) throw new HttpError(503, 'Configure an HTTPS routing service');
    const coordinates = `${rider.longitude},${rider.latitude};${pickup.longitude},${pickup.latitude}`;
    try {
      const response = await fetch(`${routing.replace(/\/+$/, '')}/route/v1/driving/${coordinates}?overview=false`, { signal: AbortSignal.timeout(5000), redirect: 'error' });
      if (!response.ok) throw new Error('Routing failed');
      const body = await response.json() as { routes?: { distance: number; duration: number }[] };
      const route = body.routes?.[0];
      if (!route) throw new Error('Invalid route');
      return roadRoute(route.distance, route.duration);
    } catch { return approximate(); }
  }
  if (process.env.GOOGLE_MAPS_API_KEY) {
    try {
      const route = await drivingRoute(rider, pickup);
      return roadRoute(route.distanceMeters, route.durationSeconds);
    }
    catch { return approximate(); }
  }
  return approximate();
}
export async function priceRoute(environment: Environment, pickup: Point, dropoff: Point, pricing: DeliveryPricing) {
  if (!pricing.enabled || !pricing.taxIncluded) throw new HttpError(503, 'Enable tax-inclusive delivery pricing in the admin panel');
  const center = { latitude: numeric('DELIVERY_CENTER_LAT', 11.3410), longitude: numeric('DELIVERY_CENTER_LNG', 77.7172) };
  const radius = numeric('DELIVERY_RADIUS_KM', 25) * 1000;
  if ([pickup, dropoff].some(p => straightDistance(center, p) > radius)) throw new HttpError(422, 'Pickup and dropoff must be inside the supported Erode delivery area');
  let distanceMeters: number, durationSeconds: number, distanceSource: string;
  const routing = process.env.DELIVERY_OSRM_URL;
  if (environment === 'test') {
    distanceMeters = Math.max(100, Math.ceil(straightDistance(pickup, dropoff) * 1.3));
    durationSeconds = Math.ceil(distanceMeters / (20000 / 3600)); distanceSource = 'sandbox_estimate';
  } else if (routing) {
    const base = new URL(routing);
    if (base.protocol !== 'https:' || base.username || base.password) throw new HttpError(503, 'Configure an HTTPS routing service');
    const coordinates = `${pickup.longitude},${pickup.latitude};${dropoff.longitude},${dropoff.latitude}`;
    let response;
    try {
      response = await fetch(`${routing.replace(/\/+$/, '')}/route/v1/driving/${coordinates}?overview=false`, { signal: AbortSignal.timeout(5000), redirect: 'error' });
      if (!response.ok) throw new Error('Routing failed');
      const body = await response.json() as { routes?: { distance: number; duration: number }[] };
      const route = body.routes?.[0];
      if (!route || !Number.isFinite(route.distance) || !Number.isFinite(route.duration) || route.distance < 0 || route.duration < 0) throw new Error('Invalid route');
      distanceMeters = Math.ceil(route.distance); durationSeconds = Math.ceil(route.duration); distanceSource = 'road_route';
    } catch { throw new HttpError(503, 'Routing service unavailable; retry the quote'); }
  } else if (process.env.GOOGLE_MAPS_API_KEY) {
    const route = await drivingRoute(pickup, dropoff);
    distanceMeters = Math.ceil(route.distanceMeters);
    durationSeconds = Math.ceil(route.durationSeconds);
    distanceSource = 'road_route';
  } else throw new HttpError(503, 'Configure road routing before live quotes');
  const hour = Number(new Intl.DateTimeFormat('en-GB', { timeZone: 'Asia/Kolkata', hour: '2-digit', hourCycle: 'h23' }).format(new Date()));
  const night = hour >= 22 || hour < 6;
  const farePaise = Math.max(pricing.minimumFeePaise,
    pricing.baseFeePaise + Math.round(Math.max(0, distanceMeters - pricing.includedMeters) * pricing.perKmPaise / 1000)
      + (night ? pricing.nightChargePaise : 0));
  if (!Number.isSafeInteger(farePaise) || farePaise > 10000000) throw new HttpError(422, 'Route exceeds fare limit');
  return { distanceMeters, durationSeconds, distanceSource, farePaise,
    captainFeePaise: farePaise - Math.round(farePaise * pricing.commissionPercent / 100) + pricing.incentivePaise,
    incentivePaise: pricing.incentivePaise,
    pricingVersion: pricing.version,
    pickupEtaMinutes: Math.ceil(numeric('DELIVERY_PICKUP_ETA_MINUTES', 15)) };
}
