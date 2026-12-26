import type { Prisma, PrismaClient } from '@prisma/client';
import { maxLocationAgeMs, maxLocationAccuracyMeters, withinStopRadius } from './dispatch.js';
import { publicBase } from './config.js';
import { getOrder, partnerStatus } from './service.js';
import { pickupRouteDetails } from './pricing.js';
import type { Environment } from './config.js';

const activeStatuses = ['accepted', 'at_pickup', 'picked_up', 'at_delivery', 'return_requested'];
const activeOrder = (order: { status: string; activeCaptainKey: string | null }) =>
  order.activeCaptainKey !== null && (activeStatuses.includes(order.status) || order.status === 'failed');

function coordinates(captain: { latitude: number | null; longitude: number | null; locationAccuracy: number | null; locationUpdatedAt: Date | null } | null, now = Date.now()) {
  if (!captain || captain.latitude === null || captain.longitude === null ||
      captain.locationAccuracy === null || captain.locationAccuracy > maxLocationAccuracyMeters ||
      !captain.locationUpdatedAt || now - captain.locationUpdatedAt.getTime() > maxLocationAgeMs ||
      captain.locationUpdatedAt.getTime() > now + 10000) return null;
  return { latitude: captain.latitude, longitude: captain.longitude,
    accuracyMeters: captain.locationAccuracy, capturedAt: captain.locationUpdatedAt.toISOString() };
}

async function routeForStage(environment: string, location: { latitude: number; longitude: number }, order: { status: string; pickupAt: Date | null; pickup: unknown; dropoff: unknown; quote: { durationSeconds: number } }) {
  const rider = { latitude: location.latitude, longitude: location.longitude };
  const customerStage = order.status !== 'return_requested' &&
    (!!order.pickupAt || ['picked_up', 'at_delivery'].includes(order.status));
  const route = await pickupRouteDetails(environment as Environment, rider,
    (customerStage ? order.dropoff : order.pickup) as { latitude: number; longitude: number });
  return customerStage
    ? { customerDistanceMeters: route.distanceMeters, customerDistanceKm: route.distanceMeters / 1000,
        customerDistanceSource: route.distanceSource,
        ...(order.status === 'failed' ? {} : { deliveryEtaMinutes: route.etaMinutes, etaType: 'estimate_not_guarantee' }) }
    : { pickupDistanceMeters: route.distanceMeters, pickupDistanceKm: route.distanceMeters / 1000,
        pickupDistanceSource: route.distanceSource,
        ...(['accepted', 'at_pickup'].includes(order.status)
          ? { pickupEtaMinutes: route.etaMinutes,
              deliveryEtaMinutes: route.etaMinutes + Math.ceil(order.quote.durationSeconds / 60),
              etaType: 'estimate_not_guarantee' }
          : {}) };
}

export async function partnerRiderLocation(db: PrismaClient, environment: string, id: string) {
  const order = await getOrder(db, environment, id);
  const trackingActive = !!order.captainId && activeOrder(order);
  const captain = trackingActive ? await db.captainAccount.findUnique({ where: { id: order.captainId! } }) : null;
  const location = coordinates(captain);
  const routeDetails = location ? await routeForStage(environment, location, order).catch(() => null) : null;
  return { bookingId: order.id, externalOrderId: order.externalOrderId, environment: order.environment,
    status: partnerStatus(order.status), trackingActive, refreshIntervalSeconds: 10,
    deliveryKm: order.quote.distanceMeters / 1000, estimatedMinutes: Math.ceil(order.quote.durationSeconds / 60),
    deliveryDistanceSource: order.quote.distanceSource,
    location, locationState: !trackingActive ? 'inactive' : location ? 'available' : 'unavailable', ...routeDetails };
}

// GPS writes may be more frequent during arrival/proof checks. Queue at most one
// partner location event per ten seconds, with the same lock order as rider actions.
export async function publishRiderLocation(db: PrismaClient, captainId: string, environment: string) {
  await db.$transaction(async (tx: Prisma.TransactionClient) => {
    await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${captainId} FOR UPDATE`;
    const captain = await tx.captainAccount.findUnique({ where: { id: captainId } });
    const location = coordinates(captain);
    if (!location) return;
    const candidate = await tx.deliveryOrder.findFirst({ where: { environment, captainId, activeCaptainKey: { not: null } }, select: { id: true } });
    if (!candidate) return;
    await tx.$queryRaw`SELECT id FROM "DeliveryOrder" WHERE id = ${candidate.id} FOR UPDATE`;
    const order = await getOrder(tx, environment, candidate.id);
    if (order.captainId !== captainId || !activeOrder(order)) return;
    const arrivalStage = order.status === 'accepted' ? 'shop' : order.status === 'picked_up' ? 'customer' : null;
    if (arrivalStage && withinStopRadius(captain, arrivalStage === 'shop' ? order.pickup : order.dropoff)) {
      const alreadyArrived = order.events.some(event =>
        (event.payload as Record<string, unknown>).arrivalStage === arrivalStage);
      if (!alreadyArrived) {
        const updated = await tx.deliveryOrder.update({ where: { id: order.id }, data: { version: { increment: 1 } }, select: { version: true } });
        await tx.deliveryEvent.create({ data: { orderId: order.id, environment, version: updated.version, type: 'status_updated',
          payload: { bookingId: order.id, externalOrderId: order.externalOrderId, status: partnerStatus(order.status),
            internalStatus: order.status, arrivalStage,
            message: arrivalStage === 'shop' ? 'Rider has reached the shop.' : 'Rider has reached the customer location.',
            rider: order.captain ?? null, trackingUrl: `${publicBase()}/api/delivery/track/${order.trackingToken}`,
            reason: order.failureReason, photoId: null } } });
      }
    }
    const previous = await tx.deliveryEvent.findFirst({ where: { orderId: order.id, type: 'rider_location' }, orderBy: { createdAt: 'desc' } });
    if (previous && Date.now() - previous.createdAt.getTime() < 10000) return;
    const routeDetails = await routeForStage(environment, location, order).catch(() => null);
    const updated = await tx.deliveryOrder.update({ where: { id: order.id }, data: { version: { increment: 1 } }, select: { version: true } });
    await tx.deliveryEvent.create({ data: { orderId: order.id, environment, version: updated.version, type: 'rider_location',
      payload: { bookingId: order.id, externalOrderId: order.externalOrderId,
        status: partnerStatus(order.status), location,
        deliveryKm: order.quote.distanceMeters / 1000, estimatedMinutes: Math.ceil(order.quote.durationSeconds / 60),
        deliveryDistanceSource: order.quote.distanceSource, ...routeDetails } } });
  });
}
