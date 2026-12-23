import { database } from "./db.js";
import { config } from "./config.js";
import { createApp } from "./app.js";
import { checkConnections } from "./connections.js";
import { errorCode, logEvent } from "./logger.js";
const db = database();
logEvent("info", "api.starting", { environment: config.NODE_ENV, demoMode: config.DEMO_MODE === "true" });
try {
  await db.$connect();
  await checkConnections(db);
} catch {
  await db.$disconnect();
  process.exit(1);
}
const server = createApp(db, config).listen(config.PORT, () =>
  logEvent("info", "api.listening", { port: config.PORT, adminOrigin: config.ADMIN_ORIGIN }),
);
server.headersTimeout = 15_000;
// Let document uploads finish on slow mobile connections without a body deadline.
// Header deadlines and the multipart file-size limit still bound incoming data.
server.requestTimeout = 0;
server.keepAliveTimeout = 5_000;
server.on("error", (error) => {
  logEvent("error", "api.listen_failed", { code: errorCode(error) });
  void db.$disconnect().finally(() => process.exit(1));
});
for (const signal of ["SIGTERM", "SIGINT"])
  process.on(signal, () => {
    logEvent("info", "api.stopping", { signal });
    server.close(() => {
      void db.$disconnect().then(() => {
        logEvent("info", "database.disconnected");
        process.exit(0);
      });
    });
  });
