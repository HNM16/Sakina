import { loadEnv } from "./env.js";
import { startGateway } from "./server.js";

// A built service is a deployment: it is in production unless told otherwise.
const env = loadEnv(
  import.meta.url.endsWith(".js") ? { NODE_ENV: "production", ...process.env } : process.env,
);
const gateway = await startGateway(env);

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => {
    void gateway.close().then(() => process.exit(0));
  });
}
