# UrPharmacy rider distance and live location integration

This guide describes how UrPharmacy receives the rider's distance to the shop and customer. These fields are available after a rider is assigned. The existing quote distance measures **shop to customer** and is a different value.

## Connection

Pickus API base URL: `https://pickus-production.up.railway.app/api/partners/urpharmacy/v1`

UrPharmacy calls Pickus from its backend with `X-API-Key: <test-or-live-key>`. Pickus sends signed webhooks to UrPharmacy's live receiver at `https://urpharmacy.up.railway.app/delivery/webhook`. Exchange the API key and webhook signing secret through a secure channel; test and live credentials are separate.

1. Pickus configures `URPHARMACY_LIVE_WEBHOOK_URL=https://urpharmacy.up.railway.app/delivery/webhook` on the hosted backend, together with a distinct live API key and webhook signing secret.
2. Pickus shares the live API key and webhook signing secret with UrPharmacy through a secure channel after deployment and verification.
3. UrPharmacy creates a quote and booking using the [full partner API handoff](URPHARMACY_PARTNER_API_HANDOFF.md), then stores `bookingId` with its `externalOrderId`.
4. When Pickus sends `rider_assigned`, UrPharmacy saves the rider, ETA, and both assignment distance snapshots.
5. While `trackingActive` is true, UrPharmacy consumes `rider_location` webhooks or polls `GET /orders/{bookingId}/location` every 10 seconds to refresh the map and distances.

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
    "pickupEtaMinutes": 8,
    "deliveryEtaMinutes": 18,
    "etaType": "estimate_not_guarantee",
    "pickupDistanceMeters": 3250,
    "pickupDistanceKm": 3.25,
    "pickupDistanceSource": "road_route",
    "customerDistanceMeters": 5800,
    "customerDistanceKm": 5.8,
    "customerDistanceSource": "road_route"
  }
}
```

`pickupDistance*` means rider to shop. `customerDistance*` means rider to customer directly from the rider's current position; it is **not** shop to customer. These are snapshots at assignment time. `GET /orders/{bookingId}` returns the same fields at the top level, alongside the ETA fields. Before assignment, those fields are `null`.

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
  "customerDistanceMeters": 5800,
  "customerDistanceKm": 5.8,
  "customerDistanceSource": "road_route"
}
```

The signed `rider_location` webhook contains `bookingId`, `externalOrderId`, `status`, `location`, and those same six distance fields under `data`. Pickus queues at most one location webhook per booking per 10 seconds. GPS availability, connectivity, and webhook delivery can delay updates. A polling response calculates distances for the returned fresh position. Use `location.capturedAt` to show freshness.

When `locationState` is `unavailable` or `inactive`, `location` is `null` and live distance fields are `null`. Clear or mark the previous marker and distances as stale. Stop polling when `trackingActive` is false.

## Distance accuracy and display

Kilometres equal metres divided by 1000. `road_route` is a routing provider's calculated driving route length. `approximate` is a live fallback estimate when routing is unavailable. `sandbox_estimate` is the test environment estimate. Display values with `approximate` or `sandbox_estimate` as estimates; even `road_route` is not a measurement of kilometres actually travelled. Do not replace the booking fare or quote distance with these changing values.

## Webhook verification

Every webhook includes `X-Pickus-Event-Id`, `X-Pickus-Timestamp` (Unix seconds), and `X-Pickus-Signature: sha256=<lowercase hex HMAC>`. Compute HMAC-SHA256 with the environment's webhook secret over the exact UTF-8 bytes of `timestamp + "." + raw_request_body`. Compare in constant time, check timestamp freshness, deduplicate by `eventId`, persist the event, and reply with **HTTP 200**. Pickus retries non-200 responses. Apply increasing `version` values per booking so delayed events cannot roll data backward.

## Integration check

Create a test booking and assign a rider. Confirm that `rider_assigned` and `GET /orders/{bookingId}` contain both assignment distances. Move the rider or simulate a fresh GPS update and confirm that `rider_location` or the location endpoint updates both distances with the position. Verify that unavailable GPS clears live values and that duplicate webhook events do not create duplicate updates. Live testing requires the updated backend deployment, configured routing, and working webhook delivery.
