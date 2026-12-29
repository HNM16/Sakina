/**
 * The team's view of what people have reported, and what it can do about it.
 * There is no route for any of it: this works on the database named by
 * DATABASE_URL, and tells connected phones through REDIS_URL. Run it with the
 * settings the servers use.
 *
 * Every command that does something is written to the team's log with who did it
 * and why. `pnpm reports` alone prints the list of commands.
 */
import { Redis } from "ioredis";
import {
  DomainError,
  dropControls,
  moderationRepo,
  reportsRepo,
  storageFrom,
  teamLogRepo,
} from "@sakina/core";
import { createDb, type Database } from "@sakina/db";
import { loadEnv } from "../src/env.js";

const USAGE = `usage: pnpm reports list [--all]
       pnpm reports show <report>
       pnpm reports open <report>                 a reported message and its file, or a photo
       pnpm reports takedown <report> [--room]    the reported message or room, for everybody
       pnpm reports clear <report> name|username|about|photo|title
       pnpm reports close-account <report | --user <id>> [--days <n>] [--devices]
       pnpm reports open-account <report | --user <id>>
       pnpm reports close <report> --outcome acted|stays
       pnpm reports log [<report>]
open, takedown, clear, close-account, open-account and close need --by <name> --note "why".
An account is closed for good unless --days is given; --devices also bars its phones.`;

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const FIELDS = ["name", "username", "about", "photo", "title"] as const;

/**
 * Text written by people, fit to print: line breaks become spaces, and control
 * characters and direction marks are taken out.
 */
function printable(value: unknown): unknown {
  if (typeof value === "string") {
    return dropControls(value.replace(/[\r\n\t\u2028\u2029]+/g, " "));
  }
  if (Array.isArray(value)) return value.map(printable);
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, printable(v)]));
  }
  return value;
}

function age(since: Date): string {
  const minutes = Math.max(0, Math.floor((Date.now() - since.getTime()) / 60_000));
  if (minutes < 60) return `${minutes}m`;
  if (minutes < 48 * 60) return `${Math.floor(minutes / 60)}h`;
  return `${Math.floor(minutes / 1440)}d`;
}

function fail(message: string): never {
  console.error(message);
  process.exit(1);
}

const [command = "", ...args] = process.argv.slice(2);

/** The value after a flag such as `--by`. */
function option(name: string): string {
  const value = args[args.indexOf(name) + 1]?.trim();
  // Another flag in its place means the value was left out.
  if (!args.includes(name) || !value || value.startsWith("--")) fail(USAGE);
  return value;
}

const stamp = () => ({ by: option("--by"), note: option("--note") });

function idOrFail(value: string, what: string): string {
  if (!UUID.test(value)) fail(`no ${what} ${printable(value)}`);
  return value.toLowerCase();
}

/** The report named first on the line. */
const reportId = () => (args[0] ? idOrFail(args[0], "report") : fail(USAGE));

/** Without Redis the change is made all the same, and connected phones are not told. */
async function connectRedis(): Promise<Redis | undefined> {
  const redis = new Redis(process.env.REDIS_URL ?? "redis://localhost:6379", {
    lazyConnect: true,
    connectTimeout: 3000,
    maxRetriesPerRequest: 0,
    retryStrategy: () => null,
  });
  redis.on("error", () => {});
  try {
    await redis.connect();
    return redis;
  } catch {
    console.error("Redis is not reachable: connected phones are not told. Repeat a takedown to tell them");
    redis.disconnect();
    return undefined;
  }
}

async function list(db: Database) {
  const rows = await reportsRepo.listReports(db, args.includes("--all"));
  for (const row of rows) {
    console.log(
      [
        row.id,
        age(row.createdAt).padStart(4),
        row.reason.padEnd(10),
        row.subjectKind.padEnd(7),
        `reported by ${row.reporters}`,
        ...(row.closedAt ? ["closed"] : []),
      ].join("  "),
    );
  }
  console.log(`${rows.length} report(s)`);
}

async function show(db: Database) {
  const id = reportId();
  const report = await reportsRepo.getReport(db, id);
  if (!report) fail(`no report ${id}`);
  const lines: [string, unknown][] = [
    ["report", report.id],
    ["reason", report.reason],
    ["made", `${report.createdAt.toISOString()} (${age(report.createdAt)} ago)`],
    ["reporter", report.reporterId],
    ["reported by", `${report.reporters} different people`],
    ["kind", report.subjectKind],
    [`${report.subjectKind} id`, report.subjectId],
    ...(report.subjectKind === "message"
      ? ([
          ["chat id", report.chatId],
          ["seq", report.seq],
          ["sender id", (report.snapshot as { sender_id: string }).sender_id],
        ] as [string, unknown][])
      : []),
    ...(report.ownerId ? ([["owner id", report.ownerId]] as [string, unknown][]) : []),
    ...(report.closedAt
      ? ([
          ["closed", report.closedAt.toISOString()],
          ["closed by", printable(report.closedBy)],
          ["outcome", report.outcome ?? "-"],
          ["note", printable(report.closeNote)],
        ] as [string, unknown][])
      : []),
  ];
  for (const [label, value] of lines) console.log(`${label.padEnd(12)}${value}`);
  console.log("as it was when reported:");
  console.log(JSON.stringify(printable(report.snapshot), null, 2));
}

async function log(db: Database) {
  const rows = await teamLogRepo.readTeamLog(db, args[0] ? reportId() : undefined);
  for (const row of rows) {
    console.log(
      [
        row.at.toISOString(),
        printable(row.by),
        row.action.padEnd(17),
        `${row.subjectKind} ${row.subjectId}`,
        `report ${row.reportId ?? "-"}`,
        printable(row.note),
      ].join("  "),
    );
  }
  console.log(`${rows.length} action(s)`);
}

async function open(db: Database) {
  const id = reportId();
  const env = loadEnv();
  const storage = storageFrom(env, env.JWT_SECRET);
  const who = stamp();
  const report = await reportsRepo.getReport(db, id);
  if (report && report.subjectKind !== "message") {
    for (const file of await moderationRepo.openReportedPhoto(db, storage, id, who)) {
      console.log(`file (the address works for 5 minutes):\n${file.url}`);
    }
    return;
  }
  const opened = await moderationRepo.openReportedMessage(db, storage, id, who);
  console.log(`sender id   ${opened.senderId}`);
  console.log(JSON.stringify(printable(opened.payload), null, 2));
  for (const file of opened.files) console.log(`file (the address works for 5 minutes):\n${file.url}`);
}

async function takedown(db: Database) {
  const id = reportId();
  const who = stamp();
  const report = await reportsRepo.getReport(db, id);
  if (!report) fail(`no report ${id}`);
  if (report.subjectKind === "user") {
    fail("that report is of a person: clear what they show, or close the account");
  }
  const room = args.includes("--room") || report.subjectKind === "chat";
  const redis = await connectRedis();
  const act = room ? moderationRepo.takeDownRoom : moderationRepo.takeDownMessage;
  const done = await act(db, id, who, redis);
  const what = room ? "the room" : "the message";
  console.log(done === "done" ? `took down ${what}` : `${what} is already down; nothing changed`);
  await redis?.quit();
}

async function clear(db: Database) {
  const id = reportId();
  const field = FIELDS.find((f) => f === args[1]) ?? fail(USAGE);
  const who = stamp();
  const redis = await connectRedis();
  const report = await reportsRepo.getReport(db, id);
  const done =
    field === "title"
      ? await moderationRepo.clearTitle(db, id, who, redis)
      : field === "photo" && report?.subjectKind === "chat"
        ? await moderationRepo.clearRoomPhoto(db, id, who, redis)
        : await moderationRepo.clearPerson(db, id, field, who, redis);
  console.log(done === "done" ? `cleared the ${field}` : `there is no ${field} to clear`);
  await redis?.quit();
}

/** The account a command is about: named by `--user`, or the one behind a report. */
async function account(db: Database) {
  if (args.includes("--user")) {
    return { userId: idOrFail(option("--user"), "account"), reportId: undefined };
  }
  const id = reportId();
  return { userId: await moderationRepo.personBehind(db, id), reportId: id };
}

async function closeAccount(db: Database) {
  const who = stamp();
  const days = args.includes("--days") ? Number(option("--days")) : undefined;
  if (days !== undefined && !(Number.isInteger(days) && days > 0 && days <= 36_500)) fail(USAGE);
  const target = await account(db);
  const redis = await connectRedis();
  const closed = await moderationRepo.closeAccount(
    db,
    target.userId,
    who,
    { days, devices: args.includes("--devices"), reportId: target.reportId },
    redis,
  );
  console.log(
    `closed account ${target.userId} ${days === undefined ? "for good" : `for ${days} day(s)`}`,
  );
  if (args.includes("--devices")) {
    console.log(`with ${closed.devices.length} phone(s) and ${closed.users.length} account(s) in all`);
  }
  await redis?.quit();
}

async function openAccount(db: Database) {
  const who = stamp();
  const target = await account(db);
  const opened = await moderationRepo.openAccount(db, target.userId, who, target);
  console.log(
    opened.lifted > 0
      ? `opened account ${target.userId}; it signs in anew`
      : `account ${target.userId} is not closed; nothing changed`,
  );
  if (opened.phoneStillBarred) {
    console.log("a phone it used is still barred, by the closing of another account");
  }
}

async function close(db: Database) {
  const id = reportId();
  const { by, note } = stamp();
  const outcome = option("--outcome");
  if (outcome !== "acted" && outcome !== "stays") fail(USAGE);
  const redis = await connectRedis();
  const result = await reportsRepo.closeReport(db, id, by, note, outcome, redis);
  await redis?.quit();
  if (result === "unknown") fail(`no report ${id}`);
  console.log(result === "closed" ? `closed ${id}` : `${id} is already closed; nothing changed`);
}

const COMMANDS: Record<string, (db: Database) => Promise<void>> = {
  list,
  show,
  log,
  open,
  takedown,
  clear,
  "close-account": closeAccount,
  "open-account": openAccount,
  close,
};

const run = Object.hasOwn(COMMANDS, command) ? COMMANDS[command]! : fail(USAGE);
if (!process.env.DATABASE_URL) fail("DATABASE_URL is not set");

const { db, sql } = createDb(process.env.DATABASE_URL, { max: 1 });
try {
  await run(db);
} catch (err) {
  // A refusal says why; anything else is a fault, and is shown whole.
  if (!(err instanceof DomainError)) throw err;
  fail(err.message);
}
await sql.end();
