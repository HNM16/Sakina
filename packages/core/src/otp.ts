import { and, count, desc, eq, gt, isNull, lt, sql } from "drizzle-orm";
import { createHmac, randomInt, timingSafeEqual } from "node:crypto";
import type { Database } from "@sakina/db";
import { otpCodes } from "@sakina/db";
import { DomainError } from "./errors.js";
import type { AccountTx } from "./repo/users.js";

export type IdentityKind = "email" | "phone";

export const OTP_TTL_SECONDS = 600;
export const OTP_MAX_ATTEMPTS = 5;
/** Cooldown between code requests for one identity. */
export const OTP_RESEND_COOLDOWN_SECONDS = 60;
/**
 * Codes one identity may be sent. Each code allows OTP_MAX_ATTEMPTS guesses, so
 * these are what bound the guesses against one account over time.
 */
export const OTP_MAX_CODES_PER_HOUR = 10;
export const OTP_MAX_CODES_PER_DAY = 20;

function hashCode(canonical: string, code: string, pepper: string): string {
  // Peppered HMAC, not a bare hash: a leaked otp_codes table must not be
  // brute-forceable offline against a 6-digit space.
  return createHmac("sha256", pepper).update(`${canonical}:${code}`).digest("hex");
}

/**
 * A code for something other than signing in. It is good for that alone, and
 * only for the device that asked for it.
 */
export interface OtpPurpose {
  name: "sign_out";
  deviceId: string;
}

/** What a code's hash is bound to, beside the code itself. */
function boundTo(canonical: string, purpose: OtpPurpose | undefined): string {
  return purpose ? `${purpose.name}:${purpose.deviceId.toLowerCase()}:${canonical}` : canonical;
}

/** The rows that are codes of this sort. A sign-in code has no purpose. */
function ofPurpose(purpose: OtpPurpose | undefined) {
  return purpose
    ? and(eq(otpCodes.purpose, purpose.name), eq(otpCodes.deviceId, purpose.deviceId))
    : isNull(otpCodes.purpose);
}

function constantTimeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

export function generateOtpCode(): string {
  return randomInt(0, 1_000_000).toString().padStart(6, "0");
}

/**
 * Reserved test identities: fixed value/code pairs that skip delivery entirely.
 *
 * Not a development shortcut to strip before launch — a permanent production
 * requirement. Apple's and Google's reviewers cannot receive a Tajik SMS, and
 * an app they cannot sign into is an app they reject. Firebase Auth ships the
 * same mechanism for the same reason. It also happens to be how you sign in
 * while building from another country.
 *
 * Format: "qa@sakina.tj:000000,+992000000001:111111"
 *
 * Safety properties, since this does bypass delivery:
 *  - an explicit allowlist, never a pattern or prefix rule;
 *  - the code is still checked in constant time, so a reserved identity with
 *    the wrong code is rejected exactly like any other;
 *  - values are compared canonically, so a reserved address cannot be reached
 *    by a dotted or plus-tagged variant that skipped normalisation.
 */
export function parseTestIdentities(raw: string): Map<string, string> {
  const entries = new Map<string, string>();

  for (const pair of raw.split(",")) {
    const trimmed = pair.trim();
    if (!trimmed) continue;

    const separator = trimmed.lastIndexOf(":");
    if (separator === -1) continue;

    const value = trimmed.slice(0, separator).trim().toLowerCase();
    const code = trimmed.slice(separator + 1).trim();

    if (!value || !/^\d{6}$/.test(code)) continue;
    entries.set(value, code);
  }

  return entries;
}

export interface OtpOptions {
  testIdentities?: Map<string, string> | undefined;
  /** Overrides OTP_RESEND_COOLDOWN_SECONDS. Set to 0 in tests. */
  resendCooldownSeconds?: number | undefined;
  /** Left out for a sign-in code. */
  purpose?: OtpPurpose | undefined;
}

export interface IssuedOtp {
  code: string;
  expiresAt: Date;
  isTestIdentity: boolean;
}

export async function issueOtp(
  db: Database,
  kind: IdentityKind,
  canonical: string,
  pepper: string,
  options: OtpOptions = {},
): Promise<IssuedOtp> {
  const testCode = options.testIdentities?.get(canonical);
  if (testCode) {
    // No row and no cooldown: a reviewer or a developer re-requesting in a loop
    // must never lock themselves out of the only identity they have.
    return {
      code: testCode,
      expiresAt: new Date(Date.now() + OTP_TTL_SECONDS * 1000),
      isTestIdentity: true,
    };
  }

  const cooldown = options.resendCooldownSeconds ?? OTP_RESEND_COOLDOWN_SECONDS;
  const code = generateOtpCode();
  const expiresAt = new Date(Date.now() + OTP_TTL_SECONDS * 1000);

  // The limits are read and the row written under one lock per identity, so
  // requests arriving together are counted one after another.
  await db.transaction(async (tx) => {
    await tx.execute(sql`select pg_advisory_xact_lock(hashtext(${`otp:${kind}:${canonical}`}))`);

    const sentSince = async (seconds: number): Promise<number> => {
      const rows = await tx
        .select({ n: count() })
        .from(otpCodes)
        .where(
          and(
            eq(otpCodes.kind, kind),
            eq(otpCodes.canonical, canonical),
            gt(otpCodes.createdAt, new Date(Date.now() - seconds * 1000)),
          ),
        );
      return rows[0]?.n ?? 0;
    };

    if (cooldown > 0) {
      const [latest] = await tx
        .select({ sentAt: otpCodes.createdAt })
        .from(otpCodes)
        .where(
          and(
            eq(otpCodes.kind, kind),
            eq(otpCodes.canonical, canonical),
            options.purpose ? eq(otpCodes.purpose, options.purpose.name) : isNull(otpCodes.purpose),
            gt(otpCodes.createdAt, new Date(Date.now() - cooldown * 1000)),
          ),
        )
        .orderBy(desc(otpCodes.createdAt))
        .limit(1);
      if (latest) {
        // The two clocks may differ a little, so the answer is kept in range.
        const left = Math.ceil((latest.sentAt.getTime() + cooldown * 1000 - Date.now()) / 1000);
        throw new DomainError(
          "rate_limited",
          "a code was already sent; wait before requesting another",
          { retry_after: Math.min(cooldown, Math.max(1, left)) },
        );
      }
    }
    if (
      (await sentSince(60 * 60)) >= OTP_MAX_CODES_PER_HOUR ||
      (await sentSince(24 * 60 * 60)) >= OTP_MAX_CODES_PER_DAY
    ) {
      throw new DomainError("rate_limited", "too many codes requested; try again later");
    }

    await tx.insert(otpCodes).values({
      kind,
      canonical,
      codeHash: hashCode(boundTo(canonical, options.purpose), code, pepper),
      purpose: options.purpose?.name ?? null,
      deviceId: options.purpose?.deviceId ?? null,
      expiresAt,
    });
  });

  return { code, expiresAt, isTestIdentity: false };
}

/** How long a proven address waits, when its account cannot be made yet. */
export const OTP_HOLD_SECONDS = 3600;

/** A code that was given rightly and is not yet used. */
export interface ProvenOtp {
  /**
   * Uses the code. Throws when it has been used meanwhile. Given the transaction
   * that does the thing the code is for, both happen or neither.
   */
  spend(db: Database | AccountTx): Promise<void>;
  /**
   * Keeps the code usable by the phone that proved it, for OTP_HOLD_SECONDS from
   * the first time it was held.
   */
  hold(): Promise<void>;
}

export async function verifyOtp(
  db: Database,
  kind: IdentityKind,
  canonical: string,
  code: string,
  pepper: string,
  options: OtpOptions = {},
): Promise<void> {
  const proven = await proveOtp(db, kind, canonical, code, pepper, options);
  await proven.spend(db);
}

/**
 * Checks a code without using it. `deviceId` is the phone asking: a code that is
 * being held is good only on the phone it is held for.
 */
export async function proveOtp(
  db: Database,
  kind: IdentityKind,
  canonical: string,
  code: string,
  pepper: string,
  options: OtpOptions & { deviceId?: string | undefined } = {},
): Promise<ProvenOtp> {
  const testCode = options.testIdentities?.get(canonical);
  if (testCode) {
    // Still a real check, still constant time. A reserved identity skips
    // delivery; it does not skip verification.
    if (!constantTimeEqual(testCode, code)) {
      throw new DomainError("unauthorized", "invalid code");
    }
    // A reserved code never runs out, so there is nothing to use or to hold.
    return { spend: async () => {}, hold: async () => {} };
  }

  // Only the newest code of its sort counts. Once it is used, older ones stay dead.
  const rows = await db
    .select()
    .from(otpCodes)
    .where(
      and(eq(otpCodes.kind, kind), eq(otpCodes.canonical, canonical), ofPurpose(options.purpose)),
    )
    .orderBy(desc(otpCodes.createdAt))
    .limit(1);

  const row = rows[0];
  const elsewhere =
    row?.provenAt != null && row.deviceId !== options.deviceId?.toLowerCase();
  if (!row || row.consumedAt || elsewhere) {
    throw new DomainError("unauthorized", "no pending code for this address");
  }
  if (row.expiresAt.getTime() < Date.now()) throw new DomainError("unauthorized", "code expired");

  // An attempt is taken before the code is compared, in one statement, so the
  // ceiling holds however many guesses arrive at once.
  const claimed = await db
    .update(otpCodes)
    .set({ attempts: sql`${otpCodes.attempts} + 1` })
    .where(and(eq(otpCodes.id, row.id), lt(otpCodes.attempts, OTP_MAX_ATTEMPTS)))
    .returning({ id: otpCodes.id });
  if (!claimed[0]) {
    throw new DomainError("rate_limited", "too many attempts; request a new code");
  }

  const given = hashCode(boundTo(canonical, options.purpose), code, pepper);
  if (!constantTimeEqual(row.codeHash, given)) {
    throw new DomainError("unauthorized", "invalid code");
  }

  // Only wrong guesses count: a right one may be sent again while it is held.
  await db
    .update(otpCodes)
    .set({ attempts: sql`${otpCodes.attempts} - 1` })
    .where(eq(otpCodes.id, row.id));

  const deviceId = options.deviceId;
  return {
    // A code is used once.
    async spend(at) {
      const consumed = await at
        .update(otpCodes)
        .set({ consumedAt: new Date() })
        .where(and(eq(otpCodes.id, row.id), isNull(otpCodes.consumedAt)))
        .returning({ id: otpCodes.id });
      if (!consumed[0]) throw new DomainError("unauthorized", "no pending code for this address");
    },
    async hold() {
      // Only a sign-in code waits, and once: trying again does not move the end.
      if (options.purpose || !deviceId) return;
      const until = new Date(Date.now() + OTP_HOLD_SECONDS * 1000);
      await db
        .update(otpCodes)
        .set({ provenAt: new Date(), deviceId, expiresAt: until })
        .where(and(eq(otpCodes.id, row.id), isNull(otpCodes.provenAt)));
    },
  };
}
