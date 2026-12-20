# Pickus Rider release candidate — 19 December 2026

## Newer location update candidate

Use `releases/pickus-rider-1.0.10-11.apk` for the one-minute foreground GPS update. It is signed with the same production certificate and verified as version 1.0.10 build 11. Its checksum is in `releases/SHA256SUMS.txt`. Backend deployment adds authenticated `GET /orders/{bookingId}/location` and minute-limited `rider_location` webhooks. The updated API contract is `URPHARMACY_INTEGRATION_SHARE.html`. Final verification: 69 Flutter tests passed, 8 conditional skips; 39 backend tests passed with no skips against isolated PostgreSQL. Backend build passed. Background/closed-app GPS delivery is not implemented.

The artifact details below describe the earlier 1.0.9 build retained for history.

## Artifact

- APK: `releases/pickus-rider-1.0.9-10.apk`
- Package: `app.pickus.pickus`
- Version: `1.0.9`, code `10`
- Minimum Android API: 24; target API: 36
- API endpoint: `https://pickus-production.up.railway.app`
- SHA-256: `916750589c8e25f0c533c81e9d789841336f30f66b7ff8bb2e39ad9eafc346c9`

This APK was signed with a new local production key. A phone with the old debug-signed APK cannot install it as an in-place update. Android will require removing the old application first; that removes its local session/settings. Back up anything local before doing so. Subsequent releases must use this same production key.

## Signing identity and secure backup

Keystore: `.local/android-signing/pickus-release.jks`.
Passwords and build configuration: `app/captain/android/key.properties`.
Both are excluded from Git. Keep a secure offline backup of both; do not send them with the APK.

Public certificate fingerprints (safe to register with providers):

- SHA-1: `A8:05:E8:4D:05:44:F8:98:F2:8A:74:A6:DF:C5:BB:4A:B9:BB:58:05`
- SHA-256: `BB:68:53:49:5E:8E:F5:6D:0E:E2:18:88:4B:4E:86:E6:23:F3:54:3A:83:5D:32:8B:49:3E:DA:51:F7:72:2C:57`

Register the new certificate for the existing Android Firebase app and Android Maps key restrictions. The app package is `app.pickus.pickus`. Live provider registration has not been performed from this environment. The existing Maps key was used for this candidate; use separate Android and backend keys with the appropriate restrictions before broad distribution.

## Verified locally

- Flutter: 68 tests passed, 0 failed, 8 conditional skips; analyzer clean.
- Backend: 38 tests passed, 0 failed, 0 skipped against isolated local PostgreSQL; migrations passed.
- Admin: production build passed; 3 real-browser tests passed.
- APK signature and release manifest verified.

The eight former Flutter failures were stale UI expectations, missing platform mocks and lazy-list visibility assumptions. Updated assertions still check KYC/vehicle validation, translated language, splash fallback, navigation destinations and legal/settings reachability.

## Before giving this to users

1. Rotate previously disclosed secrets at their issuing services and update the backend environment. This has not been done by generating an Android signing key.
2. Deploy backend and admin changes. Configure production HTTPS origins and confirm AWS startup verification logs. Start/check both delivery and notification worker processes.
3. Register the certificate fingerprints above and test on a physical phone. No Android device was connected during this work.
4. Verify login, precise GPS permission, online status, real road route/distance, a near/far arrival check, pickup/delivery photo submission, earnings, background notification and partner webhook acknowledgment. Verify admin availability and order overrides with audit entries.
5. Keep PostgreSQL available. The AWS-only migration is unfinished and removing `DATABASE_URL` still breaks the application. Live deployment, data reconciliation, worker recovery and backup restore are not established by these local results.

Builds and tests are ready for a supervised release-candidate test. Broad production approval remains pending the live checks above.
