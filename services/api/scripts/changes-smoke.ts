/**
 * Changing and deleting messages, and telling a phone that was away.
 *
 *   pnpm test:changes
 *
 * Needs api :4000 and gateway :4001, and here the same DATABASE_URL, REDIS_URL,
 * JWT_SECRET and storage settings as there. It reads and ages rows in the
 * database, and starts an API of its own inside this process for one look at the
 * files of deleted messages.
 *
 * The questions that matter:
 *   - can anybody touch a message that is not theirs?
 *   - is anything of a deleted message still readable?
 *   - does a phone that was away learn of every change, once?
 *   - does an app that knows nothing of changes hear anything new?
 */
import { randomUUID } from "node:crypto";
import { resolve } from "node:path";
import { Readable } from "node:stream";
import { LocalStorage, storageFrom } from "@sakina/core";
import { createDb } from "@sakina/db";
import { Redis } from "ioredis";
import WebSocket from "ws";
import { buildApp } from "../src/app.js";
import { loadEnv } from "../src/env.js";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";
const REDIS_URL = process.env.REDIS_URL ?? "redis://localhost:6379";

const env = loadEnv(process.env);
const storage = storageFrom(env, env.JWT_SECRET);
const { sql } = createDb(DATABASE_URL, { max: 3 });
const redis = new Redis(REDIS_URL);

let failures = 0;
function check(label: string, condition: unknown, detail = ""): void {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

const pause = (ms: number) => new Promise((done) => setTimeout(done, ms));
const stamp = Date.now().toString().slice(-8);

interface Person {
  id: string;
  token: string;
  deviceId: string;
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
const get = (path: string, who: Person) => call("GET", path, who);
const post = (path: string, who: Person, body?: unknown) => call("POST", path, who, body);

/** A sign-in on a new install. The same label again is the same account. */
async function register(label: string): Promise<Person> {
  const identity = { kind: "email", value: `${label}${stamp}@example.com` };
  const deviceId = randomUUID();
  const requested = await call("POST", "/v1/auth/otp/request", undefined, {
    identity,
    locale: "ru",
  });
  const verified = await call("POST", "/v1/auth/otp/verify", undefined, {
    identity,
    code: requested.body.dev_code,
    device: { device_id: deviceId, platform: "android", name: "Test handset" },
  });
  if (verified.status !== 200) throw new Error(`sign-in ${verified.status}`);
  return { id: verified.body.user.id, token: verified.body.tokens.access_token, deviceId };
}

interface Phone {
  frames: any[];
  send(frame: unknown): void;
  wait(matches: (f: any) => boolean, from?: number): Promise<any>;
  close(): void;
}

async function connect(who: Person): Promise<Phone> {
  const socket = new WebSocket(GATEWAY);
  const frames: any[] = [];
  socket.on("message", (raw) => frames.push(JSON.parse(raw.toString())));
  await new Promise((done, reject) => socket.once("open", done).once("error", reject));
  const phone: Phone = {
    frames,
    send: (frame) => socket.send(JSON.stringify(frame)),
    async wait(matches, from = 0) {
      for (const deadline = Date.now() + 3000; Date.now() < deadline; ) {
        const found = frames.slice(from).find(matches);
        if (found) return found;
        await pause(20);
      }
      return null;
    },
    close: () => socket.close(),
  };
  phone.send({ t: "hello", d: { v: 1, token: who.token, device_id: who.deviceId } });
  await phone.wait((f) => f.t === "ready");
  return phone;
}

async function send(phone: Phone, chatId: string, payload: object): Promise<number> {
  const clientId = randomUUID();
  phone.send({ t: "send", d: { client_id: clientId, chat_id: chatId, payload } });
  const answer = await phone.wait(
    (f) => (f.t === "sent" && f.d.client_id === clientId) || (f.t === "error" && f.d.ref === clientId),
  );
  if (answer?.t !== "sent") throw new Error(`send: ${answer?.d.message ?? "no answer"}`);
  return answer.d.seq;
}
const say = (phone: Phone, chatId: string, text: string, replyTo?: number) =>
  send(phone, chatId, { type: "text", text, ...(replyTo ? { reply_to_seq: replyTo } : {}) });

/** The counts that keep changes to the rate of sending are tested on their own. */
const rested = (who: Person) => redis.del(`sakina:limit:message-change:${who.id}`);
async function edit(who: Person, chatId: string, seq: number, text: string): Promise<Answer> {
  await rested(who);
  return call("PATCH", `/v1/chats/${chatId}/messages/${seq}`, who, { text });
}
async function remove(who: Person, chatId: string, seq: number, whom: string): Promise<Answer> {
  await rested(who);
  return call("DELETE", `/v1/chats/${chatId}/messages/${seq}?for=${whom}`, who);
}

const summaryOf = async (who: Person, chatId: string) =>
  (await get("/v1/chats", who)).body.chats.find((c: any) => c.id === chatId);
const historyOf = async (who: Person, chatId: string): Promise<any[]> =>
  (await get(`/v1/chats/${chatId}/messages?limit=200`, who)).body.messages;
const atSeq = async (who: Person, chatId: string, seq: number) =>
  (await historyOf(who, chatId)).find((m) => m.seq === seq);
const changeSeqOf = async (chatId: string): Promise<number> =>
  Number((await sql`select change_seq from chats where id = ${chatId}`)[0]!.change_seq);
const age = (chatId: string, seq: number, hours: number) =>
  sql`update messages set created_at = now() - make_interval(secs => ${hours * 3600})
      where chat_id = ${chatId} and seq = ${seq}`;
const changedAt = (seq: number) => (f: any) => f.t === "changed" && f.d.message.seq === seq;
const statuses = (answers: Answer[]) => answers.map((a) => a.status).join(" ");
const said = (a: Answer) => `${a.status} ${a.body?.error?.code} ${a.body?.error?.message}`;
const seqs = (messages: any[]) => messages.map((m) => m.seq).sort((a, b) => a - b).join();
const GONE = "Сообщение удалено";

async function sync(phone: Phone, cursor: { chat_id: string; [key: string]: unknown }): Promise<any> {
  const from = phone.frames.length;
  phone.send({ t: "sync", d: { cursors: [cursor] } });
  return (await phone.wait((f) => f.t === "sync" && f.d.chat_id === cursor.chat_id, from))?.d;
}

interface Ticket {
  key: string;
  url: string;
  headers: Record<string, string>;
}
const FILE = Buffer.from(`file-${stamp}`);
const askUpload = async (who: Person, chatId: string, mime = "image/jpeg"): Promise<Ticket> =>
  (await post("/v1/media/upload", who, { chat_id: chatId, name: "a.jpg", mime, size: FILE.length }))
    .body;
const putFile = async ({ url, headers }: Ticket) =>
  (await fetch(url, { method: "PUT", headers, body: FILE })).status;
async function upload(who: Person, chatId: string, mime?: string): Promise<string> {
  const given = await askUpload(who, chatId, mime);
  const put = await putFile(given);
  if (put !== 204) throw new Error(`upload ${put}`);
  return given.key;
}
const image = (key: string, extra: object = {}) =>
  ({ type: "media", kind: "image", key, mime: "image/jpeg", size: 4, ...extra });
const urlStatus = async (who: Person, chatId: string, key: string) =>
  (await get(`/v1/media/url?key=${encodeURIComponent(key)}&chat_id=${chatId}`, who)).status;
const stored = async (key: string) =>
  (await fetch(await storage.createDownloadUrl(key, 60))).status === 200;
/** Files are removed just after the answer, so this waits a little for it. */
async function removed(key: string): Promise<boolean> {
  for (let i = 0; i < 100; i += 1) {
    if (!(await stored(key))) return true;
    await pause(30);
  }
  return false;
}
/** A start of the API looks at the files still waiting. */
async function lookAtFiles(): Promise<void> {
  const app = await buildApp(
    loadEnv({ ...process.env, STORAGE_LOCAL_DIR: resolve(env.STORAGE_LOCAL_DIR) }),
    {},
    { write: () => {} },
  );
  await app.ready();
  await app.close();
}

// =============================================================================

console.log("\nSakina changes\n");

const anna = await register("anna");
const bahrom = await register("bahrom");
const dilya = await register("dilya");
const stranger = await register("stranger");
const annaTablet = await register("anna");

const direct: string = (await post("/v1/chats", anna, { kind: "direct", peer_id: bahrom.id })).body.id;
const group: string = (
  await post("/v1/chats", anna, { kind: "group", title: "Хона", member_ids: [bahrom.id, dilya.id] })
).body.id;

const annaPhone = await connect(anna);
const tablet = await connect(annaTablet);
const bahromPhone = await connect(bahrom);
const dilyaPhone = await connect(dilya);

console.log("changing");

const first = await say(annaPhone, direct, "first");
const second = await say(annaPhone, direct, `secret-${stamp}`, first);
const sentAt = (await atSeq(anna, direct, second)).created_at;
let marks = [bahromPhone.frames.length, tablet.frames.length, annaPhone.frames.length];
await rested(anna);
const changed = await call("PATCH", `/v1/chats/${direct}/messages/${second}`, anna, {
  text: "better words",
});
const heard = await bahromPhone.wait(changedAt(second), marks[0]);
const ownHeard = await tablet.wait(changedAt(second), marks[1]);
const now = await atSeq(bahrom, direct, second);
check(
  "your own text changes in place: same number and time, marked as changed",
  changed.status === 200 && now.payload.text === "better words" &&
    now.payload.reply_to_seq === first && now.edited_at > 0 && now.created_at === sentAt &&
    now.change_seq === 1 && now.deleted_at === null &&
    (await historyOf(bahrom, direct)).length === 2,
  `${changed.status}, change ${now.change_seq}`,
);
await pause(200);
check(
  "both people's other phones are told, with a frame an old app does not act on",
  heard?.d.message.payload.text === "better words" && ownHeard &&
    !bahromPhone.frames.slice(marks[0]).some((f) => f.t === "message") &&
    !annaPhone.frames.slice(marks[2]).some((f) => f.t === "changed"),
);
const words = await sql`select payload::text as p from messages where chat_id = ${direct}`;
check("the earlier words are not kept", words.every((r) => !r.p.includes(`secret-${stamp}`)));

marks = [bahromPhone.frames.length];
const same = await edit(anna, direct, second, "better words");
await pause(200);
check(
  "the same words again change nothing and tell nobody",
  same.status === 200 && (await changeSeqOf(direct)) === 1 &&
    !bahromPhone.frames.slice(marks[0]).some((f) => f.t === "changed"),
);

const notOwn = await edit(bahrom, direct, second, "mine now");
const outside = await edit(stranger, direct, second, "mine now");
const noSuch = await edit(anna, direct, 999, "x");
check(
  "only the author changes it; to somebody outside the chat it does not exist",
  statuses([notOwn, outside, noSuch]) === "403 404 404" &&
    (await atSeq(anna, direct, second)).payload.text === "better words",
  statuses([notOwn, outside, noSuch]),
);

const photo = await upload(anna, direct);
const media = await send(annaPhone, direct, image(photo, { caption: "old caption" }));
const captioned = await edit(anna, direct, media, "new caption");
const bare = await edit(anna, direct, media, "");
const voiceKey = await upload(anna, direct, "audio/ogg");
const voice = await send(annaPhone, direct, { type: "voice", key: voiceKey, duration_ms: 1000 });
const notice = (await historyOf(anna, group)).find((m) => m.payload.type === "system").seq;
const refusedShapes = [
  await edit(anna, direct, voice, "words"),
  await edit(anna, group, notice, "words"),
  await edit(anna, direct, second, ""),
  await edit(anna, direct, second, "\u0000"),
  await edit(anna, direct, second, "x".repeat(4097)),
  await edit(anna, direct, media, "x".repeat(1025)),
];
const mediaNow = await atSeq(anna, direct, media);
check(
  "a caption can be changed and taken off; the file stays as it was",
  captioned.body.message.payload.caption === "new caption" && bare.status === 200 &&
    !("caption" in mediaNow.payload) && mediaNow.payload.key === photo && mediaNow.edited_at > 0,
);
check(
  "nothing else is changed: a voice message, a notice, nothing, too much",
  statuses(refusedShapes) === "400 400 400 400 400 400",
  statuses(refusedShapes),
);

await age(direct, second, 48.5);
const stillInTime = await edit(anna, direct, second, "nearly late");
await age(direct, second, 49.1);
const late = await edit(anna, direct, second, "too late");
const lateSame = await edit(anna, direct, second, "nearly late");
check(
  "words change for 48 hours and an hour's grace, by the server's clock",
  stillInTime.status === 200 &&
    said(late) === "403 too_late it is too late to change this message" &&
    lateSame.status === 200 && (await atSeq(anna, direct, second)).payload.text === "nearly late",
  `${stillInTime.status}, ${said(late)}`,
);

console.log("\nwhere you may no longer write");

await call("PUT", `/v1/blocks/${anna.id}`, bahrom);
const early = await say(annaPhone, group, "in the group");
const blockedEdit = await edit(anna, direct, voice - 1, "still editing");
const blockedSame = await edit(anna, direct, second, "nearly late");
const blockedDelete = await remove(anna, direct, voice, "everyone");
await call("DELETE", `/v1/blocks/${anna.id}`, bahrom);
check(
  "after a block: no change, but deleting still works",
  said(blockedEdit) === "403 forbidden this message cannot be sent" && blockedDelete.status === 200,
  `${said(blockedEdit)}, ${blockedDelete.status}`,
);
check(
  "but a change already made is answered the same when it is sent again",
  blockedSame.status === 200 && blockedSame.body.message.payload.text === "nearly late",
  `${blockedSame.status}`,
);

const parting = await say(dilyaPhone, group, "by dilya");
const parting2 = await say(dilyaPhone, group, "by dilya too");
await call("DELETE", `/v1/chats/${group}/members/${dilya.id}`, dilya);
const goneEdit = await edit(dilya, group, parting, "after leaving");
const goneDelete = await remove(dilya, group, parting, "everyone");
const goneHide = await remove(dilya, group, parting2, "me");
const otherAfter = await remove(dilya, group, early, "everyone");
check(
  "after leaving a group: no change, your own can still be deleted, nothing else is yours",
  goneEdit.status === 403 && goneDelete.status === 200 &&
    statuses([goneHide, otherAfter]) === "404 404",
  `${goneEdit.status} ${goneDelete.status} ${goneHide.status} ${otherAfter.status}`,
);

const channel: string = (
  await post("/v1/chats", anna, { kind: "channel", title: "Ахбор", member_ids: [bahrom.id] })
).body.id;
await post(`/v1/chats/${channel}/role`, anna, { user_id: bahrom.id, role: "admin" });
const post1 = await say(bahromPhone, channel, "a post");
const annaPost = await say(annaPhone, channel, "owner's post");
const ownerOnOthers = [
  await remove(anna, channel, post1, "everyone"),
  await edit(anna, channel, post1, "x"),
  await remove(bahrom, channel, annaPost, "everyone"),
];
const authorEdit = await edit(bahrom, channel, post1, "a better post");
await post(`/v1/chats/${channel}/role`, anna, { user_id: bahrom.id, role: "member" });
const demoted = [await edit(bahrom, channel, post1, "again"), await remove(bahrom, channel, post1, "everyone")];
check(
  "owners and admins cannot change or delete what others wrote",
  statuses(ownerOnOthers) === "403 403 403",
  statuses(ownerOnOthers),
);
check(
  "a channel post's author changes it while they may post, and can always delete it",
  authorEdit.status === 200 && statuses(demoted) === "403 200",
  `${authorEdit.status} ${statuses(demoted)}`,
);

console.log("\ndeleting for everyone");

const room: string = (
  await post("/v1/chats", anna, { kind: "group", title: "Ду", member_ids: [bahrom.id] })
).body.id;
await post(`/v1/chats/${room}/read`, bahrom, { up_to_seq: 1 });
const kept = await say(annaPhone, room, "stays");
const doomed = await say(annaPhone, room, `doomed-${stamp}`, kept);
const answered = await say(bahromPhone, room, "answer", doomed);
const last = await say(annaPhone, room, "very last");
const waitingBefore = (await summaryOf(bahrom, room)).unread;
await age(room, doomed, 24 * 40);
marks = [bahromPhone.frames.length];
const wiped = await remove(anna, room, doomed, "everyone");
const toldGone = await bahromPhone.wait(changedAt(doomed), marks[0]);
const forThem = await atSeq(bahrom, room, doomed);
const dump = await sql`select payload::text as p from messages where chat_id = ${room}`;
check(
  "however old, it goes for everybody: no words kept, the number stays",
  wiped.status === 200 && forThem.deleted_at > 0 && forThem.edited_at === null &&
    forThem.payload.text === GONE && !("reply_to_seq" in forThem.payload) &&
    toldGone?.d.message.deleted_at > 0 && dump.every((r) => !r.p.includes(`doomed-${stamp}`)) &&
    (await historyOf(bahrom, room)).length === 5,
  `${wiped.status}`,
);
check(
  "an app that knows nothing of this is sent no message again",
  !bahromPhone.frames.slice(marks[0]).some((f) => f.t === "message"),
);
check(
  "what answered it still points at its number",
  (await atSeq(bahrom, room, answered)).payload.reply_to_seq === doomed,
);
const again = await remove(anna, room, doomed, "everyone");
const theirs = await remove(anna, room, answered, "everyone");
const system = await remove(anna, room, 1, "everyone");
const unsaid = await call("DELETE", `/v1/chats/${room}/messages/${kept}`, anna);
const editGone = await edit(anna, room, doomed, "back again");
check(
  "twice is once; not another's, not a notice, not without saying for whom",
  again.status === 200 && again.body.message.change_seq === forThem.change_seq &&
    statuses([theirs, system, unsaid, editGone]) === "403 400 400 404",
  statuses([again, theirs, system, unsaid, editGone]),
);
const reportGone = await post("/v1/reports", bahrom, {
  reason: "spam", target: { kind: "message", chat_id: room, seq: doomed },
});
check("there is nothing left of it to report", reportGone.status === 404, `${reportGone.status}`);

await remove(anna, room, last, "everyone");
const afterDelete = await summaryOf(bahrom, room);
check(
  "the chat list shows the message before, and one unread message less for each",
  waitingBefore === 3 && afterDelete.unread === 1 && afterDelete.last_message.seq === answered &&
    afterDelete.last_seq === last,
  `${waitingBefore} -> ${afterDelete.unread}, last ${afterDelete.last_message?.seq}`,
);

console.log("\ndeleting for yourself");

const bahromTablet = await register("bahrom");
const hisTablet = await connect(bahromTablet);
marks = [hisTablet.frames.length, annaPhone.frames.length, bahromPhone.frames.length];
await rested(bahrom);
const hid = await call("DELETE", `/v1/chats/${room}/messages/${kept}?for=me`, bahromTablet);
const ownTold = await bahromPhone.wait(changedAt(kept), marks[2]);
await pause(200);
const mine = await atSeq(bahrom, room, kept);
check(
  "anybody's message can be deleted for yourself, on all your phones",
  hid.status === 200 && hid.body.hide_seq === 1 && ownTold?.d.hide_seq === 1 &&
    ownTold.d.message.deleted_at > 0 && mine.deleted_at > 0 && mine.payload.text === GONE &&
    (await summaryOf(bahrom, room)).hide_seq === 1 &&
    !hisTablet.frames.slice(marks[0]).some((f) => f.t === "changed"),
  `${hid.status}`,
);
const annaSees = await atSeq(anna, room, kept);
check(
  "and nobody else is told or sees a difference",
  annaSees.payload.text === "stays" && annaSees.deleted_at === null &&
    !annaPhone.frames.slice(marks[1]).some((f) => f.t === "changed") &&
    (await summaryOf(anna, room)).hide_seq === 0,
);
const hidAgain = await remove(bahrom, room, kept, "me");
const hidNotice = await remove(bahrom, room, 1, "me");
const hidOutside = await remove(stranger, room, kept, "me");
check(
  "twice is once; a notice too; nothing of a chat you are not in",
  hidAgain.body.hide_seq === 1 && hidNotice.body.hide_seq === 2 && hidOutside.status === 404,
  `${hidAgain.body.hide_seq} ${hidNotice.body.hide_seq} ${hidOutside.status}`,
);
await remove(bahrom, room, answered, "me");
await remove(bahrom, room, answered, "me");
const emptied = await summaryOf(bahrom, room);
check(
  "with all of them gone for one person, their chat list has no last message",
  emptied.last_message === null && emptied.unread === 0 &&
    (await summaryOf(anna, room)).last_message.seq === answered,
  `${emptied.last_message?.seq} ${emptied.unread}`,
);
marks = [bahromPhone.frames.length, annaPhone.frames.length];
await edit(anna, room, kept, "changed after you hid it");
await pause(200);
check(
  "a later change of it does not bring it back to you",
  !bahromPhone.frames.slice(marks[0]).some((f) => f.t === "changed") &&
    (await atSeq(bahrom, room, kept)).payload.text === GONE,
);
hisTablet.close();

console.log("\na phone that was away");

const away: string = (
  await post("/v1/chats", anna, { kind: "group", title: "Сафар", member_ids: [bahrom.id] })
).body.id;
const one = await say(annaPhone, away, "one");
const two = await say(annaPhone, away, "two");
const three = await say(annaPhone, away, "three");
await say(annaPhone, away, "four");
const held = await summaryOf(bahrom, away);
bahromPhone.close();

await edit(anna, away, one, "one, once");
await edit(anna, away, one, "one, twice");
await remove(anna, away, two, "everyone");
await remove(bahrom, away, three, "me");
const five = await say(annaPhone, away, "five");
await edit(anna, away, five, "five, changed");

const back = await connect(bahrom);
const cursor = { chat_id: away, last_seq: held.last_seq };
const counts = { change_seq: held.change_seq, hide_seq: held.hide_seq };
const got = await sync(back, { ...cursor, ...counts });
const byNumber = new Map((got?.changes ?? []).map((m: any) => [m.seq, m]));
check(
  "it gets each changed message once, as it now is, and nothing it did not need",
  seqs(got.changes) === [one, two, three].join() &&
    (byNumber.get(one) as any).payload.text === "one, twice" &&
    (byNumber.get(two) as any).payload.text === GONE && (byNumber.get(three) as any).deleted_at > 0 &&
    seqs(got.messages) === String(five) && got.messages[0].payload.text === "five, changed",
  `changes ${seqs(got?.changes ?? [])}, new ${seqs(got?.messages ?? [])}`,
);
const next = await sync(back, {
  chat_id: away, last_seq: five, change_seq: got.change_seq, hide_seq: got.hide_seq,
});
check(
  "with the numbers it was given, there is nothing more",
  got.change_seq === (await changeSeqOf(away)) && got.hide_seq === 1 && got.more_changes === false &&
    next.changes.length === 0 && next.messages.length === 0 &&
    next.change_seq === got.change_seq && next.hide_seq === got.hide_seq,
);
const oldApp = await sync(back, cursor);
check(
  "a sync without the numbers is answered as before",
  Object.keys(oldApp).sort().join() === "chat_id,has_more,messages" &&
    seqs(oldApp.messages) === String(five),
  Object.keys(oldApp).sort().join(),
);
const fresh = await sync(back, { ...cursor, change_seq: 0, hide_seq: 0 });
check(
  "a phone that never kept the numbers asks from zero and gets the changes alone",
  seqs(fresh.changes) === [one, two, three].join(),
  seqs(fresh.changes),
);
const overHttp = await get(
  `/v1/chats/${away}/changes?change_seq=${held.change_seq}&hide_seq=${held.hide_seq}&up_to_seq=${held.last_seq}`,
  bahrom,
);
const overHttpOutside = await get(`/v1/chats/${away}/changes?change_seq=0&hide_seq=0`, stranger);
check(
  "the same over HTTP, and only for a member",
  seqs(overHttp.body.changes) === [one, two, three].join() &&
    overHttp.body.change_seq === got.change_seq && overHttpOutside.status === 403,
  `${overHttp.status} ${overHttpOutside.status}`,
);
back.close();

// More than one page of each, put in by hand. Number 205 is in both: changed by
// its author, and deleted by the reader for herself.
const long: string = (await post("/v1/chats", anna, { kind: "direct", peer_id: dilya.id })).body.id;
await sql`insert into messages (chat_id, seq, id, client_id, sender_id, type, payload, edited_at, change_seq)
  select ${long}, g, gen_random_uuid(), gen_random_uuid(), ${anna.id}, 'text',
         jsonb_build_object('type', 'text', 'text', 'm' || g),
         case when g <= 205 then now() end, case when g <= 205 then g end
  from generate_series(1, 407) g`;
await sql`update chats set last_seq = 407, change_seq = 205 where id = ${long}`;
await sql`insert into hidden_messages (user_id, chat_id, seq, hide_seq)
  select ${dilya.id}, ${long}, 204 + g, g from generate_series(1, 203) g`;
await sql`update chat_members set hide_seq = 203 where chat_id = ${long} and user_id = ${dilya.id}`;
const paging = await sync(dilyaPhone, { chat_id: long, last_seq: 407, change_seq: 0, hide_seq: 0 });
const rest = await get(
  `/v1/chats/${long}/changes?change_seq=${paging.change_seq}&hide_seq=${paging.hide_seq}`,
  dilya,
);
const allOfIt = [...paging.changes, ...rest.body.changes];
check(
  "a long absence comes in pages: nothing is skipped between them, nothing comes twice",
  paging.changes.length === 400 && paging.change_seq === 200 && paging.hide_seq === 200 &&
    paging.more_changes === true && rest.body.change_seq === 205 && rest.body.hide_seq === 203 &&
    rest.body.more_changes === false && allOfIt.length === 407 &&
    new Set(allOfIt.map((m) => m.seq)).size === 407 &&
    allOfIt.find((m) => m.seq === 205).deleted_at > 0,
  `${paging.changes.length} at ${paging.change_seq}/${paging.hide_seq}, then ${rest.body.changes?.length}`,
);
check(
  "a page holds them in the order they were made",
  allOfIt.filter((m) => m.change_seq && !m.deleted_at)
    .every((m, i, list) => i === 0 || m.change_seq > list[i - 1].change_seq),
);

console.log("\nfiles");

const files: string = (
  await post("/v1/chats", anna, { kind: "group", title: "Расм", member_ids: [dilya.id] })
).body.id;
const [full, thumb] = [await upload(anna, files), await upload(anna, files)];
const picture = await send(annaPhone, files, image(full, { thumb_key: thumb }));
const before = [await urlStatus(dilya, files, full), await urlStatus(dilya, files, thumb)].join();
await remove(anna, files, picture, "everyone");
const after = [await urlStatus(dilya, files, full), await urlStatus(anna, files, thumb)].join();
check(
  "the file of a deleted message and its small copy are gone, address and bytes",
  before === "200,200" && after === "404,404" && (await removed(full)) && (await removed(thumb)),
  `${before} -> ${after}`,
);

const shared = await upload(anna, files);
const use1 = await send(annaPhone, files, image(shared));
const use2 = await send(annaPhone, files, image(shared));
await remove(anna, files, use1, "everyone");
await pause(300);
const whileUsed = (await urlStatus(dilya, files, shared)) === 200 && (await stored(shared));
await remove(anna, files, use2, "everyone");
check(
  "a file another message still shows stays until that one goes too",
  whileUsed && (await removed(shared)),
);

// Both messages of one file, deleted within a few thousandths of a second. Two
// people of their own, so that nobody reaches the ceiling of sending.
const [farid, gulya] = [await register("farid"), await register("gulya")];
const pair: string = (await post("/v1/chats", farid, { kind: "direct", peer_id: gulya.id })).body.id;
const [faridPhone, gulyaPhone] = [await connect(farid), await connect(gulya)];
const twins: string[] = [];
for (let i = 0; i < 20; i += 1) {
  const key = await upload(farid, pair);
  const one = await send(faridPhone, pair, image(key));
  const two = await send(gulyaPhone, pair, image(key));
  await Promise.all([
    remove(farid, pair, one, "everyone"),
    pause(i % 6).then(() => remove(gulya, pair, two, "everyone")),
  ]);
  twins.push(key);
}
await pause(500);
const leftOver = [];
for (const key of twins) {
  if ((await stored(key)) || (await urlStatus(gulya, pair, key)) !== 404) leftOver.push(key);
}
check(
  "nor does it stay when both go at the same moment",
  leftOver.length === 0,
  `${leftOver.length} of ${twins.length} left`,
);

// The address an upload was given lives some minutes longer than its file here.
const ticket = await askUpload(farid, pair);
const firstPut = [await putFile(ticket), await putFile(ticket)].join();
const onceShown = await send(faridPhone, pair, image(ticket.key));
await remove(farid, pair, onceShown, "everyone");
const wentAway = await removed(ticket.key);
const putBack = await putFile(ticket);
check(
  "a deleted file is not uploaded again",
  firstPut === "204,204" && wentAway && putBack === 403 && !(await stored(ticket.key)),
  `${firstPut}, then ${putBack}`,
);
// Put there by hand: a file listed before is removed again.
if (!(storage instanceof LocalStorage)) throw new Error("needs STORAGE_PROVIDER=local");
await storage.put(ticket.key, Readable.from([FILE]), FILE.length);
const cameBack = await stored(ticket.key);
const shownAgain = await send(faridPhone, pair, image(ticket.key));
await remove(farid, pair, shownAgain, "everyone");
check(
  "and one that came back goes with its next message",
  cameBack && (await removed(ticket.key)),
);

// One request for a file must not read a whole chat: 150 000 messages here.
const endless: string = (
  await post("/v1/chats", gulya, { kind: "group", title: "Дароз", member_ids: [farid.id] })
).body.id;
const oldFile = await upload(gulya, endless);
await remove(gulya, endless, await send(gulyaPhone, endless, image(oldFile)), "everyone");
await sql`insert into messages (chat_id, seq, sender_id, client_id, type, payload)
  select ${endless}, n, ${gulya.id}, gen_random_uuid(), 'text', '{"type":"text","text":"ҳа"}'
  from generate_series(100, 150000) as n`;
await sql`analyze messages`;
const timed = async (key: string) => {
  const from = Date.now();
  const answers = await Promise.all(Array.from({ length: 100 }, () => urlStatus(gulya, endless, key)));
  return { ms: Date.now() - from, all: new Set(answers) };
};
const untouched = await upload(gulya, endless);
await timed(untouched);
const [other, dropped] = [await timed(untouched), await timed(oldFile)];
await sql`delete from messages where chat_id = ${endless} and seq >= 100`;
check(
  "in a long chat a deleted file is answered as fast as any other",
  [...other.all].join() === "200" && [...dropped.all].join() === "404" &&
    dropped.ms < 5 * other.ms + 150,
  `${dropped.ms} ms and ${other.ms} ms for 100`,
);

const evidence = await upload(anna, files);
const grave = await upload(anna, files);
const reportedSeq = await send(annaPhone, files, image(evidence, { caption: "reported words" }));
const graveSeq = await send(annaPhone, files, image(grave));
const report = async (seq: number, reason: string) =>
  (await post("/v1/reports", dilya, { reason, target: { kind: "message", chat_id: files, seq } }))
    .status;
const filed = [await report(reportedSeq, "spam"), await report(graveSeq, "child_harm")].join();
await remove(anna, files, reportedSeq, "everyone");
await remove(anna, files, graveSeq, "everyone");
await lookAtFiles();
const rows = await sql`select snapshot::text as s from reports where chat_id = ${files}`;
check(
  "an open report keeps the words and the file, which nobody in the chat can get",
  filed === "201,201" && (await urlStatus(dilya, files, evidence)) === 404 &&
    (await stored(evidence)) && (await stored(grave)) &&
    rows.some((r) => r.s.includes("reported words")),
  filed,
);
await sql`update reports set closed_at = now(), outcome = 'stays' where chat_id = ${files}`;
await lookAtFiles();
check(
  "once closed the file goes; one reported as harm to a child stays",
  !(await stored(evidence)) && (await stored(grave)),
);

// The report has read the message and is not written down yet when the author
// deletes it: the lock holds the one there, and the deletion has to wait for it.
const crossed = await upload(anna, files);
const crossedSeq = await send(annaPhone, files, image(crossed));
let reporting: Promise<number> = Promise.resolve(0);
let deleting: Promise<Answer> | undefined;
await sql.begin(async (tx) => {
  await tx`lock table reports in share mode`;
  reporting = report(crossedSeq, "spam");
  await pause(300);
  deleting = remove(anna, files, crossedSeq, "everyone");
  await pause(500);
});
const crossing = `${await reporting},${(await deleting)?.status}`;
await pause(300);
check(
  "a report and a deletion at the same moment: the report still has its file",
  crossing === "201,200" && (await stored(crossed)),
  crossing,
);

console.log("\nno faster than sending");

const hasty = await register("hasty");
const hastyChat: string = (await post("/v1/chats", hasty, { kind: "direct", peer_id: anna.id })).body.id;
const hastyPhone = await connect(hasty);
const quick = await say(hastyPhone, hastyChat, "quick");
const answers = [];
for (let i = 0; i < env.SEND_RATE_LIMIT; i += 1) {
  answers.push(
    i % 2
      ? await call("PATCH", `/v1/chats/${hastyChat}/messages/${quick}`, hasty, { text: `q${i}` })
      : await call("DELETE", `/v1/chats/${hastyChat}/messages/${quick}?for=me`, hasty),
  );
}
const over = await call("PATCH", `/v1/chats/${hastyChat}/messages/${quick}`, hasty, { text: "over" });
const overDelete = await call("DELETE", `/v1/chats/${hastyChat}/messages/${quick}?for=everyone`, hasty);
check(
  "changes and deletions have the ceiling of sending",
  answers.every((a) => a.status === 200) && statuses([over, overDelete]) === "429 429",
  statuses([over, overDelete]),
);

for (const phone of [annaPhone, tablet, dilyaPhone, faridPhone, gulyaPhone, hastyPhone]) phone.close();
console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
redis.disconnect();
await sql.end();
process.exit(failures === 0 ? 0 : 1);
