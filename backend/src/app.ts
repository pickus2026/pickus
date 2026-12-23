import { partnerRoutes, deliveryPublicRoutes, deliveryAdminRoutes } from './delivery/routes.js';
import { publicSplashRoutes, splashRoutes } from './app-content/routes.js';
import { publicLegalRoutes, legalRoutes } from './app-content/legal.js';
import { DynamoSplashStore, PrismaSplashStore, type SplashStore } from './app-content/store.js';
import { publicMediaRoutes } from './public-media.js';
import express, {
  type Request,
  type Response,
  type NextFunction,
} from "express";
import cors from "cors";
import helmet from "helmet";
import { apiRequestLimit, rejectEncodedBodies } from './request-security.js';
import cookieParser from "cookie-parser";
import { rateLimit } from "express-rate-limit";
import bcrypt from "bcryptjs";
import { PrismaClient, Prisma } from "@prisma/client";
import { z } from "zod";
import {
  adminInput,
  canDeactivateSuperAdmin,
  effectivePermissions,
  hashToken,
  issueAccess,
  newToken,
  permissions,
  roleInput,
  verifyAccess,
} from "./security.js";
import { HttpError } from "./errors.js";
import { notificationRoutes } from "./notifications/routes.js";
import {
  mobileNotifications,
  isMobileNotificationPath,
} from "./notifications/mobile.js";
import { mediaRoutes } from "./notifications/media.js";
import { openapi } from "./openapi.js";
import { demoRoutes } from "./demo/routes.js";
import { randomUUID } from "node:crypto";
import { logEvent, errorCode } from "./logger.js";
import { captainAuthRoutes } from "./captain-auth.js";
import { captainAdminRoutes, captainRoutes } from "./captain-routes.js";

type Config = {
  JWT_SECRET: string;
  ADMIN_ORIGIN: string;
  NODE_ENV: string;
  DEMO_MODE?: string;
  CAPTAIN_DELIVERY_ENVIRONMENT?: "test" | "live";
  MOBILE_ORIGIN?: string;
};
const includeRoles = { roles: { include: { role: true } } } as const;
type Identity = Prisma.AdminGetPayload<{ include: typeof includeRoles }>;
type AuthRequest = Request & { identity?: Identity; sessionId?: string };
const safeAdmin = (a: Identity) => ({
  id: a.id,
  name: a.name,
  email: a.email,
  active: a.active,
  superAdmin: a.superAdmin,
  createdAt: a.createdAt,
  roles: a.roles.map((r) => r.role),
  permissions: effectivePermissions(a),
});
const log = (
  db: Prisma.TransactionClient,
  actorId: string | null,
  action: string,
  resourceId: string | null = null,
  details: Prisma.InputJsonValue = {},
) => db.auditLog.create({ data: { actorId, action, resourceId, details } });

export function createApp(db: PrismaClient, config: Config, splashStore?: SplashStore) {
  if (config.NODE_ENV === 'production') {
    for (const origin of [config.ADMIN_ORIGIN, config.MOBILE_ORIGIN].filter(Boolean)) {
      const url = new URL(origin!);
      if (url.protocol !== 'https:' || url.username || url.password || url.origin !== origin)
        throw new Error('Production browser origins must be exact HTTPS origins');
    }
  }
  if (config.DEMO_MODE === "true" && config.NODE_ENV === "production")
    throw new Error("Demo mode must not run in production");
  const app = express();
  const splash = splashStore ?? (process.env.AWS_SPLASH_STORAGE_ENABLED === 'true'
    ? new DynamoSplashStore() : new PrismaSplashStore(db));
  // Render puts one reverse proxy in front of the service. Trust only that
  // hop so rate limiting uses the client IP without trusting arbitrary headers.
  if (process.env.RENDER === "true") app.set("trust proxy", 1);
  const secure = config.NODE_ENV === "production";
  const cookie = {
    httpOnly: true,
    secure,
    sameSite: "strict" as const,
    path: "/api",
  };
  app.disable("x-powered-by");
  app.use((req, res, next) => {
    const start = Date.now();
    const requestId = randomUUID();
    res.locals.requestId = requestId;
    res.setHeader("X-Request-Id", requestId);
    res.on("finish", () => {
      logEvent(res.statusCode >= 500 ? "error" : res.statusCode >= 400 ? "warn" : "info", "http.request", {
        requestId, method: req.method,
        path: req.path.startsWith("/api/delivery/") ? "/api/delivery/[protected-link]" : req.path, status: res.statusCode, durationMs: Date.now() - start,
      });
    });
    next();
  });
  app.use(helmet());
  app.use('/api', apiRequestLimit(), rejectEncodedBodies);
  app.use('/api', (_req, res, next) => {
    res.set('Cache-Control', 'no-store');
    res.set('Referrer-Policy', 'no-referrer');
    next();
  });
  app.get("/openapi.json", (_req, res) => res.json(openapi));
  // Captain clients authenticate with explicit bearer tokens, never cookies.
  // Allow Flutter web origins (including changing local development ports).
  // Mount before the credentialed dashboard policy so preflights end here.
  app.use("/api/v1", cors({
    origin: config.NODE_ENV === 'production'
      ? (origin, callback) => callback(null, !origin || origin === config.MOBILE_ORIGIN || origin === config.ADMIN_ORIGIN)
      : '*',
    credentials: false,
  }));
  // Mobile bearer authentication is separate from dashboard cookie/CSRF rules.
  app.use("/api/v1", express.json({ limit: "512kb" }), captainAuthRoutes(db, config.JWT_SECRET), captainRoutes(db, config.JWT_SECRET, config.CAPTAIN_DELIVERY_ENVIRONMENT ?? "live"));
  app.use(cors({ origin: (origin, callback) => callback(null, origin === config.ADMIN_ORIGIN || origin === config.MOBILE_ORIGIN ? origin : false), credentials: true }));
  app.use(express.json({ limit: "32kb" }), cookieParser());
  app.use("/api", (req, res, next) => {
    res.set("Cache-Control", "no-store");
    // All browser mutations must originate at the configured dashboard. This
    // includes login, preventing login CSRF. Non-browser clients set Origin too.
    if (
      !["GET", "HEAD", "OPTIONS"].includes(req.method) &&
      !isMobileNotificationPath(req.path) &&
      !req.path.startsWith("/partners/urpharmacy/v1/") &&
      req.headers.origin !== config.ADMIN_ORIGIN
    )
      return next(new HttpError(403, "Untrusted request origin"));
    next();
  });
  const authLimit = rateLimit({
    windowMs: 15 * 60_000,
    limit: 30,
    standardHeaders: "draft-8",
    legacyHeaders: false,
  });
  const fallbackHash = bcrypt.hashSync(newToken(), 12);
  const tokens = (
    res: Response,
    adminId: string,
    sessionId: string,
    refresh: string,
  ) => {
    res.cookie(
      "pickus_access",
      issueAccess(adminId, sessionId, config.JWT_SECRET),
      { ...cookie, maxAge: 15 * 60_000 },
    );
    res.cookie("pickus_refresh", refresh, { ...cookie, maxAge: 7 * 86400_000 });
  };
  app.get("/health", async (_req, res) => {
    await db.$queryRaw`SELECT 1`;
    res.json({ status: "ok" });
  });
  app.post("/api/auth/login", authLimit, async (req, res) => {
    const body = z
      .object({
        email: z.email().transform((v) => v.toLowerCase()),
        password: z.string().min(1).max(200),
      })
      .strict()
      .parse(req.body);
    const admin = await db.admin.findUnique({
      where: { email: body.email },
      include: includeRoles,
    });
    const valid = await bcrypt.compare(
      body.password,
      admin?.passwordHash ?? fallbackHash,
    );
    if (
      !admin ||
      !valid ||
      !admin.active ||
      (admin.lockedUntil && admin.lockedUntil > new Date())
    ) {
      if (admin)
        await db.$transaction(async (tx) => {
          const updated = await tx.admin.update({
            where: { id: admin.id },
            data: { failedAttempts: { increment: 1 } },
          });
          if (updated.failedAttempts >= 5)
            await tx.admin.update({
              where: { id: admin.id },
              data: { lockedUntil: new Date(Date.now() + 15 * 60_000) },
            });
          await log(tx, admin.id, "auth.login_failed");
        });
      throw new HttpError(
        401,
        "Sign-in failed. Check your credentials or contact your administrator.",
      );
    }
    const refresh = newToken();
    const session = await db.$transaction(async (tx) => {
      await tx.admin.update({
        where: { id: admin.id },
        data: { failedAttempts: 0, lockedUntil: null },
      });
      const session = await tx.session.create({
        data: {
          adminId: admin.id,
          refreshHash: hashToken(refresh),
          expiresAt: new Date(Date.now() + 7 * 86400_000),
          userAgent: (req.headers["user-agent"] ?? "").slice(0, 300),
        },
      });
      await log(tx, admin.id, "auth.login", session.id);
      return session;
    });
    tokens(res, admin.id, session.id, refresh);
    res.json(safeAdmin(admin));
  });
  app.post("/api/auth/refresh", authLimit, async (req, res) => {
    const old = z
      .string()
      .min(32)
      .max(200)
      .safeParse(req.cookies.pickus_refresh);
    if (!old.success) throw new HttpError(401, "Session expired");
    const refresh = newToken();
    const session = await db.$transaction(async (tx) => {
      const previous = await tx.session.findUnique({
        where: { refreshHash: hashToken(old.data) },
        include: { admin: true },
      });
      if (
        !previous ||
        previous.revokedAt ||
        previous.expiresAt <= new Date() ||
        !previous.admin.active
      )
        throw new HttpError(401, "Session expired");
      // Compare-and-set prevents two refresh requests from rotating the same token.
      const consumed = await tx.session.updateMany({
        where: { id: previous.id, revokedAt: null },
        data: { revokedAt: new Date() },
      });
      if (consumed.count !== 1) throw new HttpError(401, "Session expired");
      return tx.session.create({
        data: {
          adminId: previous.adminId,
          refreshHash: hashToken(refresh),
          expiresAt: previous.expiresAt,
          userAgent: previous.userAgent,
        },
      });
    });
    tokens(res, session.adminId, session.id, refresh);
    res.json({ ok: true });
  });
  app.post("/api/auth/logout", async (req, res) => {
    if (typeof req.cookies.pickus_refresh === "string")
      await db.session.updateMany({
        where: {
          refreshHash: hashToken(req.cookies.pickus_refresh),
          revokedAt: null,
        },
        data: { revokedAt: new Date() },
      });
    res
      .clearCookie("pickus_access", cookie)
      .clearCookie("pickus_refresh", cookie)
      .json({ ok: true });
  });
  app.use("/api/partners/urpharmacy/v1", partnerRoutes(db));
  app.use("/api/delivery", deliveryPublicRoutes(db));
  app.use("/api/public", publicSplashRoutes(splash));
  app.use("/api/public", publicLegalRoutes(db));
  app.use("/api/public", publicMediaRoutes());
  app.use("/api", mobileNotifications(db));
  app.use("/api", async (req: AuthRequest, _res, next) => {
    let claims;
    try {
      claims = verifyAccess(req.cookies.pickus_access ?? "", config.JWT_SECRET);
    } catch {
      throw new HttpError(401, "Session expired");
    }
    const session = await db.session.findUnique({
      where: { id: claims.sessionId },
      include: { admin: { include: includeRoles } },
    });
    if (
      !session ||
      session.adminId !== claims.adminId ||
      session.revokedAt ||
      session.expiresAt <= new Date() ||
      !session.admin.active
    )
      throw new HttpError(401, "Session expired");
    req.identity = session.admin;
    req.sessionId = session.id;
    next();
  });
  const requirePermission =
    (permission: string, superOnly = false) =>
    (req: AuthRequest, _res: Response, next: NextFunction) => {
      if (
        !req.identity ||
        (superOnly
          ? !req.identity.superAdmin
          : !effectivePermissions(req.identity).includes(permission))
      )
        return next(new HttpError(403, "Access denied"));
      next();
    };
  app.use("/api/admin/delivery", deliveryAdminRoutes(db, requirePermission, config.CAPTAIN_DELIVERY_ENVIRONMENT ?? "live"));
  app.use("/api/admin", captainAdminRoutes(db, requirePermission));
  app.use("/api/admin/splash", splashRoutes(splash, requirePermission));
  app.use("/api/admin/legal", legalRoutes(db, requirePermission));
  app.use("/api/admin", mediaRoutes(db, requirePermission));
  app.use(
    "/api/demo",
    demoRoutes(db, config.DEMO_MODE === "true", requirePermission),
  );
  app.use(
    "/api/admin/notifications",
    notificationRoutes(db, requirePermission),
  );
  app.get("/api/auth/me", (req: AuthRequest, res) =>
    res.json(safeAdmin(req.identity!)),
  );
  app.get("/api/auth/sessions", async (req: AuthRequest, res) =>
    res.json(
      await db.session.findMany({
        where: {
          adminId: req.identity!.id,
          revokedAt: null,
          expiresAt: { gt: new Date() },
        },
        select: { id: true, userAgent: true, createdAt: true, expiresAt: true },
        orderBy: { createdAt: "desc" },
      }),
    ),
  );
  app.post("/api/auth/logout-all", async (req: AuthRequest, res) => {
    await db.$transaction(async (tx) => {
      await tx.session.updateMany({
        where: { adminId: req.identity!.id, revokedAt: null },
        data: { revokedAt: new Date() },
      });
      await log(tx, req.identity!.id, "auth.logout_all");
    });
    res
      .clearCookie("pickus_access", cookie)
      .clearCookie("pickus_refresh", cookie)
      .json({ ok: true });
  });
  app.post("/api/auth/change-password", async (req: AuthRequest, res) => {
    const body = z
      .object({
        currentPassword: z.string().max(200),
        password: adminInput.shape.password,
      })
      .strict()
      .parse(req.body);
    if (
      !(await bcrypt.compare(body.currentPassword, req.identity!.passwordHash))
    )
      throw new HttpError(403, "Current password is incorrect");
    const passwordHash = await bcrypt.hash(body.password, 12);
    await db.$transaction(async (tx) => {
      await tx.admin.update({
        where: { id: req.identity!.id },
        data: { passwordHash },
      });
      await tx.session.updateMany({
        where: { adminId: req.identity!.id },
        data: { revokedAt: new Date() },
      });
      await log(tx, req.identity!.id, "auth.password_changed");
    });
    res
      .clearCookie("pickus_access", cookie)
      .clearCookie("pickus_refresh", cookie)
      .json({ ok: true });
  });
  app.get(
    "/api/dashboard",
    requirePermission("dashboard.view"),
    async (_req, res) => {
      // This phase exposes administration statistics only; no invented operational totals.
      const [activeAdmins, roles, sessions] = await Promise.all([
        db.admin.count({ where: { active: true } }),
        db.role.count(),
        db.session.count({
          where: { revokedAt: null, expiresAt: { gt: new Date() } },
        }),
      ]);
      res.json({
        activeAdmins,
        roles,
        sessions,
        integrations: [
          { name: "Firebase Cloud Messaging", status: "pending" },
          { name: "Google Maps", status: "pending" },
          { name: "External orders", status: "pending" },
        ],
        phase: "Administration foundation",
      });
    },
  );
  app.get("/api/permissions", requirePermission("roles.view"), (_req, res) =>
    res.json(permissions),
  );
  app.get("/api/roles", requirePermission("roles.view"), async (_req, res) =>
    res.json(await db.role.findMany({ orderBy: { name: "asc" } })),
  );
  app.post(
    "/api/roles",
    requirePermission("roles.manage", true),
    async (req: AuthRequest, res) => {
      const body = roleInput.parse(req.body);
      const role = await db.$transaction(async (tx) => {
        const role = await tx.role.create({ data: body });
        await log(tx, req.identity!.id, "role.created", role.id, body);
        return role;
      });
      res.status(201).json(role);
    },
  );
  app.patch(
    "/api/roles/:id",
    requirePermission("roles.manage", true),
    async (req: AuthRequest, res) => {
      const id = z.uuid().parse(req.params.id),
        body = roleInput.parse(req.body);
      const role = await db.$transaction(async (tx) => {
        const role = await tx.role.update({ where: { id }, data: body });
        await log(tx, req.identity!.id, "role.updated", id, body);
        return role;
      });
      res.json(role);
    },
  );
  app.get("/api/admins", requirePermission("admins.view"), async (req, res) => {
    const query = z
      .object({
        search: z.string().max(100).default(""),
        page: z.coerce.number().int().min(1).max(100000).default(1),
      })
      .parse(req.query);
    const where = {
      OR: [
        { name: { contains: query.search, mode: "insensitive" as const } },
        { email: { contains: query.search, mode: "insensitive" as const } },
      ],
    };
    const [rows, total] = await db.$transaction([
      db.admin.findMany({
        where,
        include: includeRoles,
        orderBy: { createdAt: "desc" },
        take: 20,
        skip: (query.page - 1) * 20,
      }),
      db.admin.count({ where }),
    ]);
    res.json({ rows: rows.map(safeAdmin), total, page: query.page });
  });
  app.post(
    "/api/admins",
    requirePermission("admins.create", true),
    async (req: AuthRequest, res) => {
      const { password, roleIds, ...body } = adminInput.parse(req.body);
      const passwordHash = await bcrypt.hash(password, 12);
      const admin = await db.$transaction(async (tx) => {
        const admin = await tx.admin.create({
          data: {
            ...body,
            passwordHash,
            roles: {
              create: [...new Set(roleIds)].map((roleId) => ({ roleId })),
            },
          },
          include: includeRoles,
        });
        await log(tx, req.identity!.id, "admin.created", admin.id, {
          email: body.email,
          roleIds,
        });
        return admin;
      });
      res.status(201).json(safeAdmin(admin));
    },
  );
  app.patch(
    "/api/admins/:id",
    requirePermission("admins.edit", true),
    async (req: AuthRequest, res) => {
      const id = z.uuid().parse(req.params.id);
      const body = z
        .object({
          active: z.boolean(),
          roleIds: z.array(z.uuid()).max(20),
          currentPassword: z.string().max(200),
        })
        .strict()
        .parse(req.body);
      if (
        !(await bcrypt.compare(
          body.currentPassword,
          req.identity!.passwordHash,
        ))
      )
        throw new HttpError(403, "Reauthentication failed");
      const result = await db.$transaction(async (tx) => {
        // Lock the active super-admin set to preserve the invariant under concurrency.
        await tx.$queryRaw`SELECT id FROM "Admin" WHERE "superAdmin" = true ORDER BY id FOR UPDATE`;
        const target = await tx.admin.findUniqueOrThrow({ where: { id } });
        if (
          !body.active &&
          !canDeactivateSuperAdmin(
            target.superAdmin,
            await tx.admin.count({ where: { superAdmin: true, active: true } }),
          )
        )
          throw new HttpError(
            409,
            "Cannot deactivate the last active Super Admin",
          );
        await tx.adminRole.deleteMany({ where: { adminId: id } });
        const updated = await tx.admin.update({
          where: { id },
          data: {
            active: body.active,
            roles: {
              create: [...new Set(body.roleIds)].map((roleId) => ({ roleId })),
            },
          },
          include: includeRoles,
        });
        await tx.session.updateMany({
          where: { adminId: id, revokedAt: null },
          data: { revokedAt: new Date() },
        });
        await log(tx, req.identity!.id, "admin.updated", id, {
          active: body.active,
          roleIds: body.roleIds,
        });
        return updated;
      });
      res.json(safeAdmin(result));
    },
  );
  app.get("/api/audit", requirePermission("audit.view"), async (req, res) => {
    const page = z.coerce
      .number()
      .int()
      .min(1)
      .max(100000)
      .default(1)
      .parse(req.query.page);
    const [rows, total] = await db.$transaction([
      db.auditLog.findMany({
        orderBy: [{ createdAt: "desc" }, { id: "desc" }],
        take: 30,
        skip: (page - 1) * 30,
      }),
      db.auditLog.count(),
    ]);
    res.json({ rows, total, page });
  });
  app.use((_req, _res, next) => next(new HttpError(404, "Route not found")));
  app.use(
    (error: unknown, _req: Request, res: Response, _next: NextFunction) => {
      logEvent("warn", "http.request_error", { requestId: res.locals.requestId, code: errorCode(error) });
      if (error instanceof z.ZodError) {
        res.status(400).json({
          error: "Validation failed",
          issues: error.issues.map((i) => ({
            path: i.path.join("."),
            message: i.message,
          })),
        });
        return;
      }
      if (error instanceof HttpError) {
        res.status(error.status).json({ error: error.message });
        return;
      }
      if (error instanceof Prisma.PrismaClientKnownRequestError) {
        const status =
          error.code === "P2002"
            ? 409
            : error.code === "P2025"
              ? 404
              : error.code === "P2003"
                ? 400
                : 500;
        res.status(status).json({
          error:
            status === 409
              ? "Record already exists"
              : status === 404
                ? "Record not found"
                : status === 400
                  ? "Invalid linked record"
                  : "Request could not be completed",
        });
        return;
      }
      if (error instanceof SyntaxError) {
        res.status(400).json({ error: "Invalid request body" });
        return;
      }
      if (typeof error === 'object' && error && 'type' in error && error.type === 'entity.too.large') {
        res.status(413).json({ error: 'Request body is too large' });
        return;
      }
      if (error instanceof Error && error.name === "MulterError") {
        res.status(400).json({ error: "Upload one image under 5 MB" });
        return;
      }
      console.error(
        "Unhandled request error",
        error instanceof Error ? error.name : "Unknown",
      );
      res.status(500).json({ error: "Request could not be completed" });
    },
  );
  return app;
}
