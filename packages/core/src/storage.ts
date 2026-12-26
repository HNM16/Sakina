import { createHash, createHmac, randomUUID, timingSafeEqual } from "node:crypto";
import { createReadStream, createWriteStream, type ReadStream } from "node:fs";
import { link, mkdir, readFile, rm, stat } from "node:fs/promises";
import { dirname, join, normalize, resolve, sep } from "node:path";
import type { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";

import type { MediaKind } from "@sakina/protocol";

import { DomainError } from "./errors.js";

/**
 * Object storage for photos, videos and files.
 *
 * The one architectural decision here: **the bytes never pass through the API.**
 * The client asks for a ticket, uploads straight to storage, then sends a
 * message referencing the key. A 40MB video on a slow uplink would otherwise
 * occupy a Node request for two minutes, and media is the largest thing this
 * product will ever move.
 *
 * Two providers, for the same reason push has two: `local` needs no infra and
 * makes the whole path testable on a laptop, `s3` is what runs in production
 * against MinIO. The interface is small enough that a third (a CDN, a Tajik
 * hosting provider) is an afternoon.
 */
export interface UploadTicket {
  key: string;
  url: string;
  method: "PUT" | "POST";
  headers: Record<string, string>;
  expiresIn: number;
}

export interface StorageProvider {
  readonly name: string;
  /** Where the client should PUT the bytes. */
  createUpload(input: { key: string; mime: string; size: number }): Promise<UploadTicket>;
  /** A short-lived URL the client can GET. */
  createDownloadUrl(key: string, ttlSeconds?: number): Promise<string>;
  /**
   * The bytes of a small file, for the server to look at. Null when there is
   * none, or it is larger than `maxBytes`.
   */
  read(key: string, maxBytes: number): Promise<Buffer | null>;
  /** Used for the files of deleted messages and of old reports. */
  remove(key: string): Promise<void>;
  close?(): Promise<void>;
}

/** The settings that say where files are, as the services read them. */
export interface StorageSettings {
  STORAGE_PROVIDER: "local" | "s3";
  STORAGE_LOCAL_DIR: string;
  STORAGE_PUBLIC_BASE: string;
  S3_ENDPOINT: string;
  S3_REGION: string;
  S3_BUCKET: string;
  S3_ACCESS_KEY_ID?: string | undefined;
  S3_SECRET_ACCESS_KEY?: string | undefined;
  S3_FORCE_PATH_STYLE: boolean;
}

/** `localSecret` signs the addresses of files on local disk. */
export function storageFrom(settings: StorageSettings, localSecret: string): StorageProvider {
  if (settings.STORAGE_PROVIDER === "s3") {
    if (!settings.S3_ACCESS_KEY_ID || !settings.S3_SECRET_ACCESS_KEY) {
      throw new Error("S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY are required when STORAGE_PROVIDER=s3");
    }
    return new S3Storage({
      endpoint: settings.S3_ENDPOINT,
      region: settings.S3_REGION,
      bucket: settings.S3_BUCKET,
      accessKeyId: settings.S3_ACCESS_KEY_ID,
      secretAccessKey: settings.S3_SECRET_ACCESS_KEY,
      forcePathStyle: settings.S3_FORCE_PATH_STYLE,
    });
  }
  return new LocalStorage(settings.STORAGE_LOCAL_DIR, settings.STORAGE_PUBLIC_BASE, localSecret);
}

// ---------------------------------------------------------------------------
// Keys
// ---------------------------------------------------------------------------

/**
 * Storage keys are opaque and unguessable.
 *
 * They are namespaced by chat so that a future "delete this chat's media" is a
 * prefix scan, and they carry a random component so that knowing a chat id does
 * not let you enumerate its photos. The original filename never appears in the
 * key — it goes in the message payload, where it is not part of a URL that gets
 * logged by every proxy in between.
 */
export function mediaKey(chatId: string, kind: MediaKind, ext: string): string {
  const clean = ext.replace(/[^a-z0-9]/gi, "").slice(0, 8).toLowerCase();
  return `chat/${chatId}/${kind}/${randomUUID()}${clean ? `.${clean}` : ""}`;
}

const KEY_SHAPE = /^chat\/[0-9a-f-]{36}\/(image|video|file)\/[0-9a-f-]{36}(\.[a-z0-9]{1,8})?$/;

/** Rejects traversal, absolute paths and anything not minted by [mediaKey]. */
export function isValidKey(key: string): boolean {
  return KEY_SHAPE.test(key);
}

async function digestOfFile(path: string): Promise<Buffer> {
  const hash = createHash("sha256");
  for await (const chunk of createReadStream(path)) hash.update(chunk as Buffer);
  return hash.digest();
}

// ---------------------------------------------------------------------------
// Local disk — development, tests, and a single-box deployment
// ---------------------------------------------------------------------------

/**
 * Files on disk, served back through the API with a signed token.
 *
 * The signature is what makes this a real test of the production path rather
 * than a shortcut: the client still has to request a ticket, still gets a URL
 * that expires, and still cannot read a key it was not given. Only the transport
 * differs.
 */
export class LocalStorage implements StorageProvider {
  readonly name = "local";
  /** The upload in progress for each key. */
  private readonly writing = new Map<string, AbortController>();

  constructor(
    private readonly root: string,
    private readonly publicBase: string,
    private readonly secret: string,
  ) {}

  private path(key: string): string {
    // Belt and braces: the key shape is validated, and the resolved path is
    // then confirmed to still be inside the root. Path traversal in a media
    // store is how you read /etc/passwd.
    const full = resolve(join(this.root, normalize(key)));
    const base = resolve(this.root);
    if (full !== base && !full.startsWith(base + sep)) {
      throw new Error("key escapes the storage root");
    }
    return full;
  }

  /**
   * A signature is good for one method on one key, and an upload signature also
   * fixes the largest body it accepts. A link that reads can never write.
   */
  sign(method: "GET" | "PUT", key: string, expiresAt: number, maxBytes = 0): string {
    return createHmac("sha256", this.secret)
      .update(`media\n${method}\n${key}\n${expiresAt}\n${maxBytes}`)
      .digest("hex");
  }

  /** Constant-time, because this is an auth check on every media fetch. */
  verify(
    method: "GET" | "PUT",
    key: string,
    expiresAt: number,
    token: string,
    maxBytes = 0,
  ): boolean {
    if (!Number.isFinite(expiresAt) || expiresAt * 1000 < Date.now()) return false;
    const want = Buffer.from(this.sign(method, key, expiresAt, maxBytes));
    const got = Buffer.from(token);
    return want.length === got.length && timingSafeEqual(want, got);
  }

  async createUpload(input: { key: string; mime: string; size: number }): Promise<UploadTicket> {
    const expiresIn = 900;
    const expiresAt = Math.floor(Date.now() / 1000) + expiresIn;
    const token = this.sign("PUT", input.key, expiresAt, input.size);
    const url = `${this.publicBase}/v1/media/${encodeURIComponent(input.key)}?exp=${expiresAt}&max=${input.size}&sig=${token}`;
    return {
      key: input.key,
      url,
      method: "PUT",
      headers: { "content-type": input.mime },
      expiresIn,
    };
  }

  async createDownloadUrl(key: string, ttlSeconds = 3600): Promise<string> {
    const expiresAt = Math.floor(Date.now() / 1000) + ttlSeconds;
    const token = this.sign("GET", key, expiresAt);
    return `${this.publicBase}/v1/media/${encodeURIComponent(key)}?exp=${expiresAt}&sig=${token}`;
  }

  /**
   * Written as it arrives, so an upload is never whole in memory, and stopped at
   * `maxBytes`. The key appears only once the whole body is on disk.
   *
   * A key is written once: clients cache by key for good, so the bytes behind
   * one never change. Repeating an identical upload succeeds.
   *
   * One upload of a key runs at a time, and the newest has it: a phone that lost
   * its connection sends again before the old one is known to be gone. The older
   * one ends with an AbortError.
   */
  async put(key: string, source: Readable, maxBytes: number): Promise<void> {
    const full = this.path(key);
    this.writing.get(key)?.abort();
    const turn = new AbortController();
    this.writing.set(key, turn);
    try {
      await this.write(full, source, maxBytes, turn.signal);
    } finally {
      if (this.writing.get(key) === turn) this.writing.delete(key);
    }
  }

  private async write(
    full: string,
    source: Readable,
    maxBytes: number,
    signal: AbortSignal,
  ): Promise<void> {
    await mkdir(dirname(full), { recursive: true });
    const part = `${full}.${randomUUID()}.part`;
    const hash = createHash("sha256");
    let size = 0;
    try {
      await pipeline(
        source,
        async function* (chunks: AsyncIterable<Buffer>) {
          for await (const chunk of chunks) {
            size += chunk.length;
            if (size > maxBytes) {
              throw new DomainError("bad_request", "larger than the declared size");
            }
            hash.update(chunk);
            yield chunk;
          }
        },
        createWriteStream(part, { flags: "wx" }),
        { signal },
      );
      try {
        // link() is atomic and refuses an existing target.
        await link(part, full);
      } catch (err) {
        if ((err as NodeJS.ErrnoException).code !== "EEXIST") throw err;
        const same =
          (await stat(full)).size === size && (await digestOfFile(full)).equals(hash.digest());
        if (!same) throw new DomainError("conflict", "that upload has already been used");
      }
    } finally {
      await rm(part, { force: true });
    }
  }

  async get(key: string): Promise<Buffer> {
    return readFile(this.path(key));
  }

  async read(key: string, maxBytes: number): Promise<Buffer | null> {
    try {
      if ((await stat(this.path(key))).size > maxBytes) return null;
      return await readFile(this.path(key));
    } catch (err) {
      if ((err as NodeJS.ErrnoException).code === "ENOENT") return null;
      throw err;
    }
  }

  /** For serving: a piece at a time, so a large file is never whole in memory. */
  stream(key: string): ReadStream {
    return createReadStream(this.path(key));
  }

  async size(key: string): Promise<number> {
    return (await stat(this.path(key))).size;
  }

  async exists(key: string): Promise<boolean> {
    try {
      await stat(this.path(key));
      return true;
    } catch {
      return false;
    }
  }

  async remove(key: string): Promise<void> {
    await rm(this.path(key), { force: true });
  }
}

// ---------------------------------------------------------------------------
// S3 / MinIO
// ---------------------------------------------------------------------------

export interface S3Options {
  endpoint: string; // http://127.0.0.1:9000 in dev, https://s3.example.tj in production
  region: string;
  bucket: string;
  accessKeyId: string;
  secretAccessKey: string;
  /** MinIO serves path-style (host/bucket/key); real S3 prefers virtual-host. */
  forcePathStyle?: boolean;
}

const UNSIGNED = "UNSIGNED-PAYLOAD";

function sha256Hex(value: string): string {
  return createHash("sha256").update(value, "utf8").digest("hex");
}

function hmac(key: Buffer | string, value: string): Buffer {
  return createHmac("sha256", key).update(value, "utf8").digest();
}

/**
 * RFC 3986, which is stricter than encodeURIComponent: S3 wants `!*'()` encoded
 * too, and a signature that disagrees with the server by one character fails
 * with an error that says nothing useful.
 */
function uriEncode(value: string, encodeSlash: boolean): string {
  let out = "";
  for (const ch of value) {
    if (/[A-Za-z0-9\-._~]/.test(ch)) {
      out += ch;
    } else if (ch === "/") {
      out += encodeSlash ? "%2F" : "/";
    } else {
      out += [...Buffer.from(ch, "utf8")]
        .map((b) => `%${b.toString(16).toUpperCase().padStart(2, "0")}`)
        .join("");
    }
  }
  return out;
}

/**
 * SigV4 query-string presigning, by hand.
 *
 * The AWS SDK is roughly 15MB for the one function used here, and the signing
 * algorithm has not changed since 2012. Written out rather than depended on,
 * consistent with the rest of this codebase's dependency budget.
 */
export class S3Storage implements StorageProvider {
  readonly name = "s3";

  constructor(private readonly opts: S3Options) {}

  private objectUrl(key: string): { url: URL; canonicalPath: string } {
    const base = new URL(this.opts.endpoint);
    const encodedKey = uriEncode(key, false);
    if (this.opts.forcePathStyle ?? true) {
      const path = `/${this.opts.bucket}/${encodedKey}`;
      return { url: new URL(path, base), canonicalPath: path };
    }
    base.hostname = `${this.opts.bucket}.${base.hostname}`;
    const path = `/${encodedKey}`;
    return { url: new URL(path, base), canonicalPath: path };
  }

  private presign(
    method: "PUT" | "GET" | "DELETE",
    key: string,
    expiresIn: number,
    extra: { query?: Record<string, string>; headers?: Record<string, string> } = {},
  ): string {
    const { url, canonicalPath } = this.objectUrl(key);
    const now = new Date();
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, "");
    const dateStamp = amzDate.slice(0, 8);
    const scope = `${dateStamp}/${this.opts.region}/s3/aws4_request`;

    const host = url.port ? `${url.hostname}:${url.port}` : url.hostname;
    // Header names are given in lowercase; SigV4 wants them sorted.
    const headers: Record<string, string> = { ...extra.headers, host };
    const names = Object.keys(headers).sort();
    const signedHeaders = names.join(";");

    const query: Record<string, string> = {
      ...extra.query,
      "X-Amz-Algorithm": "AWS4-HMAC-SHA256",
      "X-Amz-Credential": `${this.opts.accessKeyId}/${scope}`,
      "X-Amz-Date": amzDate,
      "X-Amz-Expires": String(expiresIn),
      "X-Amz-SignedHeaders": signedHeaders,
    };

    const canonicalQuery = Object.keys(query)
      .sort()
      .map((k) => `${uriEncode(k, true)}=${uriEncode(query[k]!, true)}`)
      .join("&");

    const canonicalRequest = [
      method,
      canonicalPath,
      canonicalQuery,
      names.map((n) => `${n}:${headers[n]}\n`).join(""),
      signedHeaders,
      UNSIGNED,
    ].join("\n");

    const stringToSign = [
      "AWS4-HMAC-SHA256",
      amzDate,
      scope,
      sha256Hex(canonicalRequest),
    ].join("\n");

    const signingKey = hmac(
      hmac(hmac(hmac(`AWS4${this.opts.secretAccessKey}`, dateStamp), this.opts.region), "s3"),
      "aws4_request",
    );
    const signature = createHmac("sha256", signingKey).update(stringToSign, "utf8").digest("hex");

    return `${url.origin}${canonicalPath}?${canonicalQuery}&X-Amz-Signature=${signature}`;
  }

  async createUpload(input: { key: string; mime: string; size: number }): Promise<UploadTicket> {
    const expiresIn = 900;
    return {
      key: input.key,
      // The length is signed, so the URL takes exactly the declared size, and
      // if-none-match means it can create the object but never replace it.
      url: this.presign("PUT", input.key, expiresIn, {
        headers: { "content-length": String(input.size), "if-none-match": "*" },
      }),
      method: "PUT",
      // content-type is deliberately NOT signed. Signing it means a client that
      // sends a charset parameter the server did not expect gets an opaque 403.
      headers: { "content-type": input.mime, "if-none-match": "*" },
      expiresIn,
    };
  }

  async createDownloadUrl(key: string, ttlSeconds = 3600): Promise<string> {
    // Uploaded bytes are always handed back as a download of unknown type,
    // whatever the uploader labelled them.
    return this.presign("GET", key, ttlSeconds, {
      query: {
        "response-content-disposition": "attachment",
        "response-content-type": "application/octet-stream",
      },
    });
  }

  async read(key: string, maxBytes: number): Promise<Buffer | null> {
    const res = await fetch(this.presign("GET", key, 300), {
      signal: AbortSignal.timeout(30_000),
    });
    if (res.status === 404) return null;
    if (!res.ok) throw new Error(`storage read failed: ${res.status}`);
    if (Number(res.headers.get("content-length") ?? 0) > maxBytes) {
      await res.body?.cancel();
      return null;
    }
    const bytes = Buffer.from(await res.arrayBuffer());
    return bytes.length > maxBytes ? null : bytes;
  }

  async remove(key: string): Promise<void> {
    const res = await fetch(this.presign("DELETE", key, 300), {
      method: "DELETE",
      signal: AbortSignal.timeout(30_000),
    });
    // 404 is success for our purposes: the orphan sweep runs over keys that may
    // already be gone, and failing there would stall the whole sweep.
    if (!res.ok && res.status !== 404) {
      throw new Error(`storage delete failed: ${res.status}`);
    }
  }
}
