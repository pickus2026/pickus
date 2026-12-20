import { spawnSync } from 'node:child_process';

const commands = [
  ['node_modules/prisma/build/index.js', 'generate'],
  ['scripts/generate-dynamo-schema.mjs'],
  ['node_modules/typescript/bin/tsc'],
];

for (const [script, ...args] of commands) {
  const result = spawnSync(process.execPath, [script, ...args], {
    stdio: 'inherit',
    env: {
      ...process.env,
      // Prisma generation still reads its PostgreSQL schema, but the
      // DynamoDB runtime does not need a PostgreSQL connection.
      DATABASE_URL: process.env.DATABASE_URL ?? 'postgresql://unused:unused@localhost:5432/unused',
    },
  });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}
