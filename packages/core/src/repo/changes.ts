import { and, asc, eq, gt, inArray, isNull, lte, sql } from "drizzle-orm";
import type { Redis } from "ioredis";
import type { Database } from "@sakina/db";
import { chatMembers, chats, deletedFiles, hiddenMessages, messages } from "@sakina/db";
import type { Message, MessageChanges, MessagePayload } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { publishFanout } from "../fanout.js";
import { fileKeys } from "../media.js";
import { photoOfFile } from "../photo.js";
import type { StorageProvider } from "../storage.js";
import { dropUnstorable } from "../text.js";
import { getMemberIds } from "./chats.js";
import {
  DELETED_TEXT,
  hiddenFrom,
  mayWrite,
  shownTo,
  toViewerMessage,
  toWireMessage,
  writeRefusal,
} from "./messages.js";
import { isHeldByReport, messageShows } from "./reports.js";
import type { AccountTx } from "./users.js";

/**
 * Changing and deleting messages, and telling a phone that was away.
 *
 * A message keeps its `seq` for good. Every change of it takes the next number of
 * its chat's `change_seq` and writes that on the message, so a phone asks for
 * what changed after the last number it has, and gets each changed message once,
 * as it now is. What one person deletes for themselves is counted the same way,
 * by member (`hide_seq`), and nobody else sees that count move.
 */

/**
 * How long after sending its words can be changed, by the server's clock. Apps
 * offer it for 48 hours; the hour on top lets a change made near the end arrive
 * over a slow connection.
 */
export const EDIT_WINDOW_HOURS = 49;
/** A caption is shorter than a message. */
const CAPTION_MAX_LENGTH = 1024;
/** Changed messages in one answer; `more_changes` says there are further ones. */
export const CHANGES_PAGE = 200;

/** What a person writes or uploads. The rest is written by the server. */
const OWN_TYPES: readonly MessagePayload["type"][] = ["text", "media", "voice"];

function notFound(): DomainError {
  return new DomainError("not_found", "message not found");
}

/**
 * Takes `count` numbers from a chat's change counter and returns the first. The
 * row lock it takes, until the commit, keeps the numbers in the order they are
 * seen.
 */
export async function takeChangeNumbers(
  tx: AccountTx,
  chatId: string,
  count: number,
): Promise<number> {
  const [chat] = await tx
    .update(chats)
    .set({ changeSeq: sql`${chats.changeSeq} + ${count}` })
    .where(eq(chats.id, chatId))
    .returning({ changeSeq: chats.changeSeq });
  return Number(chat!.changeSeq) - count + 1;
}

export interface MessageRef {
  chatId: string;
  seq: number;
  userId: string;
}

const at = (ref: MessageRef) => and(eq(messages.chatId, ref.chatId), eq(messages.seq, ref.seq));

const membership = (ref: MessageRef) =>
  and(
    eq(chatMembers.chatId, ref.chatId),
    eq(chatMembers.userId, ref.userId),
    isNull(chatMembers.leftAt),
  );

/**
 * The message, locked with its chat, for the one who wrote it. Its writer is
 * answered also after leaving the chat. To anybody else it does not exist when
 * they are outside the chat, or it is from before the chat starts for them.
 */
async function ownMessage(tx: AccountTx, ref: MessageRef) {
  // The chat first, which is the order every writer of messages takes.
  await tx.select({ id: chats.id }).from(chats).where(eq(chats.id, ref.chatId)).for("no key update");
  const [row] = await tx.select().from(messages).where(at(ref)).for("no key update");
  if (!row) throw notFound();
  if (row.senderId !== ref.userId) {
    const [member] = await tx
      .select({ historyAfterSeq: chatMembers.historyAfterSeq })
      .from(chatMembers)
      .where(membership(ref));
    if (!member || ref.seq <= member.historyAfterSeq) throw notFound();
    throw new DomainError("forbidden", "only your own message can be changed or deleted");
  }
  return row;
}

export interface Changed {
  message: Message;
  /** False when the request found nothing to do, so there is nothing to tell. */
  changed: boolean;
}

/** The payload with new words: the text of a message, or the caption of a file. */
function withWords(payload: MessagePayload, typed: string): MessagePayload {
  const words = dropUnstorable(typed);
  if (payload.type === "text") {
    if (words === "") throw new DomainError("bad_request", "a message cannot be empty");
    return { ...payload, text: words };
  }
  if (payload.type === "media") {
    if (words.length > CAPTION_MAX_LENGTH) {
      throw new DomainError("bad_request", `a caption holds ${CAPTION_MAX_LENGTH} characters`);
    }
    const { caption: _, ...rest } = payload;
    return words === "" ? rest : { ...rest, caption: words };
  }
  throw new DomainError("bad_request", "that message has no words to change");
}

/**
 * Changes the words of your own message, while you may still write in the chat
 * and it was sent less than [EDIT_WINDOW_HOURS] hours ago. The earlier words are not
 * kept; a report made before holds its own copy.
 */
export async function editMessage(
  db: Database,
  ref: MessageRef,
  text: string,
): Promise<Changed> {
  return db.transaction(async (tx) => {
    const row = await ownMessage(tx, ref);
    if (row.deletedAt) throw new DomainError("not_found", "that message was deleted");

    const before = row.payload as MessagePayload;
    const payload = withWords(before, text);

    const wordsOf = (p: MessagePayload) =>
      p.type === "text" ? p.text : p.type === "media" ? (p.caption ?? "") : "";
    // The same words again, as after a lost answer: nothing changed, whatever has
    // become of the chat meanwhile.
    if (wordsOf(payload) === wordsOf(before)) return { message: toWireMessage(row), changed: false };

    const [allowed] = await tx
      .select({ id: chats.id })
      .from(chats)
      .where(and(eq(chats.id, ref.chatId), mayWrite(ref.chatId, ref.userId)));
    if (!allowed) throw await writeRefusal(tx, ref.chatId, ref.userId);

    const [inTime] = await tx
      .select({ seq: messages.seq })
      .from(messages)
      .where(
        and(
          at(ref),
          gt(messages.createdAt, sql`now() - make_interval(hours => ${EDIT_WINDOW_HOURS})`),
        ),
      );
    if (!inTime) {
      throw new DomainError("too_late", "it is too late to change this message");
    }

    const changeSeq = await takeChangeNumbers(tx, ref.chatId, 1);
    const [edited] = await tx
      .update(messages)
      .set({ payload, editedAt: new Date(), changeSeq })
      .where(at(ref))
      .returning();
    return { message: toWireMessage(edited!), changed: true };
  });
}

/**
 * Deletes your own message for everybody, however old and also where you may no
 * longer write. Its words and what it answered are removed at once; its number
 * stays. Its files are put down for [removeDeletedFiles].
 */
export async function deleteForEveryone(
  db: Database,
  ref: MessageRef,
): Promise<Changed & { files: string[] }> {
  return db.transaction(async (tx) => {
    const row = await ownMessage(tx, ref);
    if (!OWN_TYPES.includes(row.type)) {
      throw new DomainError("bad_request", "a notice cannot be deleted for everyone");
    }
    if (row.deletedAt) return { message: toWireMessage(row), changed: false, files: [] };

    const files = fileKeys(row.payload as MessagePayload);
    if (files.length > 0) {
      await tx
        .insert(deletedFiles)
        .values(files.map((key) => ({ key })))
        // Listed before, for another message: it is to be removed again.
        .onConflictDoUpdate({ target: deletedFiles.key, set: { removedAt: null } });
    }
    const changeSeq = await takeChangeNumbers(tx, ref.chatId, 1);
    const [gone] = await tx
      .update(messages)
      .set({
        type: "text",
        payload: { type: "text", text: DELETED_TEXT },
        editedAt: null,
        deletedAt: new Date(),
        changeSeq,
      })
      .where(at(ref))
      .returning();
    return { message: toWireMessage(gone!), changed: true, files };
  });
}

export interface Hidden {
  /** The message as this person is now shown it. */
  message: Message;
  hideSeq: number;
  changed: boolean;
}

/**
 * Deletes a message of a chat you are in for yourself alone, on all your devices.
 * Nobody else is told.
 */
export async function deleteForMe(db: Database, ref: MessageRef): Promise<Hidden> {
  return db.transaction(async (tx) => {
    // The chat first, as everywhere: a room being taken down waits, or this does.
    await tx.select({ id: chats.id }).from(chats).where(eq(chats.id, ref.chatId)).for("key share");
    // One deletion at a time for a member: the count is theirs.
    const [member] = await tx
      .select({ hideSeq: chatMembers.hideSeq, historyAfterSeq: chatMembers.historyAfterSeq })
      .from(chatMembers)
      .where(membership(ref))
      .for("no key update");
    if (!member || ref.seq <= member.historyAfterSeq) throw notFound();
    const [row] = await tx.select().from(messages).where(at(ref));
    if (!row) throw notFound();

    const [already] = await tx
      .select()
      .from(hiddenMessages)
      .where(
        and(
          eq(hiddenMessages.userId, ref.userId),
          eq(hiddenMessages.chatId, ref.chatId),
          eq(hiddenMessages.seq, ref.seq),
        ),
      );
    if (already) {
      return {
        message: toViewerMessage(row, already.at),
        hideSeq: Number(already.hideSeq),
        changed: false,
      };
    }

    const hideSeq = Number(member.hideSeq) + 1;
    await tx.update(chatMembers).set({ hideSeq }).where(membership(ref));
    const [hidden] = await tx
      .insert(hiddenMessages)
      .values({ userId: ref.userId, chatId: ref.chatId, seq: ref.seq, hideSeq })
      .returning();
    return { message: toViewerMessage(row, hidden!.at), hideSeq, changed: true };
  });
}

/**
 * Tells the members who are connected that a message has changed or is gone.
 * Somebody who deleted it for themselves hears nothing more of it, and somebody it
 * was never shown to nothing at all. Call it after the commit. Gives back who was told.
 */
export async function announceChange(
  db: Database,
  redis: Redis,
  message: Message,
  excludeDeviceId?: string,
): Promise<string[]> {
  const members = await getMemberIds(db, message.chat_id, message.seq);
  const hidden = await hiddenBy(db, message.chat_id, message.seq);
  const told = members.filter((id) => !hidden.has(id));
  await publishFanout(redis, {
    user_ids: told,
    frame: { t: "changed", d: { message } },
    exclude_device_id: excludeDeviceId,
  });
  return told;
}

/** Who has deleted this message for themselves. */
export async function hiddenBy(db: Database, chatId: string, seq: number): Promise<Set<string>> {
  const rows = await db
    .select({ userId: hiddenMessages.userId })
    .from(hiddenMessages)
    .where(and(eq(hiddenMessages.chatId, chatId), eq(hiddenMessages.seq, seq)));
  return new Set(rows.map((r) => r.userId));
}

/** The two counts of a chat for one member, or null when they are not in it. */
export interface ChangeState {
  changeSeq: number;
  hideSeq: number;
}

export async function changeState(
  db: Database,
  chatId: string,
  userId: string,
): Promise<ChangeState | null> {
  const [row] = await db
    .select({ changeSeq: chats.changeSeq, hideSeq: chatMembers.hideSeq })
    .from(chatMembers)
    .innerJoin(chats, eq(chats.id, chatMembers.chatId))
    .where(
      and(
        eq(chatMembers.chatId, chatId),
        eq(chatMembers.userId, userId),
        isNull(chatMembers.leftAt),
      ),
    );
  return row ? { changeSeq: Number(row.changeSeq), hideSeq: Number(row.hideSeq) } : null;
}

export interface ChangesQuery {
  chatId: string;
  userId: string;
  /** Read with [changeState] before this is asked: it bounds what is read. */
  state: ChangeState;
  afterChange: number;
  afterHide: number;
  /** The newest message the phone holds. Later ones reach it as they now are. */
  upToSeq?: number | undefined;
}

/**
 * What changed for one person after the two numbers their phone has: each message
 * once, as they are now shown it, and the numbers to keep. A message not changed
 * since is not read at all.
 */
export async function getChanges(db: Database, query: ChangesQuery): Promise<MessageChanges> {
  const { state, chatId, userId } = query;
  const inRange =
    query.upToSeq === undefined ? undefined : lte(messages.seq, query.upToSeq);

  const changed =
    query.afterChange >= state.changeSeq
      ? []
      : await db
          .select({ message: messages })
          .from(messages)
          .leftJoin(hiddenMessages, hiddenFrom(userId))
          .where(
            and(
              eq(messages.chatId, chatId),
              gt(messages.changeSeq, query.afterChange),
              lte(messages.changeSeq, state.changeSeq),
              // One they deleted for themselves is gone for them: it comes below,
              // once, and later changes of it are nothing to them.
              isNull(hiddenMessages.seq),
              shownTo(userId, chatId),
              inRange,
            ),
          )
          .orderBy(asc(messages.changeSeq))
          .limit(CHANGES_PAGE + 1);

  const hidden =
    query.afterHide >= state.hideSeq
      ? []
      : await db
          .select({ message: messages, hiddenAt: hiddenMessages.at, hideSeq: hiddenMessages.hideSeq })
          .from(hiddenMessages)
          .innerJoin(
            messages,
            and(eq(messages.chatId, hiddenMessages.chatId), eq(messages.seq, hiddenMessages.seq)),
          )
          .where(
            and(
              eq(hiddenMessages.userId, userId),
              eq(hiddenMessages.chatId, chatId),
              gt(hiddenMessages.hideSeq, query.afterHide),
              lte(hiddenMessages.hideSeq, state.hideSeq),
              shownTo(userId, chatId),
              inRange,
            ),
          )
          .orderBy(asc(hiddenMessages.hideSeq))
          .limit(CHANGES_PAGE + 1);

  const moreChanged = changed.length > CHANGES_PAGE;
  const moreHidden = hidden.length > CHANGES_PAGE;
  const changedPage = changed.slice(0, CHANGES_PAGE);
  const hiddenPage = hidden.slice(0, CHANGES_PAGE);

  return {
    changes: [
      ...changedPage.map((row) => toWireMessage(row.message)),
      ...hiddenPage.map((row) => toViewerMessage(row.message, row.hiddenAt)),
    ],
    change_seq: moreChanged ? Number(changedPage.at(-1)!.message.changeSeq) : state.changeSeq,
    hide_seq: moreHidden ? Number(hiddenPage.at(-1)!.hideSeq) : state.hideSeq,
    more_changes: moreChanged || moreHidden,
  };
}

/** Whether a message that is still there shows this file. */
async function isShown(db: Database, key: string): Promise<boolean> {
  // A photo is listed only once nothing shows it, and it is never put up again.
  return photoOfFile(key) === null && (await messageShows(db, key));
}

/** Whether a file was put down for removal. It is not uploaded again after that. */
export async function isListedForRemoval(db: Database, key: string): Promise<boolean> {
  const [row] = await db
    .select({ key: deletedFiles.key })
    .from(deletedFiles)
    .where(eq(deletedFiles.key, key));
  return row !== undefined;
}

/** Whether a file went with its message, so that no address is given out for it. */
export async function isDeletedFile(db: Database, key: string): Promise<boolean> {
  return (await isListedForRemoval(db, key)) && !(await isShown(db, key));
}

/**
 * Whether a file is only in messages from before its chat starts for this member,
 * so that no address is given out for it to them.
 */
export async function isFileFromBefore(
  db: Database,
  key: string,
  chatId: string,
  userId: string,
): Promise<boolean> {
  const [member] = await db
    .select({ start: chatMembers.historyAfterSeq })
    .from(chatMembers)
    .where(and(eq(chatMembers.chatId, chatId), eq(chatMembers.userId, userId)));
  const start = member?.start ?? 0;
  if (start === 0) return false;
  return (
    (await messageShows(db, key, lte(messages.seq, start))) &&
    !(await messageShows(db, key, gt(messages.seq, start)))
  );
}

/** Files looked at in one query. */
const REMOVAL_BATCH = 500;

/**
 * Removes from storage the files of deleted messages that nothing holds: not a
 * message still there, not an open report, not a report of harm to a child. Name
 * `keys` to look at those alone. Safe to run again at any time; a file that could
 * not be removed waits for the next run.
 */
export async function removeDeletedFiles(
  db: Database,
  storage: Pick<StorageProvider, "remove">,
  keys?: string[],
): Promise<void> {
  if (keys?.length === 0) return;
  for (let after = ""; ; ) {
    const waiting = await db
      .select({ key: deletedFiles.key })
      .from(deletedFiles)
      .where(
        and(
          isNull(deletedFiles.removedAt),
          gt(deletedFiles.key, after),
          keys ? inArray(deletedFiles.key, keys) : undefined,
        ),
      )
      .orderBy(asc(deletedFiles.key))
      .limit(REMOVAL_BATCH);

    for (const { key } of waiting) {
      try {
        // One that another message shows stays on the list: that message may be
        // going at this very moment.
        if ((await isShown(db, key)) || (await isHeldByReport(db, key))) continue;
        await storage.remove(key);
        await db
          .update(deletedFiles)
          .set({ removedAt: new Date() })
          .where(eq(deletedFiles.key, key));
      } catch (err) {
        console.error("could not remove a deleted file", key, err);
      }
    }

    if (waiting.length < REMOVAL_BATCH) return;
    after = waiting.at(-1)!.key;
  }
}
