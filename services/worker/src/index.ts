import { loadEnv } from "./env.js";
import { startWorker } from "./worker.js";

// A built service is a deployment: it is in production unless told otherwise.
const env = loadEnv(
  import.meta.url.endsWith(".js") ? { NODE_ENV: "production", ...process.env } : process.env,
);
const worker = await startWorker(env);

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => {
    void worker.close().then(() => process.exit(0));
  });
}
