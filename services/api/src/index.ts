import { buildApp } from "./app.js";
import { loadEnv } from "./env.js";

// A built service is a deployment: it is in production unless told otherwise.
const env = loadEnv(
  import.meta.url.endsWith(".js") ? { NODE_ENV: "production", ...process.env } : process.env,
);
const app = await buildApp(env);

try {
  await app.listen({ port: env.API_PORT, host: env.API_HOST });
} catch (err) {
  app.log.error(err);
  process.exit(1);
}

/** How long requests in progress may take to finish once asked to stop. */
const STOP_TIMEOUT_MS = 8_000;

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => {
    setTimeout(() => process.exit(1), STOP_TIMEOUT_MS).unref();
    void app.close().then(() => process.exit(0));
  });
}
