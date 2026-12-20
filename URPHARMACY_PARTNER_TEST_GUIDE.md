# UrPharmacy ↔ Pickus: integration and test guide

This guide explains the order of implementation and the checks both teams should complete. The [API handoff](URPHARMACY_PARTNER_API_HANDOFF.md) contains the full request and response fields. **Test calls on the hosted API can begin only after Pickus deploys the matching test key and enables the test integration.** Credentials and webhook secrets are exchanged separately through a secure channel.

## Who does what

| Step | UrPharmacy | Pickus |
| --- | --- | --- |
| Setup | Supply a public HTTPS test webhook URL; later supply a separate live URL. | Configure the URLs, test/live API keys, webhook signing secrets, pricing, and webhook worker. |
| Price | Call `POST /quote` with pickup and dropoff coordinates and Plus Codes. | Return fare in paise, distance, estimated times, and a quote ID. |
| Booking | Once the medicine parcel is ready, call `POST /orders` with the quote ID and a stable UrPharmacy order ID. | Create a prepaid delivery and return a Pickus booking ID and tracking URL. |
| Progress | Accept signed webhooks and update the order shown to the customer. | Send rider assignment, pickup, delivery, failure, cancellation and other status events. |
| Recovery | Call `GET /orders/{bookingId}` if a webhook is delayed or the current status is uncertain. | Return the latest booking state. |
| Cancellation | Call `POST /orders/{bookingId}/cancel` before pickup when needed. | Reject cancellation after pickup with HTTP 409. |

## 1. Configure the test environment

Base URL: `https://pickus-production.up.railway.app/api/partners/urpharmacy/v1`

Send `Content-Type: application/json` and `X-API-Key: <TEST_API_KEY>` on every API request. Use HTTPS. The API key determines whether the call is test or live; there is no environment field to send. Keep the API key on your server, never in the mobile app or browser.

UrPharmacy should send Pickus:

- A public HTTPS **test webhook URL** that accepts JSON POST requests and returns HTTP 200 after saving a valid event.
- A separate public HTTPS **live webhook URL** before production launch.
- A technical contact for test results and delivery failures.

Pickus will supply, separately and securely, the test API key and test webhook signing secret. Live credentials are separate and will be supplied after test sign-off. A locally generated key does not work on the hosted server until deployed there.

## 2. Request a quote

```http
POST /quote
X-API-Key: <TEST_API_KEY>
Content-Type: application/json
```

```json
{
  "pickup": { "latitude": 11.341, "longitude": 77.7172, "plusCode": "7J3V8PR8+CV" },
  "dropoff": { "latitude": 11.3501, "longitude": 77.731, "plusCode": "7J3V8P2J+2C" }
}
```

HTTP 201 returns `quoteId`, `fare.amountPaise`, `distanceMeters`, estimated pickup and delivery times, and `expiresAt`. For example, `amountPaise: 5000` means ₹50.00. Test distance is an estimate; live pricing requires road routing. The quote expires after 10 minutes. Request a fresh quote if it expires or the pickup/dropoff changes.

## 3. Create one booking per pharmacy order

```http
POST /orders
X-API-Key: <TEST_API_KEY>
Content-Type: application/json
```

```json
{
  "quoteId": "<quoteId from the quote response>",
  "externalOrderId": "UR-ORDER-12345",
  "paymentMode": "PREPAID",
  "pickup": {
    "name": "Sample Pharmacy", "phone": "+919876543210",
    "address": "10 Main Road, Erode", "area": "Erode",
    "latitude": 11.341, "longitude": 77.7172, "plusCode": "7J3V8PR8+CV"
  },
  "dropoff": {
    "name": "Customer Name", "phone": "+919876543211",
    "address": "20 Market Street, Erode", "area": "Erode",
    "latitude": 11.3501, "longitude": 77.731, "plusCode": "7J3V8P2J+2C"
  }
}
```

Use the **same** `externalOrderId` and unchanged body if a network timeout makes the result uncertain. The first booking returns HTTP 201; an identical retry returns HTTP 200 with the existing booking. Reusing that ID with changed details returns HTTP 409. Save both IDs: `externalOrderId` for your records and `bookingId` for status/cancel calls. The coordinates and Plus Codes must match the quote. Only prepaid deliveries are supported.

## 4. Receive and verify webhooks

Pickus sends POST requests to your configured webhook URL. A typical event is:

```json
{
  "eventId": "<uuid>",
  "type": "rider_assigned",
  "version": 1,
  "environment": "test",
  "occurredAt": "<ISO-8601 UTC timestamp>",
  "data": {
    "bookingId": "<uuid>",
    "externalOrderId": "UR-ORDER-12345",
    "status": "rider_assigned",
    "rider": {
      "name": "Rider Name", "phone": "+919876543212",
      "vehicleNumber": "TN 36 AB 1234"
    },
    "trackingUrl": "<HTTPS tracking URL>",
    "reason": null
  }
}
```

Headers include `X-Pickus-Event-Id`, `X-Pickus-Timestamp` (Unix seconds) and `X-Pickus-Signature: sha256=<lowercase hex>`. Compute HMAC-SHA256 using the **test webhook secret** over the UTF-8 bytes of `timestamp + "." + raw HTTP request body`; compare the result in constant time. Verify a reasonable timestamp window, reject invalid signatures, and deduplicate by `eventId`. Process increasing `version` values per `bookingId` so delayed events do not roll status back. Return **exactly HTTP 200** after the event is stored. Non-200 responses or connection failures cause retries.

Handle at least these event types:

| `type` | Action in UrPharmacy |
| --- | --- |
| `rider_assigned` | Show rider details and tracking link. |
| `picked_up` | Mark the parcel picked up; download `data.photoUrl` if present. |
| `delivered` | Mark delivery complete; download `data.photoUrl` if present. |
| `failed` | Show or investigate `data.reason`. |
| `cancelled` | Mark cancelled and record `data.reason`. |
| `status_updated` | Record the newer version; it can represent arrival at pickup or delivery. |
| `return_requested`, `returned` | Update the return workflow. |

Photo URLs are signed and expire after seven days, so retrieve and store photos promptly. The tracking URL is a delivery **status page**, not a live rider map.

## 5. Check or cancel an order

- `GET /orders/{bookingId}` returns the latest status, rider, timestamps, failure reason, and available pickup/delivery photo URLs. Use it for reconciliation after a missed webhook.
- `POST /orders/{bookingId}/cancel` with `{"reason":"Customer cancelled"}` cancels an eligible order before pickup. A request after pickup returns HTTP 409.

Both calls require `X-API-Key`. Keep test IDs with the test key and live IDs with the live key.

## 6. Handle errors

| HTTP status | Meaning / next action |
| --- | --- |
| 400 | Fix invalid or missing request fields. |
| 401 | Check that the API key is correct and deployed for this environment. |
| 404 | Check the quote or booking ID and environment. |
| 409 | Quote expired/used, duplicate order ID has changed details, or cancellation is too late. Inspect the error; request a fresh quote when appropriate. |
| 422 | Pickup or dropoff is outside the service area. |
| 429 | Slow down and retry after a delay. |
| 503 | Pricing, routing, or integration configuration is temporarily unavailable; retry later. |

Errors contain an `error` message in JSON. Do not create a new `externalOrderId` merely because a booking request timed out; first retry the identical request or reconcile the existing order.

## Joint test checklist

Also verify `GET /orders/{bookingId}/location` and signed `rider_location` events. With the updated rider app online and in the foreground, move and confirm `capturedAt` advances approximately every minute. Test unavailable/stale GPS and completed orders: the location should be null when unavailable or inactive. This does not establish background/closed-app tracking.

1. Pickus confirms the hosted test API accepts the provided test key, and the webhook worker is running.
2. UrPharmacy quotes an in-area pickup and dropoff and displays the returned fare in rupees.
3. UrPharmacy creates a test booking, saves `bookingId`, then repeats the identical request to confirm idempotency.
4. Pickus triggers test rider assignment, pickup and delivery; UrPharmacy verifies signatures, stores the events, and downloads available photos.
5. Both teams test no-rider failure, cancellation before pickup, cancellation rejection after pickup, invalid signature rejection, and webhook retry after a temporary HTTP 500.
6. UrPharmacy compares its final state with `GET /orders/{bookingId}`.
7. After test sign-off, exchange separate live credentials and URL, then perform a controlled live check.

**Current setup dependency:** UrPharmacy has not yet supplied its webhook URL. Until it is configured, a local synthetic webhook receiver test proves the payload/signature/retry logic only; it does not deliver events to UrPharmacy. The hosted key and feature must also be deployed before UrPharmacy can run end-to-end tests against the base URL above.
