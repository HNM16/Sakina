import type { MediaKind, MessagePayload } from "@sakina/protocol";
import type { Redis } from "ioredis";

import { DomainError } from "./errors.js";
import { giveBack } from "./limits.js";
import { isValidKey } from "./storage.js";
import { dropControls, dropUnstorable } from "./text.js";

/**
 * What may be sent, how big, and what it counts as.
 *
 * The limits below are set against Tajik mobile data, not against what a server
 * can store. A 100MB video is technically easy and practically hostile: on a
 * metered connection it is real money, and on the uplink most users have it is
 * a four-minute upload that will not survive being backgrounded. Telegram's own
 * 2GB limit is a desktop feature that happens to exist on mobile.
 */
export const MEDIA_LIMITS: Record<MediaKind, number> = {
  image: 12 * 1024 * 1024, // 12MB — a modern phone photo, uncompressed, with room
  video: 64 * 1024 * 1024, // 64MB — about a minute at 1080p, or five at 480p
  file: 100 * 1024 * 1024, // 100MB — documents, archives, an APK
};

/** A poster frame has no business being large; this cap is what makes it a thumbnail. */
export const THUMBNAIL_LIMIT = 512 * 1024;

/**
 * Mime types we will hand out an upload ticket for.
 *
 * An allowlist rather than a blocklist. The blocklist version of this decision
 * is how you end up hosting phishing pages: someone uploads text/html, the
 * download URL renders it in a browser, and it is on your domain.
 */
const IMAGE = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/gif",
  "image/heic",
  "image/heif",
  "image/avif",
]);

const VIDEO = new Set([
  "video/mp4",
  "video/quicktime",
  "video/webm",
  "video/3gpp", // still common on the cheap Android half of this market
  "video/x-matroska",
]);

/**
 * Types that must never be served inline, whatever they claim to be.
 *
 * Anything here is refused outright rather than downgraded to `file`, because a
 * "document" that a browser will execute is not a document.
 */
const REFUSED = new Set([
  "text/html",
  "application/xhtml+xml",
  "image/svg+xml", // SVG is a script container wearing an image's clothes
  "application/x-msdownload",
  "application/x-sh",
  "text/javascript",
  "application/javascript",
]);

export function mediaKindFor(mime: string): MediaKind {
  const normalized = mime.split(";")[0]!.trim().toLowerCase();
  if (REFUSED.has(normalized)) {
    throw new DomainError("bad_request", `${normalized} cannot be sent as an attachment`);
  }
  if (IMAGE.has(normalized)) return "image";
  if (VIDEO.has(normalized)) return "video";
  return "file";
}

/**
 * The extension to store the object under.
 *
 * Taken from the filename but validated hard: it ends up in a URL path, and a
 * key like `x.php` on a misconfigured static host is somebody else's incident
 * report.
 */
export function extensionFor(name: string, mime: string): string {
  const fromName = name.includes(".") ? name.split(".").pop()! : "";
  if (/^[A-Za-z0-9]{1,8}$/.test(fromName)) return fromName.toLowerCase();

  const fallback: Record<string, string> = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
    "image/gif": "gif",
    "image/heic": "heic",
    "video/mp4": "mp4",
    "video/quicktime": "mov",
    "video/webm": "webm",
    "video/3gpp": "3gp",
  };
  return fallback[mime.split(";")[0]!.trim().toLowerCase()] ?? "bin";
}

export function assertWithinLimit(kind: MediaKind, size: number, isThumbnail: boolean): void {
  const limit = isThumbnail ? THUMBNAIL_LIMIT : MEDIA_LIMITS[kind];
  if (size > limit) {
    const mb = (limit / (1024 * 1024)).toFixed(limit < 1024 * 1024 ? 2 : 0);
    throw new DomainError(
      "bad_request",
      isThumbnail
        ? `a preview image may not exceed ${mb}MB`
        : `${kind} attachments may not exceed ${mb}MB`,
    );
  }
}

/**
 * A filename safe to put in a Content-Disposition header and to write to a
 * phone's downloads folder.
 *
 * Strips directory separators, control characters and the marks that reorder
 * text on screen (so a name always reads with its real extension last), keeps Cyrillic — a Tajik
 * or Russian filename is the normal case here, not an edge case, and mangling
 * it into transliterated ASCII is the kind of small insult that makes software
 * feel foreign.
 */
export function safeFilename(name: string): string {
  const cleaned = dropControls(name)
    .replace(/[/\\]/g, "_")
    .replace(/^\.+/, "")
    .trim();
  // Cleaned after the cut, which can split a character that takes two units.
  return dropUnstorable(cleaned.slice(0, 200)) || "file";
}

/** Upload allowance per account. A hundred photos with previews fit in an hour. */
export const UPLOADS_PER_HOUR = 200;
export const UPLOAD_BYTES_PER_DAY = 2 * 1024 * 1024 * 1024;

/** Spends one upload of `bytes` from the account's allowance, or throws. */
export async function takeUploadBudget(redis: Redis, userId: string, bytes: number): Promise<void> {
  const countKey = `sakina:upload:count:${userId}`;
  const bytesKey = `sakina:upload:bytes:${userId}`;
  const replies = await redis
    .multi()
    .set(countKey, 0, "EX", 3600, "NX")
    .incr(countKey)
    .set(bytesKey, 0, "EX", 86_400, "NX")
    .incrby(bytesKey, bytes)
    .exec();
  const count = Number(replies?.[1]?.[1]);
  const total = Number(replies?.[3]?.[1]);
  if (count > UPLOADS_PER_HOUR || total > UPLOAD_BYTES_PER_DAY) {
    await giveBack(redis, bytesKey, bytes);
    throw new DomainError("rate_limited", "upload limit reached; try again later");
  }
}

/**
 * What a client may put in a message, checked before it is stored.
 *
 * A client writes text and attachments. System notices, payments and service
 * cards are written by the server, because every reader trusts them as such.
 * An attachment key must be one minted for this chat, and a media attachment is
 * of the kind its mime type says.
 *
 * NUL and lone surrogates are taken out of what a person typed or pasted rather
 * than refusing the message for them.
 */
export function clientPayload(chatId: string, payload: MessagePayload): MessagePayload {
  if (payload.type === "text") {
    const text = dropUnstorable(payload.text);
    if (text === "") throw new DomainError("bad_request", "a message cannot be empty");
    return { ...payload, text };
  }
  if (payload.type !== "media" && payload.type !== "voice") {
    throw new DomainError("forbidden", "that message type cannot be sent by a client");
  }

  const inChat = (key: string, kind?: MediaKind): boolean =>
    isValidKey(key) && key.startsWith(`chat/${chatId}/${kind ? `${kind}/` : ""}`);

  const ok =
    payload.type === "voice"
      ? inChat(payload.key)
      : inChat(payload.key, payload.kind) &&
        (payload.thumb_key === undefined || inChat(payload.thumb_key, "image"));
  if (!ok) throw new DomainError("bad_request", "attachment does not belong to this chat");
  if (payload.type === "voice") return payload;

  const mime = dropUnstorable(payload.mime);
  if (mediaKindFor(mime) !== payload.kind) {
    throw new DomainError("bad_request", "that attachment is not the kind it says");
  }
  return {
    ...payload,
    mime,
    ...(payload.name === undefined ? {} : { name: safeFilename(payload.name) }),
    ...(payload.caption === undefined ? {} : { caption: dropUnstorable(payload.caption) }),
  };
}

/** The storage keys a message holds: its file, and the preview of it. */
export function fileKeys(payload: MessagePayload): string[] {
  const keys =
    payload.type === "media"
      ? [payload.key, payload.thumb_key]
      : payload.type === "voice"
        ? [payload.key]
        : [];
  return keys.filter((key): key is string => key !== undefined && isValidKey(key));
}
