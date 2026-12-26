import { and, desc, eq, isNull, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chatMembers, chats, messages, reports, users } from "@sakina/db";
import type { MessagePayload, ReportReason, ReportTarget } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { shownName } from "./users.js";

/**
 * Reports. A person can report what they can see; the report keeps the thing as
 * it was, and waits for somebody on the team. The reported side is told nothing.
 */

/** What is kept of the thing reported. Never an email address or a phone number. */
export type ReportSnapshot =
  | { display_name: string; about: string | null; username: string | null }
  | { kind: string; title: string | null; description: string | null; username: string | null }
  | {
      payload: MessagePayload;
      sender_id: string;
      created_at: number;
      chat_kind: string;
      chat_title: string | null;
    };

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

async function person(db: Database, reporterId: string, id: string): Promise<Subject> {
  if (id.toLowerCase() === reporterId.toLowerCase()) {
    throw new DomainError("bad_request", "you cannot report yourself");
  }
  const [row] = await db
    .select()
    .from(users)
    .where(and(eq(users.id, id), isNull(users.deletedAt)));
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
    },
  };
}

/** A group the reporter is in; a channel they are in or one with a public @name. */
async function room(db: Database, reporterId: string, id: string): Promise<Subject> {
  const [chat] = await db.select().from(chats).where(eq(chats.id, id));
  if (!chat) throw notFound();
  if (!(chat.kind === "channel" && chat.username !== null)) {
    const [member] = await db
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
    },
  };
}

/** A message in a chat the reporter is in, written by somebody else. */
async function message(
  db: Database,
  reporterId: string,
  chatId: string,
  seq: number,
): Promise<Subject> {
  const [row] = await db
    .select({ message: messages, chatKind: chats.kind, chatTitle: chats.title })
    .from(messages)
    .innerJoin(chats, eq(chats.id, messages.chatId))
    .innerJoin(
      chatMembers,
      and(
        eq(chatMembers.chatId, messages.chatId),
        eq(chatMembers.userId, reporterId),
        isNull(chatMembers.leftAt),
      ),
    )
    .where(and(eq(messages.chatId, chatId), eq(messages.seq, seq)));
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
  const subject =
    target.kind === "user"
      ? await person(db, reporterId, target.id)
      : target.kind === "chat"
        ? await room(db, reporterId, target.id)
        : await message(db, reporterId, target.chat_id, target.seq);
  const [row] = await db
    .insert(reports)
    .values({ reporterId, reason, ...subject })
    .onConflictDoNothing()
    .returning({ id: reports.id });
  return { id: row?.id ?? null };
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
 * Closes an open report. "already" leaves the first closing as it is; "unknown"
 * is an id no report has.
 */
export async function closeReport(
  db: Database,
  id: string,
  by: string,
  note: string,
): Promise<"closed" | "already" | "unknown"> {
  const closed = await db
    .update(reports)
    .set({ closedAt: new Date(), closedBy: by, closeNote: note })
    .where(and(eq(reports.id, id), isNull(reports.closedAt)))
    .returning({ id: reports.id });
  if (closed.length > 0) return "closed";
  const [row] = await db.select({ id: reports.id }).from(reports).where(eq(reports.id, id));
  return row ? "already" : "unknown";
}
