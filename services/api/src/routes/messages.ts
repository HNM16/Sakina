import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { changesRepo, DomainError, publishFanout } from "@sakina/core";
import { ChangesQuery, DeleteMessageQuery, EditMessageBody } from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

const MessageParams = z.object({
  id: z.string().uuid().transform((id) => id.toLowerCase()),
  seq: z.coerce.number().int().positive().safe(),
});

/** How often the files of deleted messages are looked at again. */
const FILE_SWEEP_MS = 10 * 60_000;

export function registerMessageRoutes(app: FastifyInstance, ctx: AppContext): void {
  /** What is saved is saved: a failure of what follows is only logged. */
  function after(work: Promise<unknown>): void {
    void work.catch((err: unknown) => app.log.warn({ err }, "could not follow up a changed message"));
  }

  app.patch("/chats/:id/messages/:seq", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const { id: chatId, seq } = MessageParams.parse(req.params);
    const { text } = EditMessageBody.parse(req.body);

    const result = await changesRepo.editMessage(ctx.db, { chatId, seq, userId }, text);
    if (result.changed) {
      after(changesRepo.announceChange(ctx.db, ctx.redis, result.message, deviceId));
    }
    return reply.send({ message: result.message });
  });

  app.delete("/chats/:id/messages/:seq", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const { id: chatId, seq } = MessageParams.parse(req.params);
    const query = DeleteMessageQuery.parse(req.query);
    const ref = { chatId, seq, userId };

    if (query.for === "me") {
      const { message, hideSeq, changed } = await changesRepo.deleteForMe(ctx.db, ref);
      if (changed) {
        after(
          publishFanout(ctx.redis, {
            user_ids: [userId],
            frame: { t: "changed", d: { message, hide_seq: hideSeq } },
            exclude_device_id: deviceId,
          }),
        );
      }
      return reply.send({ message, hide_seq: hideSeq });
    }

    const result = await changesRepo.deleteForEveryone(ctx.db, ref);
    if (result.changed) {
      after(changesRepo.announceChange(ctx.db, ctx.redis, result.message, deviceId));
      after(changesRepo.removeDeletedFiles(ctx.db, ctx.storage, result.files));
    }
    return reply.send({ message: result.message });
  });

  /** For paging through what `sync` cut short, or for a phone without a socket. */
  app.get("/chats/:id/changes", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const chatId = z.string().uuid().parse((req.params as { id: string }).id).toLowerCase();
    const query = ChangesQuery.parse(req.query);

    const state = await changesRepo.changeState(ctx.db, chatId, userId);
    if (!state) throw new DomainError("forbidden", "not a member of this chat");

    const result = await changesRepo.getChanges(ctx.db, {
      chatId,
      userId,
      state,
      afterChange: query.change_seq,
      afterHide: query.hide_seq,
      upToSeq: query.up_to_seq,
    });
    return reply.send({ chat_id: chatId, ...result });
  });

  // A file a report held, or one storage could not remove, goes at a later look.
  let sweeping: Promise<void> | null = null;
  const sweep = () => {
    sweeping ??= changesRepo
      .removeDeletedFiles(ctx.db, ctx.storage)
      .catch((err: unknown) => app.log.warn({ err }, "could not remove deleted files"))
      .finally(() => {
        sweeping = null;
      });
  };
  let timer: NodeJS.Timeout | undefined;
  app.addHook("onReady", async () => {
    sweep();
    timer = setInterval(sweep, FILE_SWEEP_MS);
    timer.unref();
  });
  app.addHook("preClose", async () => {
    clearInterval(timer);
    await sweeping;
  });
}
