import { and, eq, gt, inArray, isNull, lt, sql } from "drizzle-orm";
import { createHmac } from "node:crypto";
import type { Database } from "@sakina/db";
import { devices, sessions, users } from "@sakina/db";
import type { SessionEndReason } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import { generateRefreshToken, hashToken, refreshTokenExpiry } from "../tokens.js";
import { banOnUser, bannedUserIds } from "./bans.js";
import type { AccountTx } from "./users.js";

/**
 * A refused spent token that arrives later than this signs the device out. An
 * earlier one is only refused.
 */
const REUSE_GRACE_MS = 10_000;

/**
 * For this long after a token is spent, presenting it again returns the same
 * successor, so a refresh whose answer was lost can be repeated.
 */
const REFRESH_RETRY_MS = 2 * 60_000;

/**
 * One change at a time to the sessions of a phone: whatever starts or ends them
 * takes the device row first and keeps it until it commits. A sign-out and a
 * refresh that arrive together therefore happen one after the other.
 */
async function holdDevice(tx: AccountTx, deviceId: string): Promise<void> {
  await tx
    .select({ id: devices.id })
    .from(devices)
    .where(eq(devices.id, deviceId))
    .for("no key update");
}

export async function createSession(
  db: Database,
  userId: string,
  deviceId: string,
): Promise<string> {
  const refreshToken = generateRefreshToken();

  // One install holds one session: signing in ends whatever it held before.
  await db.transaction(async (tx) => {
    // Held until the commit, so a ban or a sign-out of all others is either over
    // by now or sees this session.
    await tx.select({ id: users.id }).from(users).where(eq(users.id, userId)).for("share");
    if (await banOnUser(tx, userId)) {
      throw new DomainError("forbidden", "this account has been suspended");
    }
    await holdDevice(tx, deviceId);
    // Signed out between the device being saved and this session: it is in again.
    await tx
      .update(devices)
      .set({ revokedAt: null })
      .where(and(eq(devices.id, deviceId), eq(devices.userId, userId)));
    await tx
      .update(sessions)
      .set({ revokedAt: new Date() })
      .where(and(eq(sessions.deviceId, deviceId), isNull(sessions.revokedAt)));
    await tx.insert(sessions).values({
      userId,
      deviceId,
      refreshTokenHash: hashToken(refreshToken),
      expiresAt: refreshTokenExpiry(),
    });
  });

  return refreshToken;
}

/**
 * The token that follows this one. Derived rather than drawn at random, so the
 * server can give the same answer twice while storing only hashes.
 */
function successorOf(refreshToken: string, secret: string): string {
  return createHmac("sha256", secret).update(`refresh\n${refreshToken}`).digest("base64url");
}

/**
 * Refresh tokens rotate on every use: the presented token is revoked and its
 * successor issued, in one step, so a chain has one live token however many
 * requests carry the old one.
 *
 * A spent token is answered with that same successor, and nothing is revoked,
 * while it was spent less than REFRESH_RETRY_MS ago and the successor is still
 * unused and good. Otherwise it is a copy: it is refused, and past
 * REUSE_GRACE_MS the device is signed out. Using the successor ends the repeat
 * at once.
 */
export async function rotateSession(
  db: Database,
  refreshToken: string,
  secret: string,
): Promise<{ userId: string; deviceId: string; refreshToken: string }> {
  const hash = hashToken(refreshToken);
  const next = successorOf(refreshToken, secret);

  const rotated = await db.transaction(async (tx) => {
    const [presented] = await tx
      .select({ deviceId: sessions.deviceId })
      .from(sessions)
      .where(eq(sessions.refreshTokenHash, hash))
      .limit(1);
    if (!presented) return null;
    await holdDevice(tx, presented.deviceId);

    const spent = await tx
      .update(sessions)
      .set({ revokedAt: new Date() })
      .where(
        and(
          eq(sessions.refreshTokenHash, hash),
          isNull(sessions.revokedAt),
          gt(sessions.expiresAt, new Date()),
        ),
      )
      .returning({ userId: sessions.userId, deviceId: sessions.deviceId });

    const row = spent[0];
    if (!row) return null;
    if (await banOnUser(tx, row.userId)) {
      await tx.update(sessions).set({ endReason: "banned" }).where(eq(sessions.refreshTokenHash, hash));
      return null;
    }

    await tx.insert(sessions).values({
      userId: row.userId,
      deviceId: row.deviceId,
      refreshTokenHash: hashToken(next),
      expiresAt: refreshTokenExpiry(),
    });
    return row;
  });

  // A request that lost the race waited above for the winner to commit, so the
  // successor is there to be found.
  const session = rotated ?? (await repeatedRotation(db, hash, hashToken(next)));

  if (!session) {
    await revokeOnReuse(db, hash);
    throw new DomainError("unauthorized", "invalid or expired refresh token");
  }

  return { userId: session.userId, deviceId: session.deviceId, refreshToken: next };
}

/** What a phone whose refresh was refused may be told about it. */
export interface SessionEnd {
  reason: SessionEndReason;
  /** Epoch ms. */
  at: number;
  /** Only with `other_device`; null when that device gave no name. */
  device_name?: string | null;
}

/**
 * Why the session this token belongs to is over, or null when nothing is said.
 *
 * Only the session's own last token has an answer: one never issued, one that
 * was exchanged for a newer one, and one from before the phone signed in again
 * get null. So does every end that has no reason of its own.
 */
export async function whyEnded(db: Database, refreshToken: string): Promise<SessionEnd | null> {
  const [row] = await db
    .select({
      userId: sessions.userId,
      expiresAt: sessions.expiresAt,
      revokedAt: sessions.revokedAt,
      endReason: sessions.endReason,
      endedByDeviceId: sessions.endedByDeviceId,
      // Written out in full: a bare column name here would mean the inner row.
      signedInSince: sql<boolean>`EXISTS (
        SELECT 1 FROM sessions AS later
        WHERE later.device_id = sessions.device_id AND later.created_at > sessions.created_at)`,
    })
    .from(sessions)
    .where(eq(sessions.refreshTokenHash, hashToken(refreshToken)))
    .limit(1);
  if (!row || row.signedInSince) return null;

  // Whatever touched it afterwards, a session that ran out first has expired.
  if (row.expiresAt <= (row.revokedAt ?? new Date())) {
    return { reason: "expired", at: row.expiresAt.getTime() };
  }
  if (!row.revokedAt) return null;
  const at = row.revokedAt.getTime();

  switch (row.endReason) {
    case "you":
      return { reason: "you", at };
    case "banned":
      // Said only while the ban stands, and never why or for how long.
      return (await banOnUser(db, row.userId)) ? { reason: "banned", at } : null;
    case "other_device":
      return {
        reason: "other_device",
        at,
        device_name: await deviceName(db, row.userId, row.endedByDeviceId),
      };
    default:
      return null;
  }
}

/** The name of one of the account's own devices. */
async function deviceName(
  db: Database,
  userId: string,
  deviceId: string | null,
): Promise<string | null> {
  if (!deviceId) return null;
  const [device] = await db
    .select({ name: devices.name })
    .from(devices)
    .where(and(eq(devices.id, deviceId), eq(devices.userId, userId)))
    .limit(1);
  // "unknown" is what a device that sent no name is stored as.
  return device && device.name !== "" && device.name !== "unknown" ? device.name : null;
}

/** Whose refresh this is a repeat of, or null if it may not be repeated. */
async function repeatedRotation(
  db: Database,
  hash: string,
  successorHash: string,
): Promise<SessionHolder | null> {
  const spent = await db
    .select({ userId: sessions.userId, deviceId: sessions.deviceId })
    .from(sessions)
    .where(
      and(
        eq(sessions.refreshTokenHash, hash),
        gt(sessions.revokedAt, new Date(Date.now() - REFRESH_RETRY_MS)),
      ),
    )
    .limit(1);

  const old = spent[0];
  if (!old) return null;

  const successor = await db
    .select({ id: sessions.id })
    .from(sessions)
    .where(
      and(
        eq(sessions.refreshTokenHash, successorHash),
        eq(sessions.userId, old.userId),
        eq(sessions.deviceId, old.deviceId),
        isNull(sessions.revokedAt),
        gt(sessions.expiresAt, new Date()),
      ),
    )
    .limit(1);

  if (!successor[0] || (await banOnUser(db, old.userId))) return null;
  return old;
}

async function revokeOnReuse(db: Database, hash: string): Promise<void> {
  const spent = await db
    .select({ userId: sessions.userId, deviceId: sessions.deviceId })
    .from(sessions)
    .where(
      and(
        eq(sessions.refreshTokenHash, hash),
        lt(sessions.revokedAt, new Date(Date.now() - REUSE_GRACE_MS)),
      ),
    )
    .limit(1);

  if (spent[0]) await revokeDeviceSessions(db, spent[0].userId, spent[0].deviceId);
}

export async function revokeDeviceSessions(
  db: Database,
  userId: string,
  deviceId: string,
): Promise<void> {
  await db.transaction(async (tx) => {
    await holdDevice(tx, deviceId);
    await tx
      .update(sessions)
      .set({ revokedAt: new Date() })
      .where(
        and(
          eq(sessions.userId, userId),
          eq(sessions.deviceId, deviceId),
          isNull(sessions.revokedAt),
        ),
      );
  });
}

export interface SessionHolder {
  userId: string;
  deviceId: string;
}

const holderKey = (holder: SessionHolder): string => `${holder.userId}/${holder.deviceId}`;

/**
 * Which of these (account, device) pairs may still act: there is a session that
 * is neither revoked nor expired, and the account is not banned. An access token
 * or an open socket is only as good as this answer.
 */
export async function liveHolders<T extends SessionHolder>(
  db: Database,
  holders: T[],
): Promise<T[]> {
  if (holders.length === 0) return [];

  const rows = await db
    .select({ userId: sessions.userId, deviceId: sessions.deviceId })
    .from(sessions)
    .where(
      and(
        inArray(
          sessions.deviceId,
          holders.map((h) => h.deviceId),
        ),
        isNull(sessions.revokedAt),
        gt(sessions.expiresAt, new Date()),
      ),
    );
  const banned = await bannedUserIds(
    db,
    holders.map((h) => h.userId),
  );
  const live = new Set(rows.map(holderKey));

  return holders.filter((h) => live.has(holderKey(h)) && !banned.has(h.userId));
}

export async function isSessionLive(
  db: Database,
  userId: string,
  deviceId: string,
): Promise<boolean> {
  return (await liveHolders(db, [{ userId, deviceId }])).length > 0;
}
