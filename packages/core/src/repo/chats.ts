import { and, asc, eq, inArray, isNull, or, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chatMembers, chats, messages, users } from "@sakina/db";
import type {
  ChatSummary,
  MemberRole,
  Message,
  MessagePayload,
  PublicUser,
} from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { toWireMessage } from "./messages.js";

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
 * Handles that speak for Sakina. Exact words only: Sakina is also a person's
 * name. Our own channels are given theirs in the database.
 */
const RESERVED_HANDLES = new Set([
  "sakina",
  "sakina_app",
  "sakina_official",
  "sakina_support",
  "sakina_help",
  "sakina_news",
  "sakina_security",
  "sakina_team",
  "sakina_tj",
  "sakina_bot",
  "sakina_pay",
  "support",
  "admin",
  "administrator",
  "moderator",
  "official",
  "security",
  "helpdesk",
]);

/** A reserved handle is answered like one already taken. */
function handleTaken(username: string): DomainError {
  return new DomainError("conflict", `@${username} is already taken`);
}

/** Two claims at once are settled by the index, and the later one is answered the same way. */
async function claimHandle<T>(username: string | null | undefined, work: Promise<T>): Promise<T> {
  try {
    return await work;
  } catch (err) {
    const { constraint_name } = err as { constraint_name?: string };
    if (username && constraint_name === "chats_username_key") throw handleTaken(username);
    throw err;
  }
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
}

/** Fan-out list for the gateway: who should receive a message posted to this chat. */
export async function getMemberIds(db: Database, chatId: string): Promise<string[]> {
  const rows = await db
    .select({ userId: chatMembers.userId })
    .from(chatMembers)
    .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt)));
  return rows.map((r) => r.userId);
}

export async function createDirectChat(
  db: Database,
  userId: string,
  peerId: string,
): Promise<string> {
  if (userId === peerId) throw new DomainError("bad_request", "cannot open a direct chat with yourself");

  const peer = await db.select({ id: users.id }).from(users).where(eq(users.id, peerId)).limit(1);
  if (!peer[0]) throw new DomainError("not_found", "peer not found");

  // Direct chats are unique per pair — reopening one must return the existing
  // thread, not fork the history.
  const existing = await findDirectChat(db, userId, peerId);
  if (existing) return existing;

  return db.transaction(async (tx) => {
    // One opener at a time per pair, whichever side asks: the lock is held until
    // commit, and the second look happens under it.
    const pair = [userId, peerId].map((id) => id.toLowerCase()).sort().join(":");
    await tx.execute(sql`SELECT pg_advisory_xact_lock(hashtextextended(${pair}, 0))`);
    const opened = await findDirectChat(tx, userId, peerId);
    if (opened) return opened;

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

    return chatId;
  });
}

async function findDirectChat(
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

export async function createGroupChat(
  db: Database,
  creatorId: string,
  title: string,
  memberIds: string[],
  description?: string,
): Promise<string> {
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
): Promise<string> {
  if (input.username && RESERVED_HANDLES.has(input.username)) throw handleTaken(input.username);
  return createMultiChat(db, {
    kind: "channel",
    creatorId,
    title: input.title,
    memberIds: input.memberIds ?? [],
    description: input.description,
    username: input.username,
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
  },
): Promise<string> {
  const unique = [...new Set([input.creatorId, ...input.memberIds])];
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

  if (input.username) {
    const taken = await db
      .select({ id: chats.id })
      .from(chats)
      .where(eq(chats.username, input.username))
      .limit(1);
    if (taken.length > 0) throw handleTaken(input.username);
  }

  const create = db.transaction(async (tx) => {
    const created = await tx
      .insert(chats)
      .values({
        kind: input.kind,
        title: input.title,
        description: input.description ?? null,
        username: input.username ?? null,
        createdBy: input.creatorId,
      })
      .returning({ id: chats.id });

    const chatId = created[0]?.id;
    if (!chatId) throw new DomainError("conflict", "chat insert returned no row");

    await tx.insert(chatMembers).values(
      unique.map((userId) => ({
        chatId,
        userId,
        role: userId === input.creatorId ? ("owner" as const) : ("member" as const),
      })),
    );

    return chatId;
  });
  return claimHandle(input.username, create);
}

/**
 * Add people to a group or channel.
 *
 * Rejoining is an update, not an insert: someone who left and comes back has a
 * row already, and the primary key is (chat_id, user_id). Their read cursor is
 * deliberately left where it was — coming back to a group should not mark two
 * months of messages unread. Admin rights do not come back with them: only the
 * owner grants those. An owner who left returns as the owner.
 */
export async function addMembers(
  db: Database,
  chatId: string,
  userIds: string[],
): Promise<string[]> {
  const unique = [...new Set(userIds)];
  if (unique.length === 0) return [];

  const known = await db.select({ id: users.id }).from(users).where(inArray(users.id, unique));
  if (known.length !== unique.length) {
    const found = new Set(known.map((u) => u.id));
    throw new DomainError("bad_request", `unknown user: ${unique.find((id) => !found.has(id))}`);
  }

  const kind = await getChatKind(db, chatId);
  const added = await db.transaction(async (tx) => {
    if (kind === "group") {
      // One addition at a time per group: the chat row is held until commit, so
      // the count below is still true when the rows are written.
      await tx.select({ id: chats.id }).from(chats).where(eq(chats.id, chatId)).for("no key update");
      const [counted] = await tx
        .select({
          present: sql<number>`count(*)::int`,
          already: sql<number>`count(*) FILTER (WHERE ${inArray(chatMembers.userId, unique)})::int`,
        })
        .from(chatMembers)
        .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt)));
      // Someone who is already in takes no new place.
      const newcomers = unique.length - (counted?.already ?? 0);
      if (newcomers > 0 && (counted?.present ?? 0) + newcomers > GROUP_MEMBER_LIMIT) {
        throw groupIsFull();
      }
    }

    return tx
      .insert(chatMembers)
      .values(unique.map((userId) => ({ chatId, userId, role: "member" as const })))
      .onConflictDoUpdate({
        target: [chatMembers.chatId, chatMembers.userId],
        set: {
          leftAt: null,
          role: sql`CASE WHEN ${chatMembers.role} = 'owner' THEN ${chatMembers.role} ELSE 'member'::member_role END`,
        },
        // Only resurrect rows that are actually gone; re-adding a current member
        // must not quietly reset anything about them.
        setWhere: sql`${chatMembers.leftAt} IS NOT NULL`,
      })
      .returning({ userId: chatMembers.userId });
  });

  invalidateMemberCache(chatId);
  return added.map((r) => r.userId);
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
  patch: { title?: string; description?: string | null; username?: string | null },
): Promise<void> {
  if (patch.username) {
    if (RESERVED_HANDLES.has(patch.username)) {
      // A channel that already has such a handle keeps it.
      const [current] = await db
        .select({ username: chats.username })
        .from(chats)
        .where(eq(chats.id, chatId))
        .limit(1);
      if (current?.username !== patch.username) throw handleTaken(patch.username);
    }
    const taken = await db
      .select({ id: chats.id })
      .from(chats)
      .where(and(eq(chats.username, patch.username), sql`${chats.id} <> ${chatId}`))
      .limit(1);
    if (taken.length > 0) throw handleTaken(patch.username);
  }

  const values: Record<string, unknown> = {};
  if (patch.title !== undefined) values.title = patch.title;
  if (patch.description !== undefined) values.description = patch.description;
  if (patch.username !== undefined) values.username = patch.username;
  if (Object.keys(values).length === 0) return;

  await claimHandle(
    patch.username,
    db.update(chats).set(values).where(eq(chats.id, chatId)).execute(),
  );
}

/** Look a channel up by its public handle, for joining from a link. */
export async function findByUsername(
  db: Database,
  username: string,
): Promise<{ id: string; kind: "direct" | "group" | "channel" } | null> {
  const rows = await db
    .select({ id: chats.id, kind: chats.kind })
    .from(chats)
    .where(eq(chats.username, username.toLowerCase()))
    .limit(1);
  return rows[0] ?? null;
}

export async function setReadCursor(
  db: Database,
  chatId: string,
  userId: string,
  upToSeq: number,
): Promise<number> {
  // GREATEST keeps the cursor monotonic: an out-of-order receipt from a slow
  // device must never walk the read position backwards. LEAST keeps it inside
  // the chat: nothing that has not been written yet can have been read.
  const asked = Math.min(upToSeq, Number.MAX_SAFE_INTEGER);
  const rows = await db
    .update(chatMembers)
    .set({
      readUpToSeq: sql`GREATEST(${chatMembers.readUpToSeq},
        LEAST(${asked}::bigint, (SELECT ${chats.lastSeq} FROM ${chats} WHERE ${chats.id} = ${chatId})))`,
    })
    .where(and(eq(chatMembers.chatId, chatId), eq(chatMembers.userId, userId)))
    .returning({ readUpToSeq: chatMembers.readUpToSeq });
  return Number(rows[0]?.readUpToSeq ?? 0);
}

function toPublicUser(row: typeof users.$inferSelect): PublicUser {
  return {
    id: row.id,
    username: row.username,
    display_name: row.displayName,
    avatar_key: row.avatarKey,
    kind: row.kind,
  };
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

  const roleByChat = new Map(memberships.map((m) => [m.chatId, m.role]));

  const [chatRows, membersByChat, counted, lastMessages] = await Promise.all([
    db.select().from(chats).where(inArray(chats.id, chatIds)),
    memberPreviews(db, userId, chatIds),
    db
      .select({ chatId: chatMembers.chatId, count: sql<number>`count(*)::int` })
      .from(chatMembers)
      .where(and(inArray(chatMembers.chatId, chatIds), isNull(chatMembers.leftAt)))
      .groupBy(chatMembers.chatId),
    lastMessagePerChat(db, chatIds),
  ]);

  const countByChat = new Map(counted.map((c) => [c.chatId, c.count]));
  const readByChat = new Map(memberships.map((m) => [m.chatId, Number(m.readUpToSeq)]));

  return chatRows.map((chat) => {
    const role = roleByChat.get(chat.id) ?? "member";
    return {
      id: chat.id,
      kind: chat.kind,
      title: chat.title,
      avatar_key: chat.avatarKey,
      description: chat.description,
      username: chat.username,
      last_seq: Number(chat.lastSeq),
      read_up_to_seq: readByChat.get(chat.id) ?? 0,
      members: membersByChat.get(chat.id) ?? [],
      member_count: countByChat.get(chat.id) ?? 0,
      role,
      can_post: canPost(chat.kind, role),
      last_message: lastMessages.get(chat.id) ?? null,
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
    SELECT v.chat_id, u.id, u.username, u.display_name, u.avatar_key, u.kind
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

  const byChat = new Map<string, PublicUser[]>();
  for (const row of rows) {
    const list = byChat.get(row.chat_id) ?? [];
    list.push({
      id: row.id,
      username: row.username,
      display_name: row.display_name,
      avatar_key: row.avatar_key,
      kind: row.kind,
    });
    byChat.set(row.chat_id, list);
  }
  return byChat;
}

type RawMemberRow = PublicUser & { chat_id: string };

/**
 * One DISTINCT ON query instead of one query per chat. Reads the newest row of
 * each chat straight off the (chat_id, seq) primary key.
 */
async function lastMessagePerChat(
  db: Database,
  chatIds: string[],
): Promise<Map<string, Message>> {
  const rows = (await db.execute(sql`
    SELECT DISTINCT ON (chat_id)
      chat_id, seq, id, client_id, sender_id, type, payload, created_at, edited_at, deleted_at
    FROM ${messages}
    WHERE ${inArray(messages.chatId, chatIds)}
    ORDER BY chat_id, seq DESC
  `)) as unknown as RawMessageRow[];

  return new Map(rows.map((row) => [row.chat_id, fromRawMessage(row)]));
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

const memberCache = new Map<string, { ids: string[]; expiresAt: number }>();

export function invalidateMemberCache(chatId?: string): void {
  if (chatId) memberCache.delete(chatId);
  else memberCache.clear();
}

/** Cached form of [getMemberIds] for the hot fan-out path. */
export async function getMemberIdsCached(db: Database, chatId: string): Promise<string[]> {
  const now = Date.now();
  const hit = memberCache.get(chatId);
  if (hit && hit.expiresAt > now) return hit.ids;

  const ids = await getMemberIds(db, chatId);

  // Crude bound rather than a real LRU: this is a cache of small string arrays
  // and the eviction policy matters far less than not growing without limit.
  if (memberCache.size >= MEMBER_CACHE_MAX) memberCache.clear();
  memberCache.set(chatId, { ids, expiresAt: now + MEMBER_CACHE_TTL_MS });

  return ids;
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

  return {
    members: rows.map((r) => ({ ...toPublicUser(r.user), role: r.role })),
    total: counted[0]?.count ?? 0,
  };
}
