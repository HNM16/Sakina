import { and, count, eq, gt, isNotNull, isNull, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import type { AccountTx } from "./users.js";
import type { InviteRefusal } from "@sakina/protocol";
import { inviteCodes, inviteRedemptions, signupAttempts, users } from "@sakina/db";
import { randomBytes } from "node:crypto";
import { DomainError } from "../errors.js";
import { banOnUser } from "./bans.js";

/**
 * Cost per account.
 *
 * Canonicalising addresses (see identity.ts) removes the free duplicate — the
 * same mailbox typed three ways. It does nothing about someone who simply
 * registers three different mailboxes, which takes about a minute.
 *
 * The only thing that limits that is making each additional account cost
 * something. Three layers, cheapest first:
 *
 *   1. per-device — one handset may create only so many accounts;
 *   2. per-network — one IP may create only so many accounts;
 *   3. invite codes — an account must be vouched for by an existing one.
 *
 * The third is the strong one, and for a five-to-ten-thousand-user beta it is
 * almost free to run: it also happens to be the growth mechanism, since a thing
 * people have to ask to get into spreads better than an open signup form.
 */

export interface SignupLimits {
  maxPerDevice: number;
  maxPerIp: number;
  windowHours: number;
  requireInvite: boolean;
}

export const DEFAULT_SIGNUP_LIMITS: SignupLimits = {
  // Generous enough for a shared family phone, tight enough that farming
  // accounts stops being effortless.
  maxPerDevice: 3,
  // A university lab or an office behind one NAT is a normal case here, so this
  // cannot be too tight. Tajik ISPs also put many subscribers behind CGNAT,
  // which is exactly why this is a backstop and not the primary defence.
  maxPerIp: 20,
  windowHours: 24,
  requireInvite: false,
};

export interface SignupContext {
  deviceId: string;
  ipHash: string | null;
  canonical: string;
}

/**
 * Holds signups from one network and one install in line until the surrounding
 * transaction ends, so the counts below include the ones just before.
 */
export async function lockSignup(db: Database | AccountTx, ctx: SignupContext): Promise<void> {
  // Always network then device: a fixed order cannot deadlock.
  for (const key of [`signup:ip:${ctx.ipHash ?? ""}`, `signup:device:${ctx.deviceId}`]) {
    await db.execute(sql`select pg_advisory_xact_lock(hashtext(${key}))`);
  }
}

export async function assertSignupAllowed(
  db: Database | AccountTx,
  ctx: SignupContext,
  limits: SignupLimits = DEFAULT_SIGNUP_LIMITS,
): Promise<void> {
  const since = new Date(Date.now() - limits.windowHours * 60 * 60 * 1000);

  const perDevice = await db
    .select({ n: count() })
    .from(signupAttempts)
    .where(
      and(
        eq(signupAttempts.deviceId, ctx.deviceId),
        eq(signupAttempts.succeeded, true),
        gt(signupAttempts.createdAt, since),
      ),
    );

  if ((perDevice[0]?.n ?? 0) >= limits.maxPerDevice) {
    throw new DomainError(
      "rate_limited",
      "too many accounts created from this device; try again tomorrow",
    );
  }

  if (ctx.ipHash) {
    const perIp = await db
      .select({ n: count() })
      .from(signupAttempts)
      .where(
        and(
          eq(signupAttempts.ipHash, ctx.ipHash),
          eq(signupAttempts.succeeded, true),
          gt(signupAttempts.createdAt, since),
        ),
      );

    if ((perIp[0]?.n ?? 0) >= limits.maxPerIp) {
      throw new DomainError(
        "rate_limited",
        "too many accounts created from this network; try again tomorrow",
      );
    }
  }
}

export async function recordSignup(
  db: Database | AccountTx,
  ctx: SignupContext,
  succeeded: boolean,
): Promise<void> {
  await db.insert(signupAttempts).values({
    deviceId: ctx.deviceId,
    ipHash: ctx.ipHash,
    canonical: ctx.canonical,
    succeeded,
  });
}

// ---------------------------------------------------------------------------
// Invites
// ---------------------------------------------------------------------------

/** No 0/O/1/I/L — these get read aloud and typed from a screenshot. */
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

export function generateInviteCode(length = 8): string {
  const bytes = randomBytes(length);
  let code = "";
  for (let i = 0; i < length; i += 1) {
    code += CODE_ALPHABET[bytes[i]! % CODE_ALPHABET.length];
  }
  return code;
}

export interface CreateInviteInput {
  createdBy?: string | undefined;
  uses?: number;
  note?: string | undefined;
  expiresAt?: Date | undefined;
}

export async function createInvite(db: Database | AccountTx, input: CreateInviteInput = {}): Promise<string> {
  const code = generateInviteCode();

  await db.insert(inviteCodes).values({
    code,
    createdBy: input.createdBy ?? null,
    remainingUses: input.uses ?? 1,
    note: input.note ?? null,
    expiresAt: input.expiresAt ?? null,
  });

  return code;
}

/** The code as it is kept, however it was typed or pasted. */
export const inviteCodeOf = (raw: string): string => raw.replace(/[\s-]+/g, "").toUpperCase();

/** Why an account cannot be made, in words and in `invite` for the app. */
export function refuseInvite(why: InviteRefusal): DomainError {
  const said: Record<InviteRefusal, string> = {
    required: "Sakina is invite-only right now",
    unknown: "that invite code is not valid",
    used: "that invite code has been used up",
    expired: "that invite code has expired",
  };
  // Each message has the word `invite`, which installed apps look for.
  return new DomainError("forbidden", said[why], { invite: why });
}

/**
 * The invite behind a code, or why it cannot be used. Takes nothing from it.
 *
 * An invite is worth what its maker's account is: while that account is banned
 * the code reads as unknown.
 */
export async function checkInvite(db: Database | AccountTx, rawCode: string) {
  const [invite] = await db
    .select()
    .from(inviteCodes)
    .where(eq(inviteCodes.code, inviteCodeOf(rawCode)));
  if (!invite || (invite.createdBy && (await banOnUser(db, invite.createdBy)))) {
    throw refuseInvite("unknown");
  }
  if (invite.expiresAt && invite.expiresAt.getTime() < Date.now()) throw refuseInvite("expired");
  if (invite.remainingUses <= 0) throw refuseInvite("used");
  return invite;
}

/**
 * Claim one use of a code. Decrements under a row lock and only when uses remain,
 * so a code shared in a group chat cannot be redeemed past its limit by everyone
 * tapping at once.
 */
export async function redeemInvite(
  db: Database | AccountTx,
  rawCode: string,
  userId: string,
): Promise<void> {
  await db.transaction(async (tx) => {
    const { code } = await checkInvite(tx, rawCode);

    const claimed = await tx
      .update(inviteCodes)
      .set({ remainingUses: sql`${inviteCodes.remainingUses} - 1` })
      .where(and(eq(inviteCodes.code, code), gt(inviteCodes.remainingUses, 0)))
      .returning({ remainingUses: inviteCodes.remainingUses });

    if (!claimed[0]) throw refuseInvite("used");

    await tx.insert(inviteRedemptions).values({ code, userId });
  });
}

/**
 * Who made the code an account came with. Null when the team made it, when none
 * was needed, and while the inviter's own account is closed.
 */
export async function inviterOf(db: Database, userId: string) {
  const [row] = await db
    .select({ user: users })
    .from(inviteRedemptions)
    .innerJoin(inviteCodes, eq(inviteCodes.code, inviteRedemptions.code))
    .innerJoin(users, eq(users.id, inviteCodes.createdBy))
    .where(and(eq(inviteRedemptions.userId, userId), isNull(users.deletedAt)))
    .limit(1);
  return row && !(await banOnUser(db, row.user.id)) ? row.user : null;
}

/**
 * A member's own invitation: the one code they hand out, until all its uses are
 * taken. Then the next one asked for is new, with `uses` of its own. With no
 * `uses`, members invite nobody.
 */
export async function memberInvite(
  db: Database,
  userId: string,
  uses: number,
): Promise<{ code: string; remainingUses: number }> {
  if (uses <= 0) throw new DomainError("rate_limited", "members cannot invite right now");
  return db.transaction(async (tx) => {
    await tx.execute(sql`select pg_advisory_xact_lock(hashtext(${`invite:${userId}`}))`);
    const [open] = (await listInvitesCreatedBy(tx, userId))
      .filter((i) => i.remainingUses > 0 && (!i.expiresAt || i.expiresAt.getTime() > Date.now()))
      .sort((a, b) => b.remainingUses - a.remainingUses);
    if (open) return { code: open.code, remainingUses: open.remainingUses };
    return { code: await createInvite(tx, { createdBy: userId, uses }), remainingUses: uses };
  });
}

export async function hasRedeemedInvite(db: Database, userId: string): Promise<boolean> {
  const rows = await db
    .select({ id: inviteRedemptions.id })
    .from(inviteRedemptions)
    .where(eq(inviteRedemptions.userId, userId))
    .limit(1);
  return rows.length > 0;
}

export async function listInvitesCreatedBy(db: Database | AccountTx, userId: string) {
  return db
    .select()
    .from(inviteCodes)
    .where(and(eq(inviteCodes.createdBy, userId), isNotNull(inviteCodes.code)));
}
