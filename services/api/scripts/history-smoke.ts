/**
 * What somebody new to a group is shown of what was written before them.
 *
 *   pnpm test:history
 *
 * Needs api :4000 and gateway :4001, and here the same DATABASE_URL as there.
 *
 * The questions that matter:
 *   - while the owner keeps the past closed, does any of it reach a newcomer, by
 *     any road: the list, the history, a sync, a change, a file, a report?
 *   - does the choice change anything for those who are in already?
 *   - may anybody but the owner make it?
 */
import { randomUUID } from "node:crypto";
import { chatsRepo } from "@sakina/core";
import { createDb } from "@sakina/db";
import WebSocket from "ws";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";
const { db, sql } = createDb(DATABASE_URL, { max: 2 });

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

async function register(label: string): Promise<Person> {
  const identity = { kind: "email", value: `${label}${stamp}@example.com` };
  const deviceId = randomUUID();
  const asked = await call("POST", "/v1/auth/otp/request", undefined, { identity, locale: "ru" });
  const verified = await call("POST", "/v1/auth/otp/verify", undefined, {
    identity,
    code: asked.body.dev_code,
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
const say = (phone: Phone, chatId: string, text: string) => send(phone, chatId, { type: "text", text });

const summaryOf = async (who: Person, chatId: string) =>
  (await call("GET", "/v1/chats", who)).body.chats.find((c: any) => c.id === chatId);
const page = async (who: Person, chatId: string, query = "") =>
  (await call("GET", `/v1/chats/${chatId}/messages?limit=100${query}`, who)).body;
const textsOf = (messages: any[]) =>
  messages.map((m) => (m.payload.type === "text" ? m.payload.text : m.payload.type)).join();
const add = (who: Person, chatId: string, ...people: Person[]) =>
  call("POST", `/v1/chats/${chatId}/members`, who, { user_ids: people.map((p) => p.id) });
const choose = (who: Person, chatId: string, open: boolean) =>
  call("PATCH", `/v1/chats/${chatId}`, who, { new_members_see_history: open });
const sync = async (phone: Phone, cursor: { chat_id: string; [key: string]: unknown }) => {
  const from = phone.frames.length;
  phone.send({ t: "sync", d: { cursors: [cursor] } });
  return (await phone.wait((f) => f.t === "sync" && f.d.chat_id === cursor.chat_id, from))?.d;
};

const FILE = Buffer.from(`file-${stamp}`);
async function sendPhoto(who: Person, phone: Phone, chatId: string) {
  const file = { name: "a.jpg", mime: "image/jpeg", size: FILE.length };
  const keys: string[] = [];
  for (const thumbnail of [false, true]) {
    const ticket = (await call("POST", "/v1/media/upload", who, { chat_id: chatId, ...file, thumbnail })).body;
    await fetch(ticket.url, { method: "PUT", headers: ticket.headers, body: FILE });
    keys.push(ticket.key);
  }
  const [key, thumb] = keys;
  const seq = await send(phone, chatId, {
    type: "media", kind: "image", key, thumb_key: thumb, mime: file.mime, size: file.size,
  });
  return { seq, key: key!, thumb: thumb! };
}
const urlStatus = async (who: Person, chatId: string, key: string) =>
  (await call("GET", `/v1/media/url?key=${encodeURIComponent(key)}&chat_id=${chatId}`, who)).status;

// =============================================================================

console.log("\nSakina: what new members of a group are shown\n");

const [owner, bahrom, dilya, zarina, farid] = (await Promise.all(
  ["owner", "bahrom", "dilya", "zarina", "farid"].map(register),
)) as [Person, Person, Person, Person, Person];
const [ownerPhone, bahromPhone, dilyaPhone] = (await Promise.all(
  [owner, bahrom, dilya].map(connect),
)) as [Phone, Phone, Phone];

const made = (await call("POST", "/v1/chats", owner, {
  kind: "group", title: "Family", member_ids: [bahrom.id],
})).body;
const group: string = made.id;
check(
  "a new group is closed to those who come later, and those who began it see all of it",
  made.new_members_see_history === false && made.history_after_seq === undefined,
);

const first = await say(ownerPhone, group, "one");
await say(bahromPhone, group, "two");
const oldPhoto = await sendPhoto(owner, ownerPhone, group);
const last = await say(ownerPhone, group, "three");

// --- closed ------------------------------------------------------------------

check("any member may add somebody", (await add(bahrom, group, dilya)).status === 200);
await dilyaPhone.wait((f) => f.t === "chat" && f.d.id === group);
const hers = await summaryOf(dilya, group);
check("the chat starts for her after what was written", hers.history_after_seq === last);
check(
  "her list shows the notice of her joining, and that alone waits for her",
  hers.last_message.payload.event === "member_added" && hers.unread === 1,
);
const all = await page(dilya, group);
check("the history begins with her", textsOf(all.messages) === "system" && all.has_more === false);
check(
  "asking from the start or for what is earlier brings nothing more",
  textsOf((await page(dilya, group, "&after_seq=0")).messages) === "system" &&
    (await page(dilya, group, `&before_seq=${last + 1}`)).messages.length === 0,
);

const beforeSync = await sync(dilyaPhone, { chat_id: group, last_seq: 0, change_seq: 0, hide_seq: 0 });
check(
  "nor does a phone that syncs from nothing",
  textsOf(beforeSync.messages) === "system" && beforeSync.changes.length === 0,
);

const edited = await call("PATCH", `/v1/chats/${group}/messages/${first}`, owner, { text: "one!" });
const heard = await bahromPhone.wait((f) => f.t === "changed" && f.d.message.seq === first);
const now = await say(ownerPhone, group, "four");
const live = await dilyaPhone.wait((f) => f.t === "message" && f.d.seq === now);
check("what is written from now on reaches her at once", live !== null);
check(
  "a change of an old message is told to those who have it, not to her",
  edited.status === 200 && heard !== null && !dilyaPhone.frames.some((f) => f.t === "changed"),
);
const later = await sync(dilyaPhone, { chat_id: group, last_seq: now, change_seq: 0, hide_seq: 0 });
const asked = await call("GET", `/v1/chats/${group}/changes?change_seq=0&hide_seq=0`, dilya);
check(
  "also not when her phone asks what changed",
  later.changes.length === 0 && later.change_seq === 1 && asked.body.changes.length === 0,
);

const newPhoto = await sendPhoto(owner, ownerPhone, group);
const files = await Promise.all(
  [oldPhoto.key, oldPhoto.thumb, newPhoto.key, newPhoto.thumb].map((key) => urlStatus(dilya, group, key)),
);
check("an old file has no address for her, a new one has", files.join() === "404,404,200,200", files.join());
check("those who were there still open the old one", (await urlStatus(bahrom, group, oldPhoto.key)) === 200);
await send(ownerPhone, group, {
  type: "media", kind: "image", key: oldPhoto.key, mime: "image/jpeg", size: FILE.length,
});
check("sent again after she came, it opens for her too", (await urlStatus(dilya, group, oldPhoto.key)) === 200);

const old = `/v1/chats/${group}/messages/${first}`;
const report = (seq: number) =>
  call("POST", "/v1/reports", dilya, { reason: "spam", target: { kind: "message", chat_id: group, seq } });
const touched = [
  await call("DELETE", `${old}?for=me`, dilya),
  await call("DELETE", `${old}?for=everyone`, dilya),
  await call("PATCH", old, dilya, { text: "x" }),
  await report(first),
  await report(now),
].map((a) => a.status);
check(
  "to her an old message is not there, to delete, change or report",
  touched.slice(0, 4).join() === "404,404,404,404" && touched[4]! < 300,
  touched.join(),
);

check(
  "a list of who is shown a message leaves her out of the old ones",
  !(await chatsRepo.getMemberIds(db, group, last)).includes(dilya.id) &&
    !(await chatsRepo.getMemberIdsCached(db, group, last)).includes(dilya.id) &&
    (await chatsRepo.getMemberIds(db, group, now)).includes(dilya.id) &&
    (await chatsRepo.getMemberIdsCached(db, group, now)).includes(dilya.id),
);

// --- the choice --------------------------------------------------------------

await call("POST", `/v1/chats/${group}/role`, owner, { user_id: bahrom.id, role: "admin" });
const refused = [await choose(dilya, group, true), await choose(bahrom, group, true)];
check(
  "neither a member nor an admin can open the past",
  refused.every((a) => a.status === 403) &&
    (await summaryOf(owner, group)).new_members_see_history === false,
);
const from = dilyaPhone.frames.length;
const opened = await choose(owner, group, true);
const told = await dilyaPhone.wait(
  (f) => f.t === "chat" && f.d.id === group && f.d.new_members_see_history === true, from,
);
check("the owner can, and everybody in the group is told", opened.body.new_members_see_history && told);
check(
  "it changes nothing for her: she was added while it was closed",
  textsOf((await page(dilya, group)).messages).startsWith("system,four") &&
    told?.d.history_after_seq === last,
);

await add(owner, group, zarina, dilya);
const whole = await page(zarina, group, "&after_seq=0");
check(
  "somebody added while it is open reads it from the start",
  textsOf(whole.messages).startsWith("system,one!,two,media,three,system,four") &&
    (await summaryOf(zarina, group)).history_after_seq === undefined &&
    (await urlStatus(zarina, group, oldPhoto.key)) === 200,
);
check(
  "adding again somebody who is in changes nothing for them",
  (await summaryOf(dilya, group)).history_after_seq === last,
);

await choose(owner, group, false);
check(
  "closing it takes nothing from those who are in",
  textsOf((await page(zarina, group, "&after_seq=0")).messages).startsWith("system,one!"),
);
await call("DELETE", `/v1/chats/${group}/messages/${first}?for=me`, zarina);
await call("DELETE", `/v1/chats/${group}/members/${zarina.id}`, zarina);
const missed = await say(ownerPhone, group, "while she was away");
await add(owner, group, zarina);
check(
  "somebody who left and comes back starts where they come back",
  (await summaryOf(zarina, group)).history_after_seq >= missed &&
    textsOf((await page(zarina, group, "&after_seq=0")).messages) === "system",
);
const hidden = await call("GET", `/v1/chats/${group}/changes?change_seq=0&hide_seq=0`, zarina);
check(
  "nor is the message they had deleted for themselves named to them",
  hidden.body.changes.length === 0 && hidden.body.hide_seq === 1,
);

// --- a channel, and two things at once ---------------------------------------

const channel: string = (await call("POST", "/v1/chats", owner, {
  kind: "channel", title: "News", username: `news_${stamp}`, member_ids: [],
})).body.id;
await say(ownerPhone, channel, "a post");
const joined = (await call("POST", "/v1/chats/join", dilya, { username: `news_${stamp}` })).body;
check(
  "a channel is open to whoever joins it, and has no such choice",
  textsOf((await page(dilya, channel, "&after_seq=0")).messages) === "system,a post" &&
    joined.history_after_seq === undefined && joined.new_members_see_history === undefined &&
    (await choose(owner, channel, false)).status === 400,
);

const faridPhone = await connect(farid);
await add(owner, group, farid);
const notice = await faridPhone.wait((f) => f.t === "message" && f.d.chat_id === group);
await call("DELETE", `/v1/chats/${group}/messages/${notice.d.seq}?for=me`, farid);
const bare = await summaryOf(farid, group);
check(
  "with nothing left of what he may see, his list is empty rather than old",
  bare.last_message === null && bare.unread === 0,
);
// As if he had been added between the writing of a message and its delivery.
let end: number = notice.d.seq;
for (const [what, write] of [
  ["a message", () => say(ownerPhone, group, "crossed")],
  ["a notice", () => call("PATCH", `/v1/chats/${group}`, owner, { title: "Our family" })],
] as const) {
  const crossed = end + 1;
  await sql`update chat_members set history_after_seq = ${crossed}
            where chat_id = ${group} and user_id = ${farid.id}`;
  await write();
  end = await say(ownerPhone, group, "next");
  await faridPhone.wait((f) => f.t === "message" && f.d.seq === end);
  const got = faridPhone.frames.filter(
    (f) => f.t === "message" && f.d.chat_id === group && f.d.seq >= crossed,
  );
  check(
    `${what} written just before he came is not delivered to him, the next one is`,
    end === crossed + 1 && got.map((f) => f.d.seq).join() === `${end}`,
  );
}
await call("DELETE", `/v1/chats/${group}/members/${farid.id}`, farid);

let early = 0;
for (let round = 0; round < 8; round += 1) {
  const seen = faridPhone.frames.length;
  const talk = [ownerPhone, bahromPhone, dilyaPhone].map((phone) => say(phone, group, `r${round}`));
  await Promise.all([...talk, add(owner, group, farid)]);
  const start = (await summaryOf(farid, group)).history_after_seq;
  await pause(60);
  early += faridPhone.frames.slice(seen).filter(
    (f) => f.t === "message" && f.d.chat_id === group && f.d.seq <= start,
  ).length;
  await call("DELETE", `/v1/chats/${group}/members/${farid.id}`, farid);
}
check("added while others write, a phone gets nothing from before it came", early === 0, `${early}`);

for (const phone of [ownerPhone, bahromPhone, dilyaPhone, faridPhone]) phone.close();
console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
await sql.end();
process.exit(failures === 0 ? 0 : 1);
