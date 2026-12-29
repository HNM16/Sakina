/**
 * Photos of people and rooms: putting one up, taking it down, and who sees it.
 *
 *   pnpm test:photos
 *
 * Needs api :4000 and gateway :4001 with STORAGE_PROVIDER=local, and here the
 * same DATABASE_URL, REDIS_URL, JWT_SECRET and storage settings as there.
 *
 * The questions that matter:
 *   - is a file checked before anybody is shown it?
 *   - does each way a person reaches a phone leave the photo out for those who
 *     may not see it?
 *   - is an old photo gone once it is replaced or removed?
 */
import { execFile } from "node:child_process";
import { randomUUID } from "node:crypto";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { changesRepo, photoFile, reportsRepo, storageFrom } from "@sakina/core";
import { createDb } from "@sakina/db";
import WebSocket from "ws";
import { loadEnv } from "../src/env.js";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";
const ROOT = fileURLToPath(new URL("../../..", import.meta.url));

const env = loadEnv(process.env);
const storage = storageFrom(env, env.JWT_SECRET);
const { db, sql } = createDb(DATABASE_URL, { max: 3 });

let failures = 0;
function check(label: string, condition: unknown, detail = ""): void {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}
const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
const stamp = Date.now().toString().slice(-8);

// --- pictures ----------------------------------------------------------------

/** An 8 by 8 JPEG as an encoder writes it. */
const PLAIN = Buffer.from(
  "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAA0JCgsKCA0LCgsODg0PEyAVExISEyccHhcgLikxMC4pLSwzOko+MzZGNywtQFdBRkxOUlNSMj5aYVpQYEpRUk//2wBDAQ4ODhMREyYVFSZPNS01T09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT0//wAARCAAIAAgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDCooor0zzj/9k=",
  "base64",
);

/** The same picture saying it is `side` wide and tall. */
function sized(side: number): Buffer {
  const bytes = Buffer.from(PLAIN);
  const frame = bytes.indexOf(Buffer.from([0xff, 0xc0]));
  bytes.writeUInt16BE(side, frame + 5);
  bytes.writeUInt16BE(side, frame + 7);
  return bytes;
}

/** The same picture with one more segment before its tables. */
function carrying(marker: number, text: string): Buffer {
  const body = Buffer.from(text, "latin1");
  const head = Buffer.from([0xff, marker, 0, 0]);
  head.writeUInt16BE(body.length + 2, 2);
  const after = 4 + PLAIN.readUInt16BE(4);
  return Buffer.concat([PLAIN.subarray(0, after), head, body, PLAIN.subarray(after)]);
}

// --- people and their phones -------------------------------------------------

interface Person {
  id: string;
  token: string;
  deviceId: string;
  name: string;
}

interface Answer {
  status: number;
  // Test code reads whatever shape the route answers with.
  body: any;
}

async function call(method: string, path: string, who?: Person, body?: unknown): Promise<Answer> {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(who ? { authorization: `Bearer ${who.token}` } : {}),
    },
    body: body ? JSON.stringify(body) : null,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

async function person(name: string): Promise<Person> {
  const identity = { kind: "email", value: `${name}.photo${stamp}@example.com` };
  const requested = await call("POST", "/v1/auth/otp/request", undefined, {
    identity,
    locale: "ru",
  });
  const deviceId = randomUUID();
  const verified = await call("POST", "/v1/auth/otp/verify", undefined, {
    identity,
    code: requested.body.dev_code,
    device: { device_id: deviceId, platform: "android", name: "Test handset" },
  });
  if (verified.status !== 200) throw new Error(`sign-in ${verified.status}`);
  const who = {
    id: verified.body.user.id,
    token: verified.body.tokens.access_token,
    deviceId,
    name,
  };
  await call("PATCH", "/v1/me", who, { display_name: name, username: `${name}_${stamp}` });
  return who;
}

async function connect(who: Person) {
  const socket = new WebSocket(GATEWAY);
  const frames: any[] = [];
  socket.on("message", (raw) => frames.push(JSON.parse(raw.toString())));
  await new Promise((resolve, reject) => socket.once("open", resolve).once("error", reject));
  const wait = async (matches: (f: any) => boolean, from = 0): Promise<any> => {
    for (const deadline = Date.now() + 3000; Date.now() < deadline; ) {
      const found = frames.slice(from).find(matches);
      if (found) return found;
      await pause(20);
    }
    return null;
  };
  const send = (frame: unknown) => socket.send(JSON.stringify(frame));
  send({ t: "hello", d: { v: 1, token: who.token, device_id: who.deviceId } });
  const ready = await wait((f) => f.t === "ready");
  return { frames, ready: ready.d, wait, send, close: () => socket.close() };
}

async function write(who: Person, chatId: string): Promise<void> {
  const phone = await connect(who);
  const clientId = randomUUID();
  phone.send({
    t: "send",
    d: { client_id: clientId, chat_id: chatId, payload: { type: "text", text: "салом" } },
  });
  const answer = await phone.wait((f) => f.t === "sent" || f.t === "error");
  phone.close();
  if (answer?.t !== "sent") throw new Error(`sending: ${JSON.stringify(answer)}`);
}

const direct = async (who: Person, peer: Person): Promise<string> =>
  (await call("POST", "/v1/chats", who, { kind: "direct", peer_id: peer.id })).body.id;
const group = async (who: Person, ...members: Person[]): Promise<string> =>
  (await call("POST", "/v1/chats", who, {
    kind: "group",
    title: "Room",
    member_ids: members.map((m) => m.id),
  })).body.id;
const channel = async (who: Person, members: Person[], username?: string): Promise<string> =>
  (await call("POST", "/v1/chats", who, {
    kind: "channel",
    title: "News",
    member_ids: members.map((m) => m.id),
    ...(username ? { username } : {}),
  })).body.id;

// --- photos ------------------------------------------------------------------

const put = async (to: any, bytes: Buffer): Promise<number> =>
  (await fetch(to.url, { method: to.method, headers: to.headers, body: new Uint8Array(bytes) }))
    .status;

const ticket = (who: Person, large: number, small: number) =>
  call("POST", "/v1/photos", who, { size: large, small_size: small });

/** Uploads both files and returns the key to put them up with. */
async function upload(who: Person, large = sized(640), small = sized(160)): Promise<string> {
  const given = await ticket(who, large.length, small.length);
  if (given.status !== 201) throw new Error(`ticket ${given.status}`);
  const done = [await put(given.body.large, large), await put(given.body.small, small)];
  if (done.join() !== "204,204") throw new Error(`upload ${done}`);
  return given.body.key;
}

const mine = (who: Person, key: string) => call("PUT", "/v1/me/photo", who, { key });
const of = (who: Person, chatId: string, key: string) =>
  call("PUT", `/v1/chats/${chatId}/photo`, who, { key });
const address = (who: Person, key: string, size = "small") =>
  call("GET", `/v1/photos/url?key=${encodeURIComponent(key)}&size=${size}`, who);
const download = async (url: string) => {
  const res = await fetch(url);
  return { status: res.status, bytes: Buffer.from(await res.arrayBuffer()) };
};
const onDisk = (key: string) =>
  ["large", "small"].filter((size) =>
    existsSync(join(env.STORAGE_LOCAL_DIR, photoFile(key, size as "large" | "small"))),
  ).length;
const gone = async (key: string) => {
  for (let tries = 0; tries < 100 && onDisk(key) > 0; tries += 1) await pause(20);
  return onDisk(key) === 0;
};

const chatsOf = async (who: Person) => (await call("GET", "/v1/chats", who)).body.chats as any[];
const inList = async (who: Person, chatId: string, them: Person): Promise<string | null> =>
  (await chatsOf(who)).find((c) => c.id === chatId)?.members.find((m: any) => m.id === them.id)
    ?.avatar_key;
const inMembers = async (who: Person, chatId: string, them: Person) =>
  (await call("GET", `/v1/chats/${chatId}/members`, who)).body.members.find(
    (m: any) => m.id === them.id,
  )?.avatar_key;
const card = async (who: Person, them: Person) =>
  (await call("GET", `/v1/people/${them.id}`, who)).body?.avatar_key;
const found = async (who: Person, them: Person) =>
  (await call("GET", `/v1/names/${them.name}_${stamp}`, who)).body?.user?.avatar_key;

// =============================================================================

console.log("\nSakina photos\n");

const ann = await person("ann");
const ben = await person("ben");

// --- putting one up ----------------------------------------------------------

const first = await upload(ann);
const up = await mine(ann, first);
const me = (await call("GET", "/v1/me", ann)).body.user;
const got = [];
for (const [size, sent] of [["large", sized(640)], ["small", sized(160)]] as const) {
  const given = await address(ann, first, size);
  const read = await download(given.body.url);
  got.push(
    given.status === 200 && given.body.expires_in <= 3600 && read.status === 200 &&
      read.bytes.equals(sent),
  );
}
check(
  "a photo is put up, and both sizes are read back",
  up.status === 200 && up.body.user.avatar_key === first && me.avatar_key === first &&
    got.every(Boolean),
  `${up.status} ${got}`,
);
const same = await mine(ann, first);
check(
  "the same request again changes nothing",
  same.status === 200 && same.body.user.avatar_key === first && onDisk(first) === 2,
  `${same.status}`,
);

// --- what is refused ---------------------------------------------------------

const before = await ticket(ann, PLAIN.length, PLAIN.length);
const early = await mine(ann, before.body.key);
await put(before.body.large, PLAIN);
await put(before.body.small, PLAIN);
const someoneElses = await mine(ben, before.body.key);
const late = await mine(ben, first);
check(
  "a photo is put up only by who uploaded it, once both files are there",
  early.status === 400 && someoneElses.status === 404 && late.status === 404,
  `${early.status} ${someoneElses.status} ${late.status}`,
);

const tooBig = [
  await ticket(ben, 150 * 1024 + 1, 100),
  await ticket(ben, 100, 15 * 1024 + 1),
  await ticket(ben, 150 * 1024, 15 * 1024),
];
check(
  "the large file is at most 150KB and the small one 15KB",
  tooBig.map((a) => a.status).join() === "400,400,201",
  tooBig.map((a) => a.status).join(),
);

const jon = await person("jon");
const asked = [];
for (let i = 0; i < 31; i += 1) asked.push((await ticket(jon, 100, 100)).status);
check(
  "thirty uploads an hour",
  asked.join() === [...Array(30).fill(201), 429].join(),
  `${asked.filter((s) => s === 201).length} given`,
);

const bad: [string, Buffer, Buffer?][] = [
  ["place and camera data", carrying(0xe1, "Exif\0\0where")],
  ["a comment", carrying(0xfe, "where")],
  ["another block of the maker's", carrying(0xed, "Photoshop 3.0\0where")],
  ["something after the end", Buffer.concat([PLAIN, Buffer.from("where")])],
  ["half a file", PLAIN.subarray(0, PLAIN.length - 40)],
  ["not a JPEG", Buffer.from("\x89PNG\r\n\x1a\n" + "x".repeat(40), "latin1")],
  ["a large one over 640", sized(641)],
  ["a small one over 160", PLAIN, sized(161)],
];
const passed: string[] = [];
for (const [what, large, small] of bad) {
  const key = await upload(ben, large, small ?? PLAIN);
  const refused = await mine(ben, key);
  if (refused.status !== 400 || onDisk(key) !== 0) passed.push(`${what}: ${refused.status}`);
}
const bare = (await call("GET", "/v1/me", ben)).body.user.avatar_key;
check(
  "a file that carries more than the picture, or is over its size, is refused and thrown away",
  passed.length === 0 && bare === null,
  passed.join("; "),
);
check(
  "a colour profile and a picture of the full size pass",
  (await mine(ben, await upload(ben, carrying(0xe2, "ICC_PROFILE\0abc")))).status === 200,
);
await call("DELETE", "/v1/me/photo", ben);

// --- who sees it ---------------------------------------------------------------

const eve = await person("eve");
const unseen = [await card(ben, ann), await found(ben, ann), (await address(ben, first)).status];
check(
  "somebody who only found the name is shown no photo and given no address",
  unseen[0] === undefined && unseen[1] === null && unseen[2] === 404,
  JSON.stringify(unseen),
);

const chat = await direct(ben, ann);
await write(ben, chat);
const annPhoto = await upload(ben);
await mine(ben, annPhoto);
const benPhone = await connect(ben);
const annPhone = await connect(ann);
const fromBen = benPhone.frames.length;
const fromAnn = annPhone.frames.length;
await call("PATCH", "/v1/me", ann, { display_name: "Ann" });
const toBen = await benPhone.wait((f) => f.t === "user" && f.d.id === ann.id, fromBen);
const toAnn = await annPhone.wait((f) => f.t === "user" && f.d.id === ann.id, fromAnn);
const unanswered = {
  list: await inList(ben, chat, ann),
  ready: benPhone.ready.chats.find((c: any) => c.id === chat)?.members.find(
    (m: any) => m.id === ann.id,
  )?.avatar_key,
  card: await card(ben, ann),
  name: await found(ben, ann),
  frame: toBen?.d.avatar_key,
  url: (await address(ben, first)).status,
};
check(
  "writing to somebody does not show you their photo, anywhere",
  [unanswered.list, unanswered.ready, unanswered.card, unanswered.name, unanswered.frame].every(
    (k) => k === null,
  ) && unanswered.url === 404,
  JSON.stringify(unanswered),
);
check(
  "it shows them yours, and your own phones keep yours",
  (await inList(ann, chat, ben)) === annPhoto && (await card(ann, ben)) === annPhoto &&
    toAnn?.d.avatar_key === first,
);

const fromFirst = benPhone.frames.length;
await write(ann, chat);
const atOnce = await benPhone.wait((f) => f.t === "user" && f.d.id === ann.id, fromFirst);
await write(ann, chat);
await pause(200);
const shows = benPhone.frames.slice(fromFirst).filter((f) => f.t === "user").length;
check(
  "their first message to you brings their photo to a connected phone, and only the first",
  atOnce?.d.avatar_key === first && shows === 1,
  `${shows} frame(s)`,
);
const fromReply = benPhone.frames.length;
await call("PATCH", "/v1/me", ann, { display_name: "ann" });
const afterReply = await benPhone.wait((f) => f.t === "user" && f.d.id === ann.id, fromReply);
const answered = {
  list: await inList(ben, chat, ann),
  card: await card(ben, ann),
  name: await found(ben, ann),
  frame: afterReply?.d.avatar_key,
  url: (await address(ben, first)).status,
  stranger: await found(eve, ann),
};
check(
  "once they have written to you, you see theirs",
  [answered.list, answered.card, answered.name, answered.frame].every((k) => k === first) &&
    answered.url === 200 && answered.stranger === null,
  JSON.stringify(answered),
);
benPhone.close();
annPhone.close();

await call("PUT", `/v1/blocks/${ben.id}`, ann);
check(
  "a block changes nothing about who sees a photo",
  (await inList(ben, chat, ann)) === first && (await address(ben, first)).status === 200 &&
    (await inList(ann, chat, ben)) === annPhoto,
);
await call("DELETE", `/v1/blocks/${ben.id}`, ann);

// --- groups ------------------------------------------------------------------

const cam = await person("cam");
const camPhoto = await upload(cam);
await mine(cam, camPhoto);
const theirs = await group(cam, ann);
const camReady = await connect(cam);
const put_in = {
  list: await inList(cam, theirs, ann),
  members: await inMembers(cam, theirs, ann),
  ready: camReady.ready.chats.find((c: any) => c.id === theirs)?.members.find(
    (m: any) => m.id === ann.id,
  )?.avatar_key,
  card: await card(cam, ann),
  url: (await address(cam, first)).status,
};
camReady.close();
check(
  "putting somebody in a group does not show you their photo",
  [put_in.list, put_in.members, put_in.ready, put_in.card].every((k) => k === null) &&
    put_in.url === 404 && (await inList(ann, theirs, cam)) === camPhoto,
  JSON.stringify(put_in),
);

const own = await group(ann, cam);
check(
  "a group you made shows your photo to the others in it",
  (await inMembers(cam, own, ann)) === first && (await inList(cam, own, ann)) === first &&
    (await address(cam, first)).status === 200,
);
await call("DELETE", `/v1/chats/${own}/members/${cam.id}`, cam);
check("until one of you leaves it", (await address(cam, first)).status === 404);

// Somebody both have written to each other with is a friend's invitation.
const dia = await person("dia");
const fay = await person("fay");
const friendship = await direct(dia, ann);
await write(dia, friendship);
const half = await group(dia, ann, fay);
const theyWrote = await inMembers(fay, half, ann);
const kim = await person("kim");
await write(ann, await direct(ann, kim));
const youWrote = await inMembers(fay, await group(kim, ann, fay), ann);
await write(ann, friendship);
check(
  "being put in by somebody you have both written with does, not by one side's writing",
  theyWrote === null && youWrote === null && (await inMembers(fay, half, ann)) === first,
  `${theyWrote}, ${youWrote}, then ${await inMembers(fay, half, ann)}`,
);

const gil = await person("gil");
const news = await channel(ann, [gil]);
const admins = await channel(gil, []);
await call("POST", `/v1/chats/${admins}/members`, gil, { user_ids: [ann.id] });
check(
  "a channel shows nobody's photo, to those who read it or run it",
  (await inMembers(gil, news, ann)) === null && (await inMembers(gil, admins, ann)) === null &&
    (await card(gil, ann)) === null && (await address(gil, first)).status === 404,
);

// --- replaced and removed ----------------------------------------------------

const old = (await address(ann, first)).body.url;
const second = await upload(ann, sized(320), sized(80));
const replaced = await mine(ann, second);
check(
  "a new photo has a new key, and the old one is gone",
  replaced.body.user.avatar_key === second && second !== first &&
    (await inList(ben, chat, ann)) === second && (await address(ben, first)).status === 404 &&
    (await gone(first)) && (await download(old)).status === 404,
  `${onDisk(first)} old file(s) left`,
);

// A request sent again after a lost answer, while another phone changes the photo.
const crossing = [];
let last = second;
for (let i = 0; i < 6; i += 1) {
  const next = await upload(ann);
  const [one, change, two] = await Promise.all([mine(ann, last), mine(ann, next), mine(ann, last)]);
  crossing.push(
    change.status === 200 && [one, two].every((a) => a.status === 200 || a.status === 404) &&
      (await call("GET", "/v1/me", ann)).body.user.avatar_key === next,
  );
  last = next;
}
check(
  "a repeat of the old photo and a new one at the same moment: the new one stays",
  crossing.every(Boolean),
  crossing.join(),
);

const removed = await call("DELETE", "/v1/me/photo", ann);
const again = await call("DELETE", "/v1/me/photo", ann);
check(
  "a removed photo is gone, and removing it again is not an error",
  removed.status === 200 && removed.body.user.avatar_key === null && again.status === 200 &&
    (await inList(ben, chat, ann)) === null && (await address(ben, last)).status === 404 &&
    (await gone(last)),
  `${removed.status} ${again.status}`,
);

// --- rooms -------------------------------------------------------------------

const hal = await person("hal");
const room = await group(ann, ben);
const roomPhoto = await upload(ann);
const byMember = await of(ben, room, await upload(ben));
const benRoom = await connect(ben);
const fromRoom = benRoom.frames.length;
const set = await of(ann, room, roomPhoto);
const told = await benRoom.wait((f) => f.t === "chat" && f.d.id === room, fromRoom);
benRoom.close();
check(
  "who runs a group gives it a picture, its members see it, and nobody else",
  byMember.status === 403 && set.status === 200 && set.body.avatar_key === roomPhoto &&
    told?.d.avatar_key === roomPhoto && (await address(ben, roomPhoto)).status === 200 &&
    (await address(hal, roomPhoto)).status === 404,
  `member ${byMember.status}, owner ${set.status}`,
);
const inDirect = await of(ann, chat, await upload(ann));
check("a direct chat has no picture of its own", inDirect.status === 403, `${inDirect.status}`);

const open = await channel(ann, [], `news_${stamp}`);
const closed = await channel(ann, [ben]);
const openPhoto = await upload(ann);
const closedPhoto = await upload(ann);
await of(ann, open, openPhoto);
await of(ann, closed, closedPhoto);
const bySubscriber = await call("DELETE", `/v1/chats/${closed}/photo`, ben);
const channelCard = (await call("GET", `/v1/names/news_${stamp}`, hal)).body.chat;
check(
  "a public channel shows its picture to anyone, a private one to its readers",
  channelCard.avatar_key === openPhoto && (await address(hal, openPhoto)).status === 200 &&
    (await address(ben, closedPhoto)).status === 200 &&
    (await address(hal, closedPhoto)).status === 404 && bySubscriber.status === 403,
);
const cleared = await call("DELETE", `/v1/chats/${room}/photo`, ann);
check(
  "a room's picture is removed",
  cleared.status === 200 && cleared.body.avatar_key === null &&
    (await address(ben, roomPhoto)).status === 404 && (await gone(roomPhoto)),
  `${cleared.status}`,
);

// --- reports -----------------------------------------------------------------

function team(...args: string[]): Promise<{ code: number; out: string }> {
  return new Promise((resolve) => {
    execFile(
      "pnpm",
      ["-s", "reports", ...args, "--by", "Manizha", "--note", `why-${stamp}`],
      { cwd: ROOT, env: { ...process.env, DATABASE_URL }, timeout: 20_000 },
      (err, stdout, stderr) =>
        resolve({ code: err ? Number((err as any).code ?? 1) : 0, out: stdout + stderr }),
    );
  });
}
const reportOf = async (kind: "user" | "chat", id: string): Promise<string> => {
  await call("POST", "/v1/reports", hal, { reason: "abuse", target: { kind, id } });
  const [row] = await sql`select id from reports where subject_id = ${id} and closed_at is null`;
  return row!.id;
};
const opens = async (report: string) => {
  const opened = await team("open", report);
  const urls = opened.out.match(/https?:\S+/g) ?? [];
  const read = await Promise.all(urls.map(async (url) => (await download(url)).status));
  return read.join();
};
const sweep = () => changesRepo.removeDeletedFiles(db, storage);

const shown = await upload(ben);
await mine(ben, shown);
const personReport = await reportOf("user", ben.id);
await mine(ben, await upload(ben));
await sweep();
const kept = onDisk(shown);
const openedPerson = await opens(personReport);
const clearedPerson = await team("clear", personReport, "photo");
const nowShows = (await call("GET", "/v1/me", ben)).body.user.avatar_key;
check(
  "a report keeps the photo as it was, for the team to open and clear",
  kept === 2 && openedPerson === "200,200" && clearedPerson.code === 0 && nowShows === null,
  `${kept} kept, opened ${openedPerson}, ${clearedPerson.out.trim()}`,
);

// A report waits for a photo that is just being changed, and holds what comes after.
const ivy = await person("ivy");
const [passing, staying] = [await upload(ivy), await upload(ivy)];
await mine(ivy, passing);
let filed: Promise<string> = Promise.resolve("");
await sql.begin(async (tx) => {
  await tx`select 1 from users where id = ${ivy.id} for no key update`;
  filed = reportOf("user", ivy.id);
  await pause(300);
  await tx`update users set avatar_key = ${staying} where id = ${ivy.id}`;
});
const [heldRow] = await sql`select snapshot from reports where id = ${await filed}`;
check(
  "a report and a change of photo at the same moment: the report has the photo that stays",
  heldRow!.snapshot.photo === staying,
  `${heldRow!.snapshot.photo}`,
);

const roomShown = await upload(ann);
await of(ann, open, roomShown);
const roomReport = await reportOf("chat", open);
const openedRoom = await opens(roomReport);
const clearedRoom = await team("clear", roomReport, "photo");
const noPicture = (await call("GET", `/v1/names/news_${stamp}`, hal)).body.chat.avatar_key;
await sweep();
const roomKept = onDisk(roomShown);
check(
  "so it is with a room's picture",
  openedRoom === "200,200" && clearedRoom.code === 0 && noPicture === null &&
    (await address(hal, roomShown)).status === 404 && roomKept === 2,
  `opened ${openedRoom}, ${clearedRoom.out.trim()}, ${roomKept} kept`,
);

await team("close", roomReport, "--outcome", "acted");
await sweep();
check("a closed report lets a cleared picture go", (await gone(roomShown)) === true);

// A long-closed report may still hold a photo that was never taken down.
const stays = await upload(hal);
await mine(hal, stays);
await call("POST", "/v1/reports", ann, { reason: "spam", target: { kind: "user", id: hal.id } });
await team("close", personReport, "--outcome", "acted");
await sql`update reports set closed_at = now() - interval '200 days'
          where subject_id in (${ben.id}, ${hal.id})`;
await sql`update reports set closed_at = now() - interval '200 days', outcome = 'stays'
          where subject_id = ${hal.id}`;
await reportsRepo.purgeClosedReports(db, storage, 90);
check(
  "deleting an old report removes the photo it alone held, never one still shown",
  onDisk(shown) === 0 && onDisk(stays) === 2,
  `${onDisk(shown)} and ${onDisk(stays)}`,
);

console.log(failures === 0 ? "\nall good\n" : `\n${failures} failed\n`);
await sql.end();
process.exit(failures === 0 ? 0 : 1);
