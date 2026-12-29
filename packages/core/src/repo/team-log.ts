import { asc, eq } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { teamLog } from "@sakina/db";
import type { AccountTx } from "./users.js";

/**
 * The record of what the team did: who, what, on which thing, when and why.
 * Rows are only added.
 */

export type TeamAction =
  | "open_message"
  | "open_photo"
  | "take_down_message"
  | "take_down_room"
  | "clear_name"
  | "clear_username"
  | "clear_about"
  | "clear_photo"
  | "clear_title"
  | "close_account"
  | "open_account"
  | "close_report";

/** Who did it and why. Both are asked for with every action. */
export interface Stamp {
  by: string;
  note: string;
}

export interface TeamEntry extends Stamp {
  action: TeamAction;
  reportId?: string | null | undefined;
  subjectKind: "user" | "chat" | "message";
  subjectId: string;
  /** Ids and numbers only: never words that were taken down or cleared. */
  detail?: Record<string, unknown> | undefined;
}

/** Written in the transaction that does the thing, so neither is saved alone. */
export async function writeTeamLog(db: Database | AccountTx, entry: TeamEntry): Promise<void> {
  await db.insert(teamLog).values(entry);
}

/** The whole record, or what was done under one report, oldest first. */
export async function readTeamLog(db: Database, reportId?: string) {
  return db
    .select()
    .from(teamLog)
    .where(reportId === undefined ? undefined : eq(teamLog.reportId, reportId))
    .orderBy(asc(teamLog.id));
}
