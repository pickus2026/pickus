import { test } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import type { AddressInfo } from "node:net";
import type { PrismaClient } from "@prisma/client";
import sharp from "sharp";
import jwt from "jsonwebtoken";
import { createApp } from "../src/app.js";
import { issueAccess } from "../src/security.js";

test("one backend shares KYC, orders, support and earnings between captain and admin", async () => {
  const secret = "unified-captain-test-secret-".repeat(3),
    origin = "https://admin.example";
  const captain: any = {
    id: randomUUID(),
    firebaseUid: "firebase-unified",
    phone: "+918122084966",
    username: "rider",
    passwordHash: "private",
    name: "Rider",
    email: "rider@example.com",
    city: "Chennai",
    active: true,
    online: false,
    kyc: {},
    vehicle: {},
    settings: { notifications: true },
    sessionVersion: 0,
    photoData: null,
    createdAt: new Date(),
  };
  const admin = { id: randomUUID(), active: true, superAdmin: true, roles: [] };
  const session = {
    id: randomUUID(),
    adminId: admin.id,
    admin,
    revokedAt: null,
    expiresAt: new Date(Date.now() + 3600000),
  };
  const documents: any[] = [],
    tickets: any[] = [],
    audit: any[] = [],
    notifications: any[] = [];
  const mobile = {
    id: captain.id,
    firebaseUid: captain.firebaseUid,
    active: true,
    application: "CAPTAIN",
  };
  const order: any = {
    id: randomUUID(),
    environment: "live",
    status: "requested",
    captainId: null,
    activeCaptainKey: null,
    assignmentDeadline: new Date(Date.now() + 300000),
    createdAt: new Date(),
    version: 0,
    pickupAt: null,
    deliveredAt: null,
    failureReason: null,
    quote: {
      captainFeePaise: 7250,
      distanceMeters: 5000,
      durationSeconds: 600,
      distanceSource: "road_route",
    },
    pickup: { name: "Pharmacy", address: "Pickup street", latitude: 13, longitude: 80 },
    dropoff: {
      name: "Customer",
      area: "Adyar",
      address: "Private delivery street",
      latitude: 13.01,
      longitude: 80,
    },
    photos: [],
    events: [],
    externalOrderId: "partner-1",
    trackingToken: "tracking",
  };
  const matches = (row: any, where: any): boolean =>
    !where ||
    Object.entries(where).every(([key, value]: any) => {
      if (key === "OR") return value.some((v: any) => matches(row, v));
      if (value && typeof value === "object" && !(value instanceof Date)) {
        if ("in" in value) return value.in.includes(row[key]);
        if ("gt" in value) return row[key] > value.gt;
        if ("not" in value) return row[key] !== value.not;
        if ("captainId" in value && "requestId" in value)
          return (
            row.captainId === value.captainId &&
            row.requestId === value.requestId
          );
      }
      return row[key] === value;
    });
  const apply = (row: any, data: any) => {
    for (const [key, value] of Object.entries(data))
      if (value !== undefined)
        row[key] =
          value && typeof value === "object" && "increment" in value
            ? row[key] + (value as any).increment
            : value;
    return row;
  };
  const dispatch = new Map<string, any>();
  const devices = new Map<string, any>();
  const db: any = {
    deviceToken: {
      upsert: async ({ where, create, update }: any) => {
        const row = devices.has(where.token) ? { ...devices.get(where.token), ...update } : { ...create, active: true };
        devices.set(where.token, row);
        return row;
      },
      updateMany: async ({ where, data }: any) => {
        let count = 0;
        for (const row of devices.values()) if (matches(row, where)) { Object.assign(row, data); count++; }
        return { count };
      },
    },
    deliveryDispatchSettings: {
      findUnique: async ({ where }: any) => dispatch.get(where.environment) ?? null,
      upsert: async ({ where, create, update }: any) => {
        const value = dispatch.has(where.environment) ? { ...dispatch.get(where.environment), ...update } : create;
        dispatch.set(where.environment, value); return value;
      },
    },
    captainAccount: {
      findUnique: async ({ where }: any) =>
        matches(captain, where) ? captain : null,
      findUniqueOrThrow: async () => captain,
      findMany: async () => [captain],
      count: async () => 1,
      update: async ({ data }: any) => apply(captain, data),
      updateMany: async ({ data }: any) => {
        if (!captain.locationUpdatedAt || captain.locationUpdatedAt < data.locationUpdatedAt) apply(captain, data);
        return { count: 1 };
      },
    },
    mobileAccount: {
      findUnique: async () => mobile,
      update: async ({ data }: any) => apply(mobile, data),
      updateMany: async () => ({ count: 1 }),
    },
    captainDocument: {
      create: async ({ data }: any) => {
        const row = { ...data, id: randomUUID() };
        documents.push(row);
        return { id: row.id, kind: row.kind };
      },
      findFirst: async ({ where }: any) =>
        documents.find((d) => matches(d, where)) ?? null,
      deleteMany: async () => ({ count: 0 }),
    },
    captainSupportTicket: {
      findMany: async ({ where }: any) =>
        tickets.filter((t) => matches(t, where)),
      upsert: async ({ where, create }: any) => {
        const prior = tickets.find((t) => matches(t, where));
        if (prior) return prior;
        const row = {
          id: randomUUID(),
          status: "open",
          createdAt: new Date(),
          requestId: null,
          ...create,
        };
        tickets.push(row);
        return row;
      },
      update: async ({ where, data }: any) =>
        apply(
          tickets.find((t) => matches(t, where)),
          data,
        ),
      deleteMany: async () => ({ count: 0 }),
    },
    captainIncident: {
      create: async ({ data }: any) => ({ ...data, id: randomUUID() }),
      deleteMany: async () => ({ count: 0 }),
    },
    deliveryOrder: {
      findUnique: async ({ where }: any) =>
        matches(order, where) ? order : null,
      findFirst: async ({ where }: any) =>
        matches(order, where) ? order : null,
      findMany: async ({ where }: any = {}) =>
        matches(order, where) ? [order] : [],
      update: async ({ data }: any) => apply(order, data),
    },
    deliveryEvent: {
      findFirst: async ({ where }: any) => [...order.events].reverse().find((event: any) => matches(event, where)) ?? null,
      create: async ({ data }: any) => {
        order.events.push({ ...data, createdAt: new Date() });
        return data;
      },
      count: async () => 0,
    },
    deliveryPhoto: {
      create: async ({ data }: any) => {
        const photo = { ...data, id: randomUUID(), createdAt: new Date() };
        order.photos.push(photo);
        return photo;
      },
    },
    deliveryPricing: { findMany: async () => [] },
    captainWithdrawal: { findMany: async () => [] },
    inAppNotification: {
      findMany: async ({ where }: any) =>
        notifications.filter((n) => matches(n, where)),
      updateMany: async ({ where, data }: any) => {
        const rows = notifications.filter((n) => matches(n, where));
        rows.forEach((n) => apply(n, data));
        return { count: rows.length };
      },
    },
    session: {
      findUnique: async ({ where }: any) =>
        matches(session, where) ? session : null,
    },
    auditLog: {
      create: async ({ data }: any) => {
        audit.push(data);
        return data;
      },
    },
    $queryRaw: async () => [],
  };
  db.$transaction = (callback: any) => callback(db);
  const oldBase = process.env.DELIVERY_PUBLIC_URL;
  process.env.DELIVERY_PUBLIC_URL = "https://api.example";
  const server = createApp(db as PrismaClient, {
    JWT_SECRET: secret,
    ADMIN_ORIGIN: origin,
    NODE_ENV: "test",
  }).listen(0, "127.0.0.1");
  await new Promise<void>((resolve) => server.once("listening", resolve));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}/api`;
  const token = jwt.sign({ v: 0 }, secret, {
    subject: captain.id,
    audience: "pickus-captain",
    issuer: "pickus-api",
    expiresIn: "1h",
  });
  const adminCookie = `pickus_access=${issueAccess(admin.id, session.id, secret)}`;
  const call = (
    path: string,
    method = "GET",
    body?: unknown,
    asAdmin = false,
  ) =>
    fetch(`${base}${path}`, {
      method,
      headers: {
        "content-type": "application/json",
        ...(asAdmin
          ? { cookie: adminCookie, origin }
          : { authorization: `Bearer ${token}` }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  try {
    admin.superAdmin = false;
    assert.equal((await call("/admin/captains", "GET", undefined, true)).status, 403);
    assert.equal((await call("/admin/captain-support", "GET", undefined, true)).status, 403);
    admin.superAdmin = true;
    const deviceToken = "rider-test-fcm-token-1234567890";
    assert.equal((await call("/v1/captain/devices/register-token", "POST", { token: deviceToken, platform: "ANDROID" }, true)).status, 401);
    assert.equal((await call("/v1/captain/devices/register-token", "POST", { token: "short", platform: "ANDROID" })).status, 400);
    assert.equal((await call("/v1/captain/devices/register-token", "POST", { token: deviceToken, platform: "ANDROID" })).status, 200);
    assert.equal(devices.get(deviceToken).accountId, mobile.id);
    assert.equal((await call("/v1/captain/devices/register-token", "DELETE", { token: deviceToken })).status, 200);
    assert.equal(devices.get(deviceToken).active, false);
    await call("/v1/captain/devices/register-token", "POST", { token: deviceToken, platform: "ANDROID" });
    assert.equal(devices.get(deviceToken).active, true);
    assert.equal((await call("/admin/captains")).status, 401);
    assert.equal(
      (await call("/v1/captain/me", "GET", undefined, true)).status,
      401,
    );
    assert.equal(
      (
        await call("/v1/captain/kyc", "PUT", {
          identityId: randomUUID(),
          licenceId: randomUUID(),
          vehicleRcId: randomUUID(),
          selfieId: randomUUID(),
        })
      ).status,
      400,
    );
    assert.equal(
      (
        await call(
          `/admin/captains/${captain.id}`,
          "PATCH",
          { kycStatus: "approved" },
          true,
        )
      ).status,
      409,
    );
    const photo = await sharp({
      // Legacy four-file clients must receive an actionable upgrade message.
      create: { width: 8, height: 8, channels: 3, background: "white" },
    })
      .jpeg()
      .toBuffer();
    const ids: string[] = [];
    for (const kind of ["identity", "identity_back", "licence", "licence_back", "vehicle_rc", "vehicle_rc_back", "selfie"]) {
      const form = new FormData();
      form.set("kind", kind);
      form.set("file", new Blob([photo], { type: "image/jpeg" }), "proof.jpg");
      const response = await fetch(`${base}/v1/captain/documents`, {
        method: "POST",
        headers: { authorization: `Bearer ${token}` },
        body: form,
      });
      assert.equal(response.status, 201);
      ids.push((await response.json()).id);
    }
    assert.equal(
      (
        await call(
          `/admin/captains/${randomUUID()}/documents/${ids[0]}`,
          "GET",
          undefined,
          true,
        )
      ).status,
      404,
    );
    assert.equal(
      (
        await call(
          `/admin/captains/${captain.id}/documents/${ids[0]}`,
          "GET",
          undefined,
          true,
        )
      ).status,
      200,
    );
    assert.equal(
      (
        await call("/v1/captain/kyc", "PUT", {
          identityId: ids[0],
          identityBackId: ids[1],
          licenceId: ids[2],
          licenceBackId: ids[3],
          vehicleRcId: ids[4],
          vehicleRcBackId: ids[5],
          selfieId: ids[6],
        })
      ).status,
      200,
    );
    assert.equal(
      (
        await call("/v1/captain/vehicle", "PUT", {
          plate: "TN01AB1234",
          model: "Scooter",
          type: "Bike",
        })
      ).status,
      200,
    );
    assert.equal((await (await call("/v1/captain/me")).json()).kyc.status, "submitted");
    assert.equal((await call("/v1/dashboard")).status, 403);
    assert.equal((await call("/v1/orders?status=requested")).status, 403);
    assert.equal(
      (await call("/v1/captain/availability", "PATCH", { online: true })).status,
      403,
    );
    assert.equal(
      (
        await call(
          `/admin/captains/${captain.id}`,
          "PATCH",
          { kycStatus: "approved" },
          true,
        )
      ).status,
      200,
    );
    assert.equal(
      (await (await call("/v1/captain/me")).json()).kyc.status,
      "approved",
    );
    const listing = await (
      await call("/admin/captains", "GET", undefined, true)
    ).json();
    assert.equal(listing.rows[0].passwordHash, undefined);
    assert.equal(listing.rows[0].id, captain.id);
    assert.deepEqual(
      await (await call("/v1/orders?status=requested")).json(),
      [],
    );
    assert.equal(
      (await call("/v1/captain/availability", "PATCH", { online: true }))
        .status,
      200,
    );
    const config = await (await call('/v1/captain/dispatch')).json();
    assert.equal(config.radiusMeters, 5000);
    assert.equal(config.radiusEnabled, true);
    assert.deepEqual(await (await call('/v1/orders?status=requested')).json(), []);
    assert.equal((await call(`/v1/orders/${order.id}`)).status, 404);
    assert.equal((await call(`/v1/orders/${order.id}/actions/accepted`, 'POST', {})).status, 409);
    const upload = (latitude: number, capturedAt = new Date().toISOString()) => call('/v1/captain/location', 'PUT', { latitude, longitude: 80, accuracy: 10, capturedAt });
    assert.equal((await upload(13, new Date(0).toISOString())).status, 400);
    assert.equal((await upload(91)).status, 400);
    assert.equal((await upload(14)).status, 200);
    assert.deepEqual(await (await call('/v1/orders?status=requested')).json(), []);
    admin.superAdmin = false;
    assert.equal((await call('/admin/delivery/dispatch/live', 'PUT', { radiusEnabled: false, radiusMeters: 5000 }, true)).status, 403);
    admin.superAdmin = true;
    assert.equal((await call('/admin/delivery/dispatch/live', 'PUT', { radiusEnabled: true, radiusMeters: 0 }, true)).status, 400);
    assert.equal((await call('/admin/delivery/dispatch/live', 'PUT', { radiusEnabled: false, radiusMeters: 5000 }, true)).status, 200);
    assert.equal((await (await call('/v1/orders?status=requested')).json()).length, 1);
    assert.equal((await call('/admin/delivery/dispatch/live', 'PUT', { radiusEnabled: true, radiusMeters: 5000 }, true)).status, 200);
    assert.equal((await upload(13)).status, 200);
    const available = await (await call("/v1/orders?status=requested")).json();
    assert.equal(available[0].customer.address, undefined);
    assert.equal(
      (await call(`/v1/orders/${order.id}/actions/accepted`, "POST", {}))
        .status,
      200,
    );
    assert.equal(
      (await call(`/v1/orders/${order.id}/actions/accepted`, "POST", {}))
        .status,
      200,
    );
    assert.equal(order.events.length, 1);
    assert.equal((await call("/v1/captain/me", "DELETE")).status, 409);
    assert.equal((await upload(13.01)).status, 200);
    const tooFarFromPickup = await call(`/v1/orders/${order.id}/actions/at_pickup`, "POST", {});
    assert.equal(tooFarFromPickup.status, 409);
    assert.match(JSON.stringify(await tooFarFromPickup.json()), /within 200 m of the pickup/);
    assert.equal((await upload(13)).status, 200);
    const proof = `data:image/jpeg;base64,${photo.toString("base64")}`;
    for (const [action, data] of [
      ["at_pickup", {}],
      ["picked_up", { sealIntact: true, photo: proof }],
      ["at_delivery", {}],
      ["delivered", { proofType: "photo", photo: proof }],
    ] as const) {
      if (action === 'at_delivery') {
        const tooFarFromDelivery = await call(`/v1/orders/${order.id}/actions/at_delivery`, "POST", {});
        assert.equal(tooFarFromDelivery.status, 409);
        assert.match(JSON.stringify(await tooFarFromDelivery.json()), /within 200 m of the delivery/);
        assert.equal((await upload(13.01)).status, 200);
      }
      if (action === "picked_up" || action === "delivered") {
        const previousStatus = order.status;
        assert.equal(
          (await call(`/v1/orders/${order.id}/actions/${action}`, "POST",
            action === "picked_up" ? { sealIntact: true } : { proofType: "photo" })).status,
          400,
        );
        assert.equal(order.status, previousStatus);
      }
      assert.equal(
        (await call(`/v1/orders/${order.id}/actions/${action}`, "POST", data))
          .status,
        200,
      );
    }
    const arrivals = order.events.filter((event: any) => event.payload?.arrivalStage);
    assert.deepEqual(arrivals.map((event: any) => [event.type, event.payload.arrivalStage, event.payload.message]), [
      ["status_updated", "shop", "Rider has reached the shop."],
      ["status_updated", "customer", "Rider has reached the customer location."],
    ]);
    assert.equal((await call(`/admin/captains/${captain.id}`, "PATCH", { kycStatus: "rejected" }, true)).status, 400);
    assert.equal(captain.kyc.status, "approved");
    assert.equal((await call(`/admin/captains/${captain.id}`, "PATCH", { kycStatus: "rejected", reason: "Licence image is unreadable" }, true)).status, 200);
    assert.equal(captain.kyc.reason, "Licence image is unreadable");
    assert.equal((await call(`/admin/captains/${captain.id}`, "PATCH", { kycStatus: "approved" }, true)).status, 200);
    assert.equal(captain.kyc.reason, null);
    const bankAccount = {
      accountHolderName: "Test Rider",
      accountNumber: "001234567890",
      ifscCode: "SBIN0001234",
    };
    assert.equal((await call("/v1/wallet/bank-account", "PUT", bankAccount)).status, 200);
    assert.deepEqual(captain.settings.bankAccount, bankAccount);
    assert.equal(captain.settings.notifications, true);
    const bankListing = await call("/admin/captains", "GET", undefined, true);
    assert.equal(bankListing.status, 200);
    assert.deepEqual((await bankListing.json()).rows[0].settings.bankAccount, bankAccount);
    assert.equal((await call("/v1/wallet/bank-account", "PUT", { ...bankAccount, ifscCode: "INVALID" })).status, 400);
    assert.deepEqual(captain.settings.bankAccount, bankAccount);
    const wallet = await (await call("/v1/wallet")).json();
    assert.equal(wallet.balancePaise, 7250);
    assert.equal(wallet.todayEarnedPaise, 7250);
    assert.equal((await (await call("/v1/dashboard")).json()).earnings, 72.5);
    const completedAt = order.deliveredAt;
    order.deliveredAt = new Date(Date.now() - 48 * 60 * 60 * 1000);
    const previousDayWallet = await (await call("/v1/wallet")).json();
    assert.equal(previousDayWallet.balancePaise, 7250);
    assert.equal(previousDayWallet.todayEarnedPaise, 0);
    assert.equal((await (await call("/v1/dashboard")).json()).earnings, 0);
    order.deliveredAt = completedAt;
    assert.equal(wallet.withdrawablePaise, 7250);
    assert.equal(
      (await (await call("/admin/delivery", "GET", undefined, true)).json())
        .orders[0].status,
      "delivered",
    );
    const ticket = {
      subject: "Help",
      message: "Delivery question",
      category: "orders",
      orderId: order.id,
      requestId: "a".repeat(32),
    };
    assert.equal(
      (await call("/v1/support/tickets", "POST", ticket)).status,
      201,
    );
    assert.equal(
      (await call("/v1/support/tickets", "POST", ticket)).status,
      201,
    );
    assert.equal(tickets.length, 1);
    assert.equal(
      (
        await call("/v1/support/tickets", "POST", {
          ...ticket,
          message: "different",
        })
      ).status,
      409,
    );
    assert.equal(
      (
        await call(
          `/admin/captain-support/${tickets[0].id}`,
          "PATCH",
          { status: "resolved" },
          true,
        )
      ).status,
      200,
    );
    assert.equal(
      (await (await call("/v1/support/tickets")).json())[0].status,
      "resolved",
    );
    notifications.push(
      {
        id: randomUUID(),
        accountId: mobile.id,
        readAt: null,
        createdAt: new Date(),
        campaign: {
          title: "Hello",
          description: "Message",
          category: "ACCOUNT",
          destination: "PROFILE",
        },
      },
      { id: randomUUID(), accountId: "other", readAt: null },
    );
    assert.equal((await (await call("/v1/notifications")).json()).length, 1);
    assert.equal(
      (await call(`/v1/notifications/${notifications[1].id}/read`, "PATCH"))
        .status,
      404,
    );
    assert.equal(
      (await (await call("/v1/notifications/read-all", "PATCH")).json())
        .unreadCount,
      0,
    );
    assert.equal((await call("/v1/auth/logout", "POST", {})).status, 200);
    assert.equal(devices.get(deviceToken).active, false);
    assert.equal((await call("/v1/captain/me")).status, 401);
    assert.equal(audit.filter(entry => entry.action === 'delivery.dispatch_updated').length, 2);
    assert.equal(audit.length, 6);
  } finally {
    if (oldBase === undefined) delete process.env.DELIVERY_PUBLIC_URL;
    else process.env.DELIVERY_PUBLIC_URL = oldBase;
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
});
