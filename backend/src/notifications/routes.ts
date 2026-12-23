import { Router, type Request, type RequestHandler } from "express";
import { type PrismaClient, type Prisma } from "@prisma/client";
import { z } from "zod";
import { HttpError } from "../errors.js";
import {
  audienceInput,
  audienceWhere,
  campaignInput,
  editable,
  approvedUrl,
} from "./validation.js";
import { firebaseReady, messaging } from "./firebase.js";
import { imageStorageReady } from "./image-storage.js";
import { rateLimit } from "express-rate-limit";
import { logEvent, errorCode } from "../logger.js";
type Actor = Request & { identity?: { id: string } };
const actor = (req: Request) => (req as Actor).identity!.id;
const idFor = (req: Request) => z.uuid().parse(req.params.id);
const audit = (
  tx: Prisma.TransactionClient,
  req: Request,
  action: string,
  id: string,
  details: Prisma.InputJsonValue = {},
) =>
  tx.auditLog.create({
    data: { actorId: actor(req), action, resourceId: id, details },
  });
export function notificationRoutes(
  db: PrismaClient,
  permission: (value: string) => RequestHandler,
) {
  const r = Router();
  r.post("/test-device", permission("notifications.send"),
    rateLimit({ windowMs: 60000, limit: 5, standardHeaders: "draft-8", legacyHeaders: false }),
    async (req, res) => {
      const identity = (req as Request & { identity?: { superAdmin: boolean } }).identity;
      if (!identity?.superAdmin) throw new HttpError(403, "Super Admin access required");
      if (!firebaseReady()) throw new HttpError(503, "Configure Firebase before sending");
      const body = z.object({
        token: z.string().trim().min(20).max(4096),
        title: z.string().trim().min(1).max(100),
        description: z.string().trim().min(1).max(500),
      }).strict().parse(req.body);
      // Persist intent before contacting FCM. Never retain the device token in logs.
      const intent = await db.auditLog.create({ data: {
        actorId: actor(req), action: "notification.test_requested", details: { recipientCount: 1 },
      } });
      let providerId: string;
      try {
        providerId = await messaging().send({ token: body.token,
          notification: { title: body.title, body: body.description },
          data: { type: "ADMIN_TEST" },
        });
      } catch (error) {
        logEvent("warn", "notification.test_failed", { requestId: intent.id, code: errorCode(error) });
        throw new HttpError(502, "Firebase could not accept the test notification. Check the device token and Firebase setup before trying again.");
      }
      logEvent("info", "notification.test_accepted", { requestId: intent.id });
      // A logging failure after provider acceptance must not prompt a duplicate send.
      try {
        await db.auditLog.create({ data: { actorId: actor(req), action: "notification.test_accepted", resourceId: intent.id, details: { providerId } } });
      } catch (error) {
        logEvent("error", "notification.test_audit_failed", { requestId: intent.id, code: errorCode(error) });
      }
      res.json({ accepted: true, providerId });
    });
  const validate = (body: unknown) => {
    const value = campaignInput.parse(body);
    if (
      new Date(value.expiresAt) <= new Date() ||
      new Date(value.expiresAt).getTime() > Date.now() + 30 * 86400_000
    )
      throw new HttpError(400, "Expiry must be in the next 30 days");
    if (
      value.destination === "EXTERNAL" &&
      (!value.externalUrl ||
        !approvedUrl(
          value.externalUrl,
          (process.env.NOTIFICATION_ALLOWED_HOSTS ?? "")
            .split(",")
            .filter(Boolean),
        ))
    )
      throw new HttpError(
        400,
        "External destination must use an approved HTTPS host",
      );
    if (value.destination !== "EXTERNAL" && value.externalUrl)
      throw new HttpError(
        400,
        "External URL requires the EXTERNAL destination",
      );
    return { ...value, expiresAt: new Date(value.expiresAt) };
  };
  r.get("/", permission("notifications.view"), async (req, res) => {
    const q = z
      .object({
        page: z.coerce.number().int().min(1).max(100000).default(1),
        search: z.string().max(100).default(""),
      })
      .parse(req.query);
    const where = {
      name: { contains: q.search, mode: "insensitive" as const },
    };
    const [rows, total] = await db.$transaction([
      db.notificationCampaign.findMany({
        where,
        include: {
          media: true,
          _count: { select: { notifications: true, submissions: true } },
        },
        orderBy: { createdAt: "desc" },
        take: 20,
        skip: (q.page - 1) * 20,
      }),
      db.notificationCampaign.count({ where }),
    ]);
    res.json({ rows, total });
  });
  r.get(
    "/summary",
    permission("notifications.analytics"),
    async (_req, res) => {
      const byStatus = await db.notificationCampaign.groupBy({
        by: ["status"],
        _count: true,
      });
      const [accepted, failed, opened, clicked, unknown, inbox] =
        await Promise.all([
          db.notificationSubmission.count({ where: { status: "ACCEPTED" } }),
          db.notificationSubmission.count({ where: { status: "FAILED" } }),
          db.inAppNotification.count({ where: { openedAt: { not: null } } }),
          db.inAppNotification.count({ where: { clickedAt: { not: null } } }),
          db.notificationSubmission.count({ where: { status: "UNKNOWN" } }),
          db.inAppNotification.count(),
        ]);
      res.json({
        byStatus,
        accepted,
        failed,
        opened,
        clicked,
        unknown,
        inbox,
        confirmedDeliveries: null,
        firebaseConfigured: firebaseReady(),
        storageConfigured: imageStorageReady(),
      });
    },
  );
  r.post(
    "/preview-audience",
    permission("notifications.view"),
    async (req, res) => {
      const v = z
        .object({
          application: z.enum(["CAPTAIN", "MEDICAL"]),
          audience: audienceInput,
        })
        .strict()
        .parse(req.body);
      const where = audienceWhere(v.application, v.audience);
      const [recipients, devices] = await Promise.all([
        db.mobileAccount.count({ where }),
        db.deviceToken.count({ where: { active: true, account: where } }),
      ]);
      res.json({ recipients, devices });
    },
  );
  r.post("/", permission("notifications.create"), async (req, res) => {
    const data = validate(req.body);
    const result = await db.$transaction(async (tx) => {
      const c = await tx.notificationCampaign.create({
        data: { ...data, createdBy: actor(req) },
      });
      await audit(tx, req, "notification.created", c.id);
      return c;
    });
    res.status(201).json(result);
  });
  for (const mode of ["send-now", "schedule-new"] as const)
    r.post(
      `/${mode}`,
      permission("notifications.create"),
      permission(mode === "send-now" ? "notifications.send" : "notifications.schedule"),
      permission("notifications.bulk"),
      async (req, res) => {
        if (!firebaseReady())
          throw new HttpError(503, "Configure Firebase before sending or scheduling");
        const input = z.object({
          notification: campaignInput,
          scheduledAt: mode === "schedule-new" ? z.iso.datetime({ offset: true }) : z.undefined().optional(),
          repeatDaily: z.boolean().optional(),
        }).strict().parse(req.body);
        const data = validate(input.notification);
        const when = input.scheduledAt ? new Date(input.scheduledAt) : new Date();
        if (mode === "schedule-new" && when <= new Date())
          throw new HttpError(400, "Choose a future schedule time");
        if (data.expiresAt <= when)
          throw new HttpError(400, "Notification expires before the scheduled time");
        const result = await db.$transaction(async (tx) => {
          const where = audienceWhere(data.application, data.audience);
          const [recipients, devices] = await Promise.all([
            tx.mobileAccount.count({ where }),
            tx.deviceToken.count({ where: { active: true, account: where } }),
          ]);
          if (!recipients)
            throw new HttpError(409, "No eligible recipients match this notification");
          if (!devices)
            throw new HttpError(409, "No active devices can receive a push notification. Open the Rider app and register a device first.");
          const notification = await tx.notificationCampaign.create({
            data: {
              ...data, createdBy: actor(req), status: "SCHEDULED", scheduledAt: when,
              repeatDaily: input.repeatDaily === true,
              nextRepeatAt: input.repeatDaily === true ? new Date(when.getTime() + 86400000) : null,
            },
          });
          await audit(tx, req, `notification.${mode}`, notification.id, {
            scheduledAt: when.toISOString(), recipients, devices, repeatDaily: input.repeatDaily === true,
          });
          return notification;
        });
        res.status(201).json(result);
      },
    );
  r.get("/:id", permission("notifications.view"), async (req, res) =>
    res.json(
      await db.notificationCampaign.findUniqueOrThrow({
        where: { id: idFor(req) },
        include: { media: true },
      }),
    ),
  );
  r.patch("/:id", permission("notifications.edit"), async (req, res) => {
    const id = idFor(req),
      data = validate(req.body);
    await db.$transaction(async (tx) => {
      const changed = await tx.notificationCampaign.updateMany({
        where: { id, status: "DRAFT" },
        data,
      });
      if (changed.count !== 1)
        throw new HttpError(409, "Only draft campaigns can be edited");
      await audit(tx, req, "notification.updated", id);
    });
    res.json({ ok: true });
  });
  r.post("/:id/submit", permission("notifications.send"), async (req, res) => {
    const id = idFor(req);
    await db.$transaction(async (tx) => {
      const changed = await tx.notificationCampaign.updateMany({
        where: { id, status: "DRAFT", expiresAt: { gt: new Date() } },
        data: { status: "PENDING_APPROVAL" },
      });
      if (changed.count !== 1)
        throw new HttpError(409, "An unexpired draft is required");
      await audit(tx, req, "notification.submitted", id);
    });
    res.json({ ok: true });
  });
  r.post(
    "/:id/approve",
    permission("notifications.approve"),
    async (req, res) => {
      const id = idFor(req);
      await db.$transaction(async (tx) => {
        const changed = await tx.notificationCampaign.updateMany({
          where: {
            id,
            status: "PENDING_APPROVAL",
            createdBy: { not: actor(req) },
            expiresAt: { gt: new Date() },
          },
          data: { approvedBy: actor(req) },
        });
        if (changed.count !== 1)
          throw new HttpError(
            409,
            "A different administrator must approve an unexpired submitted campaign",
          );
        await audit(tx, req, "notification.approved", id);
      });
      res.json({ ok: true });
    },
  );
  for (const action of ["send", "schedule"] as const)
    r.post(
      `/:id/${action}`,
      permission(
        action === "send" ? "notifications.send" : "notifications.schedule",
      ),
      permission("notifications.bulk"),
      async (req, res) => {
        if (!firebaseReady())
          throw new HttpError(
            503,
            "Configure Firebase before sending or scheduling",
          );
        const id = idFor(req);
        const repeatDaily = action === "schedule" && req.body?.repeatDaily === true;
        const when =
          action === "send"
            ? new Date()
            : new Date(
                z
                  .object({ scheduledAt: z.iso.datetime({ offset: true }), repeatDaily: z.boolean().optional() })
                  .strict()
                  .parse(req.body).scheduledAt,
              );
        if (action === "schedule" && when <= new Date())
          throw new HttpError(400, "Choose a future schedule time");
        await db.$transaction(async (tx) => {
          const campaign = await tx.notificationCampaign.findUniqueOrThrow({
            where: { id },
          });
          if (campaign.expiresAt <= when)
            throw new HttpError(
              400,
              "Campaign expires before the scheduled time",
            );
          if (
            (await tx.mobileAccount.count({
              where: audienceWhere(
                campaign.application,
                audienceInput.parse(campaign.audience),
              ),
            })) === 0
          )
            throw new HttpError(
              409,
              "No eligible recipients match this audience",
            );
          const changed = await tx.notificationCampaign.updateMany({
            where: {
              id,
              status: { in: ["DRAFT", "PENDING_APPROVAL"] },
            },
            data: { status: "SCHEDULED", scheduledAt: when, repeatDaily,
              nextRepeatAt: repeatDaily ? new Date(when.getTime() + 86400000) : null },
          });
          if (changed.count !== 1)
            throw new HttpError(
              409,
              "Notification has already been sent or scheduled",
            );
          await audit(tx, req, `notification.${action}`, id, {
            scheduledAt: when.toISOString(),
            repeatDaily,
          });
        });
        res.json({ ok: true });
      },
    );
  r.post("/:id/stop-repeat", permission("notifications.cancel"), async (req, res) => {
    const id = idFor(req);
    await db.$transaction(async tx => {
      await tx.notificationCampaign.update({ where: { id }, data: { repeatDaily: false, nextRepeatAt: null } });
      await audit(tx, req, "notification.daily_stopped", id);
    });
    res.json({ ok: true });
  });
  r.post(
    "/:id/cancel",
    permission("notifications.cancel"),
    async (req, res) => {
      const id = idFor(req);
      await db.$transaction(async (tx) => {
        const changed = await tx.notificationCampaign.updateMany({
          where: {
            id,
            status: { in: ["DRAFT", "PENDING_APPROVAL", "SCHEDULED"] },
          },
          data: { status: "CANCELLED", repeatDaily: false, nextRepeatAt: null },
        });
        if (changed.count !== 1)
          throw new HttpError(
            409,
            "Campaign cannot be cancelled after processing starts",
          );
        await audit(tx, req, "notification.cancelled", id);
      });
      res.json({ ok: true });
    },
  );
  r.post(
    "/:id/retry",
    permission("notifications.send"),
    permission("notifications.bulk"),
    async (req, res) => {
      if (!firebaseReady())
        throw new HttpError(
          503,
          "Configure Firebase before retrying",
        );
      const id = idFor(req);
      await db.$transaction(async (tx) => {
        const c = await tx.notificationCampaign.findUniqueOrThrow({
          where: { id },
        });
        if (
          !["FAILED", "PARTIALLY_FAILED"].includes(c.status) ||
          c.expiresAt <= new Date()
        )
          throw new HttpError(
            409,
            "Only unexpired failed campaigns can be retried",
          );
        const changed = await tx.notificationSubmission.updateMany({
          where: {
            campaignId: id,
            status: "FAILED",
            errorCode: {
              in: [
                "messaging/server-unavailable",
                "messaging/internal-error",
                "messaging/quota-exceeded",
              ],
            },
          },
          data: { status: "PENDING", errorCode: null },
        });
        if (!changed.count)
          throw new HttpError(
            409,
            "No retryable provider rejections. Ambiguous submissions are never automatically retried",
          );
        const claimed = await tx.notificationCampaign.updateMany({
          where: { id, status: { in: ["FAILED", "PARTIALLY_FAILED"] } },
          data: { status: "PROCESSING", scheduledAt: new Date() },
        });
        if (!claimed.count)
          throw new HttpError(409, "Campaign has already been retried");
        await audit(tx, req, "notification.retry_requested", id, {
          submissions: changed.count,
        });
      });
      res.json({ ok: true });
    },
  );
  r.get(
    "/:id/analytics",
    permission("notifications.analytics"),
    async (req, res) => {
      const id = idFor(req);
      await db.notificationCampaign.findUniqueOrThrow({ where: { id } });
      const [submissions, recipients, opens, clicks] = await Promise.all([
        db.notificationSubmission.groupBy({
          by: ["status"],
          where: { campaignId: id },
          _count: true,
        }),
        db.inAppNotification.count({ where: { campaignId: id } }),
        db.inAppNotification.count({
          where: { campaignId: id, openedAt: { not: null } },
        }),
        db.inAppNotification.count({
          where: { campaignId: id, clickedAt: { not: null } },
        }),
      ]);
      res.json({
        submissions,
        recipients,
        opens,
        clicks,
        confirmedDeliveries: null,
      });
    },
  );
  return r;
}
