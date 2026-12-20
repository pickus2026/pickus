# Pickus API

## One backend for app and admin

Run only this service. It serves the Captain app at /api/v1, the administration
API at /api, and public splash configuration at /api/public, using one PostgreSQL
database. The retired standalone server code has been removed; this is the only backend.
Both clients default to https://pickus-production.up.railway.app.

For local demo dispatch, set CAPTAIN_DELIVERY_ENVIRONMENT=test in the backend
and API_PROXY_TARGET=http://localhost:4100 in the admin frontend's .env.local.
Restart both services after changing these settings. Manually created demo
orders publish atomically to the test delivery queue for 24 hours; seeded demo
history stays isolated. Test captains must be online and register a vehicle to
accept orders. Live orders still require KYC approval. Demo pickup/dropoff points
are simulated city locations, and test fees use the demo's 20% commission.

Captain authentication uses Firebase phone verification and isolated bearer
sessions. Admin authentication uses existing cookies, origin checks and role
permissions. Sharing a backend does not grant captains administrator access.
Captain accounts, private KYC documents, vehicle/settings, support and safety
records are stored in PostgreSQL. Orders and earnings use the same DeliveryOrder
records that administrators and partner bookings use. Notification inboxes use
the existing MobileAccount/campaign tables, linked by the verified Firebase UID.

### Deploy the consolidation

1. Run npm run db:generate, npm run db:migrate, then npm run build in backend.
   Apply 202612120001_captain_auth, 202612120002_unified_captain, and 202612120003_delivery_tables. The final migration creates the shared delivery tables.
2. On Render keep Root Directory backend, Build Command npm run build:render,
   Start Command npm start, and configure the existing DATABASE_URL and JWT_SECRET.
3. Set FIREBASE_AUTH_ENABLED=true, FIREBASE_PROJECT_ID=pickus-e9a85, and supply
   Firebase Admin credentials as a Render Secret File. Point
   GOOGLE_APPLICATION_CREDENTIALS to /etc/secrets/<your-file>.json.
4. Set ADMIN_ORIGIN to the exact dashboard origin. Set NEXT_PUBLIC_API_URL in
   the admin frontend to this same API URL. Host dashboard and API on same-site
   domains for the existing strict cookie authentication. Captain routes under
   /api/v1 allow browser origins without cookies and use bearer authentication;
   Flutter web development ports do not require MOBILE_ORIGIN configuration.
   MOBILE_ORIGIN remains available for other existing mobile browser routes.
5. Set CAPTAIN_DELIVERY_ENVIRONMENT=live for real orders. An isolated test
   deployment may use test; the phone cannot select this environment. Configure
   delivery pricing, partner keys, DELIVERY_PUBLIC_URL and DELIVERY_LINK_SECRET
   as documented by the delivery module. Run the delivery webhook worker when
   partner event delivery is needed; it uses this same backend/database.
6. Rebuild/install the Captain app. CAPTAIN_API_URL is its single backend URL;
   splash video uses that same URL. Remove CAPTAIN_SERVICE_URL and ADMIN_API_URL.

Admin App captains, App deliveries and App support pages show actual app data.
App deliveries can show test and live bookings and edit each environment's fare settings. The per-kilometre rate applies after the included distance. A fixed incentive per delivered order is added to rider earnings, not the customer fare; existing quotes retain the incentive saved when they were created. Deploy migration `20261215000200_delivery_incentive` before starting the updated backend.
Super Admin has access automatically; grant captains.view/captains.manage and
support.view/support.manage to other roles as needed. KYC approval requires all
four private uploaded documents plus vehicle details. A client cannot approve
itself. Live order acceptance requires approval, online status and a vehicle.
KYC documents are authenticated downloads, never public media URLs. Back up and
protect the database and apply your reviewed retention requirements to these files.

Logout invalidates all captain sessions using a database session version.
Account deletion refuses unresolved deliveries and removes private documents,
profile details, tickets and incidents while retaining disabled audit identity
and historical order records. Payouts and emergency dispatch are not implemented;
wallet earnings are delivered-order credits and are not withdrawable funds.

### Existing prototype data

The old captain.json data is backed up in .local/legacy-captain-data-* at the repository root (ignored by Git). Its sample accounts,
passwords and orders are not silently imported into production. Existing users
must verify their phone in Firebase and register against the unified API; any
historical-data import requires explicit identity reconciliation. Existing
PostgreSQL delivery and admin records are retained by the additive migrations.

### Firebase device setup

Test numbers use the verification code configured in Firebase; no test codes are
hardcoded. Ten-digit phone input defaults to +91. Set APNs and Push Notifications
for iOS; the reCAPTCHA return scheme/background modes are included. Flutter web
also needs Firebase web initialization and an authorized Firebase web domain.

## Local setup

Requires Node 22.12+. PostgreSQL is needed only for the PostgreSQL datastore or source migrations; the DynamoDB runtime uses AWS DynamoDB and S3.

1. Copy `.env.example` to `.env`, configure `DATABASE_URL`, a cryptographically random `JWT_SECRET`, and `ADMIN_ORIGIN`.
2. Run `npm ci`, `npm run db:generate`, `npm run db:migrate`, then `npm run build`.
3. Set `BOOTSTRAP_EMAIL` and `BOOTSTRAP_PASSWORD` (12–72 UTF-8 bytes). Run `npm run bootstrap` once. Remove these values afterward. Bootstrap refuses to run once any admin exists and uses a transaction advisory lock.
4. Start `npm run dev` or `npm start` after building. Default URL: `http://localhost:4100`.
5. Configure and start `../admin/admin-frontend` using its README.

No credentials or development users are seeded automatically. Only a Super Admin can create administrators or change access. Other roles can use assigned supported permissions. Newly created accounts should change their temporary password; forced first-login password rotation is still pending.

`GET /openapi.json` provides the implemented OpenAPI contract, suitable for importing into Swagger Editor/UI or an API client. No interactive Swagger UI is bundled.

## Firebase and notification delivery

Firebase and image storage are disabled by default, as requested. Draft preparation, approval, cancellation, audience preview and history use PostgreSQL without Firebase. Sending and scheduling return 503 until Firebase is configured. Empty audiences cannot be sent. Actual provider delivery has not been verified.

- Set `FIREBASE_PROJECT_ID`, `FIREBASE_ENABLED=true`, `REDIS_URL` and application-default credentials. Prefer workload identity; for local development point `GOOGLE_APPLICATION_CREDENTIALS` at a private service-account file outside the repository.
- For campaign images set `FIREBASE_STORAGE_BUCKET` and grant the backend least-privilege object write/read/delete access. Use a bucket dedicated to non-sensitive campaign art. Never upload KYC files to it. Uploaded images are decoded, metadata stripped, center-cropped to 1200×600 and JPEG-compressed under 1 MB. Random download-token URLs make these images device-accessible; these are not private document URLs. Storage access remains unverified until credentials exist.
- Set `NOTIFICATION_ALLOWED_HOSTS` to exact approved HTTPS hostnames for external actions. No arbitrary schemes, user-info URLs or custom ports are allowed.
- Start `npm run worker` after configuration. For a built deployment use `node dist/notifications/worker.js`. PostgreSQL schedules are the source of truth; a 15-second poll processes due campaigns directly. A dedicated PostgreSQL session holds advisory lock 601282 for the worker lifetime; only one worker runs at a time. Use a direct or session-pooler database connection, not transaction pooling. Explicit transient rejections retry up to three times per worker run with backoff; interrupted submissions remain UNKNOWN and are not automatically resent.
- Provision explicit Firebase identities using deployment-only `npm run provision-mobile`, with `MOBILE_FIREBASE_UID`, `MOBILE_APPLICATION` (`CAPTAIN` or `MEDICAL`), `MOBILE_EXTERNAL_ID`, and optional `MOBILE_CITY`/`MOBILE_ZONE`. The command checks that the Firebase user exists. It does not silently match legacy identities. Promotional opt-in defaults to false.
- The mobile client must authenticate with Firebase, register/refresh/unregister its FCM token, set consent, retrieve its inbox and report OPEN/CLICK events. Those client changes and legacy identity migration are **not implemented yet**.
- Every manual campaign currently requires approval by a different admin, and sending requires both send/schedule and bulk permissions. The approval workflow is stricter than the optional approval requested. There is no approval bypass for the sole initial Super Admin; create a second authorized reviewer.

The worker records provider acceptance, explicit failures and ambiguous submissions separately. Interrupted `SENDING` records become `UNKNOWN` and are not automatically resent. Explicit transient Firebase rejections retry up to three queue attempts. Terminal invalid tokens are disabled. Inbox entries exist independently of push success. Confirmed device-delivery telemetry is unavailable. `SENT` means processing completed, possibly with no registered devices; it never means read or device-delivered.

Retries of explicitly rejected transient submissions are supported by the API. Campaigns already processing cannot be cancelled. Large audience snapshotting, recurring schedules, test-send isolation and campaign templates require further work. Run only the documented worker; manually running the processor concurrently bypasses BullMQ’s job lock.

## Verification

`npm test` runs unit/HTTP tests; the database suite is skipped unless `TEST_DATABASE_URL` exists. It **truncates fixture tables** and refuses database names that do not end in `_test`. Use a dedicated disposable database, migrate it first, then run:

```powershell
$env:TEST_DATABASE_URL='postgresql://USER:PASSWORD@localhost:5432/pickus_admin_test'
$env:DATABASE_URL=$env:TEST_DATABASE_URL
npm run db:migrate
npm test
npm run build
# Build the frontend first. E2E starts dedicated servers on 3000/4100.
npm run test:e2e
```

Browser tests use an installed Chrome channel. Database notification tests use an explicitly injected test provider; they do not claim actual Firebase delivery. The E2E database retains test audit evidence. Never use a production database for tests.

## Deployment and operations

For the native Node.js web service on Render, use these settings:

| Setting | Value |
| --- | --- |
| Root Directory | `backend` |
| Build Command | `npm run build:render` |
| Start Command | `npm start` |

Set `DATABASE_URL` in the Render service environment so Prisma can load its configuration during the build. The build command installs dependencies from `package-lock.json`, generates the Prisma client, and compiles `dist/index.js` before the service starts.

For Railway, set the root directory to `/backend`, use the Railpack builder, set the build command to `npm run build:railway`, and use `npm start` for the API. The build script supplies a dummy PostgreSQL URL only while generating Prisma code; it does not connect to PostgreSQL. Set `DATASTORE=dynamodb` and the AWS variables at runtime. Run bootstrap as a controlled one-time job. Build and host the frontend separately behind HTTPS using a same-site API domain, configure exact CORS origin, and inject runtime secrets through your platform.

Back up PostgreSQL using `pg_dump` and test restoration into an isolated database using `pg_restore` before release. Enable managed database encryption, retention policies, alerting and restricted database roles. Audit triggers reject UPDATE/DELETE, but database owners can bypass triggers; application roles must not own audit tables in production.

Dependency audits currently report zero vulnerabilities in both new projects. Compatible `effect` and `ws` overrides address advisories in transitive dependencies; retain and review these overrides when upgrading.

**Release is blocked:** optional MFA and recovery, distributed IP rate limiting, zone/resource-scoped permissions, forced password change, full security review, cloud image testing, worker crash/restart recovery tests, real-device FCM/APNs tests, mobile inbox/deep links, and the operational modules listed in the implementation report. Current HTTP errors intentionally mask internal database and provider details.

## Captain splash video

## UrPharmacy partner setup

Run `npm run setup:partner` once in `backend` to append local test/live API keys,
webhook signing secrets, a photo-link secret, and the public URL to the ignored
`.env`. This does not configure Render. Run `npm run check:partner` for a
non-secret readiness report. Copy the required values into the Render API and
delivery worker environments through the hosting platform's secret settings;
keep test and live values distinct. Share only the corresponding API key and
webhook signing secret with UrPharmacy through a secure channel.

Run `npm run verify:partner-webhook` to start a temporary local receiver and
verify signed assignment, pickup, delivery, failure, cancellation and retry
messages. It prints the synthetic received payloads with link values hidden.
This checks our sender and receiver contract without contacting
UrPharmacy. Their actual HTTPS webhook URL is still needed for a partner
end-to-end test.

UrPharmacy must provide separate test and live HTTPS webhook URLs. Set
`URPHARMACY_TEST_WEBHOOK_URL` before test end-to-end verification. Run one
dedicated `npm run worker:delivery` process with the same database and partner
settings as the API. It retries missed webhooks and expires unassigned orders.
Do not start another copy of this worker; it takes a PostgreSQL advisory lock.
For live, enable tax-inclusive live pricing in App deliveries, provide an HTTPS
OSRM service or a server-side Google Maps key with Routes API enabled, set the
live webhook URL, verify the test flow, then set `URPHARMACY_LIVE_ENABLED=true`.
The handoff contract is in `../URPHARMACY_PARTNER_API_HANDOFF.md`.

## Captain pickup radius

Apply migrations and regenerate Prisma before deploying the updated API:
`npm run db:generate` and `npm run db:migrate`. The migration adds nullable
captain GPS fields and test/live dispatch settings, both enabled at 5000 metres.
Rebuild/deploy the admin and Captain clients alongside this API. Existing
captains need a fresh GPS update before new orders become visible.

Admin **App deliveries > Captain pickup radius** accepts 100–100000 metres and
an on/off switch, independently for test and live. Viewing requires
`delivery.view`; saving requires `delivery.manage` and creates an audit entry.
`PUT /api/admin/delivery/dispatch/:environment` accepts
`{ "radiusEnabled": true, "radiusMeters": 5000 }`.

Authenticated captains send `PUT /api/v1/captain/location` with latitude,
longitude, accuracy (metres), and capturedAt (UTC ISO time). Only the most recent
position is retained. Missing, over-120-second-old or over-200-metre-accuracy
positions cannot receive new orders, even when distance filtering is disabled. The radius is
straight-line distance to pickup, not road distance. Lists, detail access,
bridge reads and transactional acceptance enforce the same rule. Assigned
orders remain accessible. Turning the filter off retains online/KYC/busy rules.
The app updates location every 30 seconds while online in the foreground;
background delivery notifications/tracking are not added by this feature.

## Captain splash video

Run `npm run db:generate` and `npm run db:migrate` after updating the backend.
The new `SplashVideo` and `AppSplash` tables store uploads and the published
selection. Uploads use the existing Supabase storage credentials and public
`SUPABASE_STORAGE_BUCKET`; that bucket must allow `video/mp4` and files up to
20 MB, in addition to existing image formats.

The admin **Splash video** page requires `app-content.view` to view and
`app-content.manage` to upload, publish, or reset. Super Admins automatically
have both; grant them explicitly to other roles as needed. All mutations are
authenticated, origin checked, and audited. Uploads are limited to 20 MB and
checked for MP4 container structure; admins should preview H.264 videos before
publishing. Old uploads remain available for rollback.

- `GET /api/public/captain/splash`: unauthenticated published video URL or null.
- `GET /api/admin/splash`: current selection, recent uploads and storage status.
- `POST /api/admin/splash/upload`: multipart `video` file; upload without publishing.
- `PUT /api/admin/splash`: `{ "videoId": "uploaded UUID" }`, or null to restore the asset.

Build the Captain app with `--dart-define=CAPTAIN_API_URL=https://your-api`
pointing to this backend. The app uses a two-second configuration timeout and
falls back to its bundled video if configuration or playback is unavailable.
