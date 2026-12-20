# Production readiness

## Verification on 12 December 2026

The unified backend passed 22 tests against a disposable PostgreSQL database,
including competing order acceptance, delivery lifecycle, shared admin views,
support retries, and session revocation. All eight migrations applied to a fresh
database and Prisma reported no schema difference. Admin production build,
Chrome browser tests for the shared app pages and administration, Flutter static
analysis, both Flutter widget-test modes, and Android release APK build passed.
Production dependency audits reported zero known npm advisories at test time.

The Android APK is still signed with the debug key. No Android or iOS device was
connected, so real Firebase SMS, camera/location permissions, APNs, and push
delivery remain unverified. The Render database has not been migrated or tested
with this version. Before a public release, use a production signing key, run
the migrations on the intended database, deploy the backend and admin together,
and complete a real-device registration, KYC, order, and admin approval smoke test.

Current architecture: one Node/Express backend in backend with PostgreSQL, used
by both Flutter Captain and the administration UI. The retired standalone Captain backend code has been removed. Follow backend/README.md for deployment and both additive
20261212 migrations, including delivery tables. Both clients default to https://pickus-production.up.railway.app.

Implemented: Firebase phone token verification, profile and credential storage,
private KYC upload/admin review, vehicle/settings persistence, direct shared
DeliveryOrder reads/actions, wallet/earnings, support, campaign inboxes, isolated
admin and captain authentication, audit logging and logout session invalidation.

Before launch, complete production signing, real-device Firebase SMS/APNs and
camera tests, managed database encryption/backups/restore checks, document/data
retention review, operator/privacy details, deployment migration verification,
monitoring and realistic load testing. Database-backed tests need an isolated
test database; fixture-only HTTP tests do not establish database concurrency.

Live partner orders require enabled partner integration, pricing, routing and
webhook configuration. Test/live records are separated by a server-controlled
environment. Wallet credits are not a payout ledger and no withdrawals exist.
SOS incidents are stored but no emergency dispatch is connected. Push delivery
requires configured Firebase messaging and worker validation. Several secondary
prototype screens remain; review every customer-facing flow before launch.

Historical JSON data is preserved and needs explicit verified identity
reconciliation rather than automatic import into production.
