import { and, desc, eq, gt, isNotNull, isNull, lt, ne, or, sql, type SQL } from "drizzle-orm";
import type { Redis } from "ioredis";
import type { Database } from "@sakina/db";
import { chatMembers, chats, messages, reports, users } from "@sakina/db";
import type { MessagePayload, ReportAnswer, ReportReason, ReportTarget } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { publishFanout } from "../fanout.js";
import { fileKeys } from "../media.js";
import { photoFiles, photoIdOf, photoOfFile } from "../photo.js";
import type { StorageProvider } from "../storage.js";
import { writeTeamLog } from "./team-log.js";
import { shownName, type AccountTx } from "./users.js";

/**
 * Reports. A person can report what they can see; the report keeps the thing as
 * it was, and waits for somebody on the team. The reported side is told nothing.
 */

/**
 * What is kept of the thing reported. Never an email address or a phone number.
 * `photo` is the key of the photo it showed, when it showed one.
 */
export type ReportSnapshot =
  | { display_name: string; about: string | null; username: string | null; photo?: string }
  | {
      kind: string;
      title: string | null;
      description: string | null;
      username: string | null;
      photo?: string;
    }
  | {
      payload: MessagePayload;
      sender_id: string;
      created_at: number;
      chat_kind: string;
      chat_title: string | null;
    };

const photoKept = (avatarKey: string | null): { photo?: string } =>
  avatarKey !== null && photoIdOf(avatarKey) ? { photo: avatarKey } : {};

interface Subject {
  subjectKind: "user" | "chat" | "message";
  subjectId: string;
  chatId: string | null;
  seq: number | null;
  snapshot: ReportSnapshot;
}

/** What the reporter cannot see is answered like what does not exist. */
function notFound(): DomainError {
  return new DomainError("not_found", "not found");
}

async function person(tx: AccountTx, reporterId: string, id: string): Promise<Subject> {
  if (id.toLowerCase() === reporterId.toLowerCase()) {
    throw new DomainError("bad_request", "you cannot report yourself");
  }
  const [row] = await tx
    .select()
    .from(users)
    .where(and(eq(users.id, id), isNull(users.deletedAt)))
    // Held until the report is kept, as a message is below: a photo taken down
    // meanwhile waits, and then its files are held.
    .for("share");
  if (!row) throw notFound();
  return {
    subjectKind: "user",
    subjectId: row.id,
    chatId: null,
    seq: null,
    snapshot: {
      display_name: shownName(row.displayName, row.nameSetAt),
      about: row.about,
      username: row.username,
      ...photoKept(row.avatarKey),
    },
  };
}

/** A group the reporter is in; a channel they are in or one with a public @name. */
async function room(tx: AccountTx, reporterId: string, id: string): Promise<Subject> {
  const [chat] = await tx.select().from(chats).where(eq(chats.id, id)).for("share");
  if (!chat) throw notFound();
  if (!(chat.kind === "channel" && chat.username !== null)) {
    const [member] = await tx
      .select({ userId: chatMembers.userId })
      .from(chatMembers)
      .where(
        and(
          eq(chatMembers.chatId, id),
          eq(chatMembers.userId, reporterId),
          isNull(chatMembers.leftAt),
        ),
      );
    if (!member) throw notFound();
  }
  if (chat.kind === "direct") {
    throw new DomainError("bad_request", "report the person, not the chat with them");
  }
  return {
    subjectKind: "chat",
    subjectId: chat.id,
    chatId: chat.id,
    seq: null,
    snapshot: {
      kind: chat.kind,
      title: chat.title,
      description: chat.description,
      username: chat.username,
      ...photoKept(chat.avatarKey),
    },
  };
}

/** A message shown to the reporter in a chat they are in, written by somebody else. */
async function message(
  tx: AccountTx,
  reporterId: string,
  chatId: string,
  seq: number,
): Promise<Subject> {
  const [row] = await tx
    .select({ message: messages, chatKind: chats.kind, chatTitle: chats.title })
    .from(messages)
    .innerJoin(chats, eq(chats.id, messages.chatId))
    .innerJoin(
      chatMembers,
      and(
        eq(chatMembers.chatId, messages.chatId),
        eq(chatMembers.userId, reporterId),
        isNull(chatMembers.leftAt),
        gt(messages.seq, chatMembers.historyAfterSeq),
      ),
    )
    // A deleted message has nothing left to report.
    .where(and(eq(messages.chatId, chatId), eq(messages.seq, seq), isNull(messages.deletedAt)))
    // Held until the report is kept: a deletion that comes meanwhile waits, and
    // then finds the report holding the message's file.
    .for("share", { of: messages });
  if (!row) throw notFound();
  if (row.message.type === "system") {
    throw new DomainError("bad_request", "a notice cannot be reported");
  }
  if (row.message.senderId === reporterId.toLowerCase()) {
    throw new DomainError("bad_request", "you cannot report your own message");
  }
  return {
    subjectKind: "message",
    subjectId: row.message.id,
    chatId: row.message.chatId,
    seq: Number(row.message.seq),
    snapshot: {
      payload: row.message.payload as MessagePayload,
      sender_id: row.message.senderId,
      created_at: row.message.createdAt.getTime(),
      chat_kind: row.chatKind,
      chat_title: row.chatTitle,
    },
  };
}

/**
 * Keeps a report. `id` is null while this person's report of the same thing for
 * the same reason is still open: the team has it, and nothing new is kept.
 */
export async function fileReport(
  db: Database,
  reporterId: string,
  target: ReportTarget,
  reason: ReportReason,
): Promise<{ id: string | null }> {
  return db.transaction(async (tx) => {
    const subject =
      target.kind === "user"
        ? await person(tx, reporterId, target.id)
        : target.kind === "chat"
          ? await room(tx, reporterId, target.id)
          : await message(tx, reporterId, target.chat_id, target.seq);
    const [row] = await tx
      .insert(reports)
      .values({ reporterId, reason, ...subject })
      .onConflictDoNothing()
      .returning({ id: reports.id });
    return { id: row?.id ?? null };
  });
}

// ---------------------------------------------------------------------------
// For the team's command. No route calls these.
// ---------------------------------------------------------------------------

/**
 * How many different people reported the same thing as this row. The outer
 * columns are written out with their table: in a query on one table drizzle
 * leaves it off, and they would name the inner row.
 */
const reporters = sql<number>`(SELECT count(DISTINCT same.reporter_id)::int FROM reports AS same
  WHERE same.subject_kind = reports.subject_kind AND same.subject_id = reports.subject_id)`;

/** Open reports, or all of them: harm to a child first, then the oldest. */
export async function listReports(db: Database, all = false) {
  return db
    .select({
      id: reports.id,
      createdAt: reports.createdAt,
      reason: reports.reason,
      subjectKind: reports.subjectKind,
      closedAt: reports.closedAt,
      reporters,
    })
    .from(reports)
    .where(all ? undefined : isNull(reports.closedAt))
    .orderBy(desc(sql`${reports.reason} = 'child_harm'`), reports.createdAt, reports.id);
}

/** One report, with who runs the room when it is a room that was reported. */
export async function getReport(db: Database, id: string) {
  const [row] = await db.select().from(reports).where(eq(reports.id, id));
  if (!row) return null;
  const [counted] = await db.select({ reporters }).from(reports).where(eq(reports.id, id));
  const [owner] =
    row.subjectKind === "chat"
      ? await db
          .select({ userId: chatMembers.userId })
          .from(chatMembers)
          .where(and(eq(chatMembers.chatId, row.subjectId), eq(chatMembers.role, "owner")))
      : [];
  return { ...row, reporters: counted!.reporters, ownerId: owner?.userId ?? null };
}

/**
 * Closes an open report, and tells its reporter whether the team acted: nothing
 * about what was done, or to whom. With `redis` their connected phones hear it
 * at once. "already" leaves the first closing as it is; "unknown" is an id no
 * report has.
 */
export async function closeReport(
  db: Database,
  id: string,
  by: string,
  note: string,
  outcome: ReportAnswer["outcome"],
  redis?: Redis,
): Promise<"closed" | "already" | "unknown"> {
  const closed = await db.transaction(async (tx) => {
    const [row] = await tx
      .update(reports)
      .set({ closedAt: new Date(), closedBy: by, closeNote: note, outcome })
      .where(and(eq(reports.id, id), isNull(reports.closedAt)))
      .returning();
    if (row) {
      await writeTeamLog(tx, {
        by,
        // Why is in the report's own note, which goes when the report does.
        note: outcome,
        action: "close_report",
        reportId: id,
        subjectKind: row.subjectKind,
        subjectId: row.subjectId,
      });
    }
    return row;
  });
  if (!closed) {
    const [row] = await db.select({ id: reports.id }).from(reports).where(eq(reports.id, id));
    return row ? "already" : "unknown";
  }
  if (redis) {
    try {
      await publishFanout(redis, {
        user_ids: [closed.reporterId],
        frame: { t: "report_closed", d: answerOf({ ...closed, outcome }) },
      });
    } catch (err) {
      // The answer is saved; their app reads it from the API.
      console.error("could not tell the reporter", err);
    }
  }
  return "closed";
}

function answerOf(row: {
  id: string;
  outcome: ReportAnswer["outcome"];
  createdAt: Date;
  closedAt: Date | null;
}): ReportAnswer {
  return {
    id: row.id,
    outcome: row.outcome,
    reported_at: row.createdAt.getTime(),
    closed_at: row.closedAt!.getTime(),
  };
}

/** How many answers a reporter is given. */
const ANSWERS_SHOWN = 50;

/** What one person has been told about their own reports, the latest first. */
export async function listAnswers(db: Database, reporterId: string): Promise<ReportAnswer[]> {
  const rows = await db
    .select()
    .from(reports)
    .where(
      and(
        eq(reports.reporterId, reporterId),
        isNotNull(reports.closedAt),
        isNotNull(reports.outcome),
      ),
    )
    .orderBy(desc(reports.closedAt), reports.id)
    .limit(ANSWERS_SHOWN);
  return rows.map((row) => answerOf({ ...row, outcome: row.outcome! }));
}

// ---------------------------------------------------------------------------
// How long a closed report is kept
// ---------------------------------------------------------------------------

/** A report whose copy names this file: a message's, or a size of a photo. */
const names = (key: string) =>
  sql`(${reports.snapshot} -> 'payload' ->> 'key' = ${key}
    OR ${reports.snapshot} -> 'payload' ->> 'thumb_key' = ${key}
    OR ${reports.snapshot} ->> 'photo' = ${photoOfFile(key)?.key ?? null})`;

/**
 * Whether a report keeps a file whose message its author deleted: an open one,
 * or one of harm to a child, which nothing deletes by itself.
 */
export async function isHeldByReport(db: Database, key: string): Promise<boolean> {
  const [held] = await db
    .select({ id: reports.id })
    .from(reports)
    .where(and(or(isNull(reports.closedAt), eq(reports.reason, "child_harm")), names(key)))
    .limit(1);
  return held !== undefined;
}

/** Whether somebody or some room still shows this file's photo. */
async function photoShown(db: Database, key: string): Promise<boolean> {
  const [person] = await db.select({ id: users.id }).from(users).where(eq(users.avatarKey, key));
  if (person) return true;
  const [room] = await db.select({ id: chats.id }).from(chats).where(eq(chats.avatarKey, key));
  return room !== undefined;
}

/** Whether a message that is still there, one of `among` when given, shows this file. */
export async function messageShows(db: Database, key: string, among?: SQL): Promise<boolean> {
  // Asked one by one: each has an index of its own, and a chat may be long.
  for (const names of [
    sql`${messages.payload} ->> 'key' = ${key}`,
    sql`${messages.payload} ->> 'thumb_key' = ${key}`,
  ]) {
    const [live] = await db
      .select({ seq: messages.seq })
      .from(messages)
      .where(
        and(names, eq(messages.chatId, key.split("/")[1]!), isNull(messages.deletedAt), among),
      )
      .limit(1);
    if (live) return true;
  }
  return false;
}

/** Whether a file is still wanted: shown somewhere, or held by another report. */
async function stillWanted(db: Database, reportId: string, key: string): Promise<boolean> {
  const photo = photoOfFile(key);
  if (photo ? await photoShown(db, photo.key) : await messageShows(db, key)) return true;
  const [held] = await db
    .select({ id: reports.id })
    .from(reports)
    .where(and(ne(reports.id, reportId), names(key)))
    .limit(1);
  return held !== undefined;
}

/**
 * Deletes reports closed more than `keepDays` ago, whole: the copy, the reporter
 * and the team's note, and the file a report alone was still holding. Open
 * reports and reports of harm to a child are never deleted here. A report whose
 * file could not be removed stays for the next run. Returns how many went.
 */
export async function purgeClosedReports(
  db: Database,
  storage: Pick<StorageProvider, "remove">,
  keepDays: number,
): Promise<number> {
  const old = await db
    .select({ id: reports.id, snapshot: reports.snapshot })
    .from(reports)
    .where(
      and(
        lt(reports.closedAt, new Date(Date.now() - keepDays * 86_400_000)),
        ne(reports.reason, "child_harm"),
      ),
    );
  let gone = 0;
  for (const report of old) {
    try {
      const { payload, photo } = report.snapshot as { payload?: MessagePayload; photo?: string };
      for (const key of payload ? fileKeys(payload) : photoFiles(photo ?? "")) {
        if (!(await stillWanted(db, report.id, key))) await storage.remove(key);
      }
      await db.delete(reports).where(eq(reports.id, report.id));
      gone += 1;
    } catch (err) {
      console.error("could not delete an old report", report.id, err);
    }
  }
  return gone;
}
