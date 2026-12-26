import { and, desc, eq, inArray, ne, not, sql, type SQL } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { blocks, chatMembers, chats, users } from "@sakina/db";
import type { BlockedPerson } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { shownName, type AccountTx } from "./users.js";

/**
 * Who has blocked whom, and what that stops. Every way of reaching a person asks
 * here, from inside core, so that a route cannot forget to.
 *
 * A block stops a new direct chat, writing in the one that exists, typing in it,
 * and being added to a room by the person blocked. It changes nothing in the
 * groups and channels both are in, and the person blocked is never told.
 */

type Reader = Pick<Database, "select"> | AccountTx;

/**
 * One change at a time between two people, held until the transaction ends.
 * Opening a direct chat and blocking both take it.
 */
export async function lockPair(tx: AccountTx, a: string, b: string): Promise<void> {
  const pair = [a, b].map((id) => id.toLowerCase()).sort().join(":");
  await tx.execute(sql`SELECT pg_advisory_xact_lock(hashtextextended(${pair}, 0))`);
}

/** Which way blocks stand between two people: `mine` is the first one's. */
export async function blockBetween(
  db: Reader,
  userId: string,
  otherId: string,
): Promise<{ mine: boolean; theirs: boolean }> {
  const both = [userId, otherId];
  const rows = await db
    .select({ blockerId: blocks.blockerId })
    .from(blocks)
    .where(and(inArray(blocks.blockerId, both), inArray(blocks.blockedId, both)));
  const me = userId.toLowerCase();
  return {
    mine: rows.some((r) => r.blockerId === me),
    theirs: rows.some((r) => r.blockerId !== me),
  };
}

/** Refuses a new direct chat between two people with a block either way. */
export async function assertMayOpenDirectChat(
  db: Reader,
  userId: string,
  peerId: string,
): Promise<void> {
  const { mine, theirs } = await blockBetween(db, userId, peerId);
  if (mine) throw new DomainError("forbidden", "unblock this person first");
  if (theirs) throw new DomainError("forbidden", "this chat cannot be started");
}

/**
 * For a query on `chats`: true of a direct chat of `userId` with a block between
 * its two people, whichever way.
 */
function directChatBlocked(userId: string): SQL {
  return sql`(${chats.kind} = 'direct' AND EXISTS (
    SELECT 1 FROM ${chatMembers} AS other
    JOIN ${blocks}
      ON (${blocks.blockerId} = other.user_id AND ${blocks.blockedId} = ${userId})
      OR (${blocks.blockerId} = ${userId} AND ${blocks.blockedId} = other.user_id)
    WHERE other.chat_id = ${chats.id}))`;
}

/** The part of the statement that lets a message in: no block stands in this chat. */
export function noBlockInChat(senderId: string): SQL {
  return not(directChatBlocked(senderId));
}

export async function isBlockedInChat(
  db: Pick<Database, "select">,
  chatId: string,
  userId: string,
): Promise<boolean> {
  const rows = await db
    .select({ id: chats.id })
    .from(chats)
    .where(and(eq(chats.id, chatId), directChatBlocked(userId)))
    .limit(1);
  return rows.length > 0;
}

/** Which of these people have blocked `userId`: they are not added to a room by them. */
export async function blockersOf(db: Reader, userId: string, ids: string[]): Promise<Set<string>> {
  if (ids.length === 0) return new Set();
  const rows = await db
    .select({ id: blocks.blockerId })
    .from(blocks)
    .where(and(eq(blocks.blockedId, userId), inArray(blocks.blockerId, ids)));
  return new Set(rows.map((r) => r.id));
}

/** Which of these chats are direct chats with someone `userId` has blocked. */
export async function directChatsBlockedBy(
  db: Database,
  userId: string,
  chatIds: string[],
): Promise<Set<string>> {
  if (chatIds.length === 0) return new Set();
  const rows = await db
    .select({ chatId: chatMembers.chatId })
    .from(blocks)
    .innerJoin(chatMembers, eq(chatMembers.userId, blocks.blockedId))
    .innerJoin(chats, and(eq(chats.id, chatMembers.chatId), eq(chats.kind, "direct")))
    .where(
      and(
        eq(blocks.blockerId, userId),
        ne(chatMembers.userId, userId),
        inArray(chatMembers.chatId, chatIds),
      ),
    );
  return new Set(rows.map((r) => r.chatId));
}

async function assertSomeoneElse(db: Database, blockerId: string, otherId: string): Promise<void> {
  if (blockerId.toLowerCase() === otherId.toLowerCase()) {
    throw new DomainError("bad_request", "you cannot block yourself");
  }
  const [other] = await db.select({ id: users.id }).from(users).where(eq(users.id, otherId));
  if (!other) throw new DomainError("not_found", "not found");
}

/** Blocks a person. Saying it again changes nothing. */
export async function addBlock(db: Database, blockerId: string, blockedId: string): Promise<void> {
  await assertSomeoneElse(db, blockerId, blockedId);
  await db.transaction(async (tx) => {
    await lockPair(tx, blockerId, blockedId);
    await tx.insert(blocks).values({ blockerId, blockedId }).onConflictDoNothing();
  });
}

export async function removeBlock(
  db: Database,
  blockerId: string,
  blockedId: string,
): Promise<void> {
  await assertSomeoneElse(db, blockerId, blockedId);
  await db
    .delete(blocks)
    .where(and(eq(blocks.blockerId, blockerId), eq(blocks.blockedId, blockedId)));
}

/** A page of the people someone has blocked, newest first. */
export async function listBlocks(
  db: Database,
  blockerId: string,
  limit: number,
  offset: number,
): Promise<{ blocks: BlockedPerson[]; total: number }> {
  const [rows, counted] = await Promise.all([
    db
      .select({
        id: users.id,
        displayName: users.displayName,
        nameSetAt: users.nameSetAt,
        username: users.username,
        blockedAt: blocks.createdAt,
      })
      .from(blocks)
      .innerJoin(users, eq(users.id, blocks.blockedId))
      .where(eq(blocks.blockerId, blockerId))
      .orderBy(desc(blocks.createdAt), blocks.blockedId)
      .limit(limit)
      .offset(offset),
    db
      .select({ count: sql<number>`count(*)::int` })
      .from(blocks)
      .where(eq(blocks.blockerId, blockerId)),
  ]);
  return {
    blocks: rows.map((r) => ({
      user: {
        id: r.id,
        display_name: shownName(r.displayName, r.nameSetAt),
        username: r.username,
      },
      blocked_at: r.blockedAt.getTime(),
    })),
    total: counted[0]?.count ?? 0,
  };
}
