# Pickus Captain

Flutter app using one API for registration, deliveries and admin-managed content.
Default backend: https://pickus-production.up.railway.app. Run only the service in backend;
the former standalone server code has been removed.

## Connect a physical phone to Render

Release signing uses `android/key.properties` (ignored by Git) or the
`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD` environment variables. See `android/key.properties.example`.
Debug signing is never used for release. Keep the keystore and its passwords in
a secure backup so future APK updates use the same certificate.

Android Maps configuration uses `GOOGLE_MAPS_ANDROID_API_KEY`, a Gradle property
with that name, or `mapsApiKey` in `key.properties`. It no longer reads the backend
`.env`. Restrict this key to `app.pickus.pickus` and the release signing SHA-1.

Build the installed app against the hosted backend:

    flutter build apk --release --dart-define=CAPTAIN_API_URL=https://pickus-production.up.railway.app

Install `build/app/outputs/flutter-apk/app-release.apk` on the phone. An older
APK built with a localhost or LAN override must be replaced. Sign in, obtain
admin KYC approval, enable foreground GPS, and go online.

In admin, use **App deliveries > Create mobile app order**, enter pickup and
delivery contacts and coordinates, get a quote, then create the prepaid order.
Use pickup coordinates within the configured rider radius (default 5 km).
The order must be accepted before its assignment deadline, normally 5 minutes.
Manually created demo Orders publish to test deliveries. To use these samples
on a phone, set `CAPTAIN_DELIVERY_ENVIRONMENT=test` and `DEMO_MODE=true` in the
Render environment and restart the backend. Choose Erode for an Erode pickup;
the sample pickup is at 11.3410, 77.7172. Seeded demo history stays separate.
Keep the rider environment `live` for actual live deliveries.
Admin bookings automatically use `CAPTAIN_DELIVERY_ENVIRONMENT` on the backend,
the same environment as `/api/v1/orders`. Delivery pricing must be enabled;
live bookings also require HTTPS road routing and the live partner settings.
The admin order endpoints must be deployed to Render before using the form.

## Local development

Start PostgreSQL and run npm run db:generate, npm run db:migrate, then npm run dev
from backend. For Android emulator:

    flutter run --dart-define=CAPTAIN_API_URL=http://10.0.2.2:4100

Desktop/web can use http://localhost:4100. A phone needs a reachable LAN or HTTPS
address. Use an empty CAPTAIN_API_URL only for the existing offline demo flow.
Release API URLs must use HTTPS. Splash configuration uses the same API URL;
ADMIN_API_URL and a second Captain service are no longer used.

## Current location

The signed-in dashboard has a Current location card. Tap refresh to request
foreground location permission and read GPS coordinates and accuracy. Disabled
GPS and permanently denied permissions offer a settings shortcut. Signed-in
entry requests foreground location access once. A location-required screen
blocks signed-in work if GPS or permission is disabled; service events, resume
checks and a two-second foreground check detect changes. The app requests
offline status and clears the last position when access is lost. Restore access
and go online again to receive orders. The OS remains free to disable location.
While online, GPS refreshes every 30 seconds and on resume. Later polling never
opens repeated permission prompts. This does not run in the background.

Address lookup uses the authenticated POST /api/v1/captain/location/address
endpoint, limited to 10 requests per captain per minute. Set GOOGLE_MAPS_API_KEY
in backend/.env locally and in the hosted backend environment on deployment;
enable Google's Geocoding API. Never put the server key in Flutter build defines.
Coordinates remain visible if address lookup fails. The latest coordinates,
accuracy and capture time are stored on the captain account for nearby dispatch.
Address lookup sends coordinates to Google only when refresh is tapped.

Admin > App deliveries > Captain pickup radius controls test/live filtering
separately. Default: enabled, 5000 metres (5 km), measured in a straight line
from captain to pickup. Admins with delivery.manage can change 100–100000 metres
or disable the distance filter. Other eligibility rules still apply when off.
Missing GPS, accuracy worse than 200 metres and positions older than 120 seconds
block new offers and acceptance even when the distance filter is off. Enabled
radius filtering also requires pickup coordinates. Assigned orders stay in the
account and are accessible after restoring location permission. Accepted work is never
unassigned because of a radius change. Location failure invalidates the last
position; offline devices naturally expire after two minutes.

Apply backend migrations (`npm run db:migrate`) and regenerate Prisma before
deploying this feature. Existing captains must open the updated app and grant
location access before they can receive new offers with the default filter.

Restart the backend after changing its environment. Deploy the endpoint and key
to the hosted backend before using the default API URL, or use the local API URL
above. Rebuild the app to include the location plugin and native permissions.
On a physical phone, test permission grant/denial, disabled GPS, refresh outdoors,
and address lookup. iOS builds and device validation require macOS/Xcode.

## Photo and camera access

Profile photos and KYC images use the system image picker; KYC also offers a
file/PDF chooser. Selfies and delivery proof use the camera. Android's photo
picker grants access to selected images without broad storage permission.
iOS usage descriptions cover photos and camera; selected-photo access is enough
and full metadata is not requested. Permission denial offers an Open settings
action and never submits an image. Native permission dialogs must still be
validated on physical Android and iOS devices.

## Firebase authentication

Android uses android/app/google-services.json and iOS uses
 ios/Runner/GoogleService-Info.plist, for project pickus-e9a85 and bundle/package
app.pickus.pickus. Firebase initializes on Android and iOS. Configure Firebase
web initialization before using phone auth on web. Native desktop phone auth is
not configured. Use firebase_auth to send/verify SMS; test numbers use the code
set in Firebase. Ten-digit numbers default to +91, others need a country code.
The Firebase ID token is verified by /api/v1/auth/firebase; PostgreSQL owns the
captain account and signed sessions. Credentials are stored as password hashes.
See ../../backend/README.md for backend Admin SDK credentials and migrations.

Register the Android signing SHA fingerprints in Firebase. For iOS, configure
APNs, Push Notifications and background remote notifications on macOS/Xcode.
The reCAPTCHA return scheme is included. iOS device behavior is not verified on
Windows. Production mobile signing remains a separate deployment requirement.

## Shared app/admin records

KYC uploads four private JPEG/PNG/PDF documents (5 MB each maximum; selfie must
be an image) to the backend. Vehicle setup saves actual registration/model/type.
Admin App captains reviews these same accounts/documents. KYC approval is an
explicit admin action. Live order acceptance requires approval and online status.
Admin App deliveries and partner bookings use the same DeliveryOrder records as
the app. No synthetic orders are seeded in the live API. Configure pricing and
partner ordering as described in the backend. Order transitions require package
seal confirmation and pickup/delivery photos. Google Maps launches directions;
it does not provide an embedded live tracking service.

Earnings and wallet use delivered-order fees in integer paise. Payouts are not
implemented. Support tickets persist and admin App support can update their
status; no emergency dispatch is connected. Notifications read existing admin
campaign inboxes via the same verified identity. Push delivery requires its own
Firebase messaging configuration and worker.

The admin Splash video page publishes a video fetched at app startup from
/api/public/captain/splash. Bundled video is the fallback when unavailable.

Legacy JSON-store accounts/orders are not automatically imported into this
backend. The old files are preserved for explicit migration and identity review.
