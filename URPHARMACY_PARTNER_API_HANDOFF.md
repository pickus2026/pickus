# Pickus Delivery Integration for UrPharmacy

Partner implementation handoff • Version 1.1 • 20 December 2026

**Integration status (20 December 2026):** The public Railway partner route responded HTTP 401 to a request without an API key, confirming that the route is reachable and protected. This does not verify a valid key, booking, or outbound webhook on the hosted service. The local readiness check found test pricing enabled, but no local partner API key, delivery public URL, photo signing secret, or webhook URL/secret; live pricing and access are also not ready locally. Local webhook signing, HTTP 200 acknowledgment, and retry after HTTP 500 passed a synthetic receiver check. Pickus must confirm the hosted configuration and worker before UrPharmacy makes test bookings.

This document explains the delivery APIs Pickus provides and the webhook receiver UrPharmacy must implement. UrPharmacy requests a delivery when a prepaid medicine parcel is ready; Pickus handles rider dispatch and sends delivery updates back to UrPharmacy.

**Next action:** UrPharmacy has provided its live webhook URL, `https://urpharmacy.up.railway.app/delivery/webhook`. Pickus must configure it on the hosted backend, confirm credentials and webhook delivery, and share the live API key and signing secret separately through a secure channel. A test webhook URL and technical contact are still needed for joint test acceptance. The endpoint below is the configured integration address; hosted availability and credentials must be confirmed by Pickus before testing starts.

## 1 What each team provides

| Pickus provides to UrPharmacy | UrPharmacy provides to Pickus |
| --- | --- |
| API base URL and endpoint specification | Public HTTPS test webhook URL |
| Test API key through a secure channel | Separate HTTPS live webhook URL before launch |
| Test webhook signing secret through a secure channel | Technical contact for integration and failed events |
| Quote, booking, status and cancellation APIs | Server-side implementation of API calls |
| Signed rider and delivery status webhooks | Webhook signature verification, persistence and HTTP 200 acknowledgment |
| Booking ID, status tracking link and available proof photo links | Storage of Pickus booking ID against its pharmacy order ID |
| Separate live credentials after acceptance | Test acceptance and production readiness confirmation |

Pickus calls UrPharmacy's webhook URL. UrPharmacy calls Pickus's API URL. No additional order-creation API from UrPharmacy is required for this integration direction.

## 2 Connection details

Base URL:

```text
https://pickus-production.up.railway.app/api/partners/urpharmacy/v1
```

Send these headers on API requests:

```text
X-API-Key: <TEST_API_KEY_PROVIDED_SEPARATELY>
Content-Type: application/json
Accept: application/json
```

Use HTTPS and keep credentials on your backend. The API key selects the test or live environment; do not send an environment field. Test and live keys and booking IDs must remain separate. No credentials are included in this document.

| Method | Relative path | Purpose |
| --- | --- | --- |
| POST | /quote | Get delivery fare and quote ID |
| POST | /orders | Book delivery for a ready parcel |
| GET | /orders/{bookingId} | Retrieve latest status and proof links |
| GET | /orders/{bookingId}/location | Retrieve the assigned rider location |
| POST | /orders/{bookingId}/cancel | Cancel an eligible delivery before pickup |

Partner routes currently allow 120 requests per minute per source IP, with an additional API-wide limit. Respect HTTP 429 and Retry-After. These limits are not a throughput guarantee and may be revised with notice.

## 3 Quote and booking flow

### Request a quote

UrPharmacy partner quotes charge **₹24.00 for the first 2 km**, plus **₹12.00 per additional km**, prorated for partial kilometres. The additional distance is calculated from the quoted shop-to-customer route distance. For example, 2 km costs ₹24.00, 2.5 km costs ₹30.00, and 3 km costs ₹36.00. The quote, booking, and subsequent order lookup use the same saved fare. Existing bookings keep their original saved fare; this change applies to newly created quotes after backend deployment.

POST /quote

```json
{
  "pickup": {
    "latitude": 11.341,
    "longitude": 77.7172,
    "plusCode": "7J3V8PR8+CV"
  },
  "dropoff": {
    "latitude": 11.3501,
    "longitude": 77.731,
    "plusCode": "7J3V8P2J+2C"
  }
}
```

HTTP 201 returns a response in this shape (all amounts and distances shown are illustrative):

```json
{
  "quoteId": "<QUOTE_UUID>",
  "environment": "test",
  "fare": { "amountPaise": 2520, "currency": "INR", "taxIncluded": true },
  "distanceMeters": 2100,
  "distanceSource": "sandbox_estimate",
  "pickupEtaMinutes": 15,
  "deliveryEtaMinutes": 22,
  "etaType": "estimate_not_guarantee",
  "expiresAt": "<ISO_8601_UTC>",
  "pricingVersion": 1
}
```

Amounts are integer paise: 2520 paise means INR 25.20 for the illustrative 2.1 km route. Quotes expire after 5 hours. Use the returned expiresAt timestamp as the booking deadline. The test environment uses an estimated route; live quotes require configured road routing. Example coordinates and Plus Codes illustrate the request fields; validate actual pharmacy and customer locations before booking.

### Create the delivery

POST /orders

```json
{
  "quoteId": "<QUOTE_UUID>",
  "externalOrderId": "UR-ORDER-12345",
  "paymentMode": "PREPAID",
  "pickup": {
    "name": "Sample Pharmacy",
    "phone": "+919876543210",
    "address": "10 Main Road, Erode",
    "area": "Erode",
    "latitude": 11.341,
    "longitude": 77.7172,
    "plusCode": "7J3V8PR8+CV"
  },
  "dropoff": {
    "name": "Customer Name",
    "phone": "+919876543211",
    "address": "20 Market Street, Erode",
    "area": "Erode",
    "latitude": 11.3501,
    "longitude": 77.731,
    "plusCode": "7J3V8P2J+2C"
  }
}
```

Only PREPAID parcels are supported. `pickup.address` and `dropoff.address` are optional; omit them or send an empty string if unavailable. There is no minimum address length. Keep `area`, coordinates, Plus Code, name, and phone. Pickup/dropoff coordinates and Plus Codes must match the quote. Use a stable externalOrderId for each UrPharmacy order. A new booking returns HTTP 201; an identical retry returns HTTP 200 with the existing booking. Reusing the ID with changed details returns HTTP 409. After a timeout, retry the unchanged request instead of generating a new order ID.

Booking response shape:

```json
{
  "bookingId": "<BOOKING_UUID>",
  "externalOrderId": "UR-ORDER-12345",
  "status": "looking_for_rider",
  "version": 0,
  "environment": "test",
  "fare": {
    "amountPaise": 2520,
    "currency": "INR",
    "taxIncluded": true
  },
  "rider": null,
  "deliveryKm": 2.1,
  "estimatedMinutes": 7,
  "deliveryDistanceSource": "sandbox_estimate",
  "trackingUrl": "<HTTPS_STATUS_PAGE>",
  "pickupPhotoUrl": null,
  "deliveryPhotoUrl": null,
  "pickedUpAt": null,
  "deliveredAt": null,
  "failureReason": null,
  "createdAt": "<ISO_8601_UTC>",
  "updatedAt": "<ISO_8601_UTC>"
}
```

The fare above is an example for a 2.1 km route; longer routes cost more under the UrPharmacy rate. Save bookingId and externalOrderId together. The tracking URL displays delivery status and refreshes every 30 seconds; it does not provide live rider GPS tracking.

## 4 Webhook receiver to implement

UrPharmacy supplies an endpoint such as:

```text
POST https://<URPHARMACY_HOST>/<DELIVERY_WEBHOOK_PATH>
```

This is an example URL format, not an existing receiver. Pickus sends UTF-8 JSON to the configured test/live URL. Each event contains eventId, type, version, environment, occurredAt and data.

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
    "deliveryKm": 2.1,
    "estimatedMinutes": 7,
    "deliveryDistanceSource": "sandbox_estimate",
    "rider": {
      "name": "Rider Name",
      "phone": "+919876543212",
      "vehicleNumber": "TN 36 AB 1234"
    },
    "trackingUrl": "<HTTPS_STATUS_PAGE>",
    "pickupEtaMinutes": 15,
    "deliveryEtaMinutes": 35,
    "pickupDistanceMeters": 5000,
    "pickupDistanceKm": 5,
    "pickupDistanceSource": "road_route",
    "etaType": "estimate_not_guarantee",
    "reason": null
  }
}
```

| Event type | UrPharmacy action |
| --- | --- |
| rider_assigned | Show rider name, phone, vehicle, tracking URL, estimated pickup/delivery time and rider-to-shop distance |
| rider_location | Update the rider marker using data.location, distance to the current stop, and refreshed ETA |
| status_updated | Save the newer version; for arrival updates, use `data.arrivalStage` (`shop` or `customer`) and `data.message` to show that the rider reached the stop. Arrival updates retain the current partner status. |
| picked_up | Mark parcel picked up; store data.photoUrl when present |
| delivered | Mark delivery completed; store data.photoUrl when present |
| failed | Record reason and notify operations |
| cancelled | Mark cancelled and record reason |
| return_requested | Start the return workflow |
| returned | Mark the return completed |

For `picked_up` and `delivered`, `data.photoUrl` is a signed proof-photo link when a photo exists. For `rider_assigned`, `data.pickupEtaMinutes` estimates minutes from the rider's fresh GPS position to the shop using the same Google road route as captain navigation. Routing must succeed before assignment; no approximate rider distance is sent. `data.deliveryEtaMinutes` adds the quoted shop-to-customer travel time. These are estimates, not guarantees; `etaType` is `estimate_not_guarantee`. The latest order response includes the assignment ETA fields for reconciliation (null before assignment). For `failed` and `cancelled`, `data.reason` describes the outcome. `data.status` gives the current partner status for every event; `status_updated` may keep the same status while its version increases. `rider_location` includes `data.location` instead of rider and tracking fields.

Failure reasons include no_rider_found, rider_cancelled and customer_not_reachable. An unassigned order can fail when its assignment deadline expires. Rider, tracking and photo fields may be null or absent where not applicable. Photo proof is not guaranteed for an authorized admin status override.

### Rider-to-shop distance with assignment ETA

The `rider_assigned` event includes `data.pickupDistanceMeters`, `data.pickupDistanceKm` (metres divided by 1000), and `data.pickupDistanceSource`. These measure the assigned rider's GPS position to the shop at acceptance time. ETA and distance use the same route response. This is separate from the quoted shop-to-customer delivery distance.

`pickupDistanceSource` is `road_route` because rider metrics use the same Google driving route as the captain navigation screen, in both test and live environments. No sandbox or straight-line rider distance is sent. The captain screen formats kilometres to one decimal; format `pickupDistanceKm` the same way for display, while retaining the exact `pickupDistanceMeters`. Road distance is the routing provider's calculated route length, not a guarantee of the rider's eventual travelled distance. If routing is unavailable, live location updates can omit route distance and ETA until it recovers.

`GET /orders/{bookingId}` returns these pickup distance fields at the top level; they are `null` before assignment or for historical assignments without stored distance. The assignment webhook and order lookup do not include rider-to-customer distance. Before pickup, `rider_location` events contain updated rider-to-shop distance, `pickupEtaMinutes`, and `deliveryEtaMinutes`. After pickup, they contain rider-to-customer distance and refreshed `deliveryEtaMinutes`; pickup distance and pickup ETA are omitted. No rider distance is supplied at quote time because a rider has not yet been assigned. See [rider distance integration](PARTNER_RIDER_DISTANCE_INTEGRATION.md) for the full connection flow.

### Verify and acknowledge every event

```text
X-Pickus-Event-Id: <EVENT_UUID>
X-Pickus-Timestamp: <UNIX_SECONDS>
X-Pickus-Signature: sha256=<LOWERCASE_HEX_HMAC>
```

Using the environment's webhook secret, calculate HMAC-SHA256 over the UTF-8 bytes of timestamp + "." + raw_request_body. Compare the signature in constant time before processing. Preserve the exact raw body; parsing and reserializing JSON can change it. Check timestamp freshness against an agreed tolerance, for example five minutes with synchronized clocks.

Deduplicate on eventId and match the header ID to the body ID. Acknowledge an already stored valid event with HTTP 200. Apply increasing version values per booking so delayed updates cannot roll status backward. Persist the event before replying with exactly HTTP 200; process slower downstream tasks asynchronously.

Pickus uses a 10-second request timeout and rejects redirects. Non-200 replies and transport failures are retried with exponential backoff, starting around five seconds and capped at one hour between attempts. An older unacknowledged event blocks later events for that booking. Delivery is at least once; receivers must handle duplicates. There is no documented fixed total retry count, so monitor and reconcile failures.

Photo URLs are signed and expire after seven days from generation. Download them promptly into authorized storage. If a new link is needed, retrieve the current booking state. Avoid exposing customer contact data or proof links in public logs.

## 5 Rider location updates

For the same shop-to-customer distance shown in the captain app order view, display `deliveryKm` from the booking response, `GET /orders/{bookingId}`, status webhooks, or the live location response. `estimatedMinutes` is the matching quoted shop-to-customer duration. Both stay fixed for the order. `customerDistanceKm` after pickup is a separate, changing rider-to-customer distance: a 46.8 km app order distance and a 48.46 km live rider distance can both be correct. Label the live value separately; do not overwrite the app-matching order distance with it. `deliveryEtaMinutes` remains the changing arrival estimate.

GET /orders/{bookingId}/location uses the same X-API-Key header. UrPharmacy may poll this endpoint every 10 seconds for an assigned active booking, or use signed rider_location webhooks. Example response:

```json
{
  "bookingId": "<BOOKING_UUID>",
  "externalOrderId": "UR-ORDER-12345",
  "environment": "test",
  "status": "rider_assigned",
  "trackingActive": true,
  "refreshIntervalSeconds": 10,
  "deliveryKm": 2.1,
  "estimatedMinutes": 7,
  "deliveryDistanceSource": "sandbox_estimate",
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

The rider app sends GPS updates approximately every 10 seconds while signed in, online and in the foreground. GPS, connectivity and app lifecycle can delay updates; this is not a guaranteed background tracking service. Arrival/proof actions may refresh GPS sooner.

Each fresh position or delivery-worker heartbeat may queue a signed rider_location event, limited to one event per booking per 10 seconds. The heartbeat continues while the last accurate GPS fix is fresh, including when the rider is stationary. Its data contains bookingId, externalOrderId, status, the location object, distance to the current stop, and refreshed ETA. Before pickup, pickup distance, pickup ETA, and delivery ETA are included; after pickup, customer distance and delivery ETA are included. ETA has `etaType: "estimate_not_guarantee"`. GPS, routing, connectivity, and webhook delivery can delay the event beyond 10 seconds. It uses the same signature and ordered delivery rules as other events. Status and location events share the booking version sequence; location events do not change the delivery status.

Fresh, precise rider GPS within 200 metres of the shop (`accepted` booking) or customer (`picked_up` booking) queues a signed `status_updated` arrival webhook without waiting for the rider to press the arrival button. The webhook includes `data.arrivalStage: "shop"` and `data.message: "Rider has reached the shop."`, or `data.arrivalStage: "customer"` and `data.message: "Rider has reached the customer location."`. Each stop's arrival notification is queued once per booking. The rider's **Reached shop** or **Reached customer** button continues the internal pickup/delivery workflow; it does not repeat an already queued arrival notification. UrPharmacy should display or notify the corresponding message once per event ID. Live GPS updates currently depend on the rider app running with location access; continuous tracking while the app is suspended is not guaranteed.

When no fresh accurate position is available, location is null, live distance and ETA fields are omitted and locationState is unavailable. After the assignment ends or the order is completed/cancelled/returned, trackingActive is false, location is null, live distance and ETA fields are omitted and locationState is inactive. Do not keep displaying an old marker, distance, or ETA as live; show capturedAt and clear or mark stale data. Location is available only for bookings accessible with your environment's API key. The public tracking URL remains a status page.

This location endpoint and event require deployment of the updated backend and rider APK. Confirm their availability with Pickus before enabling them in your application.

## 6 Status lookup and cancellation

GET /orders/{bookingId} returns the booking response shape, updated with current status, rider, timestamps, failure reason and available proof links. Use this for reconciliation if a webhook is delayed.

POST /orders/{bookingId}/cancel

```json
{"reason":"Customer cancelled"}
```

Cancellation is allowed while the order is requested, assigned or at pickup. After pickup, cancellation returns HTTP 409; operations must resolve the delivery/return workflow.

| HTTP status | Expected handling |
| --- | --- |
| 400 | Correct invalid or missing fields |
| 401 | Verify the provided API key and its environment |
| 404 | Check booking/quote ID and environment |
| 409 | Inspect conflict such as expired quote, changed duplicate booking or late cancellation |
| 413 / 415 | Reduce request size / send uncompressed JSON |
| 422 | Check service area eligibility |
| 429 | Back off and respect Retry-After |
| 500 / 503 | Retry with backoff; contact Pickus if persistent |

Error responses include a JSON error message. Do not assume a booking failed merely because the client timed out.

## 7 Joint acceptance and credential exchange

1. UrPharmacy sends its HTTPS test webhook URL and technical contact to Pickus.
2. Pickus confirms hosted test configuration and supplies TEST_API_KEY and TEST_WEBHOOK_SECRET separately through a secure channel.
3. UrPharmacy creates a quote and booking, saves both IDs, and repeats an unchanged booking to verify idempotency.
4. Both teams verify rider assignment, pickup, delivery, available photo links, no-rider failure, cancellation and status reconciliation.
5. UrPharmacy verifies invalid-signature rejection, duplicate-event handling and HTTP 500 retry/recovery. Pickus confirms its webhook worker is running.
6. After test acceptance, exchange the live webhook URL and separate LIVE_API_KEY and LIVE_WEBHOOK_SECRET. Pickus confirms live routing, pricing, credentials and deployment before a controlled live booking.

Only API keys and webhook signing secrets are shared for this integration. AWS credentials, database credentials, Firebase admin credentials, Google Maps server keys and internal JWT secrets are not partner credentials.

**Current handoff status:** This contract is ready for UrPharmacy to implement. UrPharmacy's HTTPS test webhook URL and technical contact are still needed. Pickus must then configure the hosted test key, signing secret, delivery settings and webhook worker, and run a joint end-to-end test before declaring test delivery operational. Live access requires separate configuration and acceptance.
## 8 Customer-arrival webhook

The receiver is UrPharmacy's configured HTTPS webhook URL, provided to Pickus for the relevant test or live environment. Pickus sends an HTTP POST with a JSON body to that URL; this is an outbound webhook, not an API call that UrPharmacy makes to Pickus.

Trigger: after pickup, a fresh, precise rider GPS update within 200 metres of the delivery stop queues the customer-arrival webhook. The rider does not need to press "Reached customer" for this notification. Pressing that button continues the internal delivery workflow; it does not repeat an arrival notification already queued by GPS. The event is `status_updated`; the current partner status is retained while the booking version increases. GPS proximity alone does not confirm parcel delivery.

Customer-arrival fields in the POST body: `eventId`, `type`, `version`, `environment`, `occurredAt`, and `data`. In `data`, use `bookingId` and `externalOrderId` to identify the order, `status` for its current partner status, `arrivalStage: "customer"`, and `message: "Rider has reached the customer location."` Other data fields can also be present.

Example excerpt (illustrative IDs, version and time; additional data fields omitted): `{"eventId":"example-event","type":"status_updated","version":4,"environment":"test","occurredAt":"2026-01-01T12:00:00.000Z","data":{"bookingId":"example-booking","externalOrderId":"example-order","status":"<current partner status>","arrivalStage":"customer","message":"Rider has reached the customer location."}}`

Headers: `Content-Type: application/json`, `X-Pickus-Event-Id`, `X-Pickus-Timestamp` (Unix seconds), and `X-Pickus-Signature: sha256=<lowercase hex HMAC>`. Verify HMAC-SHA256 over the timestamp, a dot, and the raw request body using the environment's webhook signing secret. Save and process idempotently by event ID, apply newer versions, and return exactly HTTP 200 after durable receipt. Timeouts and non-200 responses are retried; delivery is ordered per booking.
