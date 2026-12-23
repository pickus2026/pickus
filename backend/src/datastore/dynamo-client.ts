import { datastoreModels } from "./model-schema.js";
import { createHash } from "node:crypto";
import { Prisma, type PrismaClient } from "@prisma/client";
import {
  GetObjectCommand,
  PutObjectCommand,
  S3Client,
} from "@aws-sdk/client-s3";
import { DocumentSession } from "./document-session.js";
import {
  DynamoUnitTransport,
  withDynamoUnit,
  type UnitTransport,
} from "./dynamo-unit.js";

type Model = (typeof Prisma.dmmf.datamodel.models)[number];
type Row = Record<string, any>;
const operation = Symbol("datastore-operation");
class PrivateBinaryReference {
  constructor(readonly reference: Row) {}
}
class DeferredOperation implements PromiseLike<any> {
  constructor(
    readonly run: (session: DocumentSession) => Promise<any>,
    private root: DynamoDocumentClient,
    private readOnly = false,
  ) {}
  [operation] = true;
  then(onfulfilled?: any, onrejected?: any) {
    return this.execute().then(onfulfilled, onrejected);
  }
  catch(onrejected: any) {
    return this.then(undefined, onrejected);
  }
  finally(callback: () => void) {
    return this.execute().finally(callback);
  }
  private execute() {
    return this.readOnly ? this.root.read(this.run) : this.root.transaction(this.run);
  }
}

export class DynamoDocumentClient {
  private proxy: any;
  private s3?: S3Client;
  private connecting?: Promise<void>;
  private connect() {
    return (this.connecting ??= this.transport.ready().catch((error) => {
      this.connecting = undefined;
      throw error;
    }));
  }
  constructor(
    private transport: UnitTransport,
    private bucket?: string,
    region?: string,
    storage?: S3Client,
  ) {
    if (bucket) this.s3 = storage ?? new S3Client({ region });
    this.proxy = this.delegate();
  }
  private readBlob = async (reference: Row): Promise<Uint8Array> => {
    if (
      !this.s3 ||
      reference.s3Bucket !== this.bucket ||
      !/^(application-private|migration-private)\//.test(reference.s3Key)
    )
      throw new Error("Private object reference is outside configured storage");
    const object = await this.s3.send(
      new GetObjectCommand({ Bucket: this.bucket, Key: reference.s3Key }),
    );
    const bytes = await object.Body?.transformToByteArray();
    if (
      !bytes ||
      createHash("sha256").update(bytes).digest("hex") !== reference.sha256
    )
      throw new Error("Private object integrity mismatch");
    return bytes;
  };
  private decode = async (model: Model, data: Row): Promise<Row> => {
    const row = { ...data };
    for (const field of model.fields) {
      if (field.type === "DateTime" && row[field.name] != null)
        row[field.name] = new Date(row[field.name]);
      if (field.type === "Bytes" && row[field.name]?.s3Key)
        row[field.name] = new PrivateBinaryReference(row[field.name]);
      if (field.type === "Json" && row[field.name]?.$rydoJsonBlob === true)
        row[field.name] = JSON.parse(
          Buffer.from(await this.readBlob(row[field.name])).toString("utf8"),
        );
      else if (
        field.type === "Json" &&
        row[field.name] &&
        Object.hasOwn(row[field.name], "$rydoValue")
      )
        row[field.name] = row[field.name].$rydoValue;
    }
    return row;
  };
  private encode = async (model: Model, data: Row): Promise<Row> => {
    const row = { ...data };
    for (const field of model.fields) {
      const value = row[field.name];
      if (value instanceof Date) row[field.name] = value.toISOString();
      else if (value instanceof PrivateBinaryReference)
        row[field.name] = value.reference;
      else if (
        (field.type === "Bytes" && value instanceof Uint8Array) ||
        (field.type === "Json" &&
          value != null &&
          Buffer.byteLength(JSON.stringify(value)) > 150000)
      ) {
        if (!this.s3 || !this.bucket)
          throw new Error("Private S3 storage is required for binary data");
        const bytes =
          field.type === "Json" ? Buffer.from(JSON.stringify(value)) : value;
        const digest = createHash("sha256").update(bytes).digest("hex");
        const key = `application-private/${model.name}/${digest}`;
        await this.s3.send(
          new PutObjectCommand({
            Bucket: this.bucket,
            Key: key,
            Body: bytes,
            ContentType: "application/octet-stream",
          }),
        );
        row[field.name] = {
          s3Bucket: this.bucket,
          s3Key: key,
          bytes: bytes.byteLength,
          sha256: digest,
          ...(field.type === "Json" ? { $rydoJsonBlob: true } : {}),
        };
      } else if (field.type === "Json" && value != null)
        row[field.name] = { $rydoValue: value };
    }
    if (Buffer.byteLength(JSON.stringify(row)) > 350000)
      throw new Error("DynamoDocumentTooLarge");
    return row;
  };
  private async hydrate(value: any): Promise<any> {
    if (value == null || value instanceof Date || value instanceof Uint8Array)
      return value;
    if (value instanceof PrivateBinaryReference)
      return this.readBlob(value.reference);
    if (Array.isArray(value))
      return Promise.all(value.map((entry) => this.hydrate(entry)));
    if (typeof value === "object") {
      const result: Row = {};
      for (const [name, entry] of Object.entries(value))
        result[name] = await this.hydrate(entry);
      return result;
    }
    return value;
  }
  async transaction(
    action: (session: DocumentSession) => Promise<any>,
    timeout = 30000,
  ) {
    await this.connect();
    return withDynamoUnit(
      this.transport,
      async (owner) => {
        const session = new DocumentSession(
          this.transport,
          this.decode,
          this.encode,
        );
        const result = await action(session);
        await this.transport.commit(owner, await session.changes());
        return this.hydrate(result);
      },
      timeout,
    );
  }
  async read(action: (session: DocumentSession) => Promise<any>) {
    await this.connect();
    const session = new DocumentSession(this.transport, this.decode, this.encode);
    return this.hydrate(await action(session));
  }
  private delegate(session?: DocumentSession): any {
    const delegates = new Map(
      datastoreModels.map((model) => [
        model.name[0].toLowerCase() + model.name.slice(1),
        new Proxy(
          {},
          {
            get:
              (_target, method: string) =>
              (args: Row = {}) =>
                session
                  ? session.execute(model.name, method, args)
                  : new DeferredOperation(
                      (unit) => unit.execute(model.name, method, args),
                      this,
                      ["findMany", "findFirst", "findUnique", "findUniqueOrThrow",
                        "findFirstOrThrow", "count", "groupBy"].includes(method),
                    ),
          },
        ),
      ]),
    );
    return new Proxy(
      {},
      {
        get: (_target, name: string) => {
          if (name === "$provider") return "dynamodb";
          if (name === "$connect") return () => this.connect();
          if (name === "$disconnect")
            return async () => {
              this.transport.close();
              this.s3?.destroy();
            };
          if (name === "$health") return () => this.transport.ready();
          if (name === "$queryRaw" || name === "$executeRaw")
            return async (parts: TemplateStringsArray) => {
              const sql = parts.join("?").trim();
              if (sql === "SELECT 1") {
                await this.transport.ready();
                return [{ ready: 1 }];
              }
              if (
                session &&
                (/^SELECT id FROM "(?:Admin|CaptainAccount|DeliveryOrder|DeliveryQuote|DemoWorkspace)" .*FOR UPDATE$/.test(
                  sql,
                ) ||
                  sql === "SELECT pg_advisory_xact_lock(601281)")
              )
                return [];
              throw new Error(
                "SQL execution is unavailable in the DynamoDB datastore",
              );
            };
          if (name === "$lock")
            return async () => {
              if (!session)
                throw new Error("Record locks require a datastore transaction");
              // The transaction already owns the fenced datastore lease.
            };
          if (name === "$transaction")
            return async (callback: any, options?: { timeout?: number }) => {
              if (session)
                throw new Error("Nested transactions are unsupported");
              return this.transaction(async (unit) => {
                if (typeof callback === "function")
                  return callback(this.delegate(unit));
                const results = [];
                for (const item of callback) {
                  if (!item?.[operation])
                    throw new Error(
                      "Array transactions accept only deferred datastore operations",
                    );
                  results.push(await item.run(unit));
                }
                return results;
              }, options?.timeout);
            };
          return delegates.get(name);
        },
      },
    );
  }
  asClient(): PrismaClient {
    return this.proxy as PrismaClient;
  }
}

export function dynamoDatabase(): PrismaClient {
  const {
    AWS_DYNAMODB_TABLE: table,
    AWS_REGION: region,
    AWS_DYNAMODB_ENDPOINT: endpoint,
    AWS_S3_BUCKET: bucket,
  } = process.env;
  if (!table || !region || !bucket)
    throw new Error(
      "AWS_DYNAMODB_TABLE, AWS_REGION and AWS_S3_BUCKET are required",
    );
  if (process.env.NODE_ENV === "production" && endpoint)
    throw new Error("Production cannot use a local DynamoDB endpoint");
  return new DynamoDocumentClient(
    new DynamoUnitTransport(table, region, endpoint, true),
    bucket,
    region,
  ).asClient();
}

export async function lockRecords(db: any): Promise<void> {
  await db.$lock?.();
}
export async function datastoreHealth(db: any): Promise<void> {
  if (db.$health) await db.$health();
  else if (db.$queryRaw)
    await db.$queryRaw`SELECT 1`; // Existing PostgreSQL path until cutover is verified.
  else throw new Error("Datastore health is unavailable");
}
