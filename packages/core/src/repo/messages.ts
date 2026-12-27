import { and, asc, desc, eq, getTableColumns, gt, isNotNull, isNull, lt, sql, type SQL } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chatMembers, chats, hiddenMessages, messages } from "@sakina/db";
import type { Message, MessagePayload } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { noBlockInChat } from "./blocks.js";
import type { AccountTx } from "./users.js";

type MessageRow = typeof messages.$inferSelect;

/**
 * What stands where a message is gone. Apps that do not know of deletion show the
 * words; one that does draws nothing, going by `deleted_at`.
 */
export const DELETED_TEXT = "Сообщение удалено";

export function toWireMessage(row: MessageRow): Message {
  return {
    id: row.id,
    client_id: row.clientId,
    chat_id: row.chatId,
    sender_id: row.senderId,
    seq: Number(row.seq),
    payload: row.payload as MessagePayload,
    created_at: row.createdAt.getTime(),
    edited_at: row.editedAt?.getTime() ?? null,
    deleted_at: row.deletedAt?.getTime() ?? null,
    ...(row.changeSeq == null ? {} : { change_seq: Number(row.changeSeq) }),
  };
}

/**
 * A message as one person is shown it. One they deleted for themselves keeps its
 * number, so their history has no hole, and nothing else of it.
 */
export function toViewerMessage(row: MessageRow, hiddenAt: Date | null): Message {
  if (hiddenAt === null) return toWireMessage(row);
  return toWireMessage({
    ...row,
    type: "text",
    payload: { type: "text", text: DELETED_TEXT },
    editedAt: null,
    deletedAt: row.deletedAt ?? hiddenAt,
  });
}

/**
 * For a query of `messages`: this one was written after where its chat starts
 * for `viewerId`. False for somebody who was never in it.
 */
export function shownTo(viewerId: string, chatId: string): SQL {
  return sql`${messages.seq} > (
    SELECT ${chatMembers.historyAfterSeq} FROM ${chatMembers}
    WHERE ${chatMembers.chatId} = ${chatId} AND ${chatMembers.userId} = ${viewerId})`;
}

/** For a join of `messages` with what `viewerId` has deleted for themselves. */
export function hiddenFrom(viewerId: string): SQL {
  return and(
    eq(hiddenMessages.userId, viewerId),
    eq(hiddenMessages.chatId, messages.chatId),
    eq(hiddenMessages.seq, messages.seq),
  )!;
}

/**
 * For a statement on `chats`: `userId` may write in this chat now. Membership and
 * the right to post in one predicate: in a channel only owners and admins may
 * write, and that restriction is what makes a channel a channel. Nothing is
 * written into a room that was taken down, or into a direct chat with a block
 * between its two.
 */
export function mayWrite(chatId: string, userId: string): SQL {
  return and(
    isNull(chats.takenDownAt),
    sql`EXISTS (SELECT 1 FROM ${chatMembers}
                WHERE ${chatMembers.chatId} = ${chatId}
                  AND ${chatMembers.userId} = ${userId}
                  AND ${chatMembers.leftAt} IS NULL
                  AND (${chats.kind} <> 'channel'
                       OR ${chatMembers.role} IN ('owner', 'admin')))`,
    noBlockInChat(userId),
  )!;
}

/** Why [mayWrite] is false, in the words the writer is answered with. */
export async function writeRefusal(
  tx: AccountTx,
  chatId: string,
  userId: string,
): Promise<DomainError> {
  const [chat] = await tx
    .select({ id: chats.id, kind: chats.kind })
    .from(chats)
    .where(eq(chats.id, chatId))
    .limit(1);
  if (!chat) return new DomainError("not_found", "chat not found");

  const [membership] = await tx
    .select({ role: chatMembers.role })
    .from(chatMembers)
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
      ),
    )
    .limit(1);
  if (!membership) return new DomainError("forbidden", "sender is not a member of this chat");
  // A block is answered without saying that there is one.
  return new DomainError(
    "forbidden",
    chat.kind === "channel" ? "only admins can post in this channel" : "this message cannot be sent",
  );
}

const UNIQUE_VIOLATION = "23505";

function isUniqueViolation(err: unknown): boolean {
  return typeof err === "object" && err !== null && (err as { code?: string }).code === UNIQUE_VIOLATION;
}

export interface InsertMessageInput {
  chatId: string;
  senderId: string;
  clientId: string;
  payload: MessagePayload;
}

export interface InsertMessageResult {
  message: Message;
  /** True when this exact client_id had already been stored — a retry, not a new message. */
  deduped: boolean;
}

/** A `client_id` answers only to the account that sent it. */
function retryOf(stored: Message, senderId: string): InsertMessageResult {
  if (stored.sender_id !== senderId) {
    throw new DomainError("forbidden", "that client_id is already in use");
  }
  return { message: stored, deduped: true };
}

/**
 * The write path.
 *
 * Three things happen in one transaction, and the order matters:
 *   1. membership is checked (a non-member must not be able to allocate a seq),
 *   2. the chat row is locked and its seq counter incremented — this row lock is
 *      what serialises concurrent senders and keeps seq gapless,
 *   3. the message is inserted with that seq.
 *
 * Idempotency comes from the unique index on (chat_id, client_id). A client
 * retrying over a flaky link sends the same client_id; we either find the
 * earlier row up front, or lose the race and catch the unique violation. Both
 * paths return the original message, so the retry is invisible to the user.
 */
export async function insertMessage(
  db: Database,
  input: InsertMessageInput,
): Promise<InsertMessageResult> {
  const existing = await findByClientId(db, input.chatId, input.clientId);
  if (existing) return retryOf(existing, input.senderId);

  try {
    return await db.transaction(async (tx) => {
      // The right to write is folded into the UPDATE rather than checked by a
      // separate SELECT. This is a hot path — every message pays for it — and the
      // round trip saved is one of the handful the send path makes. The row lock
      // and the authorisation happen in a single statement, on the row as locked.
      const bumped = await tx
        .update(chats)
        .set({ lastSeq: sql`${chats.lastSeq} + 1` })
        .where(and(eq(chats.id, input.chatId), mayWrite(input.chatId, input.senderId)))
        .returning({ lastSeq: chats.lastSeq });

      const seq = bumped[0]?.lastSeq;
      // Telling the reasons apart costs queries, which is fine on this path: it
      // runs rarely, and "only admins can post in this channel" is a message
      // someone can act on, where "forbidden" is not.
      if (seq === undefined) throw await writeRefusal(tx, input.chatId, input.senderId);

      const inserted = await tx
        .insert(messages)
        .values({
          chatId: input.chatId,
          seq: Number(seq),
          clientId: input.clientId,
          senderId: input.senderId,
          type: input.payload.type,
          payload: input.payload,
        })
        .returning();

      const row = inserted[0];
      if (!row) throw new DomainError("conflict", "message insert returned no row");

      return { message: toWireMessage(row), deduped: false };
    });
  } catch (err) {
    // Lost the idempotency race: a concurrent retry inserted first. Its row is
    // the canonical one — the seq we burned is simply skipped.
    if (isUniqueViolation(err)) {
      const raced = await findByClientId(db, input.chatId, input.clientId);
      if (raced) return retryOf(raced, input.senderId);
    }
    throw err;
  }
}

export async function findByClientId(
  db: Database,
  chatId: string,
  clientId: string,
): Promise<Message | null> {
  const rows = await db
    .select()
    .from(messages)
    .where(and(eq(messages.chatId, chatId), eq(messages.clientId, clientId)))
    .limit(1);
  return rows[0] ? toWireMessage(rows[0]) : null;
}

export interface HistoryQuery {
  chatId: string;
  /** Who is asking: what they deleted for themselves is empty for them. */
  viewerId: string;
  afterSeq?: number;
  beforeSeq?: number;
  limit: number;
}

/**
 * `after_seq` is the sync path (catch up forward, ascending). `before_seq` is
 * the scroll-back path (older history, descending then reversed). Both are
 * range scans on the (chat_id, seq) primary key. A deleted message keeps its
 * place, so the numbers have no holes. Nothing from before the chat starts for
 * the viewer is in it, and there is no more once that is reached.
 */
export async function getHistory(
  db: Database,
  query: HistoryQuery,
): Promise<{ messages: Message[]; hasMore: boolean }> {
  const limit = Math.min(query.limit, 200);
  const forward = query.afterSeq !== undefined;

  const rows = await db
    .select({ ...getTableColumns(messages), hiddenAt: hiddenMessages.at })
    .from(messages)
    .leftJoin(hiddenMessages, hiddenFrom(query.viewerId))
    .where(
      and(
        eq(messages.chatId, query.chatId),
        shownTo(query.viewerId, query.chatId),
        forward
          ? gt(messages.seq, query.afterSeq!)
          : lt(messages.seq, query.beforeSeq ?? Number.MAX_SAFE_INTEGER),
      ),
    )
    .orderBy(forward ? asc(messages.seq) : desc(messages.seq))
    .limit(limit + 1);

  const page = rows.slice(0, limit).map((row) => toViewerMessage(row, row.hiddenAt));
  if (!forward) page.reverse();
  return { messages: page, hasMore: rows.length > limit };
}

/** Whether a message is gone for everybody. */
export async function isDeleted(db: Database, messageId: string): Promise<boolean> {
  const [row] = await db
    .select({ id: messages.id })
    .from(messages)
    .where(and(eq(messages.id, messageId), isNotNull(messages.deletedAt)));
  return row !== undefined;
}
