import { and, eq, gt, inArray, isNotNull, isNull, lt, ne, or, sql } from "drizzle-orm";
import type { Database } from "@sakina/db";
import { devices, identities, sessions, users } from "@sakina/db";
import type { DeviceSummary, Locale, Platform, PublicUser } from "@sakina/protocol";
import { DomainError } from "../errors.js";
import type { IdentityKind } from "../otp.js";

/**
 * What others are told a person is called: "" until they have given a name. An
 * account without `name_set_at` may still hold a name made from its sign-in
 * address, which is shown to nobody.
 */
export function shownName(displayName: string, nameSetAt: Date | string | null): string {
  return nameSetAt === null ? "" : displayName;
}

/**
 * The one way a user row becomes a `PublicUser`. Their photo is left out unless
 * the caller says this viewer may see it (see photos.ts).
 */
export function toPublicUser(
  row: Pick<typeof users.$inferSelect, "id" | "username" | "displayName" | "avatarKey" | "kind"> & {
    /** A string when the row came from a query written by hand. */
    nameSetAt: Date | string | null;
  },
  withPhoto = false,
): PublicUser {
  return {
    id: row.id,
    username: row.username,
    display_name: shownName(row.displayName, row.nameSetAt),
    avatar_key: withPhoto ? row.avatarKey : null,
    kind: row.kind,
  };
}

export async function findById(db: Database, id: string) {
  const rows = await db.select().from(users).where(eq(users.id, id)).limit(1);
  return rows[0] ?? null;
}

/** Lookup is always by canonical form — that is the whole point of storing it. */
export async function findByIdentity(db: Database, kind: IdentityKind, canonical: string) {
  const rows = await db
    .select({ user: users })
    .from(identities)
    .innerJoin(users, eq(users.id, identities.userId))
    .where(and(eq(identities.kind, kind), eq(identities.canonical, canonical)))
    .limit(1);

  return rows[0]?.user ?? null;
}

export interface ResolveIdentityInput {
  kind: IdentityKind;
  /** As typed, for display. */
  value: string;
  /** Normalised, for uniqueness. */
  canonical: string;
}

/** The transaction an account is being created in. */
export type AccountTx = Parameters<Parameters<Database["transaction"]>[0]>[0];

export interface ResolvedIdentity {
  user: typeof users.$inferSelect;
  /** False when this identity already belonged to someone — a returning user. */
  isNewUser: boolean;
}

/**
 * Resolve a verified identity to an account, creating one if this is the first
 * time we have seen it.
 *
 * The unique index on `(kind, canonical)` is what makes this safe: two requests
 * racing with `john+a@gmail.com` and `j.ohn@gmail.com` both canonicalise to the
 * same string, so exactly one insert wins and the loser reads back the winner's
 * account instead of creating a second one.
 *
 * `admit` holds the conditions for a new account (limits, invite). It runs in
 * the creating transaction: if it throws, no account exists afterwards.
 */
export async function resolveIdentity(
  db: Database,
  input: ResolveIdentityInput,
  admit?: (tx: AccountTx, userId: string) => Promise<void>,
): Promise<ResolvedIdentity> {
  const existing = await findByIdentity(db, input.kind, input.canonical);
  if (existing) return { user: existing, isNewUser: false };

  try {
    return await db.transaction(async (tx) => {
      const created = await tx
        .insert(users)
        // No name until the person gives one.
        .values({ displayName: "" })
        .returning();

      const user = created[0];
      if (!user) throw new DomainError("conflict", "user insert returned no row");

      await tx.insert(identities).values({
        userId: user.id,
        kind: input.kind,
        value: input.value,
        canonical: input.canonical,
        verifiedAt: new Date(),
      });

      await admit?.(tx, user.id);

      return { user, isNewUser: true };
    });
  } catch (err) {
    if (err instanceof DomainError) throw err;
    // Lost the race on the unique index — the other request's account is the
    // real one. The orphaned user row is rolled back with the transaction.
    const raced = await findByIdentity(db, input.kind, input.canonical);
    if (raced) return { user: raced, isNewUser: false };
    throw err;
  }
}

/** Attach an additional identity — how a phone number gets added at launch. */
export async function linkIdentity(
  db: Database,
  userId: string,
  input: ResolveIdentityInput,
): Promise<void> {
  const owner = await findByIdentity(db, input.kind, input.canonical);
  if (owner && owner.id !== userId) {
    throw new DomainError("conflict", "that address is already linked to another account");
  }
  if (owner) return;

  await db.insert(identities).values({
    userId,
    kind: input.kind,
    value: input.value,
    canonical: input.canonical,
    verifiedAt: new Date(),
  });
}

export async function listIdentities(db: Database, userId: string) {
  return db.select().from(identities).where(eq(identities.userId, userId));
}

export interface UpsertDeviceInput {
  deviceId: string;
  userId: string;
  platform: Platform;
  name: string;
  pushToken?: string | undefined;
  /** Left out keeps what the phone named before. */
  locale?: Locale | undefined;
}

/**
 * A push token belongs to one device: every other row holding it gives it up.
 * The lock lines up devices that register the same token at the same moment, and
 * lasts until the surrounding transaction ends.
 */
async function releasePushToken(tx: AccountTx, token: string, deviceId: string): Promise<void> {
  await tx.execute(sql`select pg_advisory_xact_lock(hashtext(${`push:${token}`}))`);
  // Every row this will touch, in the order a sign-out of several takes them.
  await tx
    .select({ id: devices.id })
    .from(devices)
    .where(or(eq(devices.pushToken, token), eq(devices.id, deviceId)))
    .orderBy(devices.id)
    .for("no key update");
  await tx
    .update(devices)
    .set({ pushToken: null, pushProvider: "none" })
    .where(and(eq(devices.pushToken, token), ne(devices.id, deviceId)));
}

export async function upsertDevice(db: Database, input: UpsertDeviceInput) {
  return db.transaction(async (tx) => {
    if (input.pushToken) await releasePushToken(tx, input.pushToken, input.deviceId);
    const created = await tx
      .insert(devices)
      .values({
        id: input.deviceId,
        userId: input.userId,
        platform: input.platform,
        name: input.name,
        pushToken: input.pushToken ?? null,
        locale: input.locale ?? null,
        lastSeenAt: new Date(),
      })
      .onConflictDoUpdate({
        target: devices.id,
        set: {
          userId: input.userId,
          platform: input.platform,
          name: input.name,
          pushToken: input.pushToken ?? null,
          ...(input.locale ? { locale: input.locale } : {}),
          lastSeenAt: new Date(),
          revokedAt: null,
        },
      })
      .returning();

    return created[0]!;
  });
}

export async function listDevices(db: Database, userId: string) {
  return db
    .select()
    .from(devices)
    .where(and(eq(devices.userId, userId), isNull(devices.revokedAt)));
}

/**
 * A device as its own account is told of it. `id` is the install's own id for the
 * device that reads it, and the handle of every other one.
 */
export function toDeviceSummary(
  row: typeof devices.$inferSelect,
  readerDeviceId?: string,
): DeviceSummary {
  return {
    id: row.id === readerDeviceId ? row.id : row.handle,
    platform: row.platform,
    name: row.name,
    last_seen_at: row.lastSeenAt?.getTime() ?? null,
    created_at: row.createdAt.getTime(),
    signed_in_at: row.signedInAt?.getTime() ?? null,
  };
}

/** The device of this account that `id` names, by its handle or its own id. */
export async function findDeviceId(
  db: Database,
  userId: string,
  id: string,
): Promise<string | null> {
  const [device] = await db
    .select({ id: devices.id })
    .from(devices)
    .where(and(eq(devices.userId, userId), or(eq(devices.handle, id), eq(devices.id, id))));
  return device?.id ?? null;
}

/** For this long after signing in, a phone is new: see [signOutNeedsCode]. */
const NEW_SIGN_IN_MS = 24 * 3600 * 1000;

/**
 * Whether `callerDeviceId` may sign `target` out only with a fresh emailed code:
 * it signed in less than a day ago, and `target` (or, for "others", any of the
 * other devices) was signed in before it. A phone may always sign out itself and
 * any device that signed in after it.
 */
export async function signOutNeedsCode(
  db: Pick<Database, "select">,
  userId: string,
  callerDeviceId: string,
  target: string | "others",
): Promise<boolean> {
  const [caller] = await db
    .select({ signedInAt: devices.signedInAt })
    .from(devices)
    .where(and(eq(devices.id, callerDeviceId), eq(devices.userId, userId)));
  const since = caller?.signedInAt;
  if (!since || since.getTime() <= Date.now() - NEW_SIGN_IN_MS) return false;
  const [older] = await db
    .select({ id: devices.id })
    .from(devices)
    .where(
      and(
        eq(devices.userId, userId),
        ne(devices.id, callerDeviceId),
        target === "others" ? undefined : eq(devices.id, target),
        isNull(devices.revokedAt),
        // No time kept means it signed in before times were kept.
        or(isNull(devices.signedInAt), lt(devices.signedInAt, since)),
      ),
    )
    .limit(1);
  return older !== undefined;
}

function codeRequired(): DomainError {
  return new DomainError("code_required", "enter the code from the email to sign out that phone");
}

/**
 * Signs one of the caller's own devices out: its sessions end, its push token is
 * dropped and it leaves the device list. Returns false if it is not theirs.
 * `byDeviceId` is the device that asked, which is what the other is told.
 * `proven` says that device has given the code [signOutNeedsCode] asks for.
 */
export async function retireDevice(
  db: Database,
  userId: string,
  deviceId: string,
  byDeviceId: string,
  proven = false,
): Promise<boolean> {
  const itself = deviceId.toLowerCase() === byDeviceId.toLowerCase();
  return db.transaction(async (tx) => {
    const now = new Date();
    if (!itself && !proven) {
      // Held first, so a sign-in on it cannot fall between the question and the answer.
      await tx
        .select({ id: devices.id })
        .from(devices)
        .where(and(eq(devices.id, deviceId), eq(devices.userId, userId)))
        .for("no key update");
      if (await signOutNeedsCode(tx, userId, byDeviceId, deviceId)) throw codeRequired();
    }
    // The device row first, which is what every change to its sessions waits for.
    const retired = await tx
      .update(devices)
      .set({ revokedAt: now, pushToken: null, pushProvider: "none" })
      .where(and(eq(devices.id, deviceId), eq(devices.userId, userId)))
      .returning({ id: devices.id });
    await tx
      .update(sessions)
      .set({
        revokedAt: now,
        endReason: itself ? "you" : "other_device",
        endedByDeviceId: itself ? null : byDeviceId,
      })
      .where(
        and(
          eq(sessions.userId, userId),
          eq(sessions.deviceId, deviceId),
          isNull(sessions.revokedAt),
        ),
      );
    return retired.length > 0;
  });
}

/**
 * Signs out every device of the account but the calling one, all or none.
 *
 * The account is held first, so sign-ins, bans and another of these wait: a phone
 * is signed in wholly before this, and ended here, or wholly after, and stays.
 * Then its devices, in the order of their ids. Of two phones that ask together
 * the second finds its own session ended and is refused: one stays signed in.
 */
export async function retireOtherDevices(
  db: Database,
  userId: string,
  callerDeviceId: string,
  proven = false,
): Promise<void> {
  await db.transaction(async (tx) => {
    await tx
      .select({ id: users.id })
      .from(users)
      .where(eq(users.id, userId))
      .for("no key update");
    await tx
      .select({ id: devices.id })
      .from(devices)
      .where(eq(devices.userId, userId))
      .orderBy(devices.id)
      .for("no key update");
    const [caller] = await tx
      .select({ id: sessions.id })
      .from(sessions)
      .where(
        and(
          eq(sessions.userId, userId),
          eq(sessions.deviceId, callerDeviceId),
          isNull(sessions.revokedAt),
          gt(sessions.expiresAt, new Date()),
        ),
      )
      .limit(1);
    if (!caller) throw new DomainError("unauthorized", "invalid or expired token");
    if (!proven && (await signOutNeedsCode(tx, userId, callerDeviceId, "others"))) {
      throw codeRequired();
    }

    const now = new Date();
    await tx
      .update(devices)
      .set({ revokedAt: now, pushToken: null, pushProvider: "none" })
      .where(
        and(
          eq(devices.userId, userId),
          ne(devices.id, callerDeviceId),
          isNull(devices.revokedAt),
        ),
      );
    await tx
      .update(sessions)
      .set({ revokedAt: now, endReason: "other_device", endedByDeviceId: callerDeviceId })
      .where(
        and(
          eq(sessions.userId, userId),
          ne(sessions.deviceId, callerDeviceId),
          isNull(sessions.revokedAt),
        ),
      );
  });
}

export async function touchDevice(
  db: Database,
  deviceId: string,
  locale?: Locale,
): Promise<void> {
  await db
    .update(devices)
    .set({ lastSeenAt: new Date(), ...(locale ? { locale } : {}) })
    .where(eq(devices.id, deviceId));
}

// ---------------------------------------------------------------------------
// Push
// ---------------------------------------------------------------------------

export type PushProviderKind = "fcm" | "apns" | "none";

/**
 * Push targets for a set of users: every device that has a live token and has
 * not been retired. The worker then removes the ones currently holding a socket.
 */
export async function pushTargetsForUsers(db: Database, userIds: string[]) {
  if (userIds.length === 0) return [];

  return db
    .select({
      deviceId: devices.id,
      userId: devices.userId,
      platform: devices.platform,
      pushToken: devices.pushToken,
      pushProvider: devices.pushProvider,
      locale: devices.locale,
    })
    .from(devices)
    .where(
      and(
        inArray(devices.userId, userIds),
        isNull(devices.revokedAt),
        isNull(devices.pushDisabledAt),
        isNotNull(devices.pushToken),
        ne(devices.pushProvider, "none"),
      ),
    );
}

export interface SetPushTokenInput {
  deviceId: string;
  userId: string;
  token: string;
  provider: PushProviderKind;
  locale?: Locale | undefined;
}

/** Registering a token clears any previous failure state — it is a new token. */
export async function setPushToken(db: Database, input: SetPushTokenInput): Promise<void> {
  await db.transaction(async (tx) => {
    await releasePushToken(tx, input.token, input.deviceId);
    await tx
      .update(devices)
      .set({
        pushToken: input.token,
        pushProvider: input.provider,
        pushFailures: 0,
        pushDisabledAt: null,
        ...(input.locale ? { locale: input.locale } : {}),
      })
      .where(and(eq(devices.id, input.deviceId), eq(devices.userId, input.userId)));
  });
}

export async function clearPushToken(db: Database, deviceId: string): Promise<void> {
  await db
    .update(devices)
    .set({ pushToken: null, pushProvider: "none", pushFailures: 0, pushDisabledAt: null })
    .where(eq(devices.id, deviceId));
}

/** How many consecutive soft failures before a token is retired. */
export const PUSH_FAILURE_LIMIT = 5;

/**
 * A provider saying "unregistered" is authoritative — retire immediately.
 * Anything else is transient and only counts toward the limit, because a
 * temporary FCM outage must not wipe every token on the platform.
 */
export async function recordPushFailure(
  db: Database,
  deviceId: string,
  permanent: boolean,
): Promise<void> {
  if (permanent) {
    await db
      .update(devices)
      .set({ pushDisabledAt: new Date(), pushToken: null, pushProvider: "none" })
      .where(eq(devices.id, deviceId));
    return;
  }

  const updated = await db
    .update(devices)
    .set({ pushFailures: sql`${devices.pushFailures} + 1` })
    .where(eq(devices.id, deviceId))
    .returning({ failures: devices.pushFailures });

  if ((updated[0]?.failures ?? 0) >= PUSH_FAILURE_LIMIT) {
    await db.update(devices).set({ pushDisabledAt: new Date() }).where(eq(devices.id, deviceId));
  }
}

export async function recordPushSuccess(db: Database, deviceId: string): Promise<void> {
  await db.update(devices).set({ pushFailures: 0 }).where(eq(devices.id, deviceId));
}
