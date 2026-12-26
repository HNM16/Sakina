import type { PhotoSize } from "@sakina/protocol";

import { DomainError } from "./errors.js";

/**
 * The files of a photo of a person or a room, and what one may hold.
 *
 * The phone makes both sizes, so the server needs no image library. It reads
 * each file before the photo is put up: a JPEG within the size, carrying the
 * picture and nothing else. No place, camera or time goes to anybody with it.
 */
export const PHOTO_SIDE: Record<PhotoSize, number> = { large: 640, small: 160 };
export const PHOTO_BYTES: Record<PhotoSize, number> = { large: 150 * 1024, small: 15 * 1024 };

const UUID = "[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}";
const PHOTO_KEY = new RegExp(`^photo/(${UUID})$`);
const PHOTO_FILE = new RegExp(`^(photo/${UUID})/(large|small)\\.jpg$`);

export const photoKey = (id: string): string => `photo/${id}`;

/** The id in a photo's key, or null for anything else. */
export function photoIdOf(key: string): string | null {
  return PHOTO_KEY.exec(key)?.[1] ?? null;
}

/** The storage key of one size of a photo. */
export const photoFile = (key: string, size: PhotoSize): string => `${key}/${size}.jpg`;

/** Both files of a photo, or none for a key that is not a photo's. */
export function photoFiles(key: string): string[] {
  return photoIdOf(key) ? [photoFile(key, "large"), photoFile(key, "small")] : [];
}

/** The photo and size a storage key belongs to, or null for any other file. */
export function photoOfFile(storageKey: string): { key: string; size: PhotoSize } | null {
  const found = PHOTO_FILE.exec(storageKey);
  return found ? { key: found[1]!, size: found[2] as PhotoSize } : null;
}

/** A JPEG segment that only says how to draw the picture. */
function isPictureSegment(marker: number, body: Buffer): boolean {
  const starts = (text: string) => body.subarray(0, text.length).toString("latin1") === text;
  // Frame, Huffman and quantisation tables, restart interval, scan.
  if ([0xc0, 0xc1, 0xc2, 0xc4, 0xdb, 0xdd, 0xda].includes(marker)) return true;
  // JFIF with no thumbnail of its own, a colour profile, Adobe's colour flag.
  if (marker === 0xe0) return starts("JFIF\0") && body.length === 14;
  if (marker === 0xe2) return starts("ICC_PROFILE\0");
  if (marker === 0xee) return starts("Adobe") && body.length === 12;
  return false;
}

/**
 * Throws unless `bytes` is one whole JPEG, no wider or taller than `side`, that
 * carries nothing besides the picture.
 */
export function assertPhoto(bytes: Buffer, side: number): void {
  const damaged = () => new DomainError("bad_request", "a photo is a whole JPEG file");
  if (bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8) throw damaged();

  let framed = false;
  let scanned = false;
  let at = 2;
  while (at + 1 < bytes.length && bytes[at] === 0xff) {
    const marker = bytes[at + 1]!;
    // Any number of these may stand before a marker.
    if (marker === 0xff) {
      at += 1;
      continue;
    }
    if (marker === 0xd9) {
      if (!scanned || at + 2 !== bytes.length) throw damaged();
      return;
    }
    const length = at + 4 <= bytes.length ? bytes.readUInt16BE(at + 2) : 0;
    if (length < 2 || at + 2 + length > bytes.length) throw damaged();
    const body = bytes.subarray(at + 4, at + 2 + length);
    if (!isPictureSegment(marker, body)) {
      throw new DomainError("bad_request", "a photo may carry nothing besides the picture");
    }
    if (marker >= 0xc0 && marker <= 0xc2) {
      if (framed || body.length < 5) throw damaged();
      const height = body.readUInt16BE(1);
      const width = body.readUInt16BE(3);
      if (width === 0 || height === 0) throw damaged();
      if (width > side || height > side) {
        throw new DomainError("bad_request", `this photo may be at most ${side} wide and tall`);
      }
      framed = true;
    }
    at += 2 + length;
    if (marker === 0xda) {
      if (!framed) throw damaged();
      // The picture data runs to the next marker. Inside it, FF is followed by
      // 00, or by one of the restart markers.
      while (at + 1 < bytes.length) {
        const next = bytes[at + 1]!;
        if (bytes[at] === 0xff && next !== 0x00 && (next < 0xd0 || next > 0xd7)) break;
        at += bytes[at] === 0xff ? 2 : 1;
      }
      scanned = true;
    }
  }
  throw damaged();
}
