# Rider reached shop and customer — partner webhook handoff

This document describes the **shop and customer arrival** notifications sent by Pickus to UrPharmacy. A fresh GPS update within 200 metres of the relevant stop queues the arrival webhook; the rider does not need to press the arrival button for this notification.

## When it is sent

While the booking is `accepted`, a fresh, precise rider GPS update within 200 metres of the shop queues the **shop arrival** webhook. While the booking is `picked_up`, the same condition near the dropoff queues the **customer arrival** webhook. Each arrival notification is queued once per booking and stop. The rider app uploads GPS when its arrival button becomes available, and regular location updates can also trigger the event. Delivery to the partner is asynchronous and depends on connectivity.

The rider's **Reached shop** and **Reached customer** buttons still move the internal order through `at_pickup` and `at_delivery` for the pickup/delivery workflow. They do not repeat an arrival message already queued by GPS. An authorized admin override may create an arrival event when no GPS arrival event exists.

Pickus sends an HTTPS `POST` to the webhook URL configured for the booking environment (`test` or `live`). UrPharmacy must provide that URL and receive the separate signing secret through a secure channel.

## Request

Headers:

```http
Content-Type: application/json
X-Pickus-Event-Id: <event UUID>
X-Pickus-Timestamp: <Unix time in seconds>
X-Pickus-Signature: sha256=<lowercase HMAC-SHA256 hex>
```

Illustrative **shop arrival** JSON body (IDs and time are examples):

```json
{
  "eventId": "c06d38fb-831b-4adc-ab18-4d034e1cf68f",
  "type": "status_updated",
  "version": 3,
  "environment": "test",
  "occurredAt": "2026-12-26T10:00:00.000Z",
  "data": {
    "bookingId": "bb1a52b8-9d63-40f5-9334-29e129ac7141",
    "externalOrderId": "UR-ORDER-12345",
    "status": "rider_assigned",
    "arrivalStage": "shop",
    "message": "Rider has reached the shop.",
    "rider": {
      "name": "Example Rider",
      "phone": "+919000000000",
      "vehicleNumber": "TN00AB0000"
    },
    "trackingUrl": "https://<pickus-backend>/api/delivery/track/<token>",
    "reason": null,
    "photoId": null
  }
}
```

Identify this update using **`type === "status_updated"` and `data.arrivalStage === "shop"`**. The partner-facing `data.status` remains `rider_assigned` until pickup is confirmed. `data.rider` and `data.trackingUrl` may be null in some flows; don't use them to identify arrival. `occurredAt` is the event creation time in UTC. `bookingId` is Pickus's ID and `externalOrderId` is the partner's order ID.

Illustrative **customer arrival** JSON body:

```json
{
  "eventId": "830af462-4c16-4d30-93bf-730f974e141b",
  "type": "status_updated",
  "version": 5,
  "environment": "test",
  "occurredAt": "2026-12-26T10:30:00.000Z",
  "data": {
    "bookingId": "bb1a52b8-9d63-40f5-9334-29e129ac7141",
    "externalOrderId": "UR-ORDER-12345",
    "status": "picked_up",
    "arrivalStage": "customer",
    "message": "Rider has reached the customer location.",
    "rider": {
      "name": "Example Rider",
      "phone": "+919000000000",
      "vehicleNumber": "TN00AB0000"
    },
    "trackingUrl": "https://<pickus-backend>/api/delivery/track/<token>",
    "reason": null,
    "photoId": null
  }
}
```

Identify customer arrival using **`type === "status_updated"` and `data.arrivalStage === "customer"`**. The partner-facing `data.status` remains `picked_up` until delivery is confirmed. The later `delivered` webhook confirms handoff to the customer. Neither arrival event is a proof of pickup or delivery.

## Receiver requirements

1. Read the raw UTF-8 request body. Compute `HMAC-SHA256(secret, timestamp + "." + rawBody)` and compare its lowercase hex value with `X-Pickus-Signature` in constant time. Use the secret for the request's environment. Check timestamp freshness and that the header event ID equals `body.eventId`.
2. Store each `eventId` once. Use `bookingId` and increasing `version` values to prevent an older event from rolling back the displayed state.
3. For `arrivalStage: "shop"`, mark the rider as reached at the shop and notify the shop/order view once. For `arrivalStage: "customer"`, mark the rider as reached at the customer location and notify the relevant customer/order view once. Keep the partner status at the value supplied in `data.status`; wait for the separate `picked_up` or `delivered` webhook to confirm those actions.
4. Return **exactly HTTP 200** after durable receipt. Return HTTP 200 for an already stored valid event too. Other responses and network failures are retried. Pickus uses a 10-second timeout and exponential retry delays. An undelivered earlier event holds later events for the same booking.

The webhook URL must be public HTTPS. Test and live URLs and secrets are configured separately. This document describes the integration contract; actual delivery requires the partner URL and secret to be configured on the deployed backend and a joint test.

For the full event list, location updates and status lookup API, see [URPHARMACY_PARTNER_API_HANDOFF.md](URPHARMACY_PARTNER_API_HANDOFF.md).
