import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { chatsRepo, DomainError, namesRepo, peopleRepo, takeLimit } from "@sakina/core";
import { NameStatusQuery, TypedUsername } from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

const STATUS_PER_HOUR = 300;
/** Looking someone up by @name and opening a link spend the same allowance. */
const FINDS_PER_HOUR = 200;
const FINDS_PER_DAY = 1000;

/** One answer for everything that is not to be found, whatever the reason. */
function notFound(): DomainError {
  return new DomainError("not_found", "not found");
}

/** Finding one person or channel. Nothing here returns a list. */
export function registerPeopleRoutes(app: FastifyInstance, ctx: AppContext): void {
  async function takeFind(userId: string): Promise<void> {
    await takeLimit(
      ctx.redis,
      [
        { key: `find:hour:${userId}`, max: FINDS_PER_HOUR, windowSeconds: 3600 },
        { key: `find:day:${userId}`, max: FINDS_PER_DAY, windowSeconds: 86_400 },
      ],
      "too many searches; try again later",
    );
  }

  app.get("/names/:username/status", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    await takeLimit(
      ctx.redis,
      [{ key: `name-status:${userId}`, max: STATUS_PER_HOUR, windowSeconds: 3600 }],
      "too many checks; try again later",
    );
    const { username } = z.object({ username: TypedUsername }).parse(req.params);
    const { chat_id: chatId } = NameStatusQuery.parse(req.query);

    let holder: namesRepo.NameHolder = { userId };
    if (chatId !== undefined) {
      const membership = await chatsRepo.getMembership(ctx.db, chatId, userId);
      // Only the owner may change it, so "free" would be untrue for an admin.
      if (membership?.kind !== "channel" || membership.role !== "owner") {
        throw new DomainError("forbidden", "only the owner can change the public handle");
      }
      holder = { chatId, by: userId };
    }

    const status = await namesRepo.nameStatus(ctx.db, username, holder, ctx.blockedWords);
    return reply.send({ username, status });
  });

  app.get("/names/:username", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    await takeFind(userId);
    const name = TypedUsername.safeParse((req.params as { username: string }).username);
    if (!name.success) throw notFound();

    const user = await peopleRepo.cardByName(ctx.db, name.data, userId);
    if (user) return reply.send({ kind: "person", user });
    const chat = await peopleRepo.channelByName(ctx.db, name.data);
    if (chat) return reply.send({ kind: "channel", chat });
    throw notFound();
  });

  app.get("/links/:token", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    await takeFind(userId);
    const { token } = req.params as { token: string };
    // Only base64url can be a token.
    if (!/^[A-Za-z0-9_-]+$/.test(token)) throw notFound();
    const user = await peopleRepo.cardByToken(ctx.db, token, userId);
    if (!user) throw notFound();
    return reply.send({ kind: "person", user });
  });

  app.get("/people/:id", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const params = z.object({ id: z.string().uuid() }).safeParse(req.params);
    const card = params.success
      ? await peopleRepo.cardShownTo(ctx.db, userId, params.data.id)
      : null;
    if (!card) throw notFound();
    return reply.send(card);
  });
}
