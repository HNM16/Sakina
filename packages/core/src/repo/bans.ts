import { and, eq, gt, inArray, isNull, or } from "drizzle-orm";
import { createHmac } from "node:crypto";
import type { Redis } from "ioredis";
import type { Database } from "@sakina/db";
import {
  bans,
  deviceFingerprints,
  deviceFingerprintUsers,
  devices,
  sessions,
  users,
} from "@sakina/db";
import type { Platform } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { publishSessionsChanged } from "../fanout.js";
import type { AccountTx } from "./users.js";

/**
 * Making a ban stick when someone comes back with a new address.
 *
 * The honest version of what is achievable, because the folklore here is a
 * decade out of date. IMEI, serial number and MAC address are **not** available
 * to an ordinary app on any current Android or iOS — `getImei()` needs a
 * privileged permission no store app is granted, and the MAC has read back as
 * 02:00:00:00:00:00 since Android 6. Anyone promising hardware-level
 * identification from a normal app is describing 2015.
 *
 * What is actually available, per platform:
 *
 *   Android — `Settings.Secure.ANDROID_ID`. Scoped to our signing key and the
 *             user profile, stable across uninstall and reinstall, cleared by a
 *             factory reset. This is the good one.
 *   iOS     — a DeviceCheck bit. Apple forbids fingerprinting outright, and
 *             `identifierForVendor` resets once every app from the vendor is
 *             removed. DeviceCheck is Apple's sanctioned answer: two bits per
 *             device per developer, surviving uninstall and reinstall, cleared
 *             only by a factory reset. Two bits is enough for "this device is
 *             banned" and not much else — which is exactly the question here.
 *
 * So a ban survives: new email, new phone number, app deleted and reinstalled,
 * OS update. It does not survive: a factory reset, or a different phone. That
 * is the ceiling for everyone, Snapchat included — the goal is to make evasion
 * cost a factory reset or new hardware, not to make it impossible.
 *
 * The stronger signal for a small invite-only network is not hardware at all.
 * It is the invite graph: see `banUserAndDevices`, which walks the accounts a
 * banned device has touched.
 */

export type FingerprintSource =
  | "android_id"
  | "devicecheck"
  | "ios_vendor_id"
  | "web_none";

export interface DeviceFingerprintInput {
  platform: Platform;
  /** Raw platform identifier. Hashed here and never stored in the clear. */
  value: string;
  source: FingerprintSource;
  /** Play Integrity / App Attest said the app is genuine and unmodified. */
  attested: boolean;
}

/**
 * Weak sources still get recorded, but should not carry a ban on their own —
 * `ios_vendor_id` resets when the user removes every app from the vendor, so
 * banning on it alone would eventually punish an innocent device that inherited
 * the identifier space.
 */
export function isStrongSource(source: FingerprintSource): boolean {
  return source === "android_id" || source === "devicecheck";
}

export function hashFingerprint(value: string, pepper: string): string {
  return createHmac("sha256", pepper).update(value).digest("hex");
}

export async function recordFingerprint(
  db: Database,
  input: DeviceFingerprintInput,
  userId: string,
  pepper: string,
): Promise<string> {
  const fingerprintHash = hashFingerprint(input.value, pepper);

  return db.transaction(async (tx) => {
    const upserted = await tx
      .insert(deviceFingerprints)
      .values({
        platform: input.platform,
        fingerprintHash,
        source: input.source,
        attested: input.attested,
      })
      .onConflictDoUpdate({
        target: [deviceFingerprints.platform, deviceFingerprints.fingerprintHash],
        set: { lastSeenAt: new Date(), attested: input.attested },
      })
      .returning({ id: deviceFingerprints.id });

    const fingerprintId = upserted[0]?.id;
    if (!fingerprintId) throw new DomainError("conflict", "fingerprint upsert returned no row");

    // The link table is the ban-propagation graph: one row per (device, account)
    // pair ever seen together.
    await tx
      .insert(deviceFingerprintUsers)
      .values({ fingerprintId, userId })
      .onConflictDoNothing();

    return fingerprintId;
  });
}

export async function findFingerprint(
  db: Database,
  platform: Platform,
  value: string,
  pepper: string,
): Promise<string | null> {
  const rows = await db
    .select({ id: deviceFingerprints.id })
    .from(deviceFingerprints)
    .where(
      and(
        eq(deviceFingerprints.platform, platform),
        eq(deviceFingerprints.fingerprintHash, hashFingerprint(value, pepper)),
      ),
    )
    .limit(1);

  return rows[0]?.id ?? null;
}

export interface ActiveBan {
  id: string;
  subject: "user" | "device";
  reason: string;
  expiresAt: Date | null;
}

async function activeBanFor(
  db: Database | AccountTx,
  subject: "user" | "device",
  subjectId: string,
): Promise<ActiveBan | null> {
  const rows = await db
    .select()
    .from(bans)
    .where(
      and(
        eq(bans.subject, subject),
        eq(bans.subjectId, subjectId),
        isNull(bans.liftedAt),
        or(isNull(bans.expiresAt), gt(bans.expiresAt, new Date())),
      ),
    )
    .limit(1);

  const ban = rows[0];
  return ban
    ? { id: ban.id, subject: ban.subject, reason: ban.reason, expiresAt: ban.expiresAt }
    : null;
}

export function banOnUser(db: Database | AccountTx, userId: string): Promise<ActiveBan | null> {
  return activeBanFor(db, "user", userId);
}

export function banOnDevice(db: Database, fingerprintId: string): Promise<ActiveBan | null> {
  return activeBanFor(db, "device", fingerprintId);
}

/** Which of these accounts are under a ban right now. */
export async function bannedUserIds(db: Database, userIds: string[]): Promise<Set<string>> {
  if (userIds.length === 0) return new Set();

  const rows = await db
    .select({ id: bans.subjectId })
    .from(bans)
    .where(
      and(
        eq(bans.subject, "user"),
        inArray(bans.subjectId, userIds),
        isNull(bans.liftedAt),
        or(isNull(bans.expiresAt), gt(bans.expiresAt, new Date())),
      ),
    );

  return new Set(rows.map((r) => r.id));
}

/** Lets a phone show its own words for a refused sign-in. */
const BANNED = { reason: "banned" } as const;

export function accountClosed(): DomainError {
  return new DomainError("forbidden", "this account has been suspended", BANNED);
}

/**
 * The check that runs before a sign-in completes.
 *
 * Deliberately checks the device *before* the account, because the whole point
 * is the case where the account is brand new and only the hardware is known.
 */
export async function assertNotBanned(
  db: Database,
  opts: {
    userId?: string | undefined;
    platform: Platform;
    fingerprint?: string | undefined;
    pepper: string;
  },
): Promise<void> {
  if (opts.fingerprint) {
    const fingerprintId = await findFingerprint(db, opts.platform, opts.fingerprint, opts.pepper);
    if (fingerprintId) {
      const deviceBan = await banOnDevice(db, fingerprintId);
      if (deviceBan) {
        // Says nothing about which account or why in detail — a precise message
        // is a free hint about exactly what to change to evade next time.
        throw new DomainError("forbidden", "this device is not allowed to use Sakina", BANNED);
      }
    }
  }

  if (opts.userId) {
    const userBan = await banOnUser(db, opts.userId);
    if (userBan) throw accountClosed();
  }
}

export interface BanInput {
  reason: string;
  createdBy?: string | undefined;
  expiresAt?: Date | undefined;
  /** Runs in the ban's own transaction, once its rows are written. */
  also?: ((tx: AccountTx, banned: Banned) => Promise<void>) | undefined;
}

export interface Banned {
  users: string[];
  devices: string[];
  /** The rows of `bans` this call added. */
  banIds: string[];
}

/** The rows of the accounts and devices of one ban, and the end of every sign-in. */
async function writeBan(
  tx: AccountTx,
  userIds: string[],
  deviceIds: string[],
  input: BanInput,
): Promise<Banned> {
  await tx
    .select({ id: users.id })
    .from(users)
    .where(inArray(users.id, userIds))
    .orderBy(users.id)
    .for("no key update");

  const row = (subject: "user" | "device", subjectId: string) => ({
    subject,
    subjectId,
    reason: input.reason,
    createdBy: input.createdBy ?? null,
    expiresAt: input.expiresAt ?? null,
  });
  const added = await tx
    .insert(bans)
    .values([
      ...userIds.map((id) => row("user", id)),
      ...deviceIds.map((id) => row("device", id)),
    ])
    .returning({ id: bans.id });

  const now = new Date();
  // Retired devices get no notifications either. Their rows first, which is
  // what every change to their sessions waits for, in the order of their ids
  // like everything else that takes several.
  await tx
    .select({ id: devices.id })
    .from(devices)
    .where(inArray(devices.userId, userIds))
    .orderBy(devices.id)
    .for("no key update");
  await tx
    .update(devices)
    .set({ revokedAt: now, pushToken: null, pushProvider: "none" })
    .where(inArray(devices.userId, userIds));
  await tx
    .update(sessions)
    .set({ revokedAt: now, endReason: "banned" })
    .where(and(inArray(sessions.userId, userIds), isNull(sessions.revokedAt)));

  const banned = { users: userIds, devices: deviceIds, banIds: added.map((b) => b.id) };
  await input.also?.(tx, banned);
  return banned;
}

/**
 * After the commit, so whoever hears it reads the ban. The ban stands whether
 * or not the notice gets through.
 */
async function announceBan(banned: Banned, redis: Redis | undefined): Promise<Banned> {
  if (redis) {
    try {
      await publishSessionsChanged(redis, banned.users);
    } catch (err) {
      console.error("could not announce ended sessions", err);
    }
  }
  return banned;
}

/**
 * Ban one account and nothing else: it is signed out on every device, their push
 * tokens are dropped, and it cannot sign in while the ban stands. The devices
 * themselves stay free for other accounts.
 */
export async function banAccount(
  db: Database,
  userId: string,
  input: BanInput,
  redis?: Redis,
): Promise<Banned> {
  const banned = await db.transaction((tx) => writeBan(tx, [userId], [], input));
  return announceBan(banned, redis);
}

/**
 * Ban an account and every device it has been seen on, then every *other*
 * account those devices have been seen on.
 *
 * Only a strong identifier (see [isStrongSource]) carries a ban to a device and
 * on to other accounts. Every banned account is signed out everywhere at once.
 * With `redis`, open sockets are told and close at once; without it they close
 * at the gateway's next heartbeat.
 *
 * A ban and a sign-in take turns: both hold the device's row, then the
 * account's, so a sign-in either comes first and is ended here or comes after
 * and finds the ban.
 *
 * One hop, not transitive. Two accounts sharing a phone is common — a family,
 * a shared handset, a repaired device passed on — so walking further would
 * eventually ban a village. One hop catches the actual pattern (one person,
 * several accounts, one phone) without that.
 */
export async function banUserAndDevices(
  db: Database,
  userId: string,
  input: BanInput,
  redis?: Redis,
): Promise<Banned> {
  const banned = await db.transaction(async (tx) => {
    const fingerprints = await tx
      .select({
        fingerprintId: deviceFingerprintUsers.fingerprintId,
        source: deviceFingerprints.source,
      })
      .from(deviceFingerprintUsers)
      .innerJoin(
        deviceFingerprints,
        eq(deviceFingerprints.id, deviceFingerprintUsers.fingerprintId),
      )
      .where(eq(deviceFingerprintUsers.userId, userId));

    const deviceIds = fingerprints
      .filter((f) => isStrongSource(f.source as FingerprintSource))
      .map((f) => f.fingerprintId);
    const userIds = new Set<string>([userId]);

    if (deviceIds.length > 0) {
      await tx
        .select({ id: deviceFingerprints.id })
        .from(deviceFingerprints)
        .where(inArray(deviceFingerprints.id, deviceIds))
        .orderBy(deviceFingerprints.id)
        .for("no key update");
    }

    for (const fingerprintId of deviceIds) {
      const siblings = await tx
        .select({ userId: deviceFingerprintUsers.userId })
        .from(deviceFingerprintUsers)
        .where(eq(deviceFingerprintUsers.fingerprintId, fingerprintId));

      for (const sibling of siblings) userIds.add(sibling.userId);
    }

    return writeBan(tx, [...userIds], deviceIds, input);
  });

  return announceBan(banned, redis);
}

export async function liftBans(
  db: Database,
  subject: "user" | "device",
  subjectId: string,
  reason: string,
): Promise<void> {
  // Lifted, not deleted: "has this person been banned before" is a question
  // moderation will need answered, and a deleted row cannot answer it.
  await db
    .update(bans)
    .set({ liftedAt: new Date(), liftedReason: reason })
    .where(and(eq(bans.subject, subject), eq(bans.subjectId, subjectId), isNull(bans.liftedAt)));
}
