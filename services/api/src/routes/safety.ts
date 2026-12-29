import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import {
  blocksRepo,
  chatsRepo,
  publishFanout,
  reportsRepo,
  takeLimit,
} from "@sakina/core";
import { BlockListQuery, ReportBody } from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

const REPORTS_PER_HOUR = 20;
const REPORTS_PER_DAY = 50;

const UserIdParams = z.object({ userId: z.string().uuid() });

/** Blocking a person, and telling the team about a person, a room or a message. */
export function registerSafetyRoutes(app: FastifyInstance, ctx: AppContext): void {
  /**
   * Sends the direct chat again to the blocker's own devices, with or without
   * `blocked`. The other person is sent nothing. The block is saved by now, so a
   * failure here is only logged.
   */
  async function announce(blockerId: string, otherId: string): Promise<void> {
    const failed = (err: unknown) => app.log.warn({ err }, "could not announce a block");
    try {
      const chatId = await chatsRepo.findDirectChat(ctx.db, blockerId, otherId);
      if (!chatId) return;
      const [summary] = await chatsRepo.listChatsForUser(ctx.db, blockerId, chatId);
      if (!summary) return;
      void publishFanout(ctx.redis, {
        user_ids: [blockerId],
        frame: { t: "chat", d: summary },
      }).catch(failed);
    } catch (err) {
      failed(err);
    }
  }

  async function change(req: FastifyRequest, apply: typeof blocksRepo.addBlock): Promise<void> {
    const { userId } = await requireAuth(ctx, req);
    const { userId: otherId } = UserIdParams.parse(req.params);
    await apply(ctx.db, userId, otherId);
    await announce(userId, otherId);
  }

  app.put("/blocks/:userId", async (req, reply) => {
    await change(req, blocksRepo.addBlock);
    return reply.status(204).send();
  });

  app.delete("/blocks/:userId", async (req, reply) => {
    await change(req, blocksRepo.removeBlock);
    return reply.status(204).send();
  });

  app.get("/blocks", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { limit, offset } = BlockListQuery.parse(req.query);
    return reply.send(await blocksRepo.listBlocks(ctx.db, userId, limit, offset));
  });

  /** What the team has answered to the caller's own reports. */
  app.get("/reports", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    return reply.send({ reports: await reportsRepo.listAnswers(ctx.db, userId) });
  });

  app.post("/reports", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    await takeLimit(
      ctx.redis,
      [
        { key: `report:hour:${userId}`, max: REPORTS_PER_HOUR, windowSeconds: 3600 },
        { key: `report:day:${userId}`, max: REPORTS_PER_DAY, windowSeconds: 86_400 },
      ],
      "too many reports; try again later",
    );
    const { reason, target } = ReportBody.parse(req.body);
    const { id } = await reportsRepo.fileReport(ctx.db, userId, target, reason);
    // That one arrived, never what is in it.
    if (id) app.log.info({ reportId: id, reason }, "report received");
    return reply.status(id ? 201 : 200).send({ received: true });
  });
}
