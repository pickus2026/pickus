import { test } from "node:test";
import assert from "node:assert/strict";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, PutCommand } from "@aws-sdk/lib-dynamodb";
import { dynamoTestDatabase } from "./dynamo-test-database.js";
import { database } from "../src/db.js";
import { waitForWorkerLease, workerLease } from "../src/datastore/worker-lease.js";

test("worker waits for a held lease instead of crashing during deployment", async () => {
  let attempts = 0, standby = 0;
  const lease = {
    async acquire() {
      attempts++;
      if (attempts === 1) throw Object.assign(new Error("held"), { name: "ConditionalCheckFailedException" });
    },
    async assertHeld() {},
    async close() {},
  };
  assert.equal(await waitForWorkerLease(lease, () => false, () => standby++, 1), true);
  assert.equal(attempts, 2);
  assert.equal(standby, 1);
  assert.equal(await waitForWorkerLease(lease, () => true, () => standby++, 1), false);
  await assert.rejects(waitForWorkerLease({ ...lease, acquire: async () => {
    throw new Error("DynamoDB unavailable");
  } }, () => false, () => standby++, 1), /DynamoDB unavailable/);
});

test(
  "Dynamo runtime starts without DATABASE_URL only after a ready dataset and fences worker owners",
  { skip: !process.env.TEST_DYNAMODB_ENDPOINT },
  async () => {
    const fixture: any = await dynamoTestDatabase();
    const keys = [
      "DATASTORE",
      "DATABASE_URL",
      "AWS_REGION",
      "AWS_DYNAMODB_TABLE",
      "AWS_DYNAMODB_ENDPOINT",
      "AWS_S3_BUCKET",
    ];
    const previous = Object.fromEntries(
      keys.map((key) => [key, process.env[key]]),
    );
    Object.assign(process.env, {
      DATASTORE: "dynamodb",
      AWS_REGION: "ap-south-1",
      AWS_DYNAMODB_TABLE: fixture.$testTable,
      AWS_DYNAMODB_ENDPOINT: process.env.TEST_DYNAMODB_ENDPOINT,
      AWS_S3_BUCKET: "test-private",
    });
    delete process.env.DATABASE_URL;
    const client = new DynamoDBClient({
      region: "ap-south-1",
      endpoint: process.env.TEST_DYNAMODB_ENDPOINT,
      credentials: { accessKeyId: "localOnly", secretAccessKey: "localOnly" },
    });
    const documents = DynamoDBDocumentClient.from(client);
    const first = workerLease("delivery", () => {}),
      second = workerLease("delivery", () => {});
    const db = database();
    try {
      await assert.rejects(db.$connect(), /not ready/);
      await documents.send(
        new PutCommand({
          TableName: fixture.$testTable,
          Item: { PK: "SYSTEM#DATASTORE", SK: "STATE", status: "ready" },
        }),
      );
      await db.$connect();
      await db.admin.create({
        data: {
          email: "aws-only@example.test",
          name: "AWS runtime",
          passwordHash: "hash",
        },
      });
      assert.equal(await db.admin.count(), 1);
      await assert.rejects(
        db.$transaction(async (tx) => {
          for (let index = 0; index < 100; index++)
            await tx.role.create({
              data: { name: `Bulk-${index}`, permissions: [] },
            });
        }),
        /DynamoUnitTooLarge/,
      );
      assert.equal(await db.role.count(), 0);
      await first.acquire();
      await assert.rejects(second.acquire(), {
        name: "ConditionalCheckFailedException",
      });
      await first.assertHeld();
      await first.close();
      await second.acquire();
      await second.assertHeld();
    } finally {
      await second.close();
      await db.$disconnect();
      await fixture.$disconnect();
      client.destroy();
      for (const key of keys) {
        if (previous[key] === undefined) delete process.env[key];
        else process.env[key] = previous[key];
      }
    }
  },
);
