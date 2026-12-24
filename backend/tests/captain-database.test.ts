import { dynamoTestDatabase } from './dynamo-test-database.js';
import "dotenv/config";
import { test } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import type { AddressInfo } from "node:net";
import { PrismaClient } from "@prisma/client";
import { PrismaPg } from "@prisma/adapter-pg";
import jwt from "jsonwebtoken";
import sharp from "sharp";
import { createApp } from "../src/app.js";
import { issueAccess } from "../src/security.js";

test(`${process.env.TEST_DYNAMODB_ENDPOINT ? "DynamoDB" : "PostgreSQL"} captain/admin share deliveries and serialize competing acceptance`, { skip: !process.env.TEST_DATABASE_URL && !process.env.TEST_DYNAMODB_ENDPOINT }, async () => {
  const url = process.env.TEST_DATABASE_URL!;
  if (!process.env.TEST_DYNAMODB_ENDPOINT && !new URL(url).pathname.endsWith("_test")) throw new Error("Use an isolated _test database");
  const db = process.env.TEST_DYNAMODB_ENDPOINT ? await dynamoTestDatabase() : new PrismaClient({ adapter: new PrismaPg({ connectionString: url }) });
  const secret = randomUUID().repeat(2), origin = "http://localhost:3000";
  const previousBase = process.env.DELIVERY_PUBLIC_URL;
  process.env.DELIVERY_PUBLIC_URL = "https://api.example";
  const server = createApp(db, { JWT_SECRET: secret, ADMIN_ORIGIN: origin, NODE_ENV: "test" }).listen(0, "127.0.0.1");
  await new Promise<void>(resolve => server.once("listening", resolve));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}/api`;
  try {
    // This disposable database is shared by sequential integration suites only.
    if (!process.env.TEST_DYNAMODB_ENDPOINT) await db.$executeRawUnsafe('TRUNCATE TABLE "CaptainAccount", "DeliveryQuote", "Admin", "MobileAccount" CASCADE');
    const admin = await db.admin.create({ data: { email: "captain-db@example.com", name: "Test admin", passwordHash: "unused", superAdmin: true } });
    const session = await db.session.create({ data: { adminId: admin.id, refreshHash: randomUUID(), expiresAt: new Date(Date.now() + 3600000), userAgent: "test" } });
    const cookie = `pickus_access=${issueAccess(admin.id, session.id, secret)}`;
    const captains = await Promise.all([1, 2].map(async i => {
      const c = await db.captainAccount.create({ data: { firebaseUid: `db-captain-${i}`, phone: `+91987654321${i}`, name: `Captain ${i}`, online: true, latitude: 13, longitude: 80, locationAccuracy: 10, locationUpdatedAt: new Date(), kyc: { status: "approved" }, vehicle: { plate: `TN01AB123${i}` } } });
      await db.mobileAccount.create({ data: { id: c.id, firebaseUid: c.firebaseUid, application: "CAPTAIN", externalId: c.id, availability: "ONLINE" } });
      return { ...c, token: jwt.sign({ v: 0 }, secret, { subject: c.id, issuer: "pickus-api", audience: "pickus-captain", expiresIn: "1h" }) };
    }));
    const call = (path: string, method = "GET", body?: unknown, captain = captains[0], asAdmin = false) => fetch(`${base}${path}`, {
      method, headers: { "content-type": "application/json", ...(asAdmin ? { cookie, origin } : { authorization: `Bearer ${captain.token}` }) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
const makeOrder = async () => {
      const quote = await db.deliveryQuote.create({ data: { environment: "live", pickup: {}, dropoff: {}, distanceMeters: 5000, durationSeconds: 600, pickupEtaMinutes: 5, farePaise: 10000, captainFeePaise: 7250, distanceSource: "road_route", pricingVersion: 1, expiresAt: new Date(Date.now() + 600000) } });
      return db.deliveryOrder.create({ data: { environment: "live", quoteId: quote.id, externalOrderId: randomUUID(), requestHash: randomUUID(), pickup: { name: "Pharmacy", address: "Pickup", latitude: 13, longitude: 80 }, dropoff: { name: "Customer", area: "Adyar", address: "Private address", latitude: 13.01, longitude: 80 }, trackingToken: randomUUID(), assignmentDeadline: new Date(Date.now() + 300000) } });
    };
    const order = await makeOrder();
    const offers = await (await call("/v1/orders?status=requested")).json();
    assert.equal(offers[0].customer.address, undefined);
    const results = await Promise.all(captains.map(c => call(`/v1/orders/${order.id}/actions/accepted`, "POST", {}, c)));
    assert.deepEqual(results.map(r => r.status).sort(), [200, 409]);
    const winner = captains[results.findIndex(r => r.status === 200)];
    assert.equal(await db.deliveryEvent.count({ where: { orderId: order.id } }), 1);
    assert.equal((await call(`/v1/orders/${order.id}/actions/accepted`, "POST", {}, winner)).status, 200);
    assert.equal(await db.deliveryEvent.count({ where: { orderId: order.id } }), 1);
    const second = await makeOrder();
    assert.equal((await call(`/v1/orders/${second.id}/actions/accepted`, "POST", {}, winner)).status, 409);
    assert.equal((await call("/v1/captain/me", "DELETE", undefined, winner)).status, 409);
    const photo = await sharp({ create: { width: 8, height: 8, channels: 3, background: "white" } }).jpeg().toBuffer();
    const blockedOffline = await call('/v1/captain/availability', 'PATCH', { online: false }, winner);
    assert.equal(blockedOffline.status, 409);
    assert.equal((await db.captainAccount.findUniqueOrThrow({ where: { id: winner.id } })).online, true);
    const proof = `data:image/jpeg;base64,${photo.toString("base64")}`;
    for (const [action, body] of [["at_pickup", {}], ["picked_up", { sealIntact: true, photo: proof }], ["at_delivery", {}], ["delivered", { proofType: "photo", photo: proof }]] as const) {
      if (action === 'at_delivery') await db.captainAccount.update({ where: { id: winner.id }, data: { latitude: 13.01, locationUpdatedAt: new Date() } });
      const result = await call(`/v1/orders/${order.id}/actions/${action}`, "POST", body, winner);
      assert.equal(result.status, 200, `${action}: ${await result.text()}`);
    }
    assert.equal((await db.deliveryOrder.findUniqueOrThrow({ where: { id: order.id } })).activeCaptainKey, null);
    const nextOffers = await (await call('/v1/orders?status=requested', 'GET', undefined, winner)).json() as { id: string }[];
    assert.ok(nextOffers.some(offer => offer.id === second.id));
    assert.equal((await call(`/v1/orders/${second.id}/actions/accepted`, 'POST', {}, winner)).status, 200);
    for (const [action, body] of [["at_pickup", {}], ["picked_up", { sealIntact: true, photo: proof }], ["at_delivery", {}], ["delivered", { proofType: "photo", photo: proof }]] as const) {
      if (action === 'at_pickup') await db.captainAccount.update({ where: { id: winner.id }, data: { latitude: 13, locationUpdatedAt: new Date() } });
      if (action === 'at_delivery') await db.captainAccount.update({ where: { id: winner.id }, data: { latitude: 13.01, locationUpdatedAt: new Date() } });
      const result = await call(`/v1/orders/${second.id}/actions/${action}`, 'POST', body, winner);
      assert.equal(result.status, 200, `second ${action}: ${await result.text()}`);
    }
    const wallet = await (await call("/v1/wallet", "GET", undefined, winner)).json();
    assert.equal((await call('/v1/captain/availability', 'PATCH', { online: false }, winner)).status, 200);
    assert.equal((await db.captainAccount.findUniqueOrThrow({ where: { id: winner.id } })).online, false);
    assert.equal(wallet.balancePaise, 14500);
    const adminOrders = await (await call("/admin/delivery", "GET", undefined, winner, true)).json();
    assert.equal(adminOrders.orders.find((o: any) => o.id === order.id).status, "delivered");
    const ticket = { subject: "Delivery help", message: "Please check this delivery", category: "orders", orderId: order.id, requestId: "b".repeat(32) };
    const submissions = await Promise.all([1, 2].map(() => call("/v1/support/tickets", "POST", ticket, winner)));
    assert.deepEqual(submissions.map(r => r.status), [201, 201]);
    assert.equal(await db.captainSupportTicket.count({ where: { captainId: winner.id } }), 1);
    assert.equal((await call("/v1/auth/logout", "POST", {}, winner)).status, 200);
    assert.equal((await call("/v1/captain/me", "GET", undefined, winner)).status, 401);
    assert.equal((await db.mobileAccount.findUniqueOrThrow({ where: { id: winner.id } })).availability, "OFFLINE");
  } finally {
    await new Promise<void>(resolve => server.close(() => resolve()));
    await db.$disconnect();
    if (previousBase === undefined) delete process.env.DELIVERY_PUBLIC_URL;
    else process.env.DELIVERY_PUBLIC_URL = previousBase;
  }
});
