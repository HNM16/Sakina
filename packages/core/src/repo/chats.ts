import { and, asc, eq, gt, inArray, isNull, lt, or, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chatMembers, chats, users } from "@sakina/db";
import type {
  ChatSummary,
  MemberRole,
  Message,
  MessagePayload,
  PublicUser,
} from "@sakina/protocol";
import { DomainError } from "../errors.js";
import type { BlockedWords } from "../words.js";
import {
  assertMayOpenDirectChat,
  blockersOf,
  directChatsBlockedBy,
  isBlockedInChat,
  lockPair,
} from "./blocks.js";
import { toWireMessage } from "./messages.js";
import { setName } from "./names.js";
import { visiblePhotos } from "./photos.js";
import { toPublicUser, type AccountTx } from "./users.js";

export async function isMember(db: Database, chatId: string, userId: string): Promise<boolean> {
  const rows = await db
    .select({ userId: chatMembers.userId })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
      ),
    )
    .limit(1);
  return rows.length > 0;
}

/** Whether a room this person was in has been taken down by the team. */
export async function wasTakenDown(db: Database, chatId: string, userId: string): Promise<boolean> {
  const [row] = await db
    .select({ takenDownAt: chats.takenDownAt })
    .from(chatMembers)
    .innerJoin(chats, eq(chats.id, chatMembers.chatId))
    .where(and(eq(chatMembers.chatId, chatId), eq(chatMembers.userId, userId)));
  return row?.takenDownAt != null;
}

/**
 * How many members a chat list response will carry per chat.
 *
 * A broadcast with 40,000 subscribers would put 40,000 user rows into every
 * chat-list response for every subscriber. The list carries a sample and the
 * true count; the full member list is its own paginated endpoint when someone
 * actually asks.
 */
export const MEMBER_PREVIEW_LIMIT = 64;

/** How many people a group holds. A channel has no limit. */
export const GROUP_MEMBER_LIMIT = 1000;

function groupIsFull(): DomainError {
  return new DomainError("conflict", `a group holds at most ${GROUP_MEMBER_LIMIT} people`);
}

/**
 * Who may post.
 *
 * In a direct chat and a group, everyone who is still a member. In a channel,
 * only owners and admins — that restriction IS the difference between a channel
 * and a group, so it lives here rather than in a route, and both the HTTP path
 * and the gateway call it.
 */
export function canPost(kind: "direct" | "group" | "channel", role: MemberRole): boolean {
  if (kind !== "channel") return true;
  return role === "owner" || role === "admin";
}

/**
 * The membership row, or null. One query, used by every permission check.
 *
 * Returns the role too, because every caller that needs to know "is this person
 * in this chat" also needs to know "and may they do this", and asking twice is
 * two round trips for one decision.
 */
export async function getMembership(
  db: Database,
  chatId: string,
  userId: string,
): Promise<{ role: MemberRole; kind: "direct" | "group" | "channel" } | null> {
  const rows = await db
    .select({ role: chatMembers.role, kind: chats.kind })
    .from(chatMembers)
    .innerJoin(chats, eq(chats.id, chatMembers.chatId))
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
      ),
    )
    .limit(1);
  const row = rows[0];
  return row ? { role: row.role, kind: row.kind } : null;
}

/**
 * A channel's subscribers are not shown to each other. Its owner and admins see
 * everyone; a subscriber sees the people who run it, and themselves. Counts stay
 * exact either way.
 */
export function seesEveryone(kind: "direct" | "group" | "channel", role: MemberRole): boolean {
  return kind !== "channel" || role !== "member";
}

/** The owner and admins of a chat. */
export async function getAdminIds(db: Database, chatId: string): Promise<string[]> {
  const rows = await db
    .select({ userId: chatMembers.userId })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        isNull(chatMembers.leftAt),
        inArray(chatMembers.role, ["owner", "admin"]),
      ),
    );
  return rows.map((r) => r.userId);
}

/** A chat's kind never changes, so it is remembered for the life of the process. */
const kindCache = new Map<string, "direct" | "group" | "channel">();

export async function getChatKind(
  db: Database,
  chatId: string,
): Promise<"direct" | "group" | "channel" | null> {
  const hit = kindCache.get(chatId);
  if (hit) return hit;

  const rows = await db.select({ kind: chats.kind }).from(chats).where(eq(chats.id, chatId)).limit(1);
  const kind = rows[0]?.kind ?? null;
  if (kind) {
    if (kindCache.size >= MEMBER_CACHE_MAX) kindCache.clear();
    kindCache.set(chatId, kind);
  }
  return kind;
}

/** Throws unless the user is a member AND allowed to post. */
export async function assertCanPost(
  db: Database,
  chatId: string,
  userId: string,
): Promise<void> {
  const membership = await getMembership(db, chatId, userId);
  if (!membership) {
    throw new DomainError("forbidden", "sender is not a member of this chat");
  }
  if (!canPost(membership.kind, membership.role)) {
    throw new DomainError("forbidden", "only admins can post in this channel");
  }
  if (membership.kind === "direct" && (await isBlockedInChat(db, chatId, userId))) {
    throw new DomainError("forbidden", "this message cannot be sent");
  }
}

/**
 * Which of these are new to `userId`: an account that is not theirs, with no
 * direct chat with them and no group they are both in, and not already in
 * `intoChatId`. Each comes once; an id no account has is left out.
 */
export async function strangersTo(
  db: Database,
  userId: string,
  ids: string[],
  intoChatId?: string,
): Promise<string[]> {
  const others = distinct(ids).filter((id) => id !== userId.toLowerCase());
  if (others.length === 0) return [];
  const rows = await db
    .select({ id: users.id })
    .from(users)
    .where(
      and(
        inArray(users.id, others),
        sql`NOT EXISTS (
          SELECT 1 FROM chat_members AS theirs
          JOIN chats AS c ON c.id = theirs.chat_id
          JOIN chat_members AS mine ON mine.chat_id = theirs.chat_id AND mine.user_id = ${userId}
          WHERE theirs.user_id = users.id
            AND (c.kind = 'direct'
              OR (c.kind = 'group' AND theirs.left_at IS NULL AND mine.left_at IS NULL)))`,
        intoChatId === undefined
          ? undefined
          : sql`NOT EXISTS (
              SELECT 1 FROM chat_members AS there
              WHERE there.chat_id = ${intoChatId} AND there.user_id = users.id
                AND there.left_at IS NULL)`,
      ),
    );
  return rows.map((r) => r.id);
}

/**
 * Who is in this chat. With `seq`, those of them who are shown that message:
 * somebody added after it was written may not be.
 */
export async function getMemberIds(
  db: Database,
  chatId: string,
  seq?: number,
): Promise<string[]> {
  const rows = await db
    .select({ userId: chatMembers.userId })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        isNull(chatMembers.leftAt),
        seq === undefined ? undefined : lt(chatMembers.historyAfterSeq, seq),
      ),
    );
  return rows.map((r) => r.userId);
}

/** `created` is false when the two had a chat already, also one opened this moment. */
export async function createDirectChat(
  db: Database,
  userId: string,
  peerId: string,
): Promise<{ chatId: string; created: boolean }> {
  if (userId.toLowerCase() === peerId.toLowerCase()) {
    throw new DomainError("bad_request", "cannot open a direct chat with yourself");
  }

  const peer = await db.select({ id: users.id }).from(users).where(eq(users.id, peerId)).limit(1);
  if (!peer[0]) throw new DomainError("not_found", "peer not found");

  // Direct chats are unique per pair — reopening one must return the existing
  // thread, not fork the history.
  const existing = await findDirectChat(db, userId, peerId);
  if (existing) return { chatId: existing, created: false };

  return db.transaction(async (tx) => {
    // One opener at a time per pair, whichever side asks: the lock is held until
    // commit, and the second look happens under it.
    await lockPair(tx, userId, peerId);
    const opened = await findDirectChat(tx, userId, peerId);
    if (opened) return { chatId: opened, created: false };
    // A chat that exists is still opened; a new one is not made across a block.
    await assertMayOpenDirectChat(tx, userId, peerId);

    const created = await tx
      .insert(chats)
      .values({ kind: "direct", createdBy: userId })
      .returning({ id: chats.id });

    const chatId = created[0]?.id;
    if (!chatId) throw new DomainError("conflict", "chat insert returned no row");

    await tx.insert(chatMembers).values([
      { chatId, userId, role: "member" },
      { chatId, userId: peerId, role: "member" },
    ]);

    return { chatId, created: true };
  });
}

export async function findDirectChat(
  db: Pick<Database, "select">,
  userId: string,
  peerId: string,
): Promise<string | null> {
  const mine = await db
    .select({ chatId: chatMembers.chatId })
    .from(chatMembers)
    .innerJoin(chats, eq(chats.id, chatMembers.chatId))
    .where(and(eq(chatMembers.userId, userId), eq(chats.kind, "direct")));

  if (mine.length === 0) return null;

  const theirs = await db
    .select({ chatId: chatMembers.chatId })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.userId, peerId),
        inArray(
          chatMembers.chatId,
          mine.map((m) => m.chatId),
        ),
      ),
    )
    .limit(1);

  return theirs[0]?.chatId ?? null;
}

/** A new room, and who of those asked for was left out of it. */
export interface CreatedChat {
  chatId: string;
  refused: string[];
}

export async function createGroupChat(
  db: Database,
  creatorId: string,
  title: string,
  memberIds: string[],
  description?: string,
): Promise<CreatedChat> {
  return createMultiChat(db, {
    kind: "group",
    creatorId,
    title,
    memberIds,
    description,
  });
}

/**
 * A channel: one-to-many, where only owners and admins post.
 *
 * Structurally a chat like any other — same seq allocator, same fan-out, same
 * sync — because the whole point of the design in docs/PROTOCOL.md is that new
 * chat shapes are not new subsystems. What makes it a channel is one predicate,
 * [canPost], and the fact that joining does not require an invitation when it
 * has a public username.
 */
export async function createChannel(
  db: Database,
  creatorId: string,
  input: { title: string; username?: string; description?: string; memberIds?: string[] },
  words: BlockedWords,
): Promise<CreatedChat> {
  // A channel with a public name is open to anybody, and so is its title.
  if (input.username) words.assertAllowed(input.title);
  return createMultiChat(db, {
    kind: "channel",
    creatorId,
    title: input.title,
    memberIds: input.memberIds ?? [],
    description: input.description,
    username: input.username,
    words,
  });
}

async function createMultiChat(
  db: Database,
  input: {
    kind: "group" | "channel";
    creatorId: string;
    title: string;
    memberIds: string[];
    description?: string;
    username?: string;
    /** Needed with `username`. */
    words?: BlockedWords;
  },
): Promise<CreatedChat> {
  const unique = distinct([input.creatorId, ...input.memberIds]);
  if (input.kind === "group" && unique.length > GROUP_MEMBER_LIMIT) throw groupIsFull();

  // Every id has to be a real user. Without this an invented uuid becomes a
  // silent foreign-key error halfway through the transaction, and the caller
  // sees "conflict" instead of "that person does not exist".
  const known = await db
    .select({ id: users.id })
    .from(users)
    .where(inArray(users.id, unique));
  if (known.length !== unique.length) {
    const found = new Set(known.map((u) => u.id));
    const missing = unique.filter((id) => !found.has(id));
    throw new DomainError("bad_request", `unknown user: ${missing[0]}`);
  }

  return db.transaction(async (tx) => {
    const blockers = await blockersOf(tx, input.creatorId, unique);
    const members = unique.filter((id) => !blockers.has(id));
    if (input.kind === "group" && blockers.size > 0 && members.length === 1) {
      throw new DomainError("forbidden", "nobody could be added");
    }

    const created = await tx
      .insert(chats)
      .values({
        kind: input.kind,
        title: input.title,
        description: input.description ?? null,
        createdBy: input.creatorId,
      })
      .returning({ id: chats.id });

    const chatId = created[0]?.id;
    if (!chatId) throw new DomainError("conflict", "chat insert returned no row");

    await tx.insert(chatMembers).values(
      members.map((userId) => ({
        chatId,
        userId,
        role: userId === input.creatorId ? ("owner" as const) : ("member" as const),
        addedBy: input.creatorId,
      })),
    );

    // A refused name undoes the chat with it.
    if (input.username) {
      await setName(tx, { chatId, by: input.creatorId }, input.username, input.words!);
    }

    return { chatId, refused: [...blockers] };
  });
}

/** Ids as the database writes them, each once, however they were typed. */
function distinct(ids: string[]): string[] {
  return [...new Set(ids.map((id) => id.toLowerCase()))];
}

/**
 * Add people to a group or channel.
 *
 * Rejoining is an update, not an insert: someone who left and comes back has a
 * row already, and the primary key is (chat_id, user_id). Whoever joins or
 * comes back starts at the end of the history, so none of it is unread; one who
 * is already in keeps their place. Someone who comes back keeps their mute, and
 * loses their pin and their place in the archive. Admin rights do not come back
 * with them: only the owner grants those. An owner who left returns as the owner.
 *
 * In a group whose owner has not opened its history to new members, whoever joins
 * or comes back is shown only what is written from then on.
 *
 * Someone who has blocked `addedBy` is left out, and named in `refused`. One who
 * is already in stays, and is not named.
 */
export async function addMembers(
  db: Database,
  chatId: string,
  userIds: string[],
  addedBy: string,
): Promise<{ added: string[]; refused: string[] }> {
  const unique = distinct(userIds);
  if (unique.length === 0) return { added: [], refused: [] };

  const known = await db.select({ id: users.id }).from(users).where(inArray(users.id, unique));
  if (known.length !== unique.length) {
    const found = new Set(known.map((u) => u.id));
    throw new DomainError("bad_request", `unknown user: ${unique.find((id) => !found.has(id))}`);
  }

  const kind = await getChatKind(db, chatId);
  const outcome = await db.transaction(async (tx) => {
    const blockers = await blockersOf(tx, addedBy, unique);
    const invited = unique.filter((id) => !blockers.has(id));
    let refused: string[] = [];
    if (blockers.size > 0) {
      const present = await tx
        .select({ userId: chatMembers.userId })
        .from(chatMembers)
        .where(
          and(
            eq(chatMembers.chatId, chatId),
            inArray(chatMembers.userId, [...blockers]),
            isNull(chatMembers.leftAt),
          ),
        );
      const already = new Set(present.map((m) => m.userId));
      refused = [...blockers].filter((id) => !already.has(id));
    }
    if (invited.length === 0) return { added: [], refused };

    // Held until the commit, so a room is not taken down underneath. In a group
    // also one addition at a time: the count below is still true when the rows
    // are written. In a channel posts do not wait for those who join.
    const [room] = await tx
      .select({ takenDownAt: chats.takenDownAt, open: chats.newMembersSeeHistory })
      .from(chats)
      .where(eq(chats.id, chatId))
      .for(kind === "group" ? "no key update" : "key share");
    if (room?.takenDownAt) throw new DomainError("not_found", "chat not found");

    if (kind === "group") {
      const [counted] = await tx
        .select({
          present: sql<number>`count(*)::int`,
          already: sql<number>`count(*) FILTER (WHERE ${inArray(chatMembers.userId, invited)})::int`,
        })
        .from(chatMembers)
        .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt)));
      // Someone who is already in takes no new place.
      const newcomers = invited.length - (counted?.already ?? 0);
      if (newcomers > 0 && (counted?.present ?? 0) + newcomers > GROUP_MEMBER_LIMIT) {
        throw groupIsFull();
      }
    }

    const end = sql`(SELECT ${chats.lastSeq} FROM ${chats} WHERE ${chats.id} = ${chatId})`;
    // What is written in a channel is for whoever comes to it.
    const seesAll = kind !== "group" || room?.open === true;
    const rows = await tx
      .insert(chatMembers)
      .values(
        invited.map((userId) => ({
          chatId,
          userId,
          role: "member" as const,
          readUpToSeq: end,
          joinedSeq: end,
          historyAfterSeq: seesAll ? 0 : end,
          addedBy,
        })),
      )
      .onConflictDoUpdate({
        target: [chatMembers.chatId, chatMembers.userId],
        set: {
          leftAt: null,
          readUpToSeq: sql`excluded.read_up_to_seq`,
          joinedSeq: sql`excluded.joined_seq`,
          historyAfterSeq: sql`excluded.history_after_seq`,
          addedBy: sql`excluded.added_by`,
          pinnedAt: null,
          archivedSeq: null,
          role: sql`CASE WHEN ${chatMembers.role} = 'owner' THEN ${chatMembers.role} ELSE 'member'::member_role END`,
        },
        // Only resurrect rows that are actually gone; re-adding a current member
        // must not quietly reset anything about them.
        setWhere: sql`${chatMembers.leftAt} IS NOT NULL`,
      })
      .returning({ userId: chatMembers.userId });
    return { added: rows.map((r) => r.userId), refused };
  });

  invalidateMemberCache(chatId);
  return outcome;
}

/**
 * Remove someone, or leave.
 *
 * A tombstone rather than a delete: history stays attributable, the read cursor
 * survives a rejoin, and "X left" remains true afterwards. Deleting the row
 * would orphan every message they sent.
 */
export async function removeMember(
  db: Database,
  chatId: string,
  userId: string,
): Promise<void> {
  await db
    .update(chatMembers)
    .set({ leftAt: new Date() })
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
      ),
    );
  invalidateMemberCache(chatId);
}

export async function setMemberRole(
  db: Database,
  chatId: string,
  userId: string,
  role: "admin" | "member",
): Promise<void> {
  const rows = await db
    .update(chatMembers)
    .set({ role })
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
        // The owner is not demotable by this path. Handing over a channel is a
        // separate, deliberate act, not a side effect of tidying up admins.
        sql`${chatMembers.role} <> 'owner'`,
      ),
    )
    .returning({ userId: chatMembers.userId });

  if (rows.length === 0) {
    throw new DomainError("bad_request", "that person is not a member, or is the owner");
  }
}

export async function updateChat(
  db: Database,
  chatId: string,
  userId: string,
  patch: {
    title?: string;
    description?: string | null;
    username?: string | null;
    newMembersSeeHistory?: boolean;
  },
  words: BlockedWords,
): Promise<void> {
  const values: Partial<typeof chats.$inferInsert> = {};
  if (patch.title !== undefined) values.title = patch.title;
  if (patch.description !== undefined) values.description = patch.description;
  if (patch.newMembersSeeHistory !== undefined) {
    values.newMembersSeeHistory = patch.newMembersSeeHistory;
  }

  await db.transaction(async (tx) => {
    // The room first: one being taken down waits for this, or this for it.
    const [room] = await tx
      .select({ takenDownAt: chats.takenDownAt })
      .from(chats)
      .where(eq(chats.id, chatId))
      .for("update");
    if (!room || room.takenDownAt) throw new DomainError("not_found", "chat not found");
    if (patch.title !== undefined || patch.username) {
      await assertTitleAllowed(tx, chatId, patch, words);
    }
    if (Object.keys(values).length > 0) {
      await tx.update(chats).set(values).where(eq(chats.id, chatId));
    }
    if (patch.username !== undefined) {
      await setName(tx, { chatId, by: userId }, patch.username, words);
    }
  });
}

/**
 * The title of a channel with a public name is checked when it is new, and when
 * a private channel is given a public name. A saved one is not checked again.
 * The caller holds the row, so title and name cannot change past each other.
 */
async function assertTitleAllowed(
  tx: AccountTx,
  chatId: string,
  patch: { title?: string; username?: string | null },
  words: BlockedWords,
): Promise<void> {
  const [chat] = await tx
    .select({ kind: chats.kind, title: chats.title, username: chats.username })
    .from(chats)
    .where(eq(chats.id, chatId));
  if (chat?.kind !== "channel") return;
  const publicName = patch.username === undefined ? chat.username : patch.username;
  if (publicName === null) return;
  const title = patch.title ?? chat.title ?? "";
  if (title !== chat.title || chat.username === null) words.assertAllowed(title);
}

/** Look a channel up by its public handle, for joining from a link. */
export async function findByUsername(
  db: Database,
  username: string,
): Promise<{ id: string; kind: "direct" | "group" | "channel" } | null> {
  const rows = await db
    .select({ id: chats.id, kind: chats.kind })
    .from(chats)
    .where(and(eq(chats.username, username.toLowerCase()), isNull(chats.takenDownAt)))
    .limit(1);
  return rows[0] ?? null;
}

export interface ReadCursor {
  upToSeq: number;
  /** The chat's last message when this member joined. */
  joinedSeq: number;
  /** False when this call left the cursor where it was. */
  moved: boolean;
}

export async function setReadCursor(
  db: Database,
  chatId: string,
  userId: string,
  upToSeq: number,
): Promise<ReadCursor> {
  // Written only when it goes forward: an out-of-order receipt from a slow
  // device must never walk the read position backwards. LEAST keeps it inside
  // the chat: nothing that has not been written yet can have been read.
  const asked = Math.min(upToSeq, Number.MAX_SAFE_INTEGER);
  const reach = sql`LEAST(${asked}::bigint, (SELECT ${chats.lastSeq} FROM ${chats} WHERE ${chats.id} = ${chatId}))`;
  const mine = and(eq(chatMembers.chatId, chatId), eq(chatMembers.userId, userId));
  const columns = { readUpToSeq: chatMembers.readUpToSeq, joinedSeq: chatMembers.joinedSeq };

  const [moved] = await db
    .update(chatMembers)
    .set({ readUpToSeq: reach })
    .where(and(mine, sql`${chatMembers.readUpToSeq} < ${reach}`))
    .returning(columns);
  const [row] = moved ? [moved] : await db.select(columns).from(chatMembers).where(mine);
  return {
    upToSeq: Number(row?.readUpToSeq ?? 0),
    joinedSeq: Number(row?.joinedSeq ?? 0),
    moved: moved !== undefined,
  };
}

/**
 * Who hears a `read` of `readerId`, over the socket and over HTTP alike. In a
 * channel the people who run it and the reader's other devices, never other
 * subscribers; elsewhere everyone in the chat. A cursor that has not passed where
 * its owner joined is nobody else's news.
 *
 * `membersOf` is the cached list for the gateway, which is told when to drop it.
 * A process that is not told asks the database.
 */
export async function readAudience(
  db: Database,
  chatId: string,
  readerId: string,
  cursor: ReadCursor,
  membersOf: typeof getMemberIds = getMemberIdsCached,
): Promise<string[]> {
  if (cursor.upToSeq <= cursor.joinedSeq) return [readerId];
  if ((await getChatKind(db, chatId)) === "channel") {
    return [...new Set([...(await getAdminIds(db, chatId)), readerId])];
  }
  return membersOf(db, chatId);
}

// ---------------------------------------------------------------------------
// A member's own settings
// ---------------------------------------------------------------------------

/** Muting has no length, so it is stored as a date no clock will reach. */
const MUTED_FOREVER = new Date("9999-12-31T00:00:00Z");

function isMuted(mutedUntil: Date | null, now: Date): boolean {
  return mutedUntil !== null && mutedUntil > now;
}

/**
 * A chat put in the archive stays there while it is muted, or until a message
 * arrives after the one it was put away at. Nothing is written per message.
 */
function isArchived(archivedSeq: number | null, lastSeq: number, muted: boolean): boolean {
  return archivedSeq !== null && (muted || lastSeq <= archivedSeq);
}

/**
 * Mutes, pins and archives a chat for one member. What is left out stays as it
 * is. Throws unless they are in the chat.
 */
export async function setChatSettings(
  db: Database,
  chatId: string,
  userId: string,
  patch: { muted?: boolean | undefined; pinned?: boolean | undefined; archived?: boolean | undefined },
): Promise<void> {
  await db.transaction(async (tx) => {
    const mine = and(eq(chatMembers.chatId, chatId), eq(chatMembers.userId, userId));
    // One change at a time: each is worked out from what the last one left.
    const [row] = await tx
      .select({
        mutedUntil: chatMembers.mutedUntil,
        pinnedAt: chatMembers.pinnedAt,
        archivedSeq: chatMembers.archivedSeq,
      })
      .from(chatMembers)
      .where(and(mine, isNull(chatMembers.leftAt)))
      .for("no key update");
    if (!row) throw new DomainError("forbidden", "not a member of this chat");
    const [chat] = await tx.select({ lastSeq: chats.lastSeq }).from(chats).where(eq(chats.id, chatId));
    const lastSeq = Number(chat?.lastSeq ?? 0);

    const now = new Date();
    const wasMuted = isMuted(row.mutedUntil, now);
    let { archivedSeq, mutedUntil, pinnedAt } = row;

    if (patch.muted !== undefined && patch.muted !== wasMuted) {
      // A chat that is in the archive is counted from here on, so unmuting it
      // leaves it there until the next message. One that has come back stays back.
      archivedSeq = isArchived(archivedSeq, lastSeq, wasMuted) ? lastSeq : null;
      mutedUntil = patch.muted ? MUTED_FOREVER : null;
    }
    if (patch.archived !== undefined) archivedSeq = patch.archived ? lastSeq : null;
    if (patch.pinned !== undefined) pinnedAt = patch.pinned ? (pinnedAt ?? now) : null;

    await tx.update(chatMembers).set({ mutedUntil, pinnedAt, archivedSeq }).where(mine);
  });
}

/** Which of these people have this chat muted right now. */
export async function mutedMemberIds(
  db: Database,
  chatId: string,
  userIds: string[],
): Promise<Set<string>> {
  if (userIds.length === 0) return new Set();
  const rows = await db
    .select({ userId: chatMembers.userId })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        inArray(chatMembers.userId, userIds),
        gt(chatMembers.mutedUntil, new Date()),
      ),
    );
  return new Set(rows.map((r) => r.userId));
}

/**
 * The caller's chats, or the one named by `onlyChatId`.
 *
 * The cost does not grow with a chat's audience: members are counted by the
 * database, and at most [MEMBER_PREVIEW_LIMIT] of them per chat are read.
 */
export async function listChatsForUser(
  db: Database,
  userId: string,
  onlyChatId?: string,
): Promise<ChatSummary[]> {
  const memberships = await db
    .select({
      chatId: chatMembers.chatId,
      readUpToSeq: chatMembers.readUpToSeq,
      role: chatMembers.role,
      mutedUntil: chatMembers.mutedUntil,
      pinnedAt: chatMembers.pinnedAt,
      archivedSeq: chatMembers.archivedSeq,
      hideSeq: chatMembers.hideSeq,
      historyAfterSeq: chatMembers.historyAfterSeq,
    })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
        onlyChatId === undefined ? undefined : eq(chatMembers.chatId, onlyChatId),
      ),
    );

  if (memberships.length === 0) return [];
  const chatIds = memberships.map((m) => m.chatId);

  const mineByChat = new Map(memberships.map((m) => [m.chatId, m]));
  const now = new Date();

  const [chatRows, membersByChat, counted, lastMessages, blocked, unread] = await Promise.all([
    db.select().from(chats).where(inArray(chats.id, chatIds)),
    memberPreviews(db, userId, chatIds),
    db
      .select({
        chatId: chatMembers.chatId,
        count: sql<number>`count(*)::int`,
        othersRead: sql<string | null>`max(${chatMembers.readUpToSeq}) FILTER (
          WHERE ${chatMembers.userId} <> ${userId}
            AND ${chatMembers.readUpToSeq} > ${chatMembers.joinedSeq})`,
      })
      .from(chatMembers)
      .where(and(inArray(chatMembers.chatId, chatIds), isNull(chatMembers.leftAt)))
      .groupBy(chatMembers.chatId),
    lastMessagePerChat(db, userId, chatIds),
    directChatsBlockedBy(db, userId, chatIds),
    unreadPerChat(db, userId, chatIds),
  ]);

  const countByChat = new Map(counted.map((c) => [c.chatId, c]));

  return chatRows.map((chat) => {
    const mine = mineByChat.get(chat.id)!;
    const role = mine.role;
    const muted = isMuted(mine.mutedUntil, now);
    return {
      id: chat.id,
      kind: chat.kind,
      title: chat.title,
      avatar_key: chat.avatarKey,
      description: chat.description,
      username: chat.username,
      last_seq: Number(chat.lastSeq),
      read_up_to_seq: Number(mine.readUpToSeq),
      // A channel's readers are nobody's business.
      others_read_up_to_seq:
        chat.kind === "channel" ? null : Number(countByChat.get(chat.id)?.othersRead ?? 0),
      muted,
      pinned: mine.pinnedAt !== null,
      archived: isArchived(mine.archivedSeq, Number(chat.lastSeq), muted),
      members: membersByChat.get(chat.id) ?? [],
      member_count: countByChat.get(chat.id)?.count ?? 0,
      role,
      can_post: canPost(chat.kind, role),
      last_message: lastMessages.get(chat.id) ?? null,
      unread: unread.get(chat.id) ?? 0,
      change_seq: Number(chat.changeSeq),
      hide_seq: Number(mine.hideSeq),
      ...(chat.kind === "group" ? { new_members_see_history: chat.newMembersSeeHistory } : {}),
      ...(Number(mine.historyAfterSeq) > 0
        ? { history_after_seq: Number(mine.historyAfterSeq) }
        : {}),
      // Only the one who blocked is told, and only they have it.
      ...(blocked.has(chat.id) ? { blocked: true } : {}),
    };
  });
}

/**
 * The people to show for each chat, in the order of the member list: role, then
 * when they joined. The viewer is always one of them when the chat has more
 * than fit, and a channel subscriber sees only who [seesEveryone] allows.
 */
async function memberPreviews(
  db: Database,
  userId: string,
  chatIds: string[],
): Promise<Map<string, PublicUser[]>> {
  const rows = (await db.execute(sql`
    SELECT v.chat_id, u.id, u.username, u.display_name, u.name_set_at, u.avatar_key, u.kind
    FROM chat_members v
    JOIN chats c ON c.id = v.chat_id
    CROSS JOIN LATERAL (
      SELECT m.user_id, m.role, m.joined_at
      FROM chat_members m
      WHERE m.chat_id = v.chat_id
        AND m.left_at IS NULL
        AND (c.kind <> 'channel' OR v.role <> 'member'
             OR m.role <> 'member' OR m.user_id = v.user_id)
      ORDER BY m.user_id <> v.user_id, m.role, m.joined_at, m.user_id
      LIMIT ${MEMBER_PREVIEW_LIMIT}
    ) p
    JOIN users u ON u.id = p.user_id
    WHERE v.user_id = ${userId} AND ${inArray(sql`v.chat_id`, chatIds)}
    ORDER BY v.chat_id, p.role, p.joined_at, p.user_id
  `)) as unknown as RawMemberRow[];

  const pictured = new Set(rows.filter((r) => r.avatar_key !== null).map((r) => r.id));
  const photos = await visiblePhotos(db, userId, [...pictured]);

  const byChat = new Map<string, PublicUser[]>();
  for (const row of rows) {
    const list = byChat.get(row.chat_id) ?? [];
    list.push(
      toPublicUser(
        {
          id: row.id,
          username: row.username,
          displayName: row.display_name,
          nameSetAt: row.name_set_at,
          avatarKey: row.avatar_key,
          kind: row.kind,
        },
        photos.has(row.id),
      ),
    );
    byChat.set(row.chat_id, list);
  }
  return byChat;
}

type RawMemberRow = PublicUser & { chat_id: string; name_set_at: Date | string | null };

/**
 * The newest message of each chat that is still there for this person, in one
 * query. Each chat is read backwards off its (chat_id, seq) primary key until
 * one is found.
 */
async function lastMessagePerChat(
  db: Database,
  userId: string,
  chatIds: string[],
): Promise<Map<string, Message>> {
  const rows = (await db.execute(sql`
    SELECT last.* FROM chat_members v
    CROSS JOIN LATERAL (
      SELECT m.chat_id, m.seq, m.id, m.client_id, m.sender_id, m.type, m.payload,
             m.created_at, m.edited_at, m.deleted_at, m.change_seq
      FROM messages m
      WHERE m.chat_id = v.chat_id AND ${stillThere}
      ORDER BY m.seq DESC
      LIMIT 1
    ) last
    WHERE v.user_id = ${userId} AND ${inArray(sql`v.chat_id`, chatIds)}
  `)) as unknown as RawMessageRow[];

  return new Map(rows.map((row) => [row.chat_id, fromRawMessage(row)]));
}

/**
 * Of a message `m` in a chat of the member `v`: written after where the chat
 * starts for them, and not deleted, for everybody or by them.
 */
const stillThere = sql`m.seq > v.history_after_seq AND m.deleted_at IS NULL AND NOT EXISTS (
  SELECT 1 FROM hidden_messages h
  WHERE h.user_id = v.user_id AND h.chat_id = m.chat_id AND h.seq = m.seq)`;

/** Where the count of unread messages stops. */
const UNREAD_LIMIT = 1000;

/**
 * How many messages of each chat wait for this person: after their read mark,
 * written by somebody else, and still there.
 */
async function unreadPerChat(
  db: Database,
  userId: string,
  chatIds: string[],
): Promise<Map<string, number>> {
  const rows = (await db.execute(sql`
    SELECT v.chat_id, waiting.count FROM chat_members v
    CROSS JOIN LATERAL (
      SELECT count(*)::int AS count FROM (
        SELECT 1 FROM messages m
        WHERE m.chat_id = v.chat_id AND m.seq > v.read_up_to_seq
          AND m.sender_id <> v.user_id AND ${stillThere}
        LIMIT ${UNREAD_LIMIT}
      ) capped
    ) waiting
    WHERE v.user_id = ${userId} AND ${inArray(sql`v.chat_id`, chatIds)}
  `)) as unknown as { chat_id: string; count: number }[];

  return new Map(rows.map((row) => [row.chat_id, Number(row.count)]));
}

/**
 * Raw rows come back from `db.execute` untouched by the drizzle column mappers,
 * so nothing here can be assumed to already be the right JS type: timestamps may
 * arrive as strings, bigints as strings, jsonb as either an object or its text.
 * Everything is coerced explicitly rather than cast and hoped for.
 */
interface RawMessageRow {
  chat_id: string;
  seq: string | number;
  id: string;
  client_id: string;
  sender_id: string;
  payload: MessagePayload | string;
  created_at: Date | string;
  edited_at: Date | string | null;
  deleted_at: Date | string | null;
  change_seq: string | number | null;
}

function toDate(value: Date | string): Date {
  return value instanceof Date ? value : new Date(value);
}

function toNullableDate(value: Date | string | null): Date | null {
  return value === null ? null : toDate(value);
}

function fromRawMessage(row: RawMessageRow): Message {
  const payload: MessagePayload =
    typeof row.payload === "string" ? (JSON.parse(row.payload) as MessagePayload) : row.payload;

  return toWireMessage({
    chatId: row.chat_id,
    seq: Number(row.seq),
    id: row.id,
    clientId: row.client_id,
    senderId: row.sender_id,
    type: payload.type,
    payload,
    createdAt: toDate(row.created_at),
    editedAt: toNullableDate(row.edited_at),
    deletedAt: toNullableDate(row.deleted_at),
    changeSeq: row.change_seq === null ? null : Number(row.change_seq),
  });
}

// ---------------------------------------------------------------------------
// Membership cache
// ---------------------------------------------------------------------------

/**
 * Chat membership, cached in process for a few seconds.
 *
 * `getMemberIds` runs on every single message, read receipt and typing frame,
 * and it answers a question that almost never changes — a direct chat's two
 * members are fixed for its whole life. Under load it was a meaningful share of
 * the queries the gateway made.
 *
 * The gateway drops an entry when a membership change is announced on the
 * fan-out channel, so a removal takes effect at once. The short TTL covers
 * everything else, including an announcement that never arrives.
 */
const MEMBER_CACHE_TTL_MS = 5_000;
const MEMBER_CACHE_MAX = 5_000;

interface CachedMembers {
  ids: string[];
  /** Where the chat starts for those who are not shown all of it, and the last of these. */
  startsAfter: Map<string, number>;
  lastStart: number;
  expiresAt: number;
  /** For a direct chat, once asked: a block stands between the two. */
  blocked?: boolean;
}

const memberCache = new Map<string, CachedMembers>();

export function invalidateMemberCache(chatId?: string): void {
  if (chatId) memberCache.delete(chatId);
  else memberCache.clear();
}

/**
 * Who hears that `userId` is typing: the others in the chat, and nobody across a
 * block in a direct chat. May lag by the life of the member cache.
 */
export async function typingRecipients(
  db: Database,
  chatId: string,
  userId: string,
): Promise<string[]> {
  const ids = await getMemberIdsCached(db, chatId);
  if ((await getChatKind(db, chatId)) === "direct") {
    const cached = memberCache.get(chatId);
    const blocked = cached?.blocked ?? (await isBlockedInChat(db, chatId, userId));
    if (cached) cached.blocked = blocked;
    if (blocked) return [];
  }
  return ids.filter((id) => id !== userId);
}

/** Cached form of [getMemberIds] for the hot fan-out path. */
export async function getMemberIdsCached(
  db: Database,
  chatId: string,
  seq?: number,
): Promise<string[]> {
  const { ids, startsAfter, lastStart } = await cachedMembers(db, chatId);
  // Nearly every message is newer than the last person to join.
  if (seq === undefined || seq > lastStart) return ids;
  return ids.filter((id) => seq > (startsAfter.get(id) ?? 0));
}

async function cachedMembers(db: Database, chatId: string): Promise<CachedMembers> {
  const now = Date.now();
  const hit = memberCache.get(chatId);
  if (hit && hit.expiresAt > now) return hit;

  const rows = await db
    .select({ userId: chatMembers.userId, after: chatMembers.historyAfterSeq })
    .from(chatMembers)
    .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt)));
  const startsAfter = new Map(rows.filter((r) => r.after > 0).map((r) => [r.userId, r.after]));
  const members: CachedMembers = {
    ids: rows.map((r) => r.userId),
    startsAfter,
    lastStart: Math.max(0, ...startsAfter.values()),
    expiresAt: now + MEMBER_CACHE_TTL_MS,
  };

  // Crude bound rather than a real LRU: this is a cache of small string arrays
  // and the eviction policy matters far less than not growing without limit.
  if (memberCache.size >= MEMBER_CACHE_MAX) memberCache.clear();
  memberCache.set(chatId, members);

  return members;
}

/**
 * A page of members, oldest first.
 *
 * Separate from the chat summary because a channel's audience does not belong
 * in a chat-list response — see [MEMBER_PREVIEW_LIMIT]. Ordered by joinedAt so
 * paging is stable while people are joining.
 */
export async function listMembers(
  db: Database,
  viewerId: string,
  chatId: string,
  limit: number,
  offset: number,
  /** Set for a viewer who does not see everyone, to their own id. */
  onlyStaffAnd?: string,
): Promise<{ members: (PublicUser & { role: MemberRole })[]; total: number }> {
  const [rows, counted] = await Promise.all([
    db
      .select({ user: users, role: chatMembers.role })
      .from(chatMembers)
      .innerJoin(users, eq(users.id, chatMembers.userId))
      .where(
        and(
          eq(chatMembers.chatId, chatId),
          isNull(chatMembers.leftAt),
          onlyStaffAnd === undefined
            ? undefined
            : or(inArray(chatMembers.role, ["owner", "admin"]), eq(chatMembers.userId, onlyStaffAnd)),
        ),
      )
      // Role first, then join order, then id.
      //
      // The id is not decoration: everyone added when the chat was created
      // shares a joinedAt, because defaultNow() is the TRANSACTION timestamp
      // rather than the statement's. Without a total order, paging a member
      // list can show the same person twice and skip someone else.
      //
      // Role ascending happens to be owner, admin, member — that is the order
      // the enum is declared in, and it is also the order people expect to read
      // them in, so it is worth the coupling.
      .orderBy(asc(chatMembers.role), asc(chatMembers.joinedAt), asc(chatMembers.userId))
      .limit(limit)
      .offset(offset),
    db
      .select({ count: sql<number>`count(*)::int` })
      .from(chatMembers)
      .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt))),
  ]);
  const photos = await visiblePhotos(
    db,
    viewerId,
    rows.filter((r) => r.user.avatarKey !== null).map((r) => r.user.id),
  );

  return {
    members: rows.map((r) => ({ ...toPublicUser(r.user, photos.has(r.user.id)), role: r.role })),
    total: counted[0]?.count ?? 0,
  };
}
