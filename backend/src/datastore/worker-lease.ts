import { randomUUID } from "node:crypto";
import { setTimeout as delay } from "node:timers/promises";
import pg from "pg";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient,
  DeleteCommand,
  PutCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";

export interface WorkerLease {
  acquire(): Promise<void>;
  assertHeld(): Promise<void>;
  close(): Promise<void>;
}
export async function waitForWorkerLease(
  lease: WorkerLease,
  shouldStop: () => boolean,
  onWaiting: () => void,
  intervalMs = 2000,
): Promise<boolean> {
  let waiting = false;
  while (!shouldStop()) {
    try {
      await lease.acquire();
      return true;
    } catch (error) {
      if ((error as Error).name !== "ConditionalCheckFailedException" &&
          (error as Error).message !== "Worker already running") throw error;
      if (!waiting) {
        onWaiting();
        waiting = true;
      }
      await delay(intervalMs);
    }
  }
  return false;
}
export function workerLease(
  name: "delivery" | "notifications",
  onLost: (error: unknown) => void,
): WorkerLease {
  if (process.env.DATASTORE !== "dynamodb") {
    const client = new pg.Client({
      connectionString: process.env.DATABASE_URL,
      connectionTimeoutMillis: 10000,
    });
    client.on("error", onLost);
    return {
      async acquire() {
        await client.connect();
        const result = await client.query(
          "SELECT pg_try_advisory_lock($1) AS acquired",
          [name === "delivery" ? 601283 : 601282],
        );
        if (!result.rows[0]?.acquired)
          throw new Error("Worker already running");
      },
      async assertHeld() {
        await client.query("SELECT 1");
      },
      async close() {
        await client.end();
      },
    };
  }
  const table = process.env.AWS_DYNAMODB_TABLE,
    region = process.env.AWS_REGION;
  if (!table || !region)
    throw new Error("Configure DynamoDB before starting workers");
  const endpoint = process.env.AWS_DYNAMODB_ENDPOINT;
  if (
    endpoint &&
    (process.env.NODE_ENV === "production" ||
      !["127.0.0.1", "localhost"].includes(new URL(endpoint).hostname))
  )
    throw new Error("Invalid worker DynamoDB endpoint");
  const client = new DynamoDBClient({
    region,
    ...(endpoint
      ? {
          endpoint,
          credentials: {
            accessKeyId: "localOnly",
            secretAccessKey: "localOnly",
          },
        }
      : {}),
  });
  const documents = DynamoDBDocumentClient.from(client);
  const key = { PK: "SYSTEM#WORKER", SK: name },
    owner = randomUUID();
  let timer: NodeJS.Timeout | undefined,
    lost: unknown,
    renewing = false,
    acquired = false;
  const renew = async () => {
    if (lost) throw new Error("Worker lease lost");
    try {
      await documents.send(
        new UpdateCommand({
          TableName: table,
          Key: key,
          UpdateExpression: "SET expires = :expires",
          ConditionExpression: "#owner = :owner AND expires >= :now",
          ExpressionAttributeNames: { "#owner": "owner" },
          ExpressionAttributeValues: {
            ":owner": owner,
            ":expires": Date.now() + 45000,
            ":now": Date.now(),
          },
        }),
      );
    } catch (error) {
      lost = error;
      onLost(error);
      throw error;
    }
  };
  return {
    async acquire() {
      await documents.send(
        new PutCommand({
          TableName: table,
          Item: { ...key, owner, expires: Date.now() + 45000 },
          ConditionExpression: "attribute_not_exists(PK) OR expires < :now",
          ExpressionAttributeValues: { ":now": Date.now() },
        }),
      );
      acquired = true;
      timer = setInterval(() => {
        if (renewing || lost) return;
        renewing = true;
        void renew()
          .catch(() => {})
          .finally(() => {
            renewing = false;
          });
      }, 10000);
      timer.unref();
    },
    assertHeld: renew,
    async close() {
      clearInterval(timer);
      try {
        if (acquired)
          await documents.send(
            new DeleteCommand({
              TableName: table,
              Key: key,
              ConditionExpression: "#owner = :owner",
              ExpressionAttributeNames: { "#owner": "owner" },
              ExpressionAttributeValues: { ":owner": owner },
            }),
          );
      } catch (error) {
        if ((error as Error).name !== "ConditionalCheckFailedException")
          throw error;
      } finally {
        client.destroy();
      }
    },
  };
}
