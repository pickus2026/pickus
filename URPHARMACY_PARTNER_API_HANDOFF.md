# Pickus delivery API for UrPharmacy

Base URL: `https://pickus-production.up.railway.app/api/partners/urpharmacy/v1`

All requests use HTTPS and JSON. Send `X-API-Key: <test-key>` for test bookings or `X-API-Key: <live-key>` for live bookings. Keys select the environment; do not send an environment field. We will deliver keys separately through a secure channel. Test bookings are simulations and are not real pharmacy deliveries.

## 1. Get a fare

`POST /quote`

```json
{
  "pickup": { "latitude": 11.341, "longitude": 77.7172, "plusCode": "7J3V8PR8+CV" },
  "dropoff": { "latitude": 11.3501, "longitude": 77.731, "plusCode": "7J3V8P2J+2C" }
}
```

Successful response: HTTP 201.

```json
{
  "quoteId": "<uuid>", "environment": "test",
  "fare": { "amountPaise": 5000, "currency": "INR", "taxIncluded": true },
  "riderEarningsPaise": 4000, "incentivePaise": 0,
  "distanceMeters": 2100, "distanceSource": "sandbox_estimate",
  "pickupEtaMinutes": 15, "deliveryEtaMinutes": 22,
  "etaType": "estimate_not_guarantee", "expiresAt": "<ISO-8601 UTC>",
  "pricingVersion": 1
}
```

Amounts are integer paise; divide by 100 for rupees. The values above illustrate the shape and are not a live price. The test environment uses a distance estimate. Live quotes require a configured road routing service. A quote expires after 10 minutes.

## 2. Book the packed parcel

`POST /orders`

```json
{
  "quoteId": "<quoteId from step 1>",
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

The pickup and dropoff coordinates and Plus Codes must match the quote. Use one stable `externalOrderId` per UrPharmacy order. An identical retry returns the existing booking (HTTP 200); a new booking returns HTTP 201. Reusing the same ID with changed details returns HTTP 409. Only prepaid medicine parcels are supported.

```json
{
  "bookingId": "<uuid>", "externalOrderId": "UR-ORDER-12345",
  "status": "looking_for_rider", "version": 0, "environment": "test",
  "fare": { "amountPaise": 5000, "currency": "INR", "taxIncluded": true },
  "rider": null, "trackingUrl": "<HTTPS tracking URL>",
  "pickupPhotoUrl": null, "deliveryPhotoUrl": null,
  "pickedUpAt": null, "deliveredAt": null, "failureReason": null,
  "createdAt": "<ISO-8601 UTC>", "updatedAt": "<ISO-8601 UTC>"
}
```

Use `bookingId` for later API calls. The rider assignment window is configured on our server; if it expires, we report `failed` with reason `no_rider_found`.

## 3. Receive delivery updates

Give us separate HTTPS webhook URLs for test and live. We POST JSON to the URL for each environment. The event body is:

```json
{
  "eventId": "<uuid>", "type": "rider_assigned", "version": 1,
  "environment": "test", "occurredAt": "<ISO-8601 UTC>",
  "data": {
    "bookingId": "<uuid>", "externalOrderId": "UR-ORDER-12345",
    "status": "rider_assigned", "rider": {
      "name": "Rider Name", "phone": "+919876543212", "vehicleNumber": "TN 36 AB 1234"
    },
    "trackingUrl": "<HTTPS tracking URL>", "reason": null
  }
}
```

The envelope and `data.bookingId` stay the same for all events. Event types and relevant fields:

| Type | `data.status` | Relevant data |
| --- | --- | --- |
| `rider_assigned` | `rider_assigned` | `rider`, `trackingUrl` |
| `picked_up` | `picked_up` | `photoUrl` (signed pickup photo link) |
| `delivered` | `delivered` | `photoUrl` (signed delivery photo link) |
| `failed` | `failed` | `reason`: `no_rider_found`, `rider_cancelled`, or `customer_not_reachable` |
| `cancelled` | `cancelled` | `reason` |
| `status_updated` | `rider_assigned` or `picked_up` | Rider arrived at pickup or delivery; `version` distinguishes the update |
| `return_requested` / `returned` | same as type | Return workflow after a failed delivery |

Example `picked_up` event:

```json
{"eventId":"<uuid>","type":"picked_up","version":2,"environment":"test","occurredAt":"<ISO-8601 UTC>","data":{"bookingId":"<uuid>","externalOrderId":"UR-ORDER-12345","status":"picked_up","rider":{"name":"Rider Name","phone":"+919876543212","vehicleNumber":"TN 36 AB 1234"},"trackingUrl":"<HTTPS tracking URL>","reason":null,"photoUrl":"<signed HTTPS pickup photo URL>"}}
```

Example `delivered` event:

```json
{"eventId":"<uuid>","type":"delivered","version":3,"environment":"test","occurredAt":"<ISO-8601 UTC>","data":{"bookingId":"<uuid>","externalOrderId":"UR-ORDER-12345","status":"delivered","rider":{"name":"Rider Name","phone":"+919876543212","vehicleNumber":"TN 36 AB 1234"},"trackingUrl":"<HTTPS tracking URL>","reason":null,"photoUrl":"<signed HTTPS delivery photo URL>"}}
```

Example `failed` event:

```json
{"eventId":"<uuid>","type":"failed","version":2,"environment":"test","occurredAt":"<ISO-8601 UTC>","data":{"bookingId":"<uuid>","externalOrderId":"UR-ORDER-12345","status":"failed","rider":null,"trackingUrl":"<HTTPS tracking URL>","reason":"no_rider_found"}}
```

Example `cancelled` event:

```json
{"eventId":"<uuid>","type":"cancelled","version":2,"environment":"test","occurredAt":"<ISO-8601 UTC>","data":{"bookingId":"<uuid>","externalOrderId":"UR-ORDER-12345","status":"cancelled","rider":null,"trackingUrl":"<HTTPS tracking URL>","reason":"Customer cancelled"}}
```

The response to `GET /orders/{bookingId}` supplies `pickedUpAt`, `deliveredAt`, `pickupPhotoUrl`, and `deliveryPhotoUrl` after the relevant steps. Photo links expire after seven days; download them promptly. The tracking link is a status page that refreshes every 30 seconds, not a live rider map.

Webhook headers:

```text
X-Pickus-Event-Id: <eventId>
X-Pickus-Timestamp: <Unix seconds>
X-Pickus-Signature: sha256=<lowercase hex HMAC-SHA256>
```

Compute the HMAC with the environment's webhook secret over `timestamp + "." + raw_request_body` (UTF-8 bytes). Verify the signature before processing. Deduplicate using `eventId` and use `version` to order updates per booking. Reply with HTTP **200** only after persisting the event. We retry non-200 responses and transport failures with increasing delay, up to one hour between attempts. Events for one booking are sent in order.

## 4. Cancel or check status

`POST /orders/{bookingId}/cancel` with body `{"reason":"Customer cancelled"}`. Returns the booking object with `status: "cancelled"`. Cancellation is allowed only while requested, accepted, or at pickup; after pickup it returns HTTP 409.

`GET /orders/{bookingId}` returns the latest booking object shown in step 2, including status, rider, timestamps, photo URLs, and failure reason. Use this as backup when a webhook update was missed.

## Integration setup to exchange

Rider location extension: `GET /orders/{bookingId}/location` uses the same API key and returns `trackingActive`, `refreshIntervalSeconds: 60`, `locationState` and `location` (`latitude`, `longitude`, `accuracyMeters`, `capturedAt`). Signed `rider_location` webhooks also carry `data.location`, limited to one per booking per minute when fresh GPS arrives from the online foreground rider app. No fresh position means `location: null`; completed/unassigned orders return inactive tracking. This extension requires the updated backend and rider APK. See `URPHARMACY_INTEGRATION_SHARE.html` for the full response and lifecycle limits.

UrPharmacy supplies the test and live HTTPS webhook URLs. We provision distinct test and live API keys and webhook signing secrets, then share them securely. Test the quote, booking, rider update, photo download, failure, cancel, and status flows before enabling live bookings. Live pricing, tax setting, road routing, public tracking URL, photo signing key, and the delivery webhook worker must be configured on our server. Do not use the Captain app's Google Maps key, Firebase credentials, database URL, or JWT secret for partner access.
