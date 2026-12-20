# Rydo / Pickus

One backend serves the Captain app and administration dashboard.

- backend: Node.js/Express + PostgreSQL/Prisma. Run npm run dev here.
- app/captain: Flutter client, default API https://pickus-production.up.railway.app.
- admin/admin-frontend: dashboard, using that same API via NEXT_PUBLIC_API_URL.
The retired standalone Captain backend has been removed. Its local data backup is in .local/legacy-captain-data-* (ignored by Git).

See backend/README.md for migration, Firebase, Render and account-data instructions.
Both clients use the same database. Mobile bearer authentication and admin cookie
sessions/permissions remain separate. Background notification/delivery workers
belong to this backend and use the same database; they are not separate APIs.
