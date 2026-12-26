/**
 * The team's view of what people have reported. There is no route for any of it:
 * this reads the database named by DATABASE_URL.
 *
 *   pnpm reports list [--all]
 *   pnpm reports show <id>
 *   pnpm reports close <id> --by <name> --note "what was done"
 */
import { dropControls, reportsRepo } from "@sakina/core";
import { createDb } from "@sakina/db";

const USAGE = `usage: pnpm reports list [--all]
       pnpm reports show <id>
       pnpm reports close <id> --by <name> --note "..."`;

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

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

/** The value after a flag such as `--by`. */
function option(args: string[], name: string): string {
  const value = args[args.indexOf(name) + 1]?.trim();
  // Another flag in its place means the value was left out.
  if (!args.includes(name) || !value || value.startsWith("--")) fail(USAGE);
  return value;
}

const [command, ...args] = process.argv.slice(2);
if (!["list", "show", "close"].includes(command ?? "")) fail(USAGE);
if (!process.env.DATABASE_URL) fail("DATABASE_URL is not set");
const id = args[0] ?? "";
if (command !== "list" && !id) fail(USAGE);
if (command !== "list" && !UUID.test(id)) fail(`no report ${printable(id)}`);

const { db, sql } = createDb(process.env.DATABASE_URL, { max: 1 });

if (command === "list") {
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
} else if (command === "show") {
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
          ["note", printable(report.closeNote)],
        ] as [string, unknown][])
      : []),
  ];
  for (const [label, value] of lines) console.log(`${label.padEnd(12)}${value}`);
  console.log("as it was when reported:");
  console.log(JSON.stringify(printable(report.snapshot), null, 2));
} else {
  const by = option(args, "--by");
  const note = option(args, "--note");
  const result = await reportsRepo.closeReport(db, id, by, note);
  if (result === "unknown") fail(`no report ${id}`);
  console.log(result === "closed" ? `closed ${id}` : `${id} is already closed; nothing changed`);
}

await sql.end();
