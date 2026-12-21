# UrPharmacy integration: what we need from the partner

This is the short setup checklist for the **test** integration. The full API and webhook contract is in [URPHARMACY_PARTNER_API_HANDOFF.md](URPHARMACY_PARTNER_API_HANDOFF.md).

## How the two directions work

1. **UrPharmacy → Pickus:** When a prepaid parcel is ready, UrPharmacy calls our quote API and then our order API. The API response contains the Pickus booking ID.
2. **Pickus → UrPharmacy:** As delivery progresses, Pickus sends signed status updates to a webhook receiver on UrPharmacy's server. The partner must provide the actual URL of that receiver. The example URL in the API document is only a format, not a working endpoint.

## What UrPharmacy must send us now

| Item | What exactly to send | Why we need it |
| --- | --- | --- |
| **Public HTTPS test webhook URL** | The complete URL of their server endpoint that accepts `POST` JSON delivery events, for example `https://their-domain.example/webhooks/pickus`. It must be reachable from Railway without a login page or redirect. | We configure it as `URPHARMACY_TEST_WEBHOOK_URL` so Pickus knows where to send rider assignment, pickup, delivery, failure and other updates. |
| **Technical contact** | A responsible person's name and a working email or phone/WhatsApp contact. | To coordinate a test booking, confirm received events and resolve delivery failures. |
| **Test pickup and dropoff details** | Realistic service-area coordinates, Plus Codes, names, phone numbers and addresses for a controlled test; a stable test order ID. | To run a joint quote, booking and webhook test without creating an unintended customer delivery. UrPharmacy can enter these in its own system; they need not send customer data in advance. |

Their webhook receiver should verify the `X-Pickus-Signature` with the test signing secret we provide, match the event ID, store each event once and return **HTTP 200** after saving it. Pickus retries non-200 responses. Section 4 of the full handoff specifies the headers, signing formula and event payloads.

**Before live launch**, UrPharmacy also sends a **separate public HTTPS live webhook URL** and confirms the live technical contact and test acceptance. Do not use the test URL or credentials for live deliveries.

## What Pickus must provide or configure

| Item | Who provides it | Purpose |
| --- | --- | --- |
| API base URL and contract | Pickus; already written in the full handoff | UrPharmacy calls `/quote`, `/orders`, status and cancellation endpoints. |
| Working **test API key** | Pickus generates it, installs it in Railway as `URPHARMACY_TEST_API_KEY`, then shares it securely | Authenticates UrPharmacy's server-side API requests. A key saved only on a local computer will return 401 on Railway. |
| **Test webhook signing secret** | Pickus generates it, installs it as `URPHARMACY_TEST_WEBHOOK_SECRET`, then shares it securely | Lets UrPharmacy verify that a webhook came from Pickus. It is different from the API key. |
| Webhook destination | Pickus sets `URPHARMACY_TEST_WEBHOOK_URL` to the URL supplied by UrPharmacy | Directs outgoing events to their receiver. |
| Backend delivery configuration | Pickus verifies `DELIVERY_PUBLIC_URL`, `DELIVERY_LINK_SECRET`, enabled test pricing and the running webhook worker | Allows tracking/proof links, quotes and actual webhook delivery. |

The API key and signing secret should be exchanged through a secure channel, not pasted into the shareable handoff document or a public repository. Live access later needs a different API key, signing secret and webhook URL.

## Message to send UrPharmacy

> Please send us (1) your public HTTPS **test webhook receiver URL** for Pickus delivery status POST requests and (2) a technical contact for joint testing. Please implement the receiver using section 4 of our API handoff. Once we configure your URL and the hosted test environment, we will share the test API key and webhook signing secret securely and arrange a controlled test booking. Before production, we will request a separate live webhook URL.

## Current state

The document describes the contract, but it does not supply UrPharmacy's actual webhook URL. The locally generated test API key has not been verified as installed on Railway; the hosted route previously returned 401 with it. No hosted booking or outbound webhook has been confirmed yet. After receiving the partner URL, configure Railway, verify the key with a quote request, then create and trace one test booking end to end.
