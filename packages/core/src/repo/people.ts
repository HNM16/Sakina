import { randomBytes } from "node:crypto";
import { and, desc, eq, isNull, ne, or, sql } from "drizzle-orm";
import { alias } from "drizzle-orm/pg-core";
import type { Database } from "@sakina/db";
import { chatMembers, chats, personalLinks, users } from "@sakina/db";
import type { ChannelCard, PersonCard } from "@sakina/protocol";
import type { BlockedWords } from "../words.js";
import { banOnUser } from "./bans.js";
import { blockBetween } from "./blocks.js";
import { setName } from "./names.js";
import { visiblePhotos } from "./photos.js";
import { shownName } from "./users.js";

/**
 * Your own profile, and finding one person. Nothing here returns a list of
 * strangers, and nothing returns more of a person than a [PersonCard].
 */

export interface ProfilePatch {
  /** Already cleaned, and not empty. */
  displayName?: string;
  about?: string | null;
  username?: string | null;
}

/** Saves what is given, all of it or none. */
export async function updateProfile(
  db: Database,
  userId: string,
  patch: ProfilePatch,
  words: BlockedWords,
): Promise<void> {
  await db.transaction(async (tx) => {
    // The name already saved is not checked again, so a profile saved with it
    // unchanged still saves.
    if (patch.displayName !== undefined && !words.allows(patch.displayName)) {
      const [saved] = await tx
        .select({ displayName: users.displayName, nameSetAt: users.nameSetAt })
        .from(users)
        .where(eq(users.id, userId));
      if (!saved || shownName(saved.displayName, saved.nameSetAt) !== patch.displayName) {
        words.assertAllowed(patch.displayName);
      }
    }
    if (patch.displayName !== undefined || patch.about !== undefined) {
      await tx
        .update(users)
        .set({
          ...(patch.displayName === undefined
            ? {}
            : {
                displayName: patch.displayName,
                nameSetAt: sql`coalesce(${users.nameSetAt}, now())`,
              }),
          ...(patch.about === undefined ? {} : { about: patch.about }),
        })
        .where(eq(users.id, userId));
    }
    if (patch.username !== undefined) await setName(tx, { userId }, patch.username, words);
  });
}

/**
 * A card for the account that matches, unless it is deleted or banned. It says
 * `blocked` to a viewer who blocked them, and to nobody else.
 */
async function cardOf(
  db: Database,
  userId: string,
  viewerId: string,
): Promise<PersonCard | null> {
  const [row] = await db
    .select()
    .from(users)
    .where(and(eq(users.id, userId), isNull(users.deletedAt)))
    .limit(1);
  if (!row || (await banOnUser(db, row.id))) return null;
  const { mine } = await blockBetween(db, viewerId, row.id);
  const pictured = row.avatarKey !== null && (await visiblePhotos(db, viewerId, [row.id])).has(row.id);
  return {
    id: row.id,
    display_name: shownName(row.displayName, row.nameSetAt),
    username: row.username,
    about: row.about,
    avatar_key: pictured ? row.avatarKey : null,
    ...(mine ? { blocked: true } : {}),
  };
}

/** The whole name, never a part of one. */
export async function cardByName(
  db: Database,
  name: string,
  viewerId: string,
): Promise<PersonCard | null> {
  const [row] = await db.select({ id: users.id }).from(users).where(eq(users.username, name));
  return row ? cardOf(db, row.id, viewerId) : null;
}

export async function channelByName(db: Database, name: string): Promise<ChannelCard | null> {
  const [row] = await db
    .select({
      id: chats.id,
      title: chats.title,
      description: chats.description,
      avatar_key: chats.avatarKey,
    })
    .from(chats)
    .where(and(eq(chats.username, name), eq(chats.kind, "channel"), isNull(chats.takenDownAt)));
  if (!row) return null;
  const [counted] = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(chatMembers)
    .where(and(eq(chatMembers.chatId, row.id), isNull(chatMembers.leftAt)));
  return { ...row, username: name, member_count: counted?.count ?? 0 };
}

export async function cardByToken(
  db: Database,
  token: string,
  viewerId: string,
): Promise<PersonCard | null> {
  const [row] = await db
    .select({ id: personalLinks.userId })
    .from(personalLinks)
    .where(eq(personalLinks.token, token));
  return row ? cardOf(db, row.id, viewerId) : null;
}

/**
 * The card of someone the viewer can already see: themselves, someone in a
 * direct chat or group with them, someone a channel's member list shows them
 * (see `seesEveryone` in chats.ts), or someone they have blocked, whose page is
 * where the block is lifted. Null for everybody else.
 */
export async function cardShownTo(
  db: Database,
  viewerId: string,
  userId: string,
): Promise<PersonCard | null> {
  if (
    userId.toLowerCase() !== viewerId.toLowerCase() &&
    !(await blockBetween(db, viewerId, userId)).mine
  ) {
    const mine = alias(chatMembers, "mine");
    const theirs = alias(chatMembers, "theirs");
    const [shared] = await db
      .select({ chatId: mine.chatId })
      .from(mine)
      .innerJoin(chats, eq(chats.id, mine.chatId))
      .innerJoin(theirs, eq(theirs.chatId, mine.chatId))
      .where(
        and(
          eq(mine.userId, viewerId),
          isNull(mine.leftAt),
          eq(theirs.userId, userId),
          isNull(theirs.leftAt),
          or(ne(chats.kind, "channel"), ne(mine.role, "member"), ne(theirs.role, "member")),
        ),
      )
      .limit(1);
    if (!shared) return null;
  }
  return cardOf(db, userId, viewerId);
}

/** The people someone has a direct chat with, newest chats first. */
export async function directContactIds(
  db: Database,
  userId: string,
  limit = 1000,
): Promise<string[]> {
  const mine = alias(chatMembers, "mine");
  const theirs = alias(chatMembers, "theirs");
  const rows = await db
    .select({ userId: theirs.userId })
    .from(mine)
    .innerJoin(chats, and(eq(chats.id, mine.chatId), eq(chats.kind, "direct")))
    .innerJoin(theirs, and(eq(theirs.chatId, mine.chatId), ne(theirs.userId, mine.userId)))
    .where(eq(mine.userId, userId))
    .orderBy(desc(chats.createdAt))
    .limit(limit);
  return rows.map((r) => r.userId);
}

/** 128 random bits: nothing about a person is in it, and it cannot be guessed. */
function newToken(): string {
  return randomBytes(16).toString("base64url");
}

/** The token of someone's own link, made the first time it is asked for. */
export async function linkToken(db: Database, userId: string): Promise<string> {
  await db.insert(personalLinks).values({ userId, token: newToken() }).onConflictDoNothing();
  const [row] = await db
    .select({ token: personalLinks.token })
    .from(personalLinks)
    .where(eq(personalLinks.userId, userId));
  return row!.token;
}

/** A new token; the old one stops working at once. */
export async function replaceLinkToken(db: Database, userId: string): Promise<string> {
  const token = newToken();
  await db
    .insert(personalLinks)
    .values({ userId, token })
    .onConflictDoUpdate({
      target: personalLinks.userId,
      set: { token, createdAt: new Date() },
    });
  return token;
}
