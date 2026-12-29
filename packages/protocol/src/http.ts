import { z } from "zod";
import {
  ChatKind,
  ChatSummary,
  DEFAULT_LOCALE,
  Locale,
  Message,
  PersonCard,
  PublicUser,
  SentLocale,
  Uuid,
} from "./message.js";

/**
 * The HTTP contract. Deliberately small — HTTP handles only what a socket is
 * bad at: auth bootstrap, media transfer, and deep history backfill.
 */

/**
 * E.164. Tajikistan is +992 followed by 9 digits (e.g. +992901234567), but the
 * schema stays general so migrant users with Russian, Uzbek or Kazakh numbers
 * can register — a large share of the target audience works abroad.
 */
export const PhoneNumber = z
  .string()
  .regex(/^\+[1-9]\d{7,14}$/, "phone must be E.164, e.g. +992901234567");

export const Platform = z.enum(["android", "ios", "web"]);
export type Platform = z.infer<typeof Platform>;

export const EmailAddress = z.string().email().max(254);

/**
 * Sign-in identity. Email is what works today — the team is not in Tajikistan
 * and cannot receive +992 SMS. Phone stays in the union because it is what the
 * product needs at launch, and because an account may hold both.
 */
export const IdentityInput = z.discriminatedUnion("kind", [
  z.object({ kind: z.literal("email"), value: EmailAddress }),
  z.object({ kind: z.literal("phone"), value: PhoneNumber }),
]);
export type IdentityInput = z.infer<typeof IdentityInput>;

export const OtpRequestBody = z.object({
  identity: IdentityInput,
  /** Sent so the code email arrives in the right language. */
  locale: Locale.default(DEFAULT_LOCALE),
});
export const OtpRequestResponse = z.object({
  expires_in: z.number().int().positive(),
  /** Present only when the API runs with a stub SMS provider. Never set in production. */
  dev_code: z.string().optional(),
  /** Seconds until another code may be asked for. Absent when there is no wait. */
  resend_after: z.number().int().positive().optional(),
});

/**
 * Something that survives an app reinstall, so a ban is not undone by deleting
 * and re-downloading the app.
 *
 * Optional on purpose: the web client has nothing to offer, an old Android may
 * fail to read SSAID, and a missing attestation must degrade to "less trusted",
 * never to "cannot sign in". See docs/BANS.md for what each source is worth.
 */
export const DeviceAttestation = z.object({
  source: z.enum(["android_id", "devicecheck", "ios_vendor_id", "web_none"]),
  /** Raw platform identifier. The server hashes it; it is never stored plainly. */
  value: z.string().min(1).max(512),
  /** Play Integrity or App Attest verdict, when the client obtained one. */
  integrity_token: z.string().max(8192).optional(),
});
export type DeviceAttestation = z.infer<typeof DeviceAttestation>;

export const DeviceInfo = z.object({
  /** Stable per install. The client generates it once and persists it. */
  device_id: Uuid,
  platform: Platform,
  name: z.string().max(128).default("unknown"),
  push_token: z.string().max(512).optional(),
  attestation: DeviceAttestation.optional(),
  /** The language of this phone's notifications. */
  locale: SentLocale,
});

export const OtpVerifyBody = z.object({
  identity: IdentityInput,
  code: z.string().regex(/^\d{6}$/),
  device: DeviceInfo,
  /** Required only when the server runs invite-only. */
  invite_code: z.string().min(4).max(32).optional(),
});

export const AuthTokens = z.object({
  access_token: z.string(),
  refresh_token: z.string(),
  /** Seconds until access_token expires. Refresh happens ahead of this. */
  expires_in: z.number().int().positive(),
});

export const OtpVerifyResponse = z.object({
  user: PublicUser,
  tokens: AuthTokens,
  /** True when this call created the account rather than signing one back in. */
  is_new_user: z.boolean(),
  /**
   * Whose invitation the account was made with, when a member made the code.
   * Given until the account has a name.
   */
  invited_by: PublicUser.optional(),
});

export const RefreshBody = z.object({ refresh_token: z.string().min(1) });

/** Why a sign-in is over, as a refused refresh says it. */
export const SessionEndReason = z.enum(["you", "other_device", "banned", "expired"]);
export type SessionEndReason = z.infer<typeof SessionEndReason>;

export const DeviceSummary = z.object({
  id: Uuid,
  platform: Platform,
  name: z.string(),
  last_seen_at: z.number().int().nullable(),
  created_at: z.number().int(),
  /** The latest sign-in; null for one from before this was kept. */
  signed_in_at: z.number().int().nullable(),
});
export type DeviceSummary = z.infer<typeof DeviceSummary>;

/** Asking for the code that signs out other phones. */
export const SignOutCodeBody = z.object({
  /** The language of the message; left out, the one this phone last named. */
  locale: SentLocale,
});

/** The body of `DELETE /v1/devices/:id` and `/v1/devices/others`. May be left out. */
export const SignOutBody = z.object({
  /** From `POST /v1/devices/code`, when the server answered `code_required`. */
  code: z
    .string()
    .regex(/^\d{6}$/)
    .optional(),
});

export const IdentitySummary = z.object({
  kind: z.enum(["email", "phone"]),
  value: z.string(),
  verified: z.boolean(),
});

/** Your own account as `/v1/me` gives it. */
export const MeUser = PublicUser.extend({ about: z.string().nullable() });
export type MeUser = z.infer<typeof MeUser>;

export const MeResponse = z.object({
  user: MeUser,
  devices: z.array(DeviceSummary),
  identities: z.array(IdentitySummary),
});

/**
 * A channel handle, e.g. `dushanbe_news`. Stored and compared lowercase.
 *
 * Latin-only on purpose, and this one is worth defending: a handle is something
 * people type from a poster, read out on the radio, and send in an SMS. Cyrillic
 * handles would look right and be unreachable from half the keyboards in the
 * country — and a handle that mixes scripts is a homograph attack waiting to
 * impersonate a news channel.
 */
export const ChatUsername = z
  .string()
  .min(5)
  .max(32)
  .regex(/^[a-z][a-z0-9_]{4,31}$/, "5-32 characters: a-z, 0-9 and _, starting with a letter");

/** Lengths in code points, counted after the text is cleaned. */
export const NAME_MAX_LENGTH = 64;
export const ABOUT_MAX_LENGTH = 120;
/** Far more than either field holds: a bound on the work of cleaning. */
const TYPED_MAX_LENGTH = 1024;

/** A @name as typed: capital letters are read as small ones. */
export const TypedUsername = z
  .string()
  .transform((value) => value.toLowerCase())
  .pipe(ChatUsername);

export const UpdateMeBody = z
  .object({
    display_name: z.string().max(TYPED_MAX_LENGTH).optional(),
    /** Null, or nothing but space, clears it. */
    about: z.string().max(TYPED_MAX_LENGTH).nullable().optional(),
    /** Null gives the @name up. */
    username: TypedUsername.nullable().optional(),
  })
  .refine(
    (body) =>
      body.display_name !== undefined || body.about !== undefined || body.username !== undefined,
    "nothing to change",
  );

export const UpdateMeResponse = z.object({ user: MeUser });

export const NameStatusQuery = z.object({
  /** Ask for a channel the caller owns, rather than for themselves. */
  chat_id: Uuid.optional(),
});

export const NameStatusResponse = z.object({
  username: z.string(),
  status: z.enum(["free", "yours", "taken"]),
});

export const ChannelCard = z.object({
  id: Uuid,
  title: z.string().nullable(),
  username: z.string(),
  description: z.string().nullable(),
  member_count: z.number().int().nonnegative(),
  /** The channel's picture, or null. */
  avatar_key: z.string().nullable(),
});

export const FoundByName = z.discriminatedUnion("kind", [
  z.object({ kind: z.literal("person"), user: PersonCard }),
  z.object({ kind: z.literal("channel"), chat: ChannelCard }),
]);

/** What a link leads to. `kind` is there for links into rooms, later. */
export const FoundByLink = z.object({ kind: z.literal("person"), user: PersonCard });

export const PersonalLink = z.object({ token: z.string() });

export const CreateChatBody = z.discriminatedUnion("kind", [
  z.object({ kind: z.literal("direct"), peer_id: Uuid }),
  z.object({
    kind: z.literal("group"),
    title: z.string().min(1).max(128),
    member_ids: z.array(Uuid).min(1).max(200),
    description: z.string().max(512).optional(),
  }),
  z.object({
    kind: z.literal("channel"),
    title: z.string().min(1).max(128),
    /** Optional: a channel can stay private and be joined by invite only. */
    username: TypedUsername.optional(),
    description: z.string().max(512).optional(),
    /** Channels usually start empty; the creator is the only member. */
    member_ids: z.array(Uuid).max(200).default([]),
  }),
]);

/** Adding people to a group, or seeding a channel with its first members. */
export const AddMembersBody = z.object({
  user_ids: z.array(Uuid).min(1).max(200),
});

/** The new chat, and who of `member_ids` could not be added. No reason is given. */
export const CreateChatResponse = ChatSummary.extend({ refused: z.array(Uuid).optional() });

export const AddMembersResponse = z.object({
  added: z.array(Uuid),
  refused: z.array(Uuid).optional(),
});

// ---------------------------------------------------------------------------
// Blocking and reporting
// ---------------------------------------------------------------------------

/** One row of the list of people you have blocked. */
export const BlockedPerson = z.object({
  user: z.object({ id: Uuid, display_name: z.string(), username: z.string().nullable() }),
  blocked_at: z.number().int(),
});

export const BlockListQuery = z.object({
  limit: z.coerce.number().int().positive().max(200).default(100),
  offset: z.coerce.number().int().nonnegative().safe().default(0),
});

export const BlockListResponse = z.object({
  blocks: z.array(BlockedPerson),
  total: z.number().int().nonnegative(),
});

export const ReportReason = z.enum([
  "spam",
  "fraud",
  "abuse",
  "other",
  /** Sexual content. */
  "sexual",
  /** Harm to a child. */
  "child_harm",
]);

export const ReportTarget = z.discriminatedUnion("kind", [
  z.object({ kind: z.literal("user"), id: Uuid }),
  z.object({ kind: z.literal("chat"), id: Uuid }),
  z.object({
    kind: z.literal("message"),
    chat_id: Uuid,
    seq: z.number().int().positive().safe(),
  }),
]);

export const ReportBody = z.object({ reason: ReportReason, target: ReportTarget });

export const ReportResponse = z.object({ received: z.literal(true) });

/** What a reporter is told of a closed report: never what was done, or to whom. */
export const ReportAnswer = z.object({
  id: Uuid,
  /** `acted`: we looked, and acted. `stays`: we looked, and it stays. */
  outcome: z.enum(["acted", "stays"]),
  reported_at: z.number().int(),
  closed_at: z.number().int(),
});
export type ReportAnswer = z.infer<typeof ReportAnswer>;

/** The caller's own closed reports, the latest first. */
export const ReportListResponse = z.object({ reports: z.array(ReportAnswer) });
export type ReportListResponse = z.infer<typeof ReportListResponse>;

export const UpdateChatBody = z.object({
  title: z.string().min(1).max(128).optional(),
  description: z.string().max(512).nullable().optional(),
  username: TypedUsername.nullable().optional(),
  /** A group, and its owner only. See `ChatSummary`. */
  new_members_see_history: z.boolean().optional(),
});

/** Your own settings for one chat. */
export const ChatSettingsBody = z
  .object({
    muted: z.boolean().optional(),
    pinned: z.boolean().optional(),
    archived: z.boolean().optional(),
  })
  .refine(
    (body) =>
      body.muted !== undefined || body.pinned !== undefined || body.archived !== undefined,
    "nothing to change",
  );
export type ChatSettingsBody = z.infer<typeof ChatSettingsBody>;

export const SetRoleBody = z.object({
  user_id: Uuid,
  /** Cannot be "owner": ownership transfer is a separate, deliberate action. */
  role: z.enum(["admin", "member"]),
});

// ---------------------------------------------------------------------------
// Media
// ---------------------------------------------------------------------------

/**
 * Step one of an upload: ask the server where to put the bytes.
 *
 * The bytes never pass through the API. The client uploads straight to object
 * storage with a short-lived presigned URL, which keeps a 40MB video off the
 * Node event loop and means the API can stay small while media is the biggest
 * thing the product moves.
 */
export const UploadRequestBody = z.object({
  /** Where it is going. Checked for membership and post rights before signing. */
  chat_id: Uuid,
  /** Original filename, used for the extension and shown for documents. */
  name: z.string().min(1).max(255),
  mime: z.string().min(1).max(160),
  size: z.number().int().positive().safe(),
  /** True when this is the poster frame for a video or a preview for a photo. */
  thumbnail: z.boolean().default(false),
});

export const UploadTicket = z.object({
  /** The permanent identifier. This is what goes in the message payload. */
  key: z.string().min(1),
  /** Short-lived. Upload here with the given method and headers, then send. */
  url: z.string(),
  method: z.enum(["PUT", "POST"]),
  headers: z.record(z.string()),
  expires_in: z.number().int().positive(),
  max_size: z.number().int().positive(),
});

export const MediaUrlResponse = z.object({
  key: z.string(),
  url: z.string(),
  expires_in: z.number().int().positive(),
});

export const MediaLimits = z.object({
  image: z.number().int().positive(),
  video: z.number().int().positive(),
  file: z.number().int().positive(),
});

// ---------------------------------------------------------------------------
// Photos of people and rooms. A phone makes both sizes and uploads them outside
// any chat, then puts the photo up with its key.
// ---------------------------------------------------------------------------

/** `large` is at most 640 wide and tall, `small` at most 160. Lists show `small`. */
export const PhotoSize = z.enum(["large", "small"]);
export type PhotoSize = z.infer<typeof PhotoSize>;

/** The bytes of the two files. Both are JPEG, with nothing in them but the picture. */
export const PhotoUploadBody = z.object({
  size: z.number().int().positive().safe(),
  small_size: z.number().int().positive().safe(),
});
export type PhotoUploadBody = z.infer<typeof PhotoUploadBody>;

const PhotoPut = z.object({
  url: z.string(),
  method: z.enum(["PUT", "POST"]),
  headers: z.record(z.string()),
});

export const PhotoUploadResponse = z.object({
  /** What to put the photo up with. */
  key: z.string(),
  large: PhotoPut,
  small: PhotoPut,
  expires_in: z.number().int().positive(),
});
export type PhotoUploadResponse = z.infer<typeof PhotoUploadResponse>;

export const SetPhotoBody = z.object({ key: z.string().min(1).max(64) });
export type SetPhotoBody = z.infer<typeof SetPhotoBody>;

export const PhotoUrlQuery = z.object({ key: z.string().min(1).max(64), size: PhotoSize });

export const PhotoUrlResponse = z.object({
  key: z.string(),
  size: PhotoSize,
  url: z.string(),
  expires_in: z.number().int().positive(),
});
export type PhotoUrlResponse = z.infer<typeof PhotoUrlResponse>;

export const ChatListResponse = z.object({ chats: z.array(ChatSummary) });

/** The new words of your own message: its text, or the caption of its file. */
export const EditMessageBody = z.object({ text: z.string().max(4096) });
export type EditMessageBody = z.infer<typeof EditMessageBody>;

/** `me` removes it from your own devices; `everyone`, only for your own, from all. */
export const DeleteMessageQuery = z.object({ for: z.enum(["me", "everyone"]) });
export type DeleteMessageQuery = z.infer<typeof DeleteMessageQuery>;

export const ChangedMessageResponse = z.object({
  message: Message,
  /** Present after `for=me`: your count of deletions in this chat. */
  hide_seq: z.number().int().positive().optional(),
});
export type ChangedMessageResponse = z.infer<typeof ChangedMessageResponse>;

export const ChangesQuery = z.object({
  change_seq: z.coerce.number().int().nonnegative().safe(),
  hide_seq: z.coerce.number().int().nonnegative().safe(),
  /** The newest message held; changes of later ones are left out. */
  up_to_seq: z.coerce.number().int().nonnegative().safe().optional(),
});
export type ChangesQuery = z.infer<typeof ChangesQuery>;

export const HistoryQuery = z.object({
  after_seq: z.coerce.number().int().nonnegative().safe().optional(),
  before_seq: z.coerce.number().int().positive().safe().optional(),
  limit: z.coerce.number().int().positive().max(200).default(50),
});

export const HistoryResponse = z.object({
  chat_id: Uuid,
  messages: z.array(Message),
  has_more: z.boolean(),
});

/** `required`: none was given. The rest say what is wrong with the one given. */
export const InviteRefusal = z.enum(["required", "unknown", "used", "expired"]);
export type InviteRefusal = z.infer<typeof InviteRefusal>;

export const ApiError = z.object({
  error: z.object({
    code: z.string(),
    message: z.string(),
    /**
     * On a refused refresh, when the server can say why; and `banned` on a
     * sign-in that is refused because of a ban.
     */
    reason: SessionEndReason.optional(),
    /** When the sign-in ended, epoch ms. Comes with `reason`. */
    at: z.number().int().optional(),
    /** Comes with `other_device`; null when that device gave no name. */
    device_name: z.string().nullable().optional(),
    /** Whole seconds to wait: a code asked for too soon, or too many new people. */
    retry_after: z.number().int().positive().optional(),
    /** With too many new people: how many may still be added before then. */
    left: z.number().int().nonnegative().optional(),
    /** On a sign-in that cannot make an account for want of an invitation: why. */
    invite: InviteRefusal.optional(),
  }),
});

/**
 * Registering the OS-issued push token. Separate from sign-in because the
 * token arrives later — after the user grants notification permission, which
 * on both platforms is a prompt they may dismiss and revisit.
 */
export const PushTokenBody = z.object({
  device_id: Uuid,
  token: z.string().min(1).max(4096),
  provider: z.enum(["fcm", "apns"]),
  locale: SentLocale,
});
export type PushTokenBody = z.infer<typeof PushTokenBody>;

export const InviteSummary = z.object({
  code: z.string(),
  remaining_uses: z.number().int().nonnegative(),
  note: z.string().nullable(),
  created_at: z.number().int(),
});

export const InviteListResponse = z.object({ invites: z.array(InviteSummary) });

/** Your own invitation to give: the same code until all its uses are taken. */
export const MemberInviteResponse = z.object({
  code: z.string(),
  remaining_uses: z.number().int().positive(),
});
export type MemberInviteResponse = z.infer<typeof MemberInviteResponse>;

export type OtpRequestBody = z.infer<typeof OtpRequestBody>;
export type OtpVerifyBody = z.infer<typeof OtpVerifyBody>;
export type OtpVerifyResponse = z.infer<typeof OtpVerifyResponse>;
export type AuthTokens = z.infer<typeof AuthTokens>;
export type MeResponse = z.infer<typeof MeResponse>;
export type UpdateMeBody = z.infer<typeof UpdateMeBody>;
export type NameStatusResponse = z.infer<typeof NameStatusResponse>;
export type ChannelCard = z.infer<typeof ChannelCard>;
export type FoundByName = z.infer<typeof FoundByName>;
export type FoundByLink = z.infer<typeof FoundByLink>;
export type PersonalLink = z.infer<typeof PersonalLink>;
export type CreateChatBody = z.infer<typeof CreateChatBody>;
export type AddMembersBody = z.infer<typeof AddMembersBody>;
export type CreateChatResponse = z.infer<typeof CreateChatResponse>;
export type AddMembersResponse = z.infer<typeof AddMembersResponse>;
export type BlockedPerson = z.infer<typeof BlockedPerson>;
export type BlockListResponse = z.infer<typeof BlockListResponse>;
export type ReportReason = z.infer<typeof ReportReason>;
export type ReportTarget = z.infer<typeof ReportTarget>;
export type UpdateChatBody = z.infer<typeof UpdateChatBody>;
export type SetRoleBody = z.infer<typeof SetRoleBody>;
export type UploadRequestBody = z.infer<typeof UploadRequestBody>;
export type UploadTicket = z.infer<typeof UploadTicket>;
export type HistoryResponse = z.infer<typeof HistoryResponse>;
export type { ChatKind, ChatSummary };
