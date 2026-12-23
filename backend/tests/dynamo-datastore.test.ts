import { test } from "node:test";
import assert from "node:assert/strict";
import { DynamoDocumentClient } from "../src/datastore/dynamo-client.js";
import type {
  Change,
  StoredRow,
  UnitTransport,
} from "../src/datastore/dynamo-unit.js";

class MemoryDynamo implements UnitTransport {
  rows = new Map<string, StoredRow>();
  owner?: string;
  expires = 0;
  async acquire(owner: string, expires: number) {
    if (this.owner && this.expires >= Date.now()) return false;
    this.owner = owner;
    this.expires = expires;
    return true;
  }
  async renew(owner: string, expires: number) {
    assert.equal(this.owner, owner);
    this.expires = expires;
  }
  async release(owner: string) {
    if (this.owner === owner) this.owner = undefined;
  }
  async query(model: string) {
    return structuredClone(
      [...this.rows.values()].filter((row) => row.PK === `MODEL#${model}`),
    );
  }
  async commit(owner: string, changes: Change[]) {
    assert.equal(this.owner, owner);
    assert.ok(this.expires >= Date.now());
    for (const change of changes) {
      const key = JSON.stringify(change.key);
      if (change.record)
        this.rows.set(
          key,
          structuredClone({ ...change.key, record: change.record }),
        );
      else this.rows.delete(key);
    }
  }
  async ready() {}
  close() {}
}

test("standalone reads do not queue behind the write lease; transactions still acquire it", async () => {
  const transport = new MemoryDynamo();
  const db = new DynamoDocumentClient(transport).asClient();
  const role = await db.role.create({ data: { name: "Read test", permissions: [] } });
  let acquired = 0;
  const original = transport.acquire.bind(transport);
  transport.acquire = async (owner, expires) => { acquired++; return original(owner, expires); };
  transport.owner = "busy-writer";
  transport.expires = Date.now() + 60000;
  const rows = await db.role.findMany();
  assert.equal(rows[0].id, role.id);
  assert.equal(await db.role.count(), 1);
  assert.equal(acquired, 0);
  transport.owner = undefined;
  await db.$transaction(async tx => tx.role.findMany());
  assert.equal(acquired, 1);
  await db.role.update({ where: { id: role.id }, data: { name: "Updated" } });
  assert.equal(acquired, 2);
});

test("Dynamo document transactions preserve relations, uniqueness, rollback and sessions", async () => {
  const transport = new MemoryDynamo();
  const db = new DynamoDocumentClient(transport).asClient();
  const role = await db.role.create({
    data: { name: "Dispatcher", permissions: ["delivery.manage"] },
  });
  const admin = await db.admin.create({
    data: {
      name: "Admin",
      email: "admin@example.test",
      passwordHash: "hash",
      roles: { create: [{ roleId: role.id }] },
    },
    include: { roles: { include: { role: true } } },
  });
  assert.equal(admin.roles[0].role.name, "Dispatcher");
  assert.ok(admin.createdAt instanceof Date);
  await assert.rejects(
    db.admin.create({
      data: { name: "Other", email: admin.email, passwordHash: "hash" },
    }),
    { code: "P2002" },
  );
  await assert.rejects(
    db.$transaction(async (tx) => {
      await tx.admin.update({
        where: { id: admin.id },
        data: { name: "Should roll back" },
      });
      throw new Error("abort");
    }),
    /abort/,
  );
  assert.equal(
    (await db.admin.findUniqueOrThrow({ where: { id: admin.id } })).name,
    "Admin",
  );
  const session = await db.session.create({
    data: {
      adminId: admin.id,
      refreshHash: "refresh",
      expiresAt: new Date(Date.now() + 60000),
      userAgent: "test",
    },
  });
  const claims = await Promise.all(
    [1, 2].map(() =>
      db.$transaction(async (tx) => {
        const consumed = await tx.session.updateMany({
          where: { id: session.id, revokedAt: null },
          data: { revokedAt: new Date() },
        });
        return consumed.count;
      }),
    ),
  );
  assert.equal(
    claims.reduce((sum, count) => sum + count, 0),
    1,
  );
  assert.equal(
    await db.admin.count({
      where: { name: { contains: "ADMIN", mode: "insensitive" } },
    }),
    1,
  );
  const [rows, count] = await db.$transaction([
    db.admin.findMany(),
    db.admin.count(),
  ]);
  assert.equal(rows.length, count);
  await assert.rejects(db.role.delete({ where: { id: role.id } }), {
    code: "P2003",
  });
  const audit = await db.auditLog.create({
    data: { action: "test", details: {} },
  });
  await assert.rejects(
    db.auditLog.update({
      where: { id: audit.id },
      data: { action: "changed" },
    }),
    /immutable/,
  );
});

test("Dynamo document store preserves captain and delivery active-order constraints", async () => {
  const db = new DynamoDocumentClient(new MemoryDynamo()).asClient();
  const rider = await db.captainAccount.create({
    data: { firebaseUid: "uid", phone: "+919999999999" },
  });
  assert.equal(rider.online, false);
  assert.deepEqual(rider.kyc, {});
  const quote = async (external: string) =>
    db.deliveryQuote.create({
      data: {
        environment: "test",
        pickup: {},
        dropoff: {},
        distanceMeters: 1000,
        durationSeconds: 120,
        pickupEtaMinutes: 5,
        farePaise: 5000,
        captainFeePaise: 4000,
        distanceSource: "sandbox_estimate",
        pricingVersion: 1,
        expiresAt: new Date(Date.now() + 60000),
      },
    });
  const q1 = await quote("one"),
    q2 = await quote("two");
  const order = (q: typeof q1, externalOrderId: string) =>
    db.deliveryOrder.create({
      data: {
        quoteId: q.id,
        environment: "test",
        externalOrderId,
        requestHash: externalOrderId,
        pickup: {},
        dropoff: {},
        trackingToken: externalOrderId,
        assignmentDeadline: new Date(Date.now() + 60000),
        captainId: rider.id,
        activeCaptainKey: `test:${rider.id}`,
      },
      include: { quote: true },
    });
  const results = await Promise.allSettled([
    order(q1, "one"),
    order(q2, "two"),
  ]);
  assert.equal(
    results.filter((result) => result.status === "fulfilled").length,
    1,
  );
  assert.equal(
    (
      await db.deliveryOrder.findMany({
        where: { captainId: rider.id },
        include: { quote: true },
      })
    )[0].quote.farePaise,
    5000,
  );
  const withdrawal = {
    captainId: rider.id,
    environment: "test",
    weekKey: "2026-12-15",
    amountPaise: 1000,
    gpayNumber: "9999999999",
  };
  await db.captainWithdrawal.create({ data: withdrawal });
  await assert.rejects(db.captainWithdrawal.create({ data: withdrawal }), {
    code: "P2002",
  });
  await db.captainSupportTicket.create({
    data: { captainId: rider.id, subject: "Help", message: "Test" },
  });
  await db.captainAccount.delete({ where: { id: rider.id } });
  assert.equal(await db.captainSupportTicket.count(), 0);
});
