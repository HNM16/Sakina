import type { FastifyInstance } from "fastify";
import { takeLimit } from "@sakina/core";
import type { AppContext } from "./app.js";

/**
 * Counted by account, never by address. Every request that carries a valid
 * token spends from one allowance a minute, and the requests that write rows and
 * notify other people also from an hourly one. Applied before the route runs, so
 * a route cannot forget its limit.
 */
const REQUESTS_PER_MINUTE = 1200;
const CHATS_CREATED_PER_HOUR = 60;
const CHAT_CHANGES_PER_HOUR = 300;
const PROFILE_CHANGES_PER_HOUR = 60;
const BLOCK_CHANGES_PER_HOUR = 120;
const CHAT_SETTINGS_PER_HOUR = 600;

const ACCOUNT_LIMITS: Record<string, [name: string, max: number]> = {
  "PATCH /v1/me": ["profile-change", PROFILE_CHANGES_PER_HOUR],
  "PUT /v1/blocks/:userId": ["block-change", BLOCK_CHANGES_PER_HOUR],
  "DELETE /v1/blocks/:userId": ["block-change", BLOCK_CHANGES_PER_HOUR],
  "POST /v1/chats": ["chat-create", CHATS_CREATED_PER_HOUR],
  "POST /v1/chats/join": ["chat-change", CHAT_CHANGES_PER_HOUR],
  "PATCH /v1/chats/:id": ["chat-change", CHAT_CHANGES_PER_HOUR],
  "POST /v1/chats/:id/members": ["chat-change", CHAT_CHANGES_PER_HOUR],
  "DELETE /v1/chats/:id/members/:userId": ["chat-change", CHAT_CHANGES_PER_HOUR],
  "POST /v1/chats/:id/role": ["chat-change", CHAT_CHANGES_PER_HOUR],
  "PATCH /v1/chats/:id/settings": ["chat-settings", CHAT_SETTINGS_PER_HOUR],
};

/** A JSON body is small, so one still arriving after this is being held open. */
const BODY_DEADLINE_MS = 60_000;

export function registerLimits(app: FastifyInstance, ctx: AppContext): void {
  app.addHook("onRequest", async (req) => {
    // Media uploads are large and have already proved themselves with a signed URL.
    if (req.method === "PUT" && req.url.startsWith("/v1/media/")) return;
    const { headers } = req.raw;
    if (headers["content-length"] === undefined && !headers["transfer-encoding"]) return;

    const timer = setTimeout(() => req.raw.destroy(), BODY_DEADLINE_MS);
    const stop = () => clearTimeout(timer);
    req.raw.once("end", stop).once("close", stop);
  });

  app.addHook("preHandler", async (req) => {
    const header = req.headers.authorization;
    if (!header?.startsWith("Bearer ")) return;
    // Counted in Redis, which may be lost: these ceilings lapse while it is
    // away, and reading chats goes on without it.
    if (ctx.redis.status !== "ready") return;

    // An invalid token is the route's to refuse.
    const claims = await ctx.signer.verifyAccessToken(header.slice("Bearer ".length));
    if (!claims) return;
    await takeLimit(
      ctx.redis,
      [{ key: `http:${claims.sub}`, max: REQUESTS_PER_MINUTE, windowSeconds: 60 }],
      "too many requests; try again later",
    );

    const limit = ACCOUNT_LIMITS[`${req.method} ${req.routeOptions.url}`];
    if (!limit) return;
    await takeLimit(
      ctx.redis,
      [{ key: `${limit[0]}:${claims.sub}`, max: limit[1], windowSeconds: 3600 }],
      "too many changes; try again later",
    );
  });
}
