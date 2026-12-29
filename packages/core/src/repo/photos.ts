import { and, eq, inArray, isNotNull, isNull, lt, ne, notExists, sql, type SQL } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chatMembers, chats, deletedFiles, messages, photos, users } from "@sakina/db";
import type { Message, PublicUser } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import type { FanoutEnvelope } from "../fanout.js";
import { assertPhoto, PHOTO_BYTES, PHOTO_SIDE, photoFile, photoFiles, photoIdOf, photoKey } from "../photo.js";
import type { StorageProvider } from "../storage.js";
import { toPublicUser, type AccountTx } from "./users.js";

/**
 * Photos of people and rooms: putting one up, taking it down, and who sees it.
 *
 * A person's photo is seen by themselves, by someone they have written to in
 * their direct chat, and by the others in a group with them that they chose:
 * one they made, or were put into by somebody they and that person have both
 * written to each other. A block changes nothing here. A room's picture is seen
 * by whoever can open the room's page.
 */

/** Whether `from` has written to `to` in their direct chat. */
function wrote(from: SQL, to: SQL): SQL {
  return sql`EXISTS (
    SELECT 1 FROM chats AS d
    JOIN chat_members AS f ON f.chat_id = d.id AND f.user_id = ${from}
    JOIN chat_members AS t ON t.chat_id = d.id AND t.user_id = ${to}
    JOIN messages AS w ON w.chat_id = d.id AND w.sender_id = f.user_id
    WHERE d.kind = 'direct')`;
}

/**
 * Whether `viewer` may see the photo of the person `owner`. Both are SQL for a
 * user id. `owners` names everybody asked about, so that no more of a large group
 * is looked at.
 */
function seesPerson(viewer: SQL, owner: SQL, owners: string[]): SQL {
  return sql`(${viewer} = ${owner}
    OR ${wrote(owner, viewer)}
    OR EXISTS (
      SELECT 1 FROM chat_members AS theirs
      JOIN chats AS g ON g.id = theirs.chat_id AND g.kind = 'group'
      JOIN chat_members AS mine
        ON mine.chat_id = g.id AND mine.user_id = ${viewer} AND mine.left_at IS NULL
      WHERE theirs.user_id = ${owner} AND ${inArray(sql`theirs.user_id`, owners)}
        AND theirs.left_at IS NULL
        AND (theirs.added_by = theirs.user_id
          OR (${wrote(sql`theirs.user_id`, sql`theirs.added_by`)}
            AND ${wrote(sql`theirs.added_by`, sql`theirs.user_id`)}))))`;
}

/** Which of these people's photos `viewerId` may see. */
export async function visiblePhotos(
  db: Database,
  viewerId: string,
  ownerIds: string[],
): Promise<Set<string>> {
  if (ownerIds.length === 0) return new Set();
  const rows = await db
    .select({ id: users.id })
    .from(users)
    .where(
      and(
        inArray(users.id, ownerIds),
        isNotNull(users.avatarKey),
        seesPerson(sql`${viewerId}::uuid`, sql`users.id`, ownerIds),
      ),
    );
  return new Set(rows.map((r) => r.id));
}

/**
 * The `user` frames that tell these people what somebody shows now, the photo
 * only to those who may see it.
 */
export async function userFrames(
  db: Database,
  user: PublicUser,
  recipients: string[],
): Promise<FanoutEnvelope[]> {
  const to = (userIds: string[], d: PublicUser): FanoutEnvelope[] =>
    userIds.length > 0 ? [{ user_ids: userIds, frame: { t: "user", d } }] : [];
  if (user.avatar_key === null || recipients.length === 0) return to(recipients, user);
  const rows = await db
    .select({ id: users.id })
    .from(users)
    .where(
      and(inArray(users.id, recipients), seesPerson(sql`users.id`, sql`${user.id}::uuid`, [user.id])),
    );
  const see = new Set(rows.map((r) => r.id));
  return [
    ...to(recipients.filter((id) => see.has(id)), user),
    ...to(recipients.filter((id) => !see.has(id)), { ...user, avatar_key: null }),
  ];
}

/**
 * The first message somebody with a photo writes in a direct chat is what lets
 * the other person see it: the `user` frame that shows it to them. Null for every
 * other message.
 */
export async function firstWordFrame(
  db: Database,
  { chat_id, sender_id, seq }: Message,
): Promise<FanoutEnvelope | null> {
  const [row] = await db
    .select({ user: users, readerId: chatMembers.userId })
    .from(users)
    .innerJoin(chats, and(eq(chats.id, chat_id), eq(chats.kind, "direct")))
    .innerJoin(chatMembers, and(eq(chatMembers.chatId, chats.id), ne(chatMembers.userId, users.id)))
    .where(
      and(
        eq(users.id, sender_id),
        isNotNull(users.avatarKey),
        notExists(
          db
            .select({ seq: messages.seq })
            .from(messages)
            .where(
              and(
                eq(messages.chatId, chat_id),
                eq(messages.senderId, sender_id),
                lt(messages.seq, seq),
              ),
            ),
        ),
      ),
    );
  return row
    ? { user_ids: [row.readerId], frame: { t: "user", d: toPublicUser(row.user, true) } }
    : null;
}

/** Whether an address for this photo may be given to this person now. */
export async function mayOpenPhoto(db: Database, viewerId: string, key: string): Promise<boolean> {
  const id = photoIdOf(key);
  if (!id) return false;
  const [photo] = await db.select().from(photos).where(eq(photos.id, id));

  if (photo?.userId) {
    const [shown] = await db
      .select({ id: users.id })
      .from(users)
      .where(and(eq(users.id, photo.userId), eq(users.avatarKey, key), isNull(users.deletedAt)));
    return shown !== undefined && (await visiblePhotos(db, viewerId, [shown.id])).has(shown.id);
  }
  if (photo?.chatId) {
    const [room] = await db
      .select({ kind: chats.kind, username: chats.username })
      .from(chats)
      .where(
        and(eq(chats.id, photo.chatId), eq(chats.avatarKey, key), isNull(chats.takenDownAt)),
      );
    if (!room) return false;
    // A channel with a public @name shows its page to anyone.
    if (room.kind === "channel" && room.username !== null) return true;
    const [member] = await db
      .select({ userId: chatMembers.userId })
      .from(chatMembers)
      .where(
        and(
          eq(chatMembers.chatId, photo.chatId),
          eq(chatMembers.userId, viewerId),
          isNull(chatMembers.leftAt),
        ),
      );
    return member !== undefined;
  }
  return false;
}

/** Records that somebody is about to upload a photo, and names it. */
export async function createPhoto(db: Database, uploaderId: string): Promise<string> {
  const [row] = await db.insert(photos).values({ uploaderId }).returning({ id: photos.id });
  return photoKey(row!.id);
}

export type PhotoTarget = { userId: string } | { chatId: string };

export interface PhotoChange {
  /** False when it was so already. */
  changed: boolean;
  /** Storage keys of the photo that is gone, put down for removal. */
  files: string[];
}

/**
 * Locks the person or room and reads what it shows. With `by`, the room must be
 * one they run.
 */
async function lockTarget(tx: AccountTx, target: PhotoTarget, by?: string): Promise<string | null> {
  if ("userId" in target) {
    const [row] = await tx
      .select({ avatarKey: users.avatarKey })
      .from(users)
      .where(eq(users.id, target.userId))
      .for("no key update");
    if (!row) throw new DomainError("not_found", "user not found");
    return row.avatarKey;
  }
  const [room] = await tx
    .select({ avatarKey: chats.avatarKey, kind: chats.kind, takenDownAt: chats.takenDownAt })
    .from(chats)
    .where(eq(chats.id, target.chatId))
    .for("no key update");
  if (!room || room.takenDownAt) throw new DomainError("not_found", "chat not found");
  if (room.kind === "direct") {
    throw new DomainError("bad_request", "a direct chat has no picture of its own");
  }
  if (by !== undefined) {
    const [member] = await tx
      .select({ role: chatMembers.role })
      .from(chatMembers)
      .where(
        and(
          eq(chatMembers.chatId, target.chatId),
          eq(chatMembers.userId, by),
          isNull(chatMembers.leftAt),
        ),
      );
    if (!member || member.role === "member") {
      throw new DomainError("forbidden", "only admins can do that");
    }
  }
  return room.avatarKey;
}

async function show(tx: AccountTx, target: PhotoTarget, key: string | null): Promise<void> {
  if ("userId" in target) {
    await tx.update(users).set({ avatarKey: key }).where(eq(users.id, target.userId));
  } else {
    await tx.update(chats).set({ avatarKey: key }).where(eq(chats.id, target.chatId));
  }
}

/** Forgets a photo that is no longer shown and puts its files down for removal. */
async function discard(tx: AccountTx, key: string | null): Promise<string[]> {
  const files = key === null ? [] : photoFiles(key);
  if (files.length === 0) return [];
  await tx.delete(photos).where(eq(photos.id, photoIdOf(key!)!));
  await tx
    .insert(deletedFiles)
    .values(files.map((file) => ({ key: file })))
    .onConflictDoNothing();
  return files;
}

/** Takes down what a person or room shows, within the caller's transaction. */
export async function takeDownPhoto(
  tx: AccountTx,
  target: PhotoTarget,
  by?: string,
): Promise<PhotoChange> {
  const old = await lockTarget(tx, target, by);
  if (old === null) return { changed: false, files: [] };
  await show(tx, target, null);
  return { changed: true, files: await discard(tx, old) };
}

export const removePhoto = (db: Database, target: PhotoTarget, by: string): Promise<PhotoChange> =>
  db.transaction((tx) => takeDownPhoto(tx, target, by));

/**
 * Puts an uploaded photo up, in place of the one before. Both files are read and
 * checked first; a pair that does not pass is thrown away.
 */
export async function setPhoto(
  db: Database,
  storage: Pick<StorageProvider, "read" | "remove">,
  by: string,
  key: string,
  target: PhotoTarget,
): Promise<PhotoChange> {
  const unknown = () => new DomainError("not_found", "photo not found");
  const id = photoIdOf(key);
  if (!id) throw unknown();
  const own = and(eq(photos.id, id), eq(photos.uploaderId, by));
  const [asked] = await db.select().from(photos).where(own);
  if (!asked) throw unknown();

  // One already up was checked when it was put there.
  if (asked.userId === null && asked.chatId === null) {
    for (const size of ["large", "small"] as const) {
      const bytes = await storage.read(photoFile(key, size), PHOTO_BYTES[size]);
      if (!bytes) throw new DomainError("bad_request", "upload both files of the photo first");
      try {
        assertPhoto(bytes, PHOTO_SIDE[size]);
      } catch (err) {
        await db.delete(photos).where(own);
        for (const file of photoFiles(key)) await storage.remove(file);
        throw err;
      }
    }
  }

  return db.transaction(async (tx) => {
    // The person or room first, as when a photo is taken down: two requests about
    // one photo wait for each other in one order.
    const old = await lockTarget(tx, target, by);
    const [photo] = await tx.select().from(photos).where(own).for("update");
    if (!photo) throw unknown();
    if (photo.userId !== null || photo.chatId !== null) {
      // The same request again, its answer lost on the way.
      const here =
        "userId" in target ? photo.userId === target.userId.toLowerCase() : photo.chatId === target.chatId.toLowerCase();
      if (here && old === key) return { changed: false, files: [] };
      throw unknown();
    }
    await show(tx, target, key);
    await tx.update(photos).set(target).where(eq(photos.id, id));
    return { changed: true, files: await discard(tx, old) };
  });
}
