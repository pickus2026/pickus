# UrPharmacy-kku namma kodukkura data

| Eppo | Enna kodukkurom |
| --- | --- |
| Integration setup | Pickus partner API URL, test API key, webhook signing secret. Live setup-kku separate key and secret. |
| Order create response | Pickus `bookingId`, UrPharmacy `externalOrderId`, current status, delivery fare, status tracking URL. |
| Rider assigned | Rider name, phone, vehicle number, pickup ETA, delivery ETA, rider-to-shop kilometres/metres and distance source, tracking URL. |
| Delivery progress | Rider location (fresh GPS irundha), shop/customer reached update, picked up/delivered status, available proof-photo link. |
| Delivery issue | Failed/cancelled status and reason; return status irundha adhuvum. |

Pickup ETA rider-oda location-lendhu shop varaikum estimate. Delivery ETA adhoda shop-lendhu customer varaikum travel estimate serthadhu. Ivai guaranteed arrival times illa.

`pickupDistanceKm`, `pickupDistanceMeters`, `pickupDistanceSource` fields rider accept panna nerathula rider-to-shop distance-ai kodukkum. `road_route` na road routing provider distance; `approximate` / `sandbox_estimate` na estimate-nu display pannanum. Idhu assignment-time snapshot; live remaining-distance update illa. Order details API-layum same fields varum; assignment-ku munnadi null.

## Avanga epdi receive pannuvanga

1. UrPharmacy avanga server-la oru public HTTPS **webhook URL** namakku kodukkanum.
2. Rider assignment, location, pickup, delivery, failure pola update varumbodhu Pickus andha URL-kku JSON `POST` anuppum.
3. Ovvoru update-um `eventId`, `type`, `version`, `environment`, `occurredAt`, `data`-oda varum. `X-Pickus-Signature` header-ai webhook secret vechu avanga verify pannanum.
4. Update-ai save pannitu HTTP `200` return pannanum. Vera response/connection failure-na Pickus retry pannum.
5. Update miss aana, Pickus `GET /api/partners/urpharmacy/v1/orders/{bookingId}` API-ai `X-API-Key`-oda call panni latest status paakalaam. Rider location-kku `GET /api/partners/urpharmacy/v1/orders/{bookingId}/location` irukku.

**Current status:** Idhu repo-la irukkura integration contract. Actual webhook receive panna UrPharmacy-oda HTTPS URL configure aagi, backend deploy aagi, joint test complete aaganum.
