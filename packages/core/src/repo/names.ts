import { and, eq, isNotNull, isNull, lt, ne, or, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { chats, handles, users } from "@sakina/db";
import { DomainError } from "../errors.js";
import type { BlockedWords } from "../words.js";
import type { AccountTx } from "./users.js";

/**
 * @names. People and channels share one set of them, and every claim goes
 * through [setName].
 */

/** Who holds a name: a person, or a channel. `by` is the account naming the channel. */
export type NameHolder = { userId: string } | { chatId: string; by: string };

export type NameStatus = "free" | "yours" | "taken";

/** How long a name that was given up is kept for whoever had it. */
const KEPT_DAYS = 30;

/** What somebody speaking for Sakina would call themselves. */
const SERVICE_WORDS = [
  "admin",
  "administrator",
  "app",
  "bank",
  "bot",
  "code",
  "help",
  "helpdesk",
  "info",
  "moderator",
  "news",
  "official",
  "pay",
  "security",
  "service",
  "support",
  "team",
  "tj",
  "wallet",
];

/**
 * Names that speak for Sakina: ours, ours beside a service word, and the plainest
 * of those words alone. The whole name has to match, because Sakina is also a
 * person's name. Our own channels are given theirs in the database.
 */
const RESERVED_NAMES = new Set([
  "sakina",
  ...SERVICE_WORDS.flatMap((word) => [`sakina${word}`, `${word}sakina`]),
  "support",
  "admin",
  "administrator",
  "moderator",
  "official",
  "security",
  "helpdesk",
]);

/** `_` is not counted. */
function isReserved(name: string): boolean {
  return RESERVED_NAMES.has(name.replaceAll("_", ""));
}

/** Taken, reserved and kept names are all answered with this. */
function nameTaken(name: string): DomainError {
  return new DomainError("conflict", `@${name} is already taken`);
}

/** Names released before this are nobody's any more. */
function keptSince(): Date {
  return new Date(Date.now() - KEPT_DAYS * 24 * 3600 * 1000);
}

function heldBy(holder: NameHolder) {
  return "userId" in holder
    ? eq(handles.userId, holder.userId)
    : eq(handles.chatId, holder.chatId);
}

/**
 * The rows of `handles` that do not stand in the way of this holder: their own,
 * and for a channel the name that whoever is naming it gave up as a person.
 * Never a name the team took away.
 */
function mayTake(holder: NameHolder) {
  const theirs =
    "userId" in holder
      ? heldBy(holder)
      : or(heldBy(holder), and(eq(handles.userId, holder.by), isNotNull(handles.releasedAt)));
  return and(eq(handles.withheld, false), theirs);
}

type Reader = Pick<Database, "select">;

async function currentName(db: Reader, holder: NameHolder, lock = false): Promise<string | null> {
  const query =
    "userId" in holder
      ? db.select({ name: users.username }).from(users).where(eq(users.id, holder.userId))
      : db.select({ name: chats.username }).from(chats).where(eq(chats.id, holder.chatId));
  // The whole row lock from the start: writing the column needs it, and asking
  // for it only then could leave two claims waiting on each other.
  const [row] = await (lock ? query.for("update") : query);
  return row?.name ?? null;
}

/**
 * Whether `holder` could not take this name now. The two `username` columns are
 * looked at as well as `handles`, so that a server of the previous version, which
 * writes only the column, cannot lead to a name being given out twice.
 */
async function isTaken(db: Reader, name: string, holder: NameHolder): Promise<boolean> {
  const [row] = await db
    .select({
      releasedAt: handles.releasedAt,
      mine: sql<boolean>`coalesce(${mayTake(holder)}, false)`,
    })
    .from(handles)
    .where(eq(handles.name, name))
    .limit(1);
  const mine = row?.mine ?? false;
  if (row && !mine && (row.releasedAt === null || row.releasedAt > keptSince())) return true;
  if (isReserved(name) && !mine) return true;

  const [person] = await db
    .select({ id: users.id })
    .from(users)
    .where(
      and(
        eq(users.username, name),
        "userId" in holder ? ne(users.id, holder.userId) : undefined,
      ),
    )
    .limit(1);
  if (person) return true;

  const [channel] = await db
    .select({ id: chats.id })
    .from(chats)
    .where(
      and(
        eq(chats.username, name),
        "chatId" in holder ? ne(chats.id, holder.chatId) : undefined,
      ),
    )
    .limit(1);
  return channel !== undefined;
}

export async function nameStatus(
  db: Database,
  name: string,
  holder: NameHolder,
  words: BlockedWords,
): Promise<NameStatus> {
  if ((await currentName(db, holder)) === name) return "yours";
  // A name with a blocked word is answered like a taken one.
  return !words.allows(name) || (await isTaken(db, name, holder)) ? "taken" : "free";
}

/**
 * Gives `holder` the name `next`, or takes theirs away when it is null.
 *
 * A name given up stops working at once and is kept for its former holder,
 * one name for each. `handles` and the holder's own column change together:
 * call this inside a transaction, which a refusal then undoes whole.
 */
export async function setName(
  tx: AccountTx,
  holder: NameHolder,
  next: string | null,
  words: BlockedWords,
): Promise<void> {
  // One change at a time for each holder.
  const current = await currentName(tx, holder, true);
  if (next === current) return;
  // Looked at before it is claimed, so a taken name is answered without waiting.
  if (next !== null && (!words.allows(next) || (await isTaken(tx, next, holder)))) {
    throw nameTaken(next);
  }

  await tx
    .delete(handles)
    .where(
      and(
        heldBy(holder),
        isNull(handles.releasedAt),
        current === null ? undefined : ne(handles.name, current),
      ),
    );

  if (current !== null) {
    // The name given up now is the one kept; the one kept before is let go.
    await tx
      .delete(handles)
      .where(
        and(
          heldBy(holder),
          eq(handles.withheld, false),
          isNotNull(handles.releasedAt),
          next === null ? undefined : ne(handles.name, next),
        ),
      );
    const releasedAt = new Date();
    await tx
      .insert(handles)
      .values({
        name: current,
        userId: "userId" in holder ? holder.userId : null,
        chatId: "chatId" in holder ? holder.chatId : null,
        releasedAt,
      })
      .onConflictDoUpdate({ target: handles.name, set: { releasedAt }, setWhere: heldBy(holder) });
  }

  if (next !== null) {
    // A row of their own, or one kept past its time, makes way.
    await tx
      .delete(handles)
      .where(and(eq(handles.name, next), or(mayTake(holder), lt(handles.releasedAt, keptSince()))));
    // The primary key settles two claims made at once.
    const claimed = await tx
      .insert(handles)
      .values({
        name: next,
        userId: "userId" in holder ? holder.userId : null,
        chatId: "chatId" in holder ? holder.chatId : null,
      })
      .onConflictDoNothing()
      .returning({ name: handles.name });
    if (claimed.length === 0) throw nameTaken(next);
  }

  try {
    if ("userId" in holder) {
      await tx.update(users).set({ username: next }).where(eq(users.id, holder.userId));
    } else {
      await tx.update(chats).set({ username: next }).where(eq(chats.id, holder.chatId));
    }
  } catch (err) {
    const { constraint_name } = err as { constraint_name?: string };
    if (next && constraint_name?.endsWith("_username_key")) throw nameTaken(next);
    throw err;
  }
}

/**
 * Takes the holder's @name away. Unlike a name they gave up themselves, it is
 * kept from everybody, its holder too, for as long as a given-up name is kept;
 * after that it is anyone's. False when they had none. Call inside a
 * transaction.
 */
export async function withholdName(
  tx: AccountTx,
  holder: { userId: string } | { chatId: string },
): Promise<boolean> {
  const whose: NameHolder = "userId" in holder ? holder : { chatId: holder.chatId, by: "" };
  const current = await currentName(tx, whose, true);
  if (current === null) return false;
  const row = {
    userId: "userId" in holder ? holder.userId : null,
    chatId: "chatId" in holder ? holder.chatId : null,
    releasedAt: new Date(),
    withheld: true,
  };
  await tx
    .insert(handles)
    .values({ name: current, ...row })
    .onConflictDoUpdate({ target: handles.name, set: row });
  if ("userId" in holder) {
    await tx.update(users).set({ username: null }).where(eq(users.id, holder.userId));
  } else {
    await tx.update(chats).set({ username: null }).where(eq(chats.id, holder.chatId));
  }
  return true;
}
