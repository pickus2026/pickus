# Pickus administration UI

Uses the same backend as the Captain app. Set NEXT_PUBLIC_API_URL to
https://pickus-production.up.railway.app (or http://localhost:4100 for local development).

Set `API_PROXY_TARGET=https://pickus-production.up.railway.app` too; this controls the
same-origin `/api` proxy used by browser requests. Restart Next after changing
either value. `API_PROXY_TARGET` takes precedence over `NEXT_PUBLIC_API_URL`.

Create phone-visible bookings in **App deliveries > Create mobile app order**.
Get a quote, then confirm the prepaid order. This requires `delivery.manage`
and uses the backend's `CAPTAIN_DELIVERY_ENVIRONMENT`, matching the rider API.
Manually created sandbox Orders publish to test deliveries. To receive those
samples on a phone, Render must have `CAPTAIN_DELIVERY_ENVIRONMENT=test` and
`DEMO_MODE=true`. Choose Erode for pickup coordinates in Erode. Seeded history
stays separate. Use `live` for actual live deliveries. The rider must be
approved, online, have current accurate GPS, have no active delivery, and be
within the configured pickup radius. New orders expire at the displayed time.
App captains, App deliveries and App support show actual PostgreSQL records;
Demo workspace pages remain separate synthetic data. Apply backend migrations
and grant captains/support permissions to non-Super Admin roles as required.

Next.js App Router, strict TypeScript, Tailwind, React Hook Form, TanStack Query/Table and Lucide. Uses the Pickus white/cyan/mint/deep-blue palette and responsive navigation.

1. Copy `.env.example` to `.env.local` and set `NEXT_PUBLIC_API_URL` to your API origin (default `https://pickus-production.up.railway.app`, shared with Captain). For local development use `http://localhost:4100`. This URL is baked in at build time; rebuild the admin after changing it. This is a public URL, never a secret.
2. Run `npm ci` and `npm run dev`.
3. Visit `http://localhost:3000/login` and use the Super Admin created by the backend bootstrap command.

For a build, set the API URL **before** `npm run build`, then run `npm start`. Browser API requests use HTTP-only cookies and include credentials. Dashboard and API must share a site because cookies use SameSite=Strict; production requires HTTPS. Server authorization is authoritative; hiding links is only UI behavior.

Available routes: login, administration overview, admin management, roles, audit, account/password/session management, notification list, creation/preview and campaign details/actions. Operational modules are intentionally absent until they have real backend workflows. The dashboard exposes actual administration counts, not fabricated delivery statistics.

Notification drafts can be prepared while Firebase/storage are pending. Uploads, sending and scheduling report configuration failures. The preview is illustrative: notification appearance and actions vary by device. Manual campaign imagery must not contain sensitive medical or identity data.

Build and type checking have been exercised. Browser tests live in `../../backend/tests/e2e`; see the backend README. Docker recipes have not been executed locally. Source fonts fall back to Arial when Inter is not installed; self-hosting the brand font remains pending.
