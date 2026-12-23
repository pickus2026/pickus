import { Router, type Request, type RequestHandler } from "express";
import { Prisma, type CaptainAccount, type PrismaClient } from "@prisma/client";
import { z } from "zod";
import sharp from "sharp";
import multer from "multer";
import { sendReviewEmail } from "./review-email.js";
import {
  authenticateCaptain,
  publicCaptainProfile,
} from "./captain-identity.js";
import { HttpError } from "./errors.js";
import { rateLimit } from "express-rate-limit";
import { reverseGeocode } from "./captain-location.js";
import { captainLocationInput, dispatchSettings, maxLocationAgeMs } from "./delivery/dispatch.js";
import {
  captainOrder,
  getOrder,
  listForCaptain,
  move,
} from "./delivery/service.js";
import type { Environment } from "./delivery/config.js";
import { drivingRoute } from "./delivery/navigation-route.js";
import { publishRiderLocation } from './delivery/rider-location.js';

const object = (value: Prisma.JsonValue) =>
  value && typeof value === "object" && !Array.isArray(value)
    ? (value as Record<string, Prisma.JsonValue>)
    : {};
const context = (c: CaptainAccount) => ({
  id: c.id,
  name: c.name,
  phone: c.phone,
  online: c.online,
  vehicleNumber: String(object(c.vehicle).plate ?? ""),
  kycApproved: object(c.kyc).status === "approved",
});
type CaptainRequest = Request & { captain: CaptainAccount };
const owner = (req: Request) => (req as CaptainRequest).captain;
const activeStates = [
  "accepted",
  "at_pickup",
  "picked_up",
  "at_delivery",
  "return_requested",
];
const ticketView = ({
  requestId,
  ...value
}: {
  requestId: string | null;
  [key: string]: unknown;
}) => value;

export async function prepareCaptainPhoto(value: unknown) {
  if (value === null) return null;
  const input = z
    .string()
    .max(350000)
    .regex(/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/]+={0,2}$/)
    .parse(value);
  try {
    const photo = await sharp(Buffer.from(input.split(",")[1], "base64"), {
      limitInputPixels: 12000000,
      failOn: "error",
    })
      .rotate()
      .resize(512, 512, { fit: "inside", withoutEnlargement: true })
      .jpeg({ quality: 75 })
      .toBuffer();
    if (photo.length > 256000) throw new Error();
    return `data:image/jpeg;base64,${photo.toString("base64")}`;
  } catch {
    throw new HttpError(
      400,
      "Invalid profile photo. Use an image under 256 KB.",
    );
  }
}

export function captainRoutes(
  db: PrismaClient,
  secret: string,
  environment: Environment = "live",
) {
  const r = Router();
  r.use(async (req, res, next) => {
    res.set("Cache-Control", "no-store");
    (req as CaptainRequest).captain = await authenticateCaptain(
      db,
      secret,
      req,
    );
    if (object(owner(req).settings).testOnly === true && environment !== 'test') {
      throw new HttpError(403, 'This account is for the test environment only.');
    }
    next();
  });
  r.use((req, _res, next) => {
    if (environment === 'test' && object(owner(req).settings).testOnly === true) return next();
    if (object(owner(req).kyc).status === "approved") return next();
    if (/^\/(?:captain\/(?:me|kyc|documents|vehicle|settings|devices)(?:\/|$)|auth\/logout$|support(?:\/|$)|notifications(?:\/|$))/.test(req.path)) return next();
    next(new HttpError(403, "Your rider application is awaiting admin approval"));
  });
  r.post("/captain/location/address", rateLimit({
    windowMs: 60_000, limit: 10,
    keyGenerator: (req) => owner(req).id,
    standardHeaders: "draft-8", legacyHeaders: false,
    message: { error: "Please wait before refreshing your location again." },
  }), async (req, res) => res.json(await reverseGeocode(req.body)));
  r.get("/captain/dispatch", async (req, res) => res.json({
    ...await dispatchSettings(db, environment), online: owner(req).online,
  }));
  r.put("/captain/location", async (req, res) => {
    const body = captainLocationInput.parse(req.body);
    const capturedAt = new Date(body.capturedAt);
    if (Date.now() - capturedAt.getTime() > maxLocationAgeMs || capturedAt.getTime() > Date.now() + 10000)
      throw new HttpError(400, "Location is stale. Get a fresh GPS position.");
    const saved = await db.captainAccount.updateMany({
      where: { id: owner(req).id, OR: [{ locationUpdatedAt: null }, { locationUpdatedAt: { lt: capturedAt } }] },
      data: { latitude: body.latitude, longitude: body.longitude,
        locationAccuracy: body.accuracy, locationUpdatedAt: capturedAt },
    });
    if (saved.count > 0) await publishRiderLocation(db, owner(req).id, environment);
    res.json({ ok: true });
  });
  r.delete("/captain/location", async (req, res) => {
    await db.captainAccount.update({ where: { id: owner(req).id }, data: {
      latitude: null, longitude: null, locationAccuracy: null, locationUpdatedAt: null,
    } });
    res.json({ ok: true });
  });
  const ownOrders = (req: Request) =>
    db.deliveryOrder.findMany({
      where: { environment, captainId: owner(req).id, status: "delivered" },
      include: { quote: true },
      orderBy: [{ deliveredAt: "desc" }, { id: "desc" }],
    });
  const feed = async (req: Request) => {
    const c = owner(req);
    const identity = await db.mobileAccount.findUnique({
      where: { firebaseUid: c.firebaseUid },
    });
    if (!identity || !identity.active || identity.application !== "CAPTAIN")
      return [];
    const rows = await db.inAppNotification.findMany({
      where: { accountId: identity.id },
      include: { campaign: true },
      orderBy: { createdAt: "desc" },
    });
    return rows.map((n) => ({
      id: n.id,
      title: n.campaign.title,
      body: n.campaign.description,
      category: n.campaign.category.toLowerCase(),
      destination: n.campaign.destination.toLowerCase(),
      readAt: n.readAt,
      createdAt: n.createdAt,
    }));
  };
  r.get("/captain/me", (req, res) =>
    res.json(publicCaptainProfile(owner(req))),
  );
  const deviceInput = z.object({
    token: z.string().trim().min(20).max(4096),
    platform: z.enum(["ANDROID", "IOS"]),
  }).strict();
  r.post("/captain/devices/register-token", async (req, res) => {
    const body = deviceInput.parse(req.body);
    const notificationsEnabled = await db.$transaction(async (tx) => {
      const rider = owner(req);
      let account = await tx.mobileAccount.findUnique({ where: { firebaseUid: rider.firebaseUid } });
      if (!account) account = await tx.mobileAccount.create({ data: {
        id: rider.id, firebaseUid: rider.firebaseUid, application: "CAPTAIN",
        externalId: rider.id, city: rider.city,
      } });
      if (!account.active || account.application !== "CAPTAIN" ||
          (account.externalId && account.externalId !== rider.id))
        throw new HttpError(403, "Rider notification identity is unavailable");
      // Reconcile the rider's saved preference with the notification audience.
      // Explicit opt-outs remain off, even when Android notification access is on.
      const preference = object(rider.settings).notifications;
      if (typeof preference === "boolean" && account.promotionalOptIn !== preference) {
        account = await tx.mobileAccount.update({
          where: { id: account.id }, data: { promotionalOptIn: preference },
        });
      }
      await tx.deviceToken.upsert({
        where: { token: body.token },
        create: { ...body, accountId: account.id, active: true },
        update: { platform: body.platform, accountId: account.id, active: true },
      });
      return account.promotionalOptIn === true;
    });
    res.json({ ok: true, notificationsEnabled });
  });
  r.delete("/captain/devices/register-token", async (req, res) => {
    const body = z.object({ token: z.string().trim().min(20).max(4096) }).strict().parse(req.body);
    const account = await db.mobileAccount.findUnique({ where: { firebaseUid: owner(req).firebaseUid } });
    if (account?.application === "CAPTAIN") {
      await db.deviceToken.updateMany({ where: { token: body.token, accountId: account.id }, data: { active: false } });
    }
    res.json({ ok: true });
  });
  r.patch("/captain/me", async (req, res) => {
    const data = z
      .object({
        name: z.string().trim().min(2).max(120).optional(),
        email: z.union([z.email().max(254), z.literal("")]).optional(),
        city: z.string().trim().min(1).max(120).optional(),
        photoData: z.unknown().optional(),
      })
      .strict()
      .parse(req.body);
    const photoData =
      data.photoData === undefined
        ? undefined
        : await prepareCaptainPhoto(data.photoData);
    const updated = await db.$transaction(async (tx) => {
      const c = await tx.captainAccount.update({
        where: { id: owner(req).id },
        data: { ...data, photoData },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: c.firebaseUid, application: "CAPTAIN" },
        data: { city: c.city },
      });
      return c;
    });
    res.json(publicCaptainProfile(updated));
  });
  r.post("/auth/logout", async (req, res) => {
    await db.$transaction(async (tx) => {
      const account = await tx.mobileAccount.findUnique({ where: { firebaseUid: owner(req).firebaseUid } });
      if (account?.application === "CAPTAIN") {
        await tx.deviceToken.updateMany({ where: { accountId: account.id }, data: { active: false } });
      }
      await tx.captainAccount.update({
        where: { id: owner(req).id },
        data: { sessionVersion: { increment: 1 }, online: false },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: owner(req).firebaseUid, application: "CAPTAIN" },
        data: { availability: "OFFLINE" },
      });
    });
    res.json({ ok: true });
  });
  r.delete("/captain/me", async (req, res) => {
    const c = owner(req);
    await db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${c.id} FOR UPDATE`;
      const active = await tx.deliveryOrder.findFirst({
        where: {
          captainId: c.id,
          OR: [
            { status: { in: activeStates } },
            { status: "failed", pickupAt: { not: null } },
          ],
        },
      });
      if (active)
        throw new HttpError(
          409,
          "Finish or resolve your active delivery before deleting your account",
        );
      await tx.captainAccount.update({
        where: { id: c.id },
        data: {
          active: false,
          online: false,
          sessionVersion: { increment: 1 },
          name: "Deleted account",
          email: "",
          city: "",
          phone: `deleted:${c.id}`,
          username: null,
          passwordHash: null,
          photoData: null,
          kyc: {},
          vehicle: {},
        },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: c.firebaseUid, application: "CAPTAIN" },
        data: { active: false, availability: "OFFLINE" },
      });
      await tx.captainDocument.deleteMany({ where: { captainId: c.id } });
      await tx.captainSupportTicket.deleteMany({ where: { captainId: c.id } });
      await tx.captainIncident.deleteMany({ where: { captainId: c.id } });
    });
    res.json({ deleted: true });
  });
  r.patch("/captain/availability", async (req, res) => {
    const data = z.object({ online: z.boolean() }).strict().parse(req.body);
    await db.$transaction(async (tx) => {
      // Use the same lock as order acceptance to prevent an offline/claim race.
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${owner(req).id} FOR UPDATE`;
      if (!data.online) {
        const active = await tx.deliveryOrder.findFirst({
          where: { captainId: owner(req).id, activeCaptainKey: { not: null } },
          select: { id: true },
        });
        if (active) throw new HttpError(409, "Complete or resolve your active delivery before going offline.");
      }
      await tx.captainAccount.update({ where: { id: owner(req).id }, data });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: owner(req).firebaseUid, application: "CAPTAIN" },
        data: { availability: data.online ? "ONLINE" : "OFFLINE" },
      });
    });
    res.json(data);
  });
  r.put("/captain/vehicle", async (req, res) => {
    const vehicle = z
      .object({
        plate: z.string().trim().min(1).max(30),
        model: z.string().trim().min(1).max(120),
        type: z.string().trim().min(1).max(40),
      })
      .strict()
      .parse(req.body);
    await db.$transaction(async (tx) => {
      await tx.captainAccount.update({
        where: { id: owner(req).id },
        data: {
          vehicle,
          kyc: { ...object(owner(req).kyc), status: "submitted" },
        },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: owner(req).firebaseUid, application: "CAPTAIN" },
        data: { vehicle: vehicle.type, kycStatus: "SUBMITTED" },
      });
    });
    res.json(vehicle);
  });
  const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024, files: 1, fields: 1 },
  });
  r.post("/captain/documents", upload.single("file"), async (req, res) => {
    const kind = z
      .enum(["identity", "identity_back", "licence", "licence_back", "vehicle_rc", "vehicle_rc_back", "selfie"])
      .parse(req.body.kind);
    if (!req.file?.buffer.length)
      throw new HttpError(400, "Choose a document under 5 MB");
    let content = req.file.buffer,
      mimeType = "application/pdf";
    if (content.subarray(0, 5).toString() !== "%PDF-" || kind === "selfie") {
      try {
        content = await sharp(content, {
          limitInputPixels: 16000000,
          failOn: "error",
        })
          .rotate()
          .resize(1800, 1800, { fit: "inside", withoutEnlargement: true })
          .jpeg({ quality: 80 })
          .toBuffer();
        mimeType = "image/jpeg";
      } catch {
        throw new HttpError(
          400,
          "Use a valid JPEG, PNG or PDF document; selfies must be images",
        );
      }
    }
    const document = await db.captainDocument.create({
      data: {
        captainId: owner(req).id,
        kind,
        mimeType,
        content: Uint8Array.from(content),
      },
      select: { id: true, kind: true },
    });
    res.status(201).json(document);
  });
  r.put("/captain/kyc", async (req, res) => {
    if (req.body && ["identityBackId", "licenceBackId", "vehicleRcBackId"].some(field => !req.body[field])) {
      throw new HttpError(400, "Front and back images are required for Identity Proof, Driving Licence and Vehicle RC. Update the Rider app and select both sides before continuing.");
    }
    const body = z
      .object({
        identityId: z.uuid(),
        identityBackId: z.uuid(),
        licenceId: z.uuid(),
        licenceBackId: z.uuid(),
        vehicleRcId: z.uuid(),
        vehicleRcBackId: z.uuid(),
        selfieId: z.uuid(),
      })
      .strict()
      .parse(req.body);
    const references = {
      identityId: "identity",
      identityBackId: "identity_back",
      licenceId: "licence",
      licenceBackId: "licence_back",
      vehicleRcId: "vehicle_rc",
      vehicleRcBackId: "vehicle_rc_back",
      selfieId: "selfie",
    };
    for (const [field, kind] of Object.entries(references)) {
      if (
        !(await db.captainDocument.findFirst({
          where: {
            id: body[field as keyof typeof body],
            captainId: owner(req).id,
            kind,
          },
        }))
      )
        throw new HttpError(
          400,
          "Upload all required documents for this account first",
        );
    }
    const kyc = { ...body, status: "submitted" };
    await db.$transaction(async (tx) => {
      await tx.captainAccount.update({
        where: { id: owner(req).id },
        data: { kyc },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: owner(req).firebaseUid, application: "CAPTAIN" },
        data: { kycStatus: "SUBMITTED" },
      });
    });
    res.json(kyc);
  });
  r.get("/captain/settings", async (req, res) => {
    const account = await db.mobileAccount.findUnique({ where: { firebaseUid: owner(req).firebaseUid } });
    res.json({ ...object(owner(req).settings), notifications: account?.promotionalOptIn === true });
  });
  r.patch("/captain/settings", async (req, res) => {
    const body = z
      .object({
        language: z.string().trim().min(1).max(40).optional(),
        notifications: z.boolean().optional(),
        navigationApp: z.string().trim().min(1).max(40).optional(),
      })
      .strict()
      .parse(req.body);
    const c = await db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${owner(req).id} FOR UPDATE`;
      const current = await tx.captainAccount.findUniqueOrThrow({
        where: { id: owner(req).id },
      });
      if (body.notifications != null) {
        await tx.mobileAccount.updateMany({
          where: { firebaseUid: owner(req).firebaseUid, application: "CAPTAIN" },
          data: { promotionalOptIn: body.notifications },
        });
      }
      return tx.captainAccount.update({
        where: { id: current.id },
        data: { settings: { ...object(current.settings), ...body } },
      });
    });
    res.json(c.settings);
  });
  r.get("/orders", async (req, res) => {
    const status = z.string().max(40).optional().parse(req.query.status);
    const rows = await listForCaptain(db, environment, context(owner(req)));
    res.json(
      rows.filter((o) => !status || o.status === status).map(captainOrder),
    );
  });
  r.get("/orders/:id", async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const rows = await listForCaptain(db, environment, context(owner(req)));
    const order = rows.find((o) => o.id === id);
    if (!order) throw new HttpError(404, "Order not found");
    res.json(captainOrder(order));
  });
  r.get("/orders/:id/route", rateLimit({
    windowMs: 60_000, limit: 12, keyGenerator: (req) => owner(req).id,
    standardHeaders: "draft-8", legacyHeaders: false,
  }), async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const stop = z.enum(["pickup", "delivery"]).default("pickup").parse(req.query.stop);
    const order = await getOrder(db, environment, id);
    const valid = stop === "pickup" ? ["accepted", "at_pickup"] : ["picked_up", "at_delivery"];
    if (order.captainId !== owner(req).id || !valid.includes(order.status))
      throw new HttpError(403, "Route is unavailable for this order");
    const rider = await db.captainAccount.findUnique({ where: { id: owner(req).id } });
    if (!rider || rider.latitude == null || rider.longitude == null || rider.locationAccuracy == null ||
      rider.locationAccuracy > 200 || !rider.locationUpdatedAt ||
      Date.now() - rider.locationUpdatedAt.getTime() > maxLocationAgeMs)
      throw new HttpError(409, "Refresh precise GPS to view the route");
    res.json(await drivingRoute({ latitude: rider.latitude, longitude: rider.longitude },
      stop === "pickup" ? order.pickup : order.dropoff));
  });
  r.post("/orders/:id/actions/:action", async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    res.json(
      captainOrder(
        await move(db, environment, context(owner(req)), id, {
          ...req.body,
          action: req.params.action,
        }),
      ),
    );
  });
  const indiaDay = (date: Date) =>
    new Date(date.getTime() + 330 * 60000).toISOString().slice(0, 10);
  r.get("/dashboard", async (req, res) => {
    const orders = await listForCaptain(db, environment, context(owner(req)));
    const own = orders.filter((o) => o.captainId === owner(req).id);
    const delivered = own.filter((o) => o.status === "delivered");
    const today = indiaDay(new Date());
    res.json({
      online: owner(req).online,
      environment,
      newOrders: orders.filter((o) => o.status === "requested").length,
      inProgress: own.filter(
        (o) =>
          activeStates.includes(o.status) ||
          (o.status === "failed" && o.pickupAt),
      ).length,
      deliveries: delivered.length,
      earnings:
        delivered
          .filter((o) => o.deliveredAt && indiaDay(o.deliveredAt) === today)
          .reduce((sum, o) => sum + o.quote.captainFeePaise, 0) / 100,
    });
  });
  r.get("/earnings", async (req, res) => {
    const orders = await ownOrders(req);
    res.json({
      deliveries: orders.length,
      total: orders.reduce((sum, o) => sum + o.quote.captainFeePaise, 0) / 100,
      orders: orders.map((o) => ({
        id: o.id,
        fee: o.quote.captainFeePaise / 100,
        incentive: o.quote.incentivePaise / 100,
      })),
    });
  });
  const transaction = (o: Awaited<ReturnType<typeof ownOrders>>[number]) => ({
    id: o.id,
    orderId: o.id,
    type: "delivery_earnings",
    status: "posted",
    amountPaise: o.quote.captainFeePaise,
    incentivePaise: o.quote.incentivePaise,
    postedAt: o.deliveredAt?.toISOString() ?? null,
    month: o.deliveredAt
      ? new Date(o.deliveredAt.getTime() + 330 * 60000)
          .toISOString()
          .slice(0, 7)
      : "undated",
  });
  r.get("/wallet", async (req, res) => {
    const credits = (await ownOrders(req)).map(transaction);
    const total = credits.reduce((sum, t) => sum + t.amountPaise, 0);
    const withdrawals = await db.captainWithdrawal.findMany({
      where: { captainId: owner(req).id, environment },
      orderBy: { createdAt: "desc" },
    });
    const withdrawnPaise = withdrawals.reduce((sum, w) => sum + w.amountPaise, 0);
    const availablePaise = Math.max(0, total - withdrawnPaise);
    const indiaNow = new Date(Date.now() + 330 * 60000);
    const withdrawalDay = indiaNow.getUTCDay() === 6;
    const today = indiaDay(new Date());
    const todayEarnedPaise = credits
      .filter((t) => t.postedAt && indiaDay(new Date(t.postedAt)) === today)
      .reduce((sum, t) => sum + t.amountPaise, 0);
    const months = new Map<
      string,
      { month: string; earnedPaise: number; count: number }
    >();
    for (const c of credits) {
      const row = months.get(c.month) ?? {
        month: c.month,
        earnedPaise: 0,
        count: 0,
      };
      row.earnedPaise += c.amountPaise;
      row.count++;
      months.set(c.month, row);
    }
    res.json({
      balance: availablePaise / 100,
      currency: "INR",
      payouts: withdrawals.map((w) => ({ id: w.id, amountPaise: w.amountPaise, status: w.status, createdAt: w.createdAt.toISOString() })),
      bankAccount: object(owner(req).settings).bankAccount ?? null,
      withdrawalDay,
      balancePaise: availablePaise,
      totalEarnedPaise: total,
      todayEarnedPaise,
      payoutAvailable: withdrawalDay && availablePaise > 0,
      withdrawablePaise: availablePaise,
      months: [...months.values()].sort((a, b) =>
        b.month.localeCompare(a.month),
      ),
    });
  });
  r.put("/wallet/bank-account", async (req, res) => {
    const bankAccount = z.object({
      accountHolderName: z.string().trim().min(2).max(120),
      accountNumber: z.string().trim().regex(/^\d{9,18}$/, "Enter a valid 9–18 digit account number"),
      ifscCode: z.string().trim().toUpperCase().regex(/^[A-Z]{4}0[A-Z0-9]{6}$/, "Enter a valid IFSC code"),
    }).strict().parse(req.body);
    await db.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${owner(req).id} FOR UPDATE`;
      const account = await tx.captainAccount.findUniqueOrThrow({ where: { id: owner(req).id } });
      await tx.captainAccount.update({ where: { id: account.id }, data: { settings: { ...object(account.settings), bankAccount } } });
    });
    res.json({ bankAccount });
  });
  r.post("/wallet/withdrawals", async (req, res) => {
    const indiaNow = new Date(Date.now() + 330 * 60000);
    if (indiaNow.getUTCDay() !== 6) throw new HttpError(400, "Withdrawal requests open every Saturday (IST).");
    const captain = await db.captainAccount.findUniqueOrThrow({ where: { id: owner(req).id } });
    const bankAccount = object(object(captain.settings).bankAccount);
    if (!bankAccount.accountHolderName || !bankAccount.accountNumber || !bankAccount.ifscCode) throw new HttpError(400, "Add your bank account details first.");
    const weekKey = indiaNow.toISOString().slice(0, 10);
    const credits = (await ownOrders(req)).map(transaction);
    const total = credits.reduce((sum, t) => sum + t.amountPaise, 0);
    try {
      const withdrawal = await db.$transaction(async (tx) => {
        const previous = await tx.captainWithdrawal.findMany({ where: { captainId: captain.id, environment } });
        const available = total - previous.reduce((sum, w) => sum + w.amountPaise, 0);
        if (available <= 0) throw new HttpError(400, "No earnings are available to withdraw.");
        return tx.captainWithdrawal.create({ data: { captainId: captain.id, environment, weekKey, amountPaise: available, bankAccount } });
      });
      res.status(201).json({ id: withdrawal.id, amountPaise: withdrawal.amountPaise, status: withdrawal.status });
    } catch (error) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === "P2002") throw new HttpError(409, "A withdrawal was already requested this Saturday.");
      throw error;
    }
  });
  r.get("/wallet/transactions", async (req, res) => {
    const rows = (await ownOrders(req)).map(transaction);
    if (req.query.id) {
      const id = z.uuid().parse(req.query.id);
      const row = rows.find((r) => r.id === id);
      if (!row) throw new HttpError(404, "Transaction not found");
      res.json(row);
      return;
    }
    const month = z
      .string()
      .regex(/^(\d{4}-(0[1-9]|1[0-2])|undated)$/)
      .parse(req.query.month);
    const after = z.uuid().optional().parse(req.query.after);
    const filtered = rows.filter((r) => r.month === month);
    const start = after ? filtered.findIndex((r) => r.id === after) + 1 : 0;
    if (after && start === 0)
      throw new HttpError(400, "Invalid transaction cursor");
    const items = filtered.slice(start, start + 20);
    res.json({
      items,
      nextCursor:
        start + items.length < filtered.length ? items.at(-1)?.id : null,
    });
  });
  r.get("/notifications", async (req, res) => {
    const rows = await feed(req);
    res.json(
      req.query.summary === "1"
        ? { unreadCount: rows.filter((n) => !n.readAt).length }
        : rows,
    );
  });
  const read = async (req: Request, id?: string) => {
    const account = await db.mobileAccount.findUnique({
      where: { firebaseUid: owner(req).firebaseUid },
    });
    if (id && !(await feed(req)).some((n) => n.id === id))
      throw new HttpError(404, "Notification not found");
    if (account?.active && account.application === "CAPTAIN")
      await db.inAppNotification.updateMany({
        where: { accountId: account.id, readAt: null, ...(id ? { id } : {}) },
        data: { readAt: new Date() },
      });
    const rows = await feed(req);
    return {
      unreadCount: rows.filter((n) => !n.readAt).length,
      notifications: rows,
    };
  };
  r.patch("/notifications/read-all", async (req, res) =>
    res.json(await read(req)),
  );
  r.patch("/notifications/:id/read", async (req, res) =>
    res.json(await read(req, z.uuid().parse(req.params.id))),
  );
  r.get("/support/tickets", async (req, res) =>
    res.json(
      (
        await db.captainSupportTicket.findMany({
          where: { captainId: owner(req).id },
          orderBy: { createdAt: "desc" },
        })
      ).map(ticketView),
    ),
  );
  r.post("/support/tickets", async (req, res) => {
    const body = z
      .object({
        subject: z.string().trim().min(1).max(120),
        message: z.string().trim().min(1).max(2000),
        category: z
          .enum([
            "orders",
            "wallet",
            "bank",
            "kyc",
            "account",
            "gps",
            "app",
            "other",
          ])
          .optional(),
        orderId: z.uuid().optional(),
        requestId: z
          .string()
          .regex(/^[a-f0-9]{32}$/)
          .optional(),
      })
      .strict()
      .parse(req.body);
    if (body.orderId) {
      const order = await getOrder(db, environment, body.orderId);
      if (order.captainId !== owner(req).id)
        throw new HttpError(404, "Order not found");
    }
    const data = { ...body, captainId: owner(req).id };
    const ticket = body.requestId
      ? await db.captainSupportTicket.upsert({
          where: {
            captainId_requestId: {
              captainId: data.captainId,
              requestId: body.requestId,
            },
          },
          create: data,
          update: {},
        }).catch(async (error: unknown) => {
          // Concurrent retries can race in Prisma's emulated upsert. Read the
          // winning row and apply the same payload check below.
          if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === "P2002") {
            const existing = await db.captainSupportTicket.findUnique({
              where: { captainId_requestId: { captainId: data.captainId, requestId: body.requestId! } },
            });
            if (existing) return existing;
          }
          throw error;
        })
      : await db.captainSupportTicket.create({ data });
    if (
      ["subject", "message", "category", "orderId"].some(
        (key) =>
          ((ticket as any)[key] ?? null) !== ((body as any)[key] ?? null),
      )
    )
      throw new HttpError(409, "Ticket request identifier is already in use");
    res.status(201).json(ticketView(ticket));
  });
  r.post("/safety/incidents", async (req, res) => {
    const body = z
      .object({ description: z.string().trim().min(1).max(2000) })
      .strict()
      .parse(req.body);
    res.status(201).json(
      await db.captainIncident.create({
        data: { captainId: owner(req).id, ...body },
      }),
    );
  });
  r.use((_req, _res, next) => next(new HttpError(404, "Route not found")));
  return r;
}

export function captainAdminRoutes(
  db: PrismaClient,
  permission: (p: string) => RequestHandler,
) {
  const r = Router();
  r.get(
    "/captains/:id/documents/:documentId",
    permission("captains.manage"),
    async (req, res) => {
      const captainId = z.uuid().parse(req.params.id),
        id = z.uuid().parse(req.params.documentId);
      const document = await db.captainDocument.findFirst({
        where: { id, captainId },
      });
      if (!document) throw new HttpError(404, "Document not found");
      res
        .set({
          "Cache-Control": "private, no-store",
          "Content-Disposition": `attachment; filename="${document.kind}.${document.mimeType === "application/pdf" ? "pdf" : "jpg"}"`,
        })
        .type(document.mimeType)
        .send(Buffer.from(document.content));
    },
  );
  r.get("/captains", permission("captains.view"), async (req, res) => {
    const page = z.coerce
      .number()
      .int()
      .min(1)
      .default(1)
      .parse(req.query.page);
    const [rows, total] = await Promise.all([
      db.captainAccount.findMany({
        orderBy: { createdAt: "desc" },
        skip: (page - 1) * 50,
        take: 50,
      }),
      db.captainAccount.count(),
    ]);
    res.json({
      rows: rows.map((c) => ({
        ...publicCaptainProfile(c), active: c.active,
        locationUpdatedAt: c.locationUpdatedAt,
        dispatchLocationStatus: c.latitude == null || c.longitude == null || c.locationAccuracy == null
          ? "missing"
          : c.locationAccuracy > 200 ? "inaccurate"
          : !c.locationUpdatedAt || Date.now() - c.locationUpdatedAt.getTime() > maxLocationAgeMs || c.locationUpdatedAt.getTime() > Date.now() + 10000
            ? "stale" : "ready",
      })),
      total,
      page,
    });
  });
  r.patch('/captains/:id/availability', permission('captains.manage'), async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const body = z.object({ online: z.boolean(), expectedOnline: z.boolean(), reason: z.string().trim().min(5).max(500) }).strict().parse(req.body);
    const saved = await db.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${id} FOR UPDATE`;
      const captain = await tx.captainAccount.findUnique({ where: { id } });
      if (!captain) throw new HttpError(404, 'Rider not found');
      if (captain.online !== body.expectedOnline) throw new HttpError(409, 'Availability changed. Refresh and try again.');
      if (body.online && (!captain.active || !object(captain.vehicle).plate))
        throw new HttpError(409, 'An active account and registered vehicle are required to go online.');
      if (!body.online && await tx.deliveryOrder.findFirst({ where: { captainId: id, activeCaptainKey: { not: null } }, select: { id: true } }))
        throw new HttpError(409, 'Resolve the active delivery before setting this rider offline.');
      const updated = await tx.captainAccount.update({ where: { id }, data: { online: body.online } });
      await tx.mobileAccount.updateMany({ where: { firebaseUid: captain.firebaseUid, application: 'CAPTAIN' }, data: { availability: body.online ? 'ONLINE' : 'OFFLINE' } });
      await tx.auditLog.create({ data: {
        actorId: (req as Request & { identity: { id: string } }).identity.id,
        action: 'captain.availability_updated', resourceId: id,
        details: { previousOnline: captain.online, online: body.online, reason: body.reason },
      } });
      return updated;
    });
    res.json({ id: saved.id, online: saved.online });
  });
  r.patch("/captains/:id", permission("captains.manage"), async (req, res) => {
    const id = z.uuid().parse(req.params.id);
    const body = z
      .object({
        active: z.boolean().optional(),
        kycStatus: z.enum(["approved", "rejected"]).optional(),
        reason: z.string().trim().min(5).max(1000).optional(),
      })
      .strict()
      .refine(data => data.kycStatus !== "rejected" || !!data.reason, { message: "A rejection reason is required", path: ["reason"] })
      .refine(data => !data.reason || data.kycStatus === "rejected", { message: "Reason is only allowed when rejecting KYC", path: ["reason"] })
      .parse(req.body);
    const saved = await db.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "CaptainAccount" WHERE id = ${id} FOR UPDATE`;
      const c = await tx.captainAccount.findUnique({ where: { id } });
      if (!c) throw new HttpError(404, "Rider not found");
      const kyc = object(c.kyc);
      if (body.kycStatus === "approved") {
        if (!object(c.vehicle).plate)
          throw new HttpError(
            409,
            "Vehicle details are required before approving",
          );
        const requiredDocuments = {
          identityId: "identity",
          licenceId: "licence",
          vehicleRcId: "vehicle_rc",
          selfieId: "selfie",
          ...(kyc.identityBackId || kyc.licenceBackId || kyc.vehicleRcBackId
            ? {
                identityBackId: "identity_back",
                licenceBackId: "licence_back",
                vehicleRcBackId: "vehicle_rc_back",
              }
            : {}),
        };
        for (const [field, kind] of Object.entries(requiredDocuments)) {
          if (
            typeof kyc[field] !== "string" ||
            !(await tx.captainDocument.findFirst({
              where: { id: kyc[field] as string, captainId: id, kind },
            }))
          )
            throw new HttpError(
              409,
              "Review both sides of all documents and the selfie before approving",
            );
        }
      }
      const updated = await tx.captainAccount.update({
        where: { id },
        data: {
          active: body.active,
          ...(body.active === false
            ? { online: false, sessionVersion: { increment: 1 } }
            : {}),
          ...(body.kycStatus
            ? { kyc: { ...kyc, status: body.kycStatus, reason: body.kycStatus === "rejected" ? body.reason! : null } }
            : {}),
        },
      });
      await tx.mobileAccount.updateMany({
        where: { firebaseUid: c.firebaseUid, application: "CAPTAIN" },
        data: {
          active: body.active,
          ...(body.kycStatus
            ? { kycStatus: body.kycStatus.toUpperCase() }
            : {}),
        },
      });
      await tx.auditLog.create({
        data: {
          actorId: (req as Request & { identity: { id: string } }).identity.id,
          action: "captain.updated",
          resourceId: id,
          details: body,
        },
      });
      return updated;
    });
    const emailDelivery = body.kycStatus
      ? await sendReviewEmail(saved.email, saved.name, body.kycStatus, body.reason)
      : undefined;
    res.json({ ...publicCaptainProfile(saved), active: saved.active, emailDelivery });
  });
  r.get("/captain-support", permission("support.view"), async (_req, res) =>
    res.json(
      await db.captainSupportTicket.findMany({
        take: 100,
        orderBy: { createdAt: "desc" },
      }),
    ),
  );
  r.patch(
    "/captain-support/:id",
    permission("support.manage"),
    async (req, res) => {
      const id = z.uuid().parse(req.params.id);
      const body = z
        .object({
          status: z.enum(["open", "in_progress", "resolved", "closed"]),
        })
        .strict()
        .parse(req.body);
      const saved = await db.$transaction(async (tx) => {
        const ticket = await tx.captainSupportTicket.update({
          where: { id },
          data: body,
        });
        await tx.auditLog.create({
          data: {
            actorId: (req as Request & { identity: { id: string } }).identity
              .id,
            action: "captain.support_updated",
            resourceId: id,
            details: body,
          },
        });
        return ticket;
      });
      res.json(saved);
    },
  );
  return r;
}
