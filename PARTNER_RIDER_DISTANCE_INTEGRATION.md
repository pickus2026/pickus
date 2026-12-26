# UrPharmacy rider distance and live location integration

This guide describes how UrPharmacy receives the rider's distance to the current delivery stop. Before pickup, only rider-to-shop distance is sent. After pickup, only rider-to-customer distance is sent. The existing quote distance measures **shop to customer** and is a different value.

## Connection

Pickus API base URL: `https://pickus-production.up.railway.app/api/partners/urpharmacy/v1`

UrPharmacy calls Pickus from its backend with `X-API-Key: <test-or-live-key>`. Pickus sends signed webhooks to UrPharmacy's live receiver at `https://urpharmacy.up.railway.app/delivery/webhook`. Exchange the API key and webhook signing secret through a secure channel; test and live credentials are separate.

1. Pickus configures `URPHARMACY_LIVE_WEBHOOK_URL=https://urpharmacy.up.railway.app/delivery/webhook` on the hosted backend, together with a distinct live API key and webhook signing secret.
2. Pickus shares the live API key and webhook signing secret with UrPharmacy through a secure channel after deployment and verification.
3. UrPharmacy creates a quote and booking using the [full partner API handoff](URPHARMACY_PARTNER_API_HANDOFF.md), then stores `bookingId` with its `externalOrderId`.
4. When Pickus sends `rider_assigned`, UrPharmacy saves the rider, ETA, and rider-to-shop distance snapshot.
5. While `trackingActive` is true, UrPharmacy consumes `rider_location` webhooks or polls `GET /orders/{bookingId}/location` every 10 seconds to refresh the map, current-stop distance, and ETA.

## Assignment webhook

Pickus POSTs this event to UrPharmacy's configured webhook URL. The numbers below are illustrative.

```json
{
  "eventId": "<EVENT_UUID>",
  "type": "rider_assigned",
  "version": 1,
  "environment": "test",
  "occurredAt": "<ISO_8601_UTC>",
  "data": {
    "bookingId": "<BOOKING_UUID>",
    "externalOrderId": "UR-ORDER-12345",
    "status": "rider_assigned",
    "deliveryKm": 46.8,
    "estimatedMinutes": 60,
    "deliveryDistanceSource": "road_route",
    "pickupEtaMinutes": 8,
    "deliveryEtaMinutes": 18,
    "etaType": "estimate_not_guarantee",
    "pickupDistanceMeters": 3250,
    "pickupDistanceKm": 3.25,
    "pickupDistanceSource": "road_route"
  }
}
```

`pickupDistance*` means rider to shop. This is a snapshot at assignment time. The assignment webhook and `GET /orders/{bookingId}` do not contain rider-to-customer distance. `GET /orders/{bookingId}` returns pickup distance alongside ETA; pickup distance is `null` before assignment.

## Live location and distances

With the same API key, call:

```http
GET /api/partners/urpharmacy/v1/orders/<BOOKING_UUID>/location
X-API-Key: <TEST_OR_LIVE_API_KEY>
Accept: application/json
```

When a fresh rider position is available, the response includes:

```json
{
  "bookingId": "<BOOKING_UUID>",
  "externalOrderId": "UR-ORDER-12345",
  "environment": "test",
  "status": "rider_assigned",
  "trackingActive": true,
  "refreshIntervalSeconds": 10,
  "deliveryKm": 46.8,
  "estimatedMinutes": 60,
  "deliveryDistanceSource": "road_route",
  "locationState": "available",
  "location": {
    "latitude": 11.519647,
    "longitude": 77.436162,
    "accuracyMeters": 15,
    "capturedAt": "<ISO_8601_UTC>"
  },
  "pickupDistanceMeters": 3250,
  "pickupDistanceKm": 3.25,
  "pickupDistanceSource": "road_route",
  "pickupEtaMinutes": 10,
  "deliveryEtaMinutes": 20,
  "etaType": "estimate_not_guarantee"
}
```

The signed `rider_location` webhook contains `bookingId`, `externalOrderId`, `status`, `location`, current-stop distance, and ETA fields under `data`. Before pickup, both webhook and polling response contain only pickup distance, `pickupEtaMinutes`, and `deliveryEtaMinutes`. The delivery ETA adds the quoted shop-to-customer duration to the current rider-to-shop ETA. After pickup, they contain only customer distance and `deliveryEtaMinutes`, calculated from the current rider-to-customer route. They do not contain pickup ETA or pickup distance after pickup. ETA is labelled `etaType: "estimate_not_guarantee"`. The rider's GPS upload or the delivery worker queues an update about every 10 seconds while a fresh, accurate location is available, including when the rider is stationary. Events are capped at one per booking per 10 seconds. GPS availability, routing time, connectivity, and webhook delivery can delay updates. A polling response calculates distance and ETA for the returned fresh position. Use `location.capturedAt` to show freshness; a heartbeat may reuse the latest GPS fix until it becomes stale. Return and failed states can omit ETA.

After pickup, the distance and ETA portion changes to this shape:

```json
{
  "customerDistanceMeters": 1800,
  "customerDistanceKm": 1.8,
  "customerDistanceSource": "road_route",
  "deliveryEtaMinutes": 6,
  "etaType": "estimate_not_guarantee"
}
```

When `locationState` is `unavailable` or `inactive`, `location` is `null` and live distance and ETA fields are omitted. Clear or mark the previous marker, distance, and ETA as stale. Stop polling when `trackingActive` is false.

## Distance accuracy and display

To show the same shop-to-customer number as the captain app's order display, use `deliveryKm` and `estimatedMinutes` from the booking response, status webhook, or live location response. These come from the saved quote and stay fixed during the order. For example, if the app displays 46.8 km and the current rider-to-customer route is 48.46 km, show **46.8 km** for the quoted delivery distance; show **48.46 km** only when labelling it as the live rider-to-customer distance. `deliveryEtaMinutes` is the changing arrival estimate, while `estimatedMinutes` is the quoted shop-to-customer travel time. Do not substitute `customerDistanceKm` for `deliveryKm` in the order-distance display.

Kilometres equal metres divided by 1000. Partner rider distance and ETA use the same Google driving route endpoint as the captain navigation screen, including in the test environment. `distanceSource` is `road_route`; no sandbox or straight-line fallback is sent in rider metrics. The captain screen displays kilometres to one decimal and rounds ETA up to whole minutes. Partners can display the provided kilometre value to one decimal to match the screen while retaining the precise metres field. If Google routing is unavailable, a location update can omit route distance and ETA until routing recovers. Road distance is not a measurement of kilometres actually travelled. Do not replace the booking fare or quote distance with these changing values. Test quotes can still have `distanceSource: "sandbox_estimate"`; use a live API key for live order pricing.

## Webhook verification

Every webhook includes `X-Pickus-Event-Id`, `X-Pickus-Timestamp` (Unix seconds), and `X-Pickus-Signature: sha256=<lowercase hex HMAC>`. Compute HMAC-SHA256 with the environment's webhook secret over the exact UTF-8 bytes of `timestamp + "." + raw_request_body`. Compare in constant time, check timestamp freshness, deduplicate by `eventId`, persist the event, and reply with **HTTP 200**. Pickus retries non-200 responses. Apply increasing `version` values per booking so delayed events cannot roll data backward.

## Integration check

Create a test booking and assign a rider. Confirm that `rider_assigned` and `GET /orders/{bookingId}` contain only rider-to-shop distance and assignment ETA. Before pickup, confirm that `rider_location` and the location endpoint refresh rider-to-shop distance and both ETA fields. After pickup, confirm that new updates contain only rider-to-customer distance and delivery ETA. Verify that unavailable GPS clears live values and that duplicate webhook events do not create duplicate updates. Live testing requires the updated backend deployment, configured routing, and working webhook delivery.
