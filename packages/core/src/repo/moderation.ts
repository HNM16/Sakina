import { and, eq, gt, gte, inArray, isNull, or, sql } from "drizzle-orm";
import type { Redis } from "ioredis";
import type { Database } from "@sakina/db";
import {
  bans,
  chatMembers,
  chats,
  deviceFingerprintUsers,
  messages,
  teamLog,
  users,
  withheldFiles,
} from "@sakina/db";
import type { Message, MessagePayload, ServerFrame } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { publishFanout } from "../fanout.js";
import { fileKeys } from "../media.js";
import { photoFiles } from "../photo.js";
import type { StorageProvider } from "../storage.js";
import { banAccount, banUserAndDevices, type Banned } from "./bans.js";
import {
  getMemberIds,
  invalidateMemberCache,
  listChatsForUser,
  MEMBER_PREVIEW_LIMIT,
} from "./chats.js";
import { announceChange, takeChangeNumbers } from "./changes.js";
import { DELETED_TEXT, toWireMessage } from "./messages.js";
import { withholdName } from "./names.js";
import { directContactIds } from "./people.js";
import { takeDownPhoto, userFrames } from "./photos.js";
import { getReport } from "./reports.js";
import { writeTeamLog, type Stamp } from "./team-log.js";
import { findById, toPublicUser } from "./users.js";

/**
 * What the team can do about a report. No route calls these: they are for the
 * team's command. Each writes who did it and why in the same transaction as the
 * change, and tells connected phones after the commit when given `redis`.
 */

/**
 * For apps that do not know `changed`: a changed message is sent to them again
 * as a `message` only while it is this near the end of its chat. A phone that
 * asks for the latest messages gets this many, so one that did not have it yet
 * leaves no hole before it.
 */
export const RESEND_WITHIN = 50;

/** How long the address of a reported file works. */
const OPEN_FOR_SECONDS = 300;

type Report = NonNullable<Awaited<ReturnType<typeof getReport>>>;

interface MessageSnapshot {
  payload: MessagePayload;
  sender_id: string;
  chat_kind: string;
}

export type PersonField = "name" | "username" | "about" | "photo";
export type ClearField = PersonField | "title";

async function reportOf(db: Database, reportId: string): Promise<Report> {
  const report = await getReport(db, reportId);
  if (!report) throw new DomainError("not_found", `no report ${reportId}`);
  return report;
}

/** The person behind a report: reported, the writer of the message, or the room's owner. */
export async function personBehind(db: Database, reportId: string): Promise<string> {
  const report = await reportOf(db, reportId);
  if (report.subjectKind === "user") return report.subjectId;
  if (report.subjectKind === "message") return (report.snapshot as MessageSnapshot).sender_id;
  if (report.ownerId) return report.ownerId;
  throw new DomainError("not_found", "that room has no owner");
}

async function publish(
  redis: Redis | undefined,
  userIds: string[],
  frame: ServerFrame,
): Promise<void> {
  if (!redis) return;
  try {
    await publishFanout(redis, { user_ids: userIds, frame });
  } catch (err) {
    console.error("could not tell connected phones", err);
  }
}

/**
 * Tells connected members of changed messages of one chat: a `changed` frame for
 * each, and for apps that do not know it the message again when it is near enough
 * the end. Somebody who deleted one for themselves hears nothing of it.
 */
async function resend(
  db: Database,
  redis: Redis | undefined,
  chatId: string,
  changed: Message[],
  lastSeq: number,
): Promise<void> {
  if (!redis || changed.length === 0) return;
  for (const message of changed) {
    try {
      const told = await announceChange(db, redis, message);
      if (message.seq > lastSeq - RESEND_WITHIN) {
        await publish(redis, told, { t: "message", d: message });
      }
    } catch (err) {
      console.error("could not tell the phones of a change", err);
    }
  }
}

export interface OpenedMessage {
  payload: MessagePayload;
  senderId: string;
  /** An address for each file of the message, good for a few minutes. */
  files: { key: string; url: string }[];
}

/** Addresses for both sizes of the photo a reported person or room showed. */
export async function openReportedPhoto(
  db: Database,
  storage: Pick<StorageProvider, "createDownloadUrl">,
  reportId: string,
  stamp: Stamp,
): Promise<{ key: string; url: string }[]> {
  const report = await reportOf(db, reportId);
  const { photo } = report.snapshot as { photo?: string };
  if (!photo) throw new DomainError("bad_request", "that report holds no photo");
  await writeTeamLog(db, {
    ...stamp,
    action: "open_photo",
    reportId,
    subjectKind: report.subjectKind,
    subjectId: report.subjectId,
  });
  const files = [];
  for (const key of photoFiles(photo)) {
    files.push({ key, url: await storage.createDownloadUrl(key, OPEN_FOR_SECONDS) });
  }
  return files;
}

/** A reported message as it was when reported, with its file. */
export async function openReportedMessage(
  db: Database,
  storage: Pick<StorageProvider, "createDownloadUrl">,
  reportId: string,
  stamp: Stamp,
): Promise<OpenedMessage> {
  const report = await reportOf(db, reportId);
  if (report.subjectKind !== "message") {
    throw new DomainError("bad_request", "only a reported message can be opened");
  }
  const snapshot = report.snapshot as MessageSnapshot;
  // Written down before anything is shown.
  await writeTeamLog(db, {
    ...stamp,
    action: "open_message",
    reportId,
    subjectKind: "message",
    subjectId: report.subjectId,
  });
  const files = [];
  for (const key of fileKeys(snapshot.payload)) {
    files.push({ key, url: await storage.createDownloadUrl(key, OPEN_FOR_SECONDS) });
  }
  return { payload: snapshot.payload, senderId: snapshot.sender_id, files };
}

export type Done = "done" | "already";

/**
 * Takes a reported message down for everybody in its chat: its words are
 * replaced and no address is given out for its files any more. The report keeps
 * its own copy, and the file stays in storage while it does. Doing it again
 * changes nothing and tells the phones once more, for when they could not be told.
 */
export async function takeDownMessage(
  db: Database,
  reportId: string,
  stamp: Stamp,
  redis?: Redis,
): Promise<Done> {
  const report = await reportOf(db, reportId);
  if (report.subjectKind !== "message" || !report.chatId || report.seq === null) {
    throw new DomainError("bad_request", "that report is not of a message");
  }
  const chatId = report.chatId;
  const seq = Number(report.seq);

  const outcome = await db.transaction(async (tx) => {
    // The chat first, which is what every new message waits for.
    const [chat] = await tx
      .select({ lastSeq: chats.lastSeq })
      .from(chats)
      .where(eq(chats.id, chatId))
      .for("no key update");
    const at = and(eq(messages.chatId, chatId), eq(messages.seq, seq));
    const [row] = await tx.select().from(messages).where(at).for("no key update");
    if (!chat || !row || row.id !== report.subjectId) {
      throw new DomainError("not_found", "that message is not there any more");
    }

    const keys = [
      ...new Set([
        ...fileKeys(row.payload as MessagePayload),
        ...fileKeys((report.snapshot as MessageSnapshot).payload),
      ]),
    ];
    const withheld =
      keys.length === 0
        ? []
        : await tx
            .insert(withheldFiles)
            .values(keys.map((key) => ({ key })))
            .onConflictDoNothing()
            .returning({ key: withheldFiles.key });
    const already = row.deletedAt !== null && withheld.length === 0;

    const changed =
      row.deletedAt !== null
        ? [row]
        : await tx
            .update(messages)
            .set({
              type: "text",
              payload: { type: "text", text: DELETED_TEXT },
              editedAt: null,
              deletedAt: new Date(),
              changeSeq: await takeChangeNumbers(tx, chatId, 1),
            })
            .where(at)
            .returning();
    if (!already) {
      await writeTeamLog(tx, {
        ...stamp,
        action: "take_down_message",
        reportId,
        subjectKind: "message",
        subjectId: row.id,
        detail: { chat_id: chatId, seq },
      });
    }
    return { already, changed: changed.map(toWireMessage), lastSeq: Number(chat.lastSeq) };
  });

  await resend(db, redis, chatId, outcome.changed, outcome.lastSeq);
  return outcome.already ? "already" : "done";
}

/**
 * Takes a group or channel down: everybody leaves it, its @name is taken away,
 * and nobody can join it. What was written in it is kept and shown to nobody.
 * The room is the reported one, or the one the reported message is in. Doing it
 * again changes nothing and tells the phones once more.
 */
export async function takeDownRoom(
  db: Database,
  reportId: string,
  stamp: Stamp,
  redis?: Redis,
): Promise<Done> {
  const report = await reportOf(db, reportId);
  const chatId = report.chatId;
  if (!chatId) throw new DomainError("bad_request", "that report is not of a room");

  const outcome = await db.transaction(async (tx) => {
    const [chat] = await tx
      .select({ kind: chats.kind, takenDownAt: chats.takenDownAt })
      .from(chats)
      .where(eq(chats.id, chatId))
      .for("update");
    if (!chat) throw new DomainError("not_found", "that room is not there any more");
    if (chat.kind === "direct") {
      throw new DomainError("bad_request", "a direct chat is not a room");
    }
    if (chat.takenDownAt) {
      const told = await tx
        .select({ userId: chatMembers.userId })
        .from(chatMembers)
        .where(and(eq(chatMembers.chatId, chatId), gte(chatMembers.leftAt, chat.takenDownAt)));
      return { already: true, members: told.map((m) => m.userId) };
    }

    await withholdName(tx, { chatId });
    await tx.update(chats).set({ takenDownAt: new Date() }).where(eq(chats.id, chatId));
    const left = await tx
      .update(chatMembers)
      .set({ leftAt: new Date() })
      .where(and(eq(chatMembers.chatId, chatId), isNull(chatMembers.leftAt)))
      .returning({ userId: chatMembers.userId });
    await writeTeamLog(tx, {
      ...stamp,
      action: "take_down_room",
      reportId,
      subjectKind: "chat",
      subjectId: chatId,
      detail: { members: left.length },
    });
    return { already: false, members: left.map((m) => m.userId) };
  });

  invalidateMemberCache(chatId);
  await publish(redis, outcome.members, { t: "chat_removed", d: { chat_id: chatId } });
  return outcome.already ? "already" : "done";
}

/**
 * Takes away one thing a person shows: their name, @name, line about themselves
 * or photo. A cleared @name is kept from everybody for a time (see
 * `withholdName`); the rest they can set again.
 */
export async function clearPerson(
  db: Database,
  reportId: string,
  field: PersonField,
  stamp: Stamp,
  redis?: Redis,
): Promise<Done> {
  const report = await reportOf(db, reportId);
  if (report.subjectKind === "chat") {
    throw new DomainError("bad_request", "that report is of a room: clear its title");
  }
  const userId =
    report.subjectKind === "user"
      ? report.subjectId
      : (report.snapshot as MessageSnapshot).sender_id;

  const changed = await db.transaction(async (tx) => {
    const one = eq(users.id, userId);
    let changed: boolean;
    if (field === "username") {
      changed = await withholdName(tx, { userId });
    } else if (field === "photo") {
      // The files stay while the report holds them; the API's sweep removes them after.
      ({ changed } = await takeDownPhoto(tx, { userId }));
    } else {
      const [set, held] =
        field === "name"
          ? [{ displayName: "", nameSetAt: null }, sql`${users.nameSetAt} IS NOT NULL`]
          : [{ about: null }, sql`${users.about} IS NOT NULL`];
      const rows = await tx.update(users).set(set).where(and(one, held)).returning({ id: users.id });
      changed = rows.length > 0;
    }
    if (changed) {
      await writeTeamLog(tx, {
        ...stamp,
        action: `clear_${field}`,
        reportId,
        subjectKind: "user",
        subjectId: userId,
      });
    }
    return changed;
  });

  if (!changed) return "already";
  const user = await findById(db, userId);
  if (redis && user) {
    // The line about a person is not in the frame, so it is news to them alone.
    const others = field === "about" ? [] : await directContactIds(db, userId);
    for (const { user_ids, frame } of await userFrames(db, toPublicUser(user, true), [userId, ...others])) {
      await publish(redis, user_ids, frame);
    }
  }
  return "done";
}

/** Takes a reported room's picture down. */
export async function clearRoomPhoto(
  db: Database,
  reportId: string,
  stamp: Stamp,
  redis?: Redis,
): Promise<Done> {
  const report = await reportOf(db, reportId);
  const chatId = report.chatId;
  if (!chatId) throw new DomainError("bad_request", "that report is not of a room");

  const changed = await db.transaction(async (tx) => {
    const { changed } = await takeDownPhoto(tx, { chatId });
    if (changed) {
      await writeTeamLog(tx, {
        ...stamp,
        action: "clear_photo",
        reportId,
        subjectKind: "chat",
        subjectId: chatId,
      });
    }
    return changed;
  });
  if (!changed) return "already";
  // The files stay while the report holds them; the API's sweep removes them after.
  if (redis) await resendSummaries(db, redis, chatId);
  return "done";
}

/** Tells the members of a room what it looks like now. */
async function resendSummaries(db: Database, redis: Redis, chatId: string): Promise<void> {
  // The people a title change is announced to; the rest see it when they connect.
  const members = (await getMemberIds(db, chatId)).slice(0, MEMBER_PREVIEW_LIMIT);
  for (const userId of members) {
    const [summary] = await listChatsForUser(db, userId, chatId);
    if (summary) await publish(redis, [userId], { t: "chat", d: summary });
  }
}

/**
 * Takes a room's title away, also from the notices in its history that repeat
 * it. An app shows such a room by the people in it until it is named again.
 */
export async function clearTitle(
  db: Database,
  reportId: string,
  stamp: Stamp,
  redis?: Redis,
): Promise<Done> {
  const report = await reportOf(db, reportId);
  const chatId = report.chatId;
  if (!chatId) throw new DomainError("bad_request", "that report is not of a room");

  const outcome = await db.transaction(async (tx) => {
    const [chat] = await tx
      .select({ kind: chats.kind, title: chats.title, lastSeq: chats.lastSeq })
      .from(chats)
      .where(eq(chats.id, chatId))
      .for("update");
    if (!chat) throw new DomainError("not_found", "that room is not there any more");
    if (chat.kind === "direct") {
      throw new DomainError("bad_request", "a direct chat has no title");
    }
    if (chat.title === null) return null;

    await tx.update(chats).set({ title: null }).where(eq(chats.id, chatId));
    const notices = await tx
      .update(messages)
      .set({
        payload: sql`jsonb_set(${messages.payload}, '{meta}', (${messages.payload} -> 'meta') - 'title')`,
      })
      .where(
        and(
          eq(messages.chatId, chatId),
          eq(messages.type, "system"),
          sql`${messages.payload} -> 'meta' ->> 'title' IS NOT NULL`,
        ),
      )
      .returning();
    // So that a phone that was away hears of them too.
    if (notices.length > 0) {
      let changeSeq = await takeChangeNumbers(tx, chatId, notices.length);
      for (const notice of notices.sort((a, b) => Number(a.seq) - Number(b.seq))) {
        notice.changeSeq = changeSeq++;
        await tx
          .update(messages)
          .set({ changeSeq: notice.changeSeq })
          .where(and(eq(messages.chatId, chatId), eq(messages.seq, notice.seq)));
      }
    }
    await writeTeamLog(tx, {
      ...stamp,
      action: "clear_title",
      reportId,
      subjectKind: "chat",
      subjectId: chatId,
    });
    return { notices: notices.map(toWireMessage), lastSeq: Number(chat.lastSeq) };
  });

  if (!outcome) return "already";
  if (redis) {
    await resend(db, redis, chatId, outcome.notices, outcome.lastSeq);
    await resendSummaries(db, redis, chatId);
  }
  return "done";
}

export interface CloseOptions {
  /** Left out, the account is closed for good. */
  days?: number | undefined;
  /** Also bars the phones it was used on, and the other accounts seen on them. */
  devices?: boolean | undefined;
  reportId?: string | undefined;
}

/**
 * Closes an account: it is signed out everywhere, its push tokens are dropped,
 * and it cannot sign in while this stands.
 */
export async function closeAccount(
  db: Database,
  userId: string,
  stamp: Stamp,
  options: CloseOptions = {},
  redis?: Redis,
): Promise<Banned> {
  if (!(await findById(db, userId))) throw new DomainError("not_found", `no account ${userId}`);
  const expiresAt =
    options.days === undefined ? undefined : new Date(Date.now() + options.days * 86_400_000);
  const ban = options.devices ? banUserAndDevices : banAccount;
  return ban(
    db,
    userId,
    {
      reason: stamp.note,
      expiresAt,
      also: (tx, banned) =>
        writeTeamLog(tx, {
          ...stamp,
          action: "close_account",
          reportId: options.reportId,
          subjectKind: "user",
          subjectId: userId,
          detail: {
            days: options.days ?? null,
            accounts: banned.users,
            devices: banned.devices.length,
            ban_ids: banned.banIds,
          },
        }),
    },
    redis,
  );
}

export interface Opened {
  /** How many bans were lifted. Zero: the account was not closed. */
  lifted: number;
  /** A phone it was used on is still barred, by a ban on another account. */
  phoneStillBarred: boolean;
}

const standing = () =>
  and(isNull(bans.liftedAt), or(isNull(bans.expiresAt), gt(bans.expiresAt, new Date())));

/**
 * Opens a closed account. What was closed together with it, as its phones are
 * with `devices`, is opened with it. Its sign-ins stay ended: it signs in anew.
 */
export async function openAccount(
  db: Database,
  userId: string,
  stamp: Stamp,
  options: { reportId?: string | undefined } = {},
): Promise<Opened> {
  const lifted = await db.transaction(async (tx) => {
    const [user] = await tx
      .select({ id: users.id })
      .from(users)
      .where(eq(users.id, userId))
      .for("no key update");
    if (!user) throw new DomainError("not_found", `no account ${userId}`);

    const closings = await tx
      .select({ detail: teamLog.detail })
      .from(teamLog)
      .where(
        and(
          eq(teamLog.action, "close_account"),
          eq(teamLog.subjectKind, "user"),
          eq(teamLog.subjectId, userId),
        ),
      );
    const together = closings.flatMap((c) => (c.detail as { ban_ids: string[] }).ban_ids);
    const own = and(eq(bans.subject, "user"), eq(bans.subjectId, userId));
    const rows = await tx
      .update(bans)
      .set({ liftedAt: new Date(), liftedReason: stamp.note })
      .where(and(standing(), together.length > 0 ? or(own, inArray(bans.id, together)) : own))
      .returning({ id: bans.id });
    if (rows.length > 0) {
      await writeTeamLog(tx, {
        ...stamp,
        action: "open_account",
        reportId: options.reportId,
        subjectKind: "user",
        subjectId: userId,
        detail: { ban_ids: rows.map((r) => r.id) },
      });
    }
    return rows.length;
  });

  const [barred] = await db
    .select({ id: bans.id })
    .from(deviceFingerprintUsers)
    .innerJoin(
      bans,
      and(eq(bans.subject, "device"), eq(bans.subjectId, deviceFingerprintUsers.fingerprintId)),
    )
    .where(and(eq(deviceFingerprintUsers.userId, userId), standing()))
    .limit(1);
  return { lifted, phoneStillBarred: barred !== undefined };
}

/** Whether a file was taken down, so that no address is given out for it. */
export async function isWithheld(db: Database, key: string): Promise<boolean> {
  const [row] = await db
    .select({ key: withheldFiles.key })
    .from(withheldFiles)
    .where(eq(withheldFiles.key, key));
  return row !== undefined;
}
