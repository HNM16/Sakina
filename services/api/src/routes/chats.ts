import type { FastifyInstance } from "fastify";
import { z } from "zod";
import {
  changesRepo,
  chatsRepo,
  cleanAbout,
  cleanTitle,
  DomainError,
  giveBackLimit,
  messagesRepo,
  photosRepo,
  publishFanout,
  takeLimit,
  takeMany,
  usersRepo,
  type FanoutEnvelope,
} from "@sakina/core";
import {
  AddMembersBody,
  ChatSettingsBody,
  CreateChatBody,
  HistoryQuery,
  SetPhotoBody,
  SetRoleBody,
  TypedUsername,
  UpdateChatBody,
  type ChatSummary,
  type MemberRole,
} from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

const ChatIdParams = z.object({ id: z.string().uuid() });

/** @names one account may ask for on channels, new ones and changed ones together. */
const CHANNEL_NAMES_PER_DAY = 20;
/**
 * People one account may reach first in a day: a new direct chat opened with
 * them, or their addition to a group or channel by someone who has no direct
 * chat with them and no group in common. Answering, opening a chat that exists
 * and adding people already known that way are not counted.
 */
const NEW_PEOPLE_PER_DAY = 20;

/** The title as it is stored, shown and checked. */
function titleOf(typed: string): string {
  const title = cleanTitle(typed);
  if (!title) throw new DomainError("bad_request", "a title cannot be empty");
  return title;
}

export function registerChatRoutes(app: FastifyInstance, ctx: AppContext): void {
  /**
   * Tell everyone who can see this chat that it changed.
   *
   * Called after every membership and title change. Without it, being added to
   * a group is invisible on a phone that is already connected — the chat list
   * only arrives in the `ready` frame at connect time, and a phone stays
   * connected for hours.
   *
   * Each recipient needs their own summary, because `role`, `can_post` and
   * `read_up_to_seq` differ per viewer. That is a set of queries per person,
   * which is why only MEMBER_PREVIEW_LIMIT of them are told.
   */
  async function announce(chatId: string, userIds: string[]): Promise<void> {
    // A channel broadcast to 40,000 subscribers is not worth 40,000 queries for
    // a title change. They will pick it up on their next sync, which for a
    // channel is exactly as timely as it needs to be.
    const recipients = userIds.slice(0, chatsRepo.MEMBER_PREVIEW_LIMIT);
    const envelopes: FanoutEnvelope[] = [];

    for (const userId of recipients) {
      const [summary] = await chatsRepo.listChatsForUser(ctx.db, userId, chatId);
      if (summary) envelopes.push({ user_ids: [userId], frame: { t: "chat", d: summary } });
    }

    await Promise.all(envelopes.map((e) => publishFanout(ctx.redis, e)));
  }

  async function announceRemoval(chatId: string, userIds: string[]): Promise<void> {
    await publishFanout(ctx.redis, {
      user_ids: userIds,
      frame: { t: "chat_removed", d: { chat_id: chatId } },
    });
  }

  /**
   * A service message in the thread — "X added Y", "X changed the title".
   *
   * Attributed to the person who did it, the same way Telegram does, because an
   * unattributed "someone was removed" is the kind of ambiguity that starts
   * arguments in a family group. Posted through the normal message path so it
   * gets a seq, syncs, and appears in history like anything else.
   */
  async function postSystemMessage(
    chatId: string,
    actorId: string,
    event: "chat_created" | "member_added" | "member_removed" | "title_changed",
    meta: Record<string, string>,
  ): Promise<void> {
    try {
      // A channel does not tell its audience who joined or was removed.
      const membership = event === "member_added" || event === "member_removed";
      if (membership && (await chatsRepo.getChatKind(ctx.db, chatId)) === "channel") return;

      const { message } = await messagesRepo.insertMessage(ctx.db, {
        chatId,
        senderId: actorId,
        clientId: crypto.randomUUID(),
        payload: { type: "system", event, meta },
      });
      const memberIds = await chatsRepo.getMemberIds(ctx.db, chatId, message.seq);
      await publishFanout(ctx.redis, {
        user_ids: memberIds,
        frame: { t: "message", d: message },
      });
    } catch (err) {
      // A service message is a nicety. Failing to write "X joined" must never
      // fail the join itself.
      app.log.warn({ err, chatId, event }, "system message failed");
    }
  }

  /** Every open channel takes a name out of the one set, so there is a daily number. */
  async function takeChannelName(userId: string): Promise<void> {
    await takeLimit(
      ctx.redis,
      [{ key: `channel-name:${userId}`, max: CHANNEL_NAMES_PER_DAY, windowSeconds: 86_400 }],
      "too many changes; try again later",
    );
  }

  /**
   * Takes `count` of the day's new people, or refuses them all, then does `work`.
   * A request that was wrong in itself, met a full group or another limit gives
   * them back, and so do those `reached` leaves out: the same person reached from
   * another phone at the same moment is one new person.
   */
  async function countingNewPeople<T>(
    userId: string,
    count: number,
    work: () => Promise<T>,
    reached: (done: T) => number = () => count,
  ): Promise<T> {
    const limit = { key: `new-people:${userId}`, max: NEW_PEOPLE_PER_DAY, windowSeconds: 86_400 };
    await takeMany(ctx.redis, limit, count, "too many new people; try again later");
    try {
      const done = await work();
      await giveBackLimit(ctx.redis, limit.key, count - reached(done));
      return done;
    } catch (err) {
      const back = ["conflict", "bad_request", "rate_limited"];
      if (err instanceof DomainError && back.includes(err.code)) {
        await giveBackLimit(ctx.redis, limit.key, count);
      }
      throw err;
    }
  }

  /** Throws unless the caller may administer this chat. */
  async function requireAdmin(
    chatId: string,
    userId: string,
  ): Promise<{ role: MemberRole; kind: "direct" | "group" | "channel" }> {
    const membership = await chatsRepo.getMembership(ctx.db, chatId, userId);
    if (!membership) throw new DomainError("forbidden", "not a member of this chat");
    if (membership.role === "member") {
      throw new DomainError("forbidden", "only admins can do that");
    }
    return membership;
  }

  app.get("/chats", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const chats = await chatsRepo.listChatsForUser(ctx.db, userId);
    return reply.send({ chats });
  });

  app.post("/chats", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const body = CreateChatBody.parse(req.body);
    const title = body.kind === "direct" ? "" : titleOf(body.title);
    const description =
      body.kind === "direct" ? undefined : (cleanAbout(body.description ?? "") ?? undefined);

    let chatId: string;
    let refused: string[] = [];
    switch (body.kind) {
      case "direct": {
        // Somebody already known through a group is new to a direct chat too.
        const isNew =
          body.peer_id.toLowerCase() !== userId &&
          !(await chatsRepo.findDirectChat(ctx.db, userId, body.peer_id)) &&
          (await usersRepo.findById(ctx.db, body.peer_id)) !== null;
        const count = isNew ? 1 : 0;
        ({ chatId } = await countingNewPeople(
          userId,
          count,
          () => chatsRepo.createDirectChat(ctx.db, userId, body.peer_id),
          (opened) => (opened.created ? count : 0),
        ));
        break;
      }
      case "group": {
        const strangers = await chatsRepo.strangersTo(ctx.db, userId, body.member_ids);
        ({ chatId, refused } = await countingNewPeople(userId, strangers.length, () =>
          chatsRepo.createGroupChat(ctx.db, userId, title, body.member_ids, description),
        ));
        break;
      }
      case "channel": {
        const strangers = await chatsRepo.strangersTo(ctx.db, userId, body.member_ids);
        ({ chatId, refused } = await countingNewPeople(userId, strangers.length, async () => {
          if (body.username) await takeChannelName(userId);
          return chatsRepo.createChannel(
            ctx.db,
            userId,
            { title, username: body.username, description, memberIds: body.member_ids },
            ctx.blockedWords,
          );
        }));
        break;
      }
    }

    const [chat] = await chatsRepo.listChatsForUser(ctx.db, userId, chatId);
    if (!chat) throw new DomainError("not_found", "chat not found after creation");

    if (body.kind !== "direct") {
      await postSystemMessage(chatId, userId, "chat_created", { title });
    }
    await announce(
      chatId,
      (await chatsRepo.getMemberIds(ctx.db, chatId)).filter((id) => id !== userId),
    );

    return reply.status(201).send({ ...chat, ...(refused.length > 0 ? { refused } : {}) });
  });

  /**
   * Join a public channel by its handle.
   *
   * The one place membership is self-service. A group needs an invitation; a
   * channel with a public username is, by definition, meant to be walked into.
   */
  app.post("/chats/join", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { username } = z.object({ username: TypedUsername }).parse(req.body);

    const found = await chatsRepo.findByUsername(ctx.db, username);
    if (!found) throw new DomainError("not_found", `no channel called @${username}`);
    if (found.kind !== "channel") {
      throw new DomainError("forbidden", "only channels can be joined by link");
    }

    await chatsRepo.addMembers(ctx.db, found.id, [userId], userId);

    const [chat] = await chatsRepo.listChatsForUser(ctx.db, userId, found.id);
    if (!chat) throw new DomainError("not_found", "chat not found after joining");
    return reply.status(200).send(chat);
  });

  app.patch("/chats/:id", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const patch = UpdateChatBody.parse(req.body);

    const membership = await requireAdmin(chatId, userId);
    if (membership.kind === "direct") {
      throw new DomainError("bad_request", "a direct chat has no title to change");
    }
    if (patch.username !== undefined && membership.kind !== "channel") {
      throw new DomainError("bad_request", "only a channel can have a public handle");
    }
    // A name given up stops working at once and is anyone's after thirty days,
    // so giving one up or changing it is the owner's call.
    if (patch.username !== undefined && membership.role !== "owner") {
      throw new DomainError("forbidden", "only the owner can change the public handle");
    }
    if (patch.new_members_see_history !== undefined) {
      if (membership.kind !== "group") {
        throw new DomainError("bad_request", "a channel is open to whoever joins it");
      }
      // It decides who reads what the others wrote.
      if (membership.role !== "owner") {
        throw new DomainError("forbidden", "only the owner can change what new members see");
      }
    }
    const title = patch.title === undefined ? undefined : titleOf(patch.title);
    const description =
      typeof patch.description === "string" ? cleanAbout(patch.description) : patch.description;
    if (patch.username) await takeChannelName(userId);

    await chatsRepo.updateChat(
      ctx.db,
      chatId,
      userId,
      {
        title,
        description,
        username: patch.username,
        newMembersSeeHistory: patch.new_members_see_history,
      },
      ctx.blockedWords,
    );

    if (title) {
      await postSystemMessage(chatId, userId, "title_changed", { title });
    }
    const memberIds = await chatsRepo.getMemberIds(ctx.db, chatId);
    await announce(chatId, memberIds);

    const [chat] = await chatsRepo.listChatsForUser(ctx.db, userId, chatId);
    return reply.send(chat);
  });

  /** Answers with the room as it is now, and tells its members of a change. */
  async function pictureChanged(
    chatId: string,
    userId: string,
    change: photosRepo.PhotoChange,
  ): Promise<ChatSummary> {
    if (change.changed) {
      const failed = (err: unknown) => app.log.warn({ err }, "could not finish a changed picture");
      // Saved by now, so a failure here is only logged.
      void changesRepo.removeDeletedFiles(ctx.db, ctx.storage, change.files).catch(failed);
      await announce(chatId, await chatsRepo.getMemberIds(ctx.db, chatId)).catch(failed);
    }
    const [chat] = await chatsRepo.listChatsForUser(ctx.db, userId, chatId);
    if (!chat) throw new DomainError("forbidden", "not a member of this chat");
    return chat;
  }

  app.put("/chats/:id/photo", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const { key } = SetPhotoBody.parse(req.body);
    await requireAdmin(chatId, userId);
    const change = await photosRepo.setPhoto(ctx.db, ctx.storage, userId, key, { chatId });
    return reply.send(await pictureChanged(chatId, userId, change));
  });

  app.delete("/chats/:id/photo", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    await requireAdmin(chatId, userId);
    const change = await photosRepo.removePhoto(ctx.db, { chatId }, userId);
    return reply.send(await pictureChanged(chatId, userId, change));
  });

  app.get("/chats/:id/members", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const membership = await chatsRepo.getMembership(ctx.db, chatId, userId);
    if (!membership) throw new DomainError("forbidden", "not a member of this chat");
    const query = z
      .object({
        limit: z.coerce.number().int().positive().max(200).default(100),
        offset: z.coerce.number().int().nonnegative().safe().default(0),
      })
      .parse(req.query);

    const result = await chatsRepo.listMembers(
      ctx.db,
      userId,
      chatId,
      query.limit,
      query.offset,
      chatsRepo.seesEveryone(membership.kind, membership.role) ? undefined : userId,
    );
    return reply.send(result);
  });

  app.post("/chats/:id/members", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const body = AddMembersBody.parse(req.body);

    const membership = await chatsRepo.getMembership(ctx.db, chatId, userId);
    if (!membership) throw new DomainError("forbidden", "not a member of this chat");
    if (membership.kind === "direct") {
      throw new DomainError("bad_request", "a direct chat has exactly two people");
    }
    // Any group member may add someone; a channel is an announcement surface and
    // its audience is the admins' business.
    if (membership.kind === "channel" && membership.role === "member") {
      throw new DomainError("forbidden", "only admins can add subscribers to a channel");
    }

    const strangers = await chatsRepo.strangersTo(ctx.db, userId, body.user_ids, chatId);
    const { added, refused } = await countingNewPeople(
      userId,
      strangers.length,
      () => chatsRepo.addMembers(ctx.db, chatId, body.user_ids, userId),
      (done) => strangers.filter((id) => [...done.added, ...done.refused].includes(id)).length,
    );
    if (added.length > 0) {
      await postSystemMessage(chatId, userId, "member_added", {
        count: String(added.length),
        first: added[0]!,
      });
      await announce(chatId, await chatsRepo.getMemberIds(ctx.db, chatId));
    }
    return reply.status(200).send({ added, ...(refused.length > 0 ? { refused } : {}) });
  });

  app.delete("/chats/:id/members/:userId", async (req, reply) => {
    const { userId: actorId } = await requireAuth(ctx, req);
    const params = z
      .object({ id: z.string().uuid(), userId: z.string().uuid() })
      .parse(req.params);

    const leaving = params.userId === actorId;
    const membership = leaving
      ? await chatsRepo.getMembership(ctx.db, params.id, actorId)
      : await requireAdmin(params.id, actorId);
    if (!membership) throw new DomainError("forbidden", "not a member of this chat");
    if (membership.kind === "direct") {
      throw new DomainError("bad_request", "a direct chat cannot be left");
    }
    if (!leaving) {
      const target = await chatsRepo.getMembership(ctx.db, params.id, params.userId);
      // Nothing to remove, so nothing to announce or write into the thread.
      if (!target) return reply.status(204).send();
      if (target.role === "owner") {
        throw new DomainError("forbidden", "the owner cannot be removed");
      }
      // Removing an admin takes their rights away, which is the owner's call.
      if (target.role === "admin" && membership.role !== "owner") {
        throw new DomainError("forbidden", "only the owner can remove an admin");
      }
    }

    // The service message goes first, while they are still a member and the
    // fan-out list still includes them: "you were removed" is information they
    // are entitled to see.
    await postSystemMessage(params.id, actorId, "member_removed", { user_id: params.userId });
    await chatsRepo.removeMember(ctx.db, params.id, params.userId);

    await announceRemoval(params.id, [params.userId]);
    await announce(params.id, await chatsRepo.getMemberIds(ctx.db, params.id));

    return reply.status(204).send();
  });

  app.post("/chats/:id/role", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const body = SetRoleBody.parse(req.body);

    const membership = await chatsRepo.getMembership(ctx.db, chatId, userId);
    // Promoting admins is the owner's call alone. An admin who can mint admins
    // can lock the owner out of their own channel.
    if (membership?.role !== "owner") {
      throw new DomainError("forbidden", "only the owner can change roles");
    }

    await chatsRepo.setMemberRole(ctx.db, chatId, body.user_id, body.role);
    await announce(chatId, [body.user_id]);
    return reply.status(204).send();
  });

  /**
   * Deep backfill. The socket handles the recent tail on reconnect; this is for
   * scroll-back and for clients that fell too far behind to catch up inline.
   */
  app.get("/chats/:id/messages", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);

    if (!(await chatsRepo.isMember(ctx.db, chatId, userId))) {
      throw new DomainError("forbidden", "not a member of this chat");
    }

    const query = HistoryQuery.parse(req.query);
    const result = await messagesRepo.getHistory(ctx.db, {
      chatId,
      viewerId: userId,
      afterSeq: query.after_seq,
      beforeSeq: query.before_seq,
      limit: query.limit,
    });

    return reply.send({
      chat_id: chatId,
      messages: result.messages,
      has_more: result.hasMore,
    });
  });

  /**
   * Mute, pin and archive belong to the member, not to the chat: only their own
   * devices hear of a change.
   */
  app.patch("/chats/:id/settings", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const patch = ChatSettingsBody.parse(req.body);

    await chatsRepo.setChatSettings(ctx.db, chatId, userId, patch);
    const [chat] = await chatsRepo.listChatsForUser(ctx.db, userId, chatId);
    if (!chat) throw new DomainError("forbidden", "not a member of this chat");
    // Saved by now, so a failure to announce it is only logged.
    void publishFanout(ctx.redis, {
      user_ids: [userId],
      frame: { t: "chat", d: chat },
      exclude_device_id: deviceId,
    }).catch((err: unknown) => app.log.warn({ err }, "could not announce a changed chat"));
    return reply.send(chat);
  });

  app.post("/chats/:id/read", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const { id: chatId } = ChatIdParams.parse(req.params);
    const body = z.object({ up_to_seq: z.number().int().nonnegative().safe() }).parse(req.body);

    if (!(await chatsRepo.isMember(ctx.db, chatId, userId))) {
      throw new DomainError("forbidden", "not a member of this chat");
    }

    const cursor = await chatsRepo.setReadCursor(ctx.db, chatId, userId, body.up_to_seq);
    // Only a cursor that moved is news, so saying it again tells nobody.
    if (cursor.moved) {
      void publishFanout(ctx.redis, {
        user_ids: await chatsRepo.readAudience(
          ctx.db,
          chatId,
          userId,
          cursor,
          chatsRepo.getMemberIds,
        ),
        frame: {
          t: "read",
          d: { chat_id: chatId.toLowerCase(), user_id: userId, up_to_seq: cursor.upToSeq },
        },
        exclude_device_id: deviceId,
      }).catch((err: unknown) => app.log.warn({ err }, "could not announce a read"));
    }
    return reply.status(204).send();
  });
}

export type { ChatSummary };
