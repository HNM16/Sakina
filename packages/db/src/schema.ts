import {
  bigint,
  bigserial,
  boolean,
  check,
  index,
  integer,
  jsonb,
  pgEnum,
  pgTable,
  primaryKey,
  text,
  timestamp,
  uniqueIndex,
  uuid,
} from "drizzle-orm/pg-core";
import { sql } from "drizzle-orm";

// ---------------------------------------------------------------------------
// Identity
// ---------------------------------------------------------------------------

export const userKind = pgEnum("user_kind", ["human", "bot", "service"]);
export const platform = pgEnum("platform", ["android", "ios", "web"]);
export const pushProvider = pgEnum("push_provider", ["fcm", "apns", "none"]);

/**
 * How an account can be proved. A user has many identities.
 *
 * Email is the identity that works today, because the team is not in
 * Tajikistan and cannot receive +992 SMS. Phone is what the product needs at
 * launch — for contact discovery, for trust, and eventually for the payments
 * layer, where an email-only account is not something a regulator will accept.
 *
 * Modelling both from the start means adding phone later is `INSERT INTO
 * identities`, not a migration of the user table and every auth path that
 * touches it.
 */
export const identityKind = pgEnum("identity_kind", ["email", "phone"]);

export const identities = pgTable(
  "identities",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    kind: identityKind("kind").notNull(),
    /** Exactly as the user typed it. Shown back to them; never used for lookup. */
    value: text("value").notNull(),
    /**
     * The normalised form, and the only thing uniqueness is judged on.
     * `J.Doe+signup@googlemail.com` and `jdoe@gmail.com` both land here as
     * `jdoe@gmail.com`, so the second signup collides with the first instead of
     * quietly creating a second account. See packages/core/src/identity.ts.
     */
    canonical: text("canonical").notNull(),
    verifiedAt: timestamp("verified_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex("identities_canonical_key").on(t.kind, t.canonical),
    index("identities_user_idx").on(t.userId),
  ],
);

export const users = pgTable(
  "users",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    username: text("username"),
    displayName: text("display_name").notNull(),
    /** A line about themselves, shown on their card. */
    about: text("about"),
    /**
     * When the person first gave a name. Null means they have not, and whatever
     * `display_name` holds is not shown to anyone.
     */
    nameSetAt: timestamp("name_set_at", { withTimezone: true }),
    avatarKey: text("avatar_key"),
    /**
     * `bot` and `service` are unused in M0. Reserved so that service accounts
     * and mini-apps can be modelled as ordinary chat participants later rather
     * than as a bolted-on parallel system.
     */
    kind: userKind("kind").notNull().default("human"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    deletedAt: timestamp("deleted_at", { withTimezone: true }),
  },
  (t) => [uniqueIndex("users_username_key").on(t.username)],
);

/**
 * Sessions belong to devices, not users. Multi-device is a day-one constraint:
 * retrofitting it means redoing auth, push routing and history sync at once.
 */
export const devices = pgTable(
  "devices",
  {
    /** The install's own id, which it gives when it signs in. Told to no other device. */
    id: uuid("id").primaryKey(),
    /** The id the account's other devices have for this one. */
    handle: uuid("handle").notNull().defaultRandom(),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    platform: platform("platform").notNull(),
    name: text("name").notNull().default("unknown"),
    /** FCM registration token or APNs device token. Null until the OS grants one. */
    pushToken: text("push_token"),
    pushProvider: pushProvider("push_provider").notNull().default("none"),
    /**
     * Consecutive hard failures. Push tokens rot constantly — reinstalls,
     * restores from backup, OS updates — and a provider answering "unregistered"
     * is authoritative. Counting lets a token be retired instead of retried
     * forever against a device that no longer exists.
     */
    pushFailures: integer("push_failures").notNull().default(0),
    pushDisabledAt: timestamp("push_disabled_at", { withTimezone: true }),
    lastSeenAt: timestamp("last_seen_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    revokedAt: timestamp("revoked_at", { withTimezone: true }),
    /** The latest sign-in on this device. Null for one from before this was kept. */
    signedInAt: timestamp("signed_in_at", { withTimezone: true }),
    /** The language the phone last named: ru, tg or en. Null until it names one. */
    locale: text("locale"),
  },
  (t) => [index("devices_user_idx").on(t.userId)],
);

export const sessions = pgTable(
  "sessions",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    deviceId: uuid("device_id")
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    /** Only the hash is stored. A database leak must not yield usable tokens. */
    refreshTokenHash: text("refresh_token_hash").notNull(),
    expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    revokedAt: timestamp("revoked_at", { withTimezone: true }),
    /**
     * Why it was ended, when a phone may be told: `you`, `other_device` or
     * `banned`. Null for every other end. Expiry is read from `expires_at`.
     */
    endReason: text("end_reason"),
    /** The device that ended it, for `other_device`. */
    endedByDeviceId: uuid("ended_by_device_id"),
  },
  (t) => [
    uniqueIndex("sessions_refresh_hash_key").on(t.refreshTokenHash),
    index("sessions_device_idx").on(t.deviceId),
  ],
);

export const otpCodes = pgTable(
  "otp_codes",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    kind: identityKind("kind").notNull(),
    /** Always the canonical form, so `a.b@gmail.com` cannot get its own code. */
    canonical: text("canonical").notNull(),
    codeHash: text("code_hash").notNull(),
    /** What the code is for. Null for a sign-in code; `sign_out` for signing out phones. */
    purpose: text("purpose"),
    /** With a purpose, the device that asked: only it may use the code. */
    deviceId: uuid("device_id"),
    attempts: integer("attempts").notNull().default(0),
    /**
     * When a sign-in code was given rightly and the account could not be made
     * yet. From then it is held for the device in `device_id`.
     */
    provenAt: timestamp("proven_at", { withTimezone: true }),
    expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
    consumedAt: timestamp("consumed_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index("otp_identity_idx").on(t.kind, t.canonical, t.createdAt)],
);

/**
 * Signup attempts, for the abuse question email brings that phone did not.
 *
 * Canonicalisation stops the lazy duplicate — the same mailbox typed three
 * ways. It cannot stop a determined person with three genuinely different
 * mailboxes, and no amount of string handling will. What actually limits that
 * is cost per account: how many can come from one device, one network, one
 * afternoon.
 */
export const signupAttempts = pgTable(
  "signup_attempts",
  {
    id: bigserial("id", { mode: "number" }).primaryKey(),
    /** Install identifier — stable across accounts created on one handset. */
    deviceId: uuid("device_id"),
    ipHash: text("ip_hash"),
    canonical: text("canonical").notNull(),
    succeeded: boolean("succeeded").notNull().default(false),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index("signup_attempts_device_idx").on(t.deviceId, t.createdAt),
    index("signup_attempts_ip_idx").on(t.ipHash, t.createdAt),
  ],
);

/**
 * A device that has been seen, identified by something that survives an app
 * reinstall.
 *
 * This is what makes a ban stick when someone re-registers with a new address.
 * The identifier differs by platform and both have hard limits, documented in
 * docs/BANS.md:
 *
 *   Android — Settings.Secure.ANDROID_ID (SSAID). Scoped to our signing key,
 *             survives uninstall/reinstall, cleared by a factory reset.
 *   iOS     — a DeviceCheck bit. Apple prohibits fingerprinting, and IDFV
 *             resets once every app from the vendor is removed; DeviceCheck is
 *             the sanctioned mechanism and survives reinstall. Two bits only.
 *
 * Never the raw value: only a peppered hash is stored. Matching does not need
 * the plaintext, and a leaked table of real device identifiers would be a
 * tracking database we have no business holding.
 */
export const deviceFingerprints = pgTable(
  "device_fingerprints",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    platform: platform("platform").notNull(),
    /** HMAC of the platform identifier. The plaintext never lands here. */
    fingerprintHash: text("fingerprint_hash").notNull(),
    /** How the identifier was obtained, so weak sources can be weighted down. */
    source: text("source").notNull(),
    /** True when the platform vouched for the app being genuine and unmodified. */
    attested: boolean("attested").notNull().default(false),
    firstSeenAt: timestamp("first_seen_at", { withTimezone: true }).notNull().defaultNow(),
    lastSeenAt: timestamp("last_seen_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("device_fingerprints_key").on(t.platform, t.fingerprintHash)],
);

/** Which accounts have been seen on which hardware. The ban-propagation graph. */
export const deviceFingerprintUsers = pgTable(
  "device_fingerprint_users",
  {
    fingerprintId: uuid("fingerprint_id")
      .notNull()
      .references(() => deviceFingerprints.id, { onDelete: "cascade" }),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    firstSeenAt: timestamp("first_seen_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({ columns: [t.fingerprintId, t.userId] }),
    index("device_fingerprint_users_user_idx").on(t.userId),
  ],
);

export const banSubject = pgEnum("ban_subject", ["user", "device"]);

/**
 * Bans, against an account or against hardware.
 *
 * Append-only in spirit: lifting a ban sets `liftedAt` rather than deleting the
 * row, because "was this person banned before" is a question moderation will
 * need to answer and a deleted row cannot.
 */
export const bans = pgTable(
  "bans",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    subject: banSubject("subject").notNull(),
    /** users.id or device_fingerprints.id, per `subject`. */
    subjectId: uuid("subject_id").notNull(),
    reason: text("reason").notNull(),
    /** Null for permanent. */
    expiresAt: timestamp("expires_at", { withTimezone: true }),
    createdBy: uuid("created_by").references(() => users.id, { onDelete: "set null" }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    liftedAt: timestamp("lifted_at", { withTimezone: true }),
    liftedReason: text("lifted_reason"),
  },
  (t) => [index("bans_subject_idx").on(t.subject, t.subjectId, t.liftedAt)],
);

/**
 * Invite codes.
 *
 * The strongest anti-abuse tool available at this stage, and the cheapest: an
 * account has to be vouched for by an existing one. It happens to also be the
 * growth mechanism — a closed beta that people ask to be let into spreads
 * better than an open signup nobody is curious about, and the target here is
 * five to ten thousand users, not five million.
 */
export const inviteCodes = pgTable(
  "invite_codes",
  {
    code: text("code").primaryKey(),
    createdBy: uuid("created_by").references(() => users.id, { onDelete: "set null" }),
    /** How many accounts this code may still create. */
    remainingUses: integer("remaining_uses").notNull().default(1),
    note: text("note"),
    expiresAt: timestamp("expires_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index("invite_codes_creator_idx").on(t.createdBy)],
);

export const inviteRedemptions = pgTable(
  "invite_redemptions",
  {
    id: bigserial("id", { mode: "number" }).primaryKey(),
    code: text("code")
      .notNull()
      .references(() => inviteCodes.code, { onDelete: "cascade" }),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex("invite_redemptions_user_key").on(t.userId),
    index("invite_redemptions_code_idx").on(t.code),
  ],
);

// ---------------------------------------------------------------------------
// Chats and messages
// ---------------------------------------------------------------------------

export const chatKind = pgEnum("chat_kind", ["direct", "group", "channel"]);
export const memberRole = pgEnum("member_role", ["owner", "admin", "member"]);
export const messageType = pgEnum("message_type", [
  "text",
  "media",
  "voice",
  "system",
  "payment",
  "service_card",
]);

export const chats = pgTable("chats", {
  id: uuid("id").primaryKey().defaultRandom(),
  kind: chatKind("kind").notNull(),
  title: text("title"),
  avatarKey: text("avatar_key"),
  description: text("description"),
  /**
   * Public handle for a channel, e.g. `dushanbe_news`. Lowercase, Latin only,
   * unique across chats — and it will eventually have to be unique across
   * users too, since @name has to resolve to one thing. Null for everything
   * that is not a public channel.
   */
  username: text("username"),
  /**
   * The per-chat sequence allocator. Sequence numbers are handed out with
   *   UPDATE chats SET last_seq = last_seq + 1 WHERE id = $1 RETURNING last_seq
   * inside the same transaction as the message insert. The row lock serialises
   * concurrent senders, which is what makes seq gapless and monotonic.
   */
  lastSeq: bigint("last_seq", { mode: "number" }).notNull().default(0),
  /**
   * Counts the messages of this chat changed after they were written. Taken the
   * same way as `last_seq`, so a number below a visible one is visible too.
   */
  changeSeq: bigint("change_seq", { mode: "number" }).notNull().default(0),
  /**
   * Whether somebody added to this group is shown what was written before. The
   * owner's choice. It is read when they are added, so it changes nothing for
   * those who are in.
   */
  newMembersSeeHistory: boolean("new_members_see_history").notNull().default(false),
  /** When the team took the room down. Nobody is in it and nobody joins it. */
  takenDownAt: timestamp("taken_down_at", { withTimezone: true }),
  createdBy: uuid("created_by").references(() => users.id),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
}, (t) => [
  uniqueIndex("chats_username_key").on(t.username),
]);

export const chatMembers = pgTable(
  "chat_members",
  {
    chatId: uuid("chat_id")
      .notNull()
      .references(() => chats.id, { onDelete: "cascade" }),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    role: memberRole("role").notNull().default("member"),
    /** Read state is a cursor, not per-message flags — O(1) per member. */
    readUpToSeq: bigint("read_up_to_seq", { mode: "number" }).notNull().default(0),
    /** Muted while this is ahead. */
    mutedUntil: timestamp("muted_until", { withTimezone: true }),
    pinnedAt: timestamp("pinned_at", { withTimezone: true }),
    /**
     * The chat's last message when it was put in the archive. It is there while
     * muted, or until a later message arrives. Null when it was not put there.
     */
    archivedSeq: bigint("archived_seq", { mode: "number" }),
    /**
     * The chat's last message when this member joined. A read cursor says they
     * have read something only once it is past this.
     */
    joinedSeq: bigint("joined_seq", { mode: "number" }).notNull().default(0),
    /** This member is shown only messages after this one. 0 is all of them. */
    historyAfterSeq: bigint("history_after_seq", { mode: "number" }).notNull().default(0),
    joinedAt: timestamp("joined_at", { withTimezone: true }).notNull().defaultNow(),
    leftAt: timestamp("left_at", { withTimezone: true }),
    /**
     * Who put this member in the group or channel: themselves for one they made
     * or walked into. Null for a direct chat.
     */
    addedBy: uuid("added_by").references(() => users.id, { onDelete: "set null" }),
    /** Counts the messages of this chat this member has deleted for themselves. */
    hideSeq: bigint("hide_seq", { mode: "number" }).notNull().default(0),
  },
  (t) => [
    primaryKey({ columns: [t.chatId, t.userId] }),
    index("chat_members_user_idx").on(t.userId),
  ],
);

export const messages = pgTable(
  "messages",
  {
    chatId: uuid("chat_id")
      .notNull()
      .references(() => chats.id, { onDelete: "cascade" }),
    seq: bigint("seq", { mode: "number" }).notNull(),
    id: uuid("id").notNull().defaultRandom(),
    /** Device-generated. The unique index below is what makes retries idempotent. */
    clientId: uuid("client_id").notNull(),
    senderId: uuid("sender_id")
      .notNull()
      .references(() => users.id),
    type: messageType("type").notNull(),
    payload: jsonb("payload").notNull(),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    editedAt: timestamp("edited_at", { withTimezone: true }),
    deletedAt: timestamp("deleted_at", { withTimezone: true }),
    /**
     * The chat's `change_seq` as of the latest change of this message, so a phone
     * can ask for what changed since a number. Null while it is as written.
     */
    changeSeq: bigint("change_seq", { mode: "number" }),
  },
  (t) => [
    // (chat_id, seq) is both the primary key and the sync-scan order. Every
    // history read is a range scan on this index.
    primaryKey({ columns: [t.chatId, t.seq] }),
    uniqueIndex("messages_chat_client_key").on(t.chatId, t.clientId),
    uniqueIndex("messages_id_key").on(t.id),
    // Whether somebody has written in a chat.
    index("messages_sender_idx").on(t.chatId, t.senderId),
    index("messages_change_idx").on(t.chatId, t.changeSeq).where(sql`${t.changeSeq} IS NOT NULL`),
    // Whether a message still shows a file, asked for every address of a deleted one.
    index("messages_file_idx")
      .on(sql`(${t.payload} ->> 'key')`)
      .where(sql`${t.payload} ->> 'key' IS NOT NULL`),
    index("messages_thumb_idx")
      .on(sql`(${t.payload} ->> 'thumb_key')`)
      .where(sql`${t.payload} ->> 'thumb_key' IS NOT NULL`),
  ],
);

/** A message one person has deleted for themselves. Nobody else is told. */
export const hiddenMessages = pgTable(
  "hidden_messages",
  {
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    chatId: uuid("chat_id")
      .notNull()
      .references(() => chats.id, { onDelete: "cascade" }),
    seq: bigint("seq", { mode: "number" }).notNull(),
    /** Their `chat_members.hide_seq` when they deleted it. */
    hideSeq: bigint("hide_seq", { mode: "number" }).notNull(),
    at: timestamp("at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({ columns: [t.userId, t.chatId, t.seq] }),
    index("hidden_messages_news_idx").on(t.userId, t.chatId, t.hideSeq),
    index("hidden_messages_message_idx").on(t.chatId, t.seq),
  ],
);

// ---------------------------------------------------------------------------
// Ledger — shipped empty in M0, on purpose.
//
// Double-entry, append-only: no UPDATE, no DELETE, and every transaction's
// entries must sum to zero (enforced by a deferred constraint trigger, see
// drizzle/0001_ledger_guards.sql). Amounts are integer minor units (diram,
// 1/100 TJS) — never floating point.
//
// Sakina will not hold funds until it is licensed by the NBT; until then a
// partner bank is the ledger of record and these tables mirror it. The schema
// exists now anyway because reshaping a money model after it holds real
// balances is the single most expensive migration a fintech can face.
// ---------------------------------------------------------------------------

export const accountOwnerType = pgEnum("account_owner_type", ["user", "merchant", "system"]);
export const accountKind = pgEnum("account_kind", ["asset", "liability", "revenue", "expense"]);
export const entryDirection = pgEnum("entry_direction", ["debit", "credit"]);
export const txStatus = pgEnum("tx_status", ["pending", "completed", "failed", "reversed"]);

export const ledgerAccounts = pgTable(
  "ledger_accounts",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    ownerType: accountOwnerType("owner_type").notNull(),
    ownerId: uuid("owner_id"),
    kind: accountKind("kind").notNull(),
    currency: text("currency").notNull().default("TJS"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("ledger_accounts_owner_key").on(t.ownerType, t.ownerId, t.currency, t.kind)],
);

export const ledgerTransactions = pgTable(
  "ledger_transactions",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    /** Every money-moving call carries one. Replays return the original result. */
    idempotencyKey: text("idempotency_key").notNull(),
    kind: text("kind").notNull(), // p2p_transfer | bill_payment | topup | payout | fee ...
    status: txStatus("status").notNull().default("pending"),
    /** Provider-side identifier: Korti Milli / Alif / DC / operator wallet. */
    externalRef: text("external_ref"),
    provider: text("provider"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("ledger_tx_idempotency_key").on(t.idempotencyKey)],
);

export const ledgerEntries = pgTable(
  "ledger_entries",
  {
    id: bigserial("id", { mode: "number" }).primaryKey(),
    transactionId: uuid("transaction_id")
      .notNull()
      .references(() => ledgerTransactions.id),
    accountId: uuid("account_id")
      .notNull()
      .references(() => ledgerAccounts.id),
    direction: entryDirection("direction").notNull(),
    /** Minor units (diram). Always positive; `direction` carries the sign. */
    amountMinor: bigint("amount_minor", { mode: "number" }).notNull(),
    currency: text("currency").notNull().default("TJS"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index("ledger_entries_tx_idx").on(t.transactionId),
    index("ledger_entries_account_idx").on(t.accountId, t.createdAt),
  ],
);

// ---------------------------------------------------------------------------
// Names and links
// ---------------------------------------------------------------------------

/**
 * Every @name, of people and channels together: the primary key is what makes
 * it one set of names. `users.username` and `chats.username` hold the current
 * ones too and are written in the same transaction.
 *
 * A row with `released_at` set is a name its holder gave up. It is kept for
 * them for a while and finds nobody.
 */
export const handles = pgTable(
  "handles",
  {
    name: text("name").primaryKey(),
    userId: uuid("user_id").references(() => users.id, { onDelete: "cascade" }),
    chatId: uuid("chat_id").references(() => chats.id, { onDelete: "cascade" }),
    releasedAt: timestamp("released_at", { withTimezone: true }),
    /** A released name the team took away: its former holder may not take it back. */
    withheld: boolean("withheld").notNull().default(false),
  },
  (t) => [
    check("handles_one_holder", sql`(${t.userId} IS NULL) <> (${t.chatId} IS NULL)`),
    uniqueIndex("handles_user_current_key").on(t.userId).where(sql`${t.releasedAt} IS NULL`),
    uniqueIndex("handles_chat_current_key").on(t.chatId).where(sql`${t.releasedAt} IS NULL`),
    index("handles_user_idx").on(t.userId),
    index("handles_chat_idx").on(t.chatId),
  ],
);

/**
 * The token in a person's own link. A table of its own, so that it is never
 * read along with a user row.
 */
export const personalLinks = pgTable("personal_links", {
  userId: uuid("user_id")
    .primaryKey()
    .references(() => users.id, { onDelete: "cascade" }),
  token: text("token").notNull().unique(),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

// ---------------------------------------------------------------------------
// Blocking and reporting
// ---------------------------------------------------------------------------

/** One person has stopped another from reaching them. One row for each direction. */
export const blocks = pgTable(
  "blocks",
  {
    blockerId: uuid("blocker_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    blockedId: uuid("blocked_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({ columns: [t.blockerId, t.blockedId] }),
    index("blocks_blocked_idx").on(t.blockedId),
    check("blocks_not_self", sql`${t.blockerId} <> ${t.blockedId}`),
  ],
);

export const reportSubject = pgEnum("report_subject", ["user", "chat", "message"]);
export const reportReason = pgEnum("report_reason", [
  "spam",
  "fraud",
  "abuse",
  "other",
  "sexual",
  "child_harm",
]);

/** What the reporter is told when their report is closed. */
export const reportOutcome = pgEnum("report_outcome", ["acted", "stays"]);

/**
 * What people have told the team. One open row for each reporter, thing and
 * reason: once it is closed, the same report is news again.
 *
 * `snapshot` is the thing as it was when it was reported, so `subject_id` and
 * `chat_id` point at nothing the database enforces: what they named may change
 * or go, and the report stays.
 */
export const reports = pgTable(
  "reports",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    reporterId: uuid("reporter_id")
      .notNull()
      .references(() => users.id),
    subjectKind: reportSubject("subject_kind").notNull(),
    /** users.id, chats.id or messages.id, per `subject_kind`. */
    subjectId: uuid("subject_id").notNull(),
    /** Where it was, for a room or a message. */
    chatId: uuid("chat_id"),
    seq: bigint("seq", { mode: "number" }),
    reason: reportReason("reason").notNull(),
    snapshot: jsonb("snapshot").notNull(),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    closedAt: timestamp("closed_at", { withTimezone: true }),
    closedBy: text("closed_by"),
    closeNote: text("close_note"),
    /** Null while open, and on a report closed before an outcome was kept. */
    outcome: reportOutcome("outcome"),
  },
  (t) => [
    uniqueIndex("reports_open_subject_key")
      .on(t.reporterId, t.subjectKind, t.subjectId, t.reason)
      .where(sql`${t.closedAt} IS NULL`),
    index("reports_open_idx").on(t.createdAt).where(sql`${t.closedAt} IS NULL`),
    index("reports_subject_idx").on(t.subjectKind, t.subjectId),
    index("reports_reporter_idx").on(t.reporterId, t.closedAt),
  ],
);

// ---------------------------------------------------------------------------
// What the team does
// ---------------------------------------------------------------------------

/**
 * Every action the team takes: who, what, on which thing, when and why. Rows are
 * only added. It holds ids, never what was taken down or cleared, and points at
 * nothing the database enforces, so a row outlives what it names.
 */
export const teamLog = pgTable(
  "team_log",
  {
    id: bigserial("id", { mode: "number" }).primaryKey(),
    at: timestamp("at", { withTimezone: true }).notNull().defaultNow(),
    by: text("by").notNull(),
    action: text("action").notNull(),
    reportId: uuid("report_id"),
    /** `user`, `chat` or `message`, with its id. */
    subjectKind: text("subject_kind").notNull(),
    subjectId: uuid("subject_id").notNull(),
    note: text("note").notNull(),
    detail: jsonb("detail"),
  },
  (t) => [
    index("team_log_report_idx").on(t.reportId),
    index("team_log_subject_idx").on(t.subjectKind, t.subjectId),
  ],
);

/**
 * Storage keys of files that were taken down. No address is given out for one.
 */
export const withheldFiles = pgTable("withheld_files", {
  key: text("key").primaryKey(),
  at: timestamp("at", { withTimezone: true }).notNull().defaultNow(),
});

/**
 * Files of messages their authors deleted for everyone, and of photos that were
 * replaced or removed. No address is given out for one unless a message still
 * shows it. The bytes are removed once no message
 * and no report holds them, and `removed_at` says when.
 */
export const deletedFiles = pgTable(
  "deleted_files",
  {
    key: text("key").primaryKey(),
    at: timestamp("at", { withTimezone: true }).notNull().defaultNow(),
    removedAt: timestamp("removed_at", { withTimezone: true }),
  },
  (t) => [index("deleted_files_waiting_idx").on(t.key).where(sql`${t.removedAt} IS NULL`)],
);

/**
 * A picture of a person or a room. The row is made when somebody asks to upload
 * one, and says whose it is once it is put up. It goes when the picture is
 * replaced or removed.
 */
export const photos = pgTable("photos", {
  id: uuid("id").primaryKey().defaultRandom(),
  uploaderId: uuid("uploader_id")
    .notNull()
    .references(() => users.id, { onDelete: "cascade" }),
  /** The person it shows as theirs, once put up. */
  userId: uuid("user_id").references(() => users.id, { onDelete: "cascade" }),
  /** The group or channel it is the picture of, once put up. */
  chatId: uuid("chat_id").references(() => chats.id, { onDelete: "cascade" }),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

export const schema = {
  users,
  identities,
  deviceFingerprints,
  deviceFingerprintUsers,
  bans,
  signupAttempts,
  inviteCodes,
  inviteRedemptions,
  devices,
  sessions,
  otpCodes,
  chats,
  chatMembers,
  messages,
  handles,
  personalLinks,
  blocks,
  reports,
  teamLog,
  withheldFiles,
  hiddenMessages,
  deletedFiles,
  photos,
  ledgerAccounts,
  ledgerTransactions,
  ledgerEntries,
};
