/**
 * Blocking, reporting, the team's command and the words names may not contain.
 *
 *   pnpm test:safety
 *
 * Needs api :4000 and gateway :4001, and here the same DATABASE_URL, REDIS_URL
 * and JWT_SECRET as there. It reads the database, and for the word list starts
 * an API of its own inside this process, so the running one needs no setting.
 *
 * The questions that matter:
 *   - once a block is saved, is there any way left to reach the person?
 *   - does the one who was blocked see anything different?
 *   - is a report kept as the thing was, and readable by the team alone?
 */
import { execFile } from "node:child_process";
import { randomUUID } from "node:crypto";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { request } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { createDb } from "@sakina/db";
import { Redis } from "ioredis";
import WebSocket from "ws";
import { buildApp } from "../src/app.js";
import { loadEnv } from "../src/env.js";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";
const REDIS_URL = process.env.REDIS_URL ?? "redis://localhost:6379";
const ROOT = fileURLToPath(new URL("../../..", import.meta.url));

const { sql } = createDb(DATABASE_URL, { max: 3 });
const redis = new Redis(REDIS_URL);

let failures = 0;
function check(label: string, condition: unknown, detail = ""): void {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
const stamp = Date.now().toString().slice(-8);

// --- people ------------------------------------------------------------------

interface Person {
  id: string;
  token: string;
  deviceId: string;
  email: string;
  /** Everything this person has been answered and sent, as text. */
  saw: string[];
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
  who?.saw.push(text);
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

/**
 * A request as the installed app sends one with nothing in it: JSON named, a
 * length of zero and no body. `fetch` leaves the length off a DELETE.
 */
function bare(method: string, path: string, who: Person): Promise<Answer> {
  return new Promise((resolve, reject) => {
    const req = request(
      `${API}${path}`,
      {
        method,
        headers: {
          authorization: `Bearer ${who.token}`,
          "content-type": "application/json",
          "content-length": "0",
        },
      },
      (res) => {
        let text = "";
        res.setEncoding("utf8");
        res.on("data", (chunk) => (text += chunk));
        res.on("end", () => {
          who.saw.push(text);
          resolve({ status: res.statusCode!, body: text ? JSON.parse(text) : null });
        });
      },
    );
    req.on("error", reject);
    req.end();
  });
}

const get = (path: string, who: Person) => call("GET", path, who);
const post = (path: string, who: Person, body?: unknown) => call("POST", path, who, body);

/** A sign-in on a new install. The same label again is the same account. */
async function register(label: string): Promise<Person> {
  const email = `${label}${stamp}@example.com`;
  const identity = { kind: "email", value: email };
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
  return {
    id: verified.body.user.id,
    token: verified.body.tokens.access_token,
    deviceId,
    email,
    saw: [],
  };
}

async function named(label: string, extra: Record<string, unknown> = {}): Promise<Person> {
  const who = await register(label);
  const saved = await call("PATCH", "/v1/me", who, { display_name: label, ...extra });
  if (saved.status !== 200) throw new Error(`naming ${label}: ${saved.status}`);
  return who;
}

// --- sockets -----------------------------------------------------------------

interface Phone {
  frames: any[];
  send(frame: unknown): void;
  wait(matches: (f: any) => boolean, from?: number): Promise<any>;
  close(): void;
}

async function connect(who: Person): Promise<Phone> {
  const socket = new WebSocket(GATEWAY);
  const frames: any[] = [];
  socket.on("message", (raw) => {
    const frame = JSON.parse(raw.toString());
    // `ready` is the account as it stands; it is compared over HTTP.
    if (frame.t !== "ready") who.saw.push(raw.toString());
    frames.push(frame);
  });
  await new Promise((resolve, reject) => socket.once("open", resolve).once("error", reject));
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

/** Sends one message and returns the ack or the error that answers it. */
async function write(phone: Phone, chatId: string, text: string) {
  const clientId = randomUUID();
  phone.send({
    t: "send",
    d: { client_id: clientId, chat_id: chatId, payload: { type: "text", text } },
  });
  const answer = await phone.wait(
    (f) => (f.t === "sent" && f.d.client_id === clientId) || (f.t === "error" && f.d.ref === clientId),
  );
  return { clientId, answer };
}

const gotText = (text: string) => (f: any) => f.t === "message" && f.d.payload.text === text;
const typingIn = (chatId: string) => (f: any) => f.t === "typing" && f.d.chat_id === chatId;

// --- shared reading ----------------------------------------------------------

const summaryOf = async (who: Person, chatId: string) =>
  (await get("/v1/chats", who)).body.chats.find((c: any) => c.id === chatId);
const open = (who: Person, peerId: string) =>
  post("/v1/chats", who, { kind: "direct", peer_id: peerId });
const block = (who: Person, id: string) => call("PUT", `/v1/blocks/${id}`, who);
const unblock = (who: Person, id: string) => call("DELETE", `/v1/blocks/${id}`, who);
const ticket = (who: Person, chatId: string) =>
  post("/v1/media/upload", who, { chat_id: chatId, name: "a.jpg", mime: "image/jpeg", size: 100 });

const count = async (query: PromiseLike<any[]>): Promise<number> => (await query)[0]!.n;
const messagesIn = (chatId: string) =>
  count(sql`select count(*)::int as n from messages where chat_id = ${chatId}`);
const roomsOf = (who: Person) =>
  count(sql`select count(*)::int as n from chats where created_by = ${who.id}`);

/** A time read by hand comes back as text. */
const time = (value: string) => new Date(value).getTime();
const keys = (object: object) => Object.keys(object ?? {}).sort().join(",");
const statuses = (answers: Answer[]) => answers.map((a) => a.status).join(" ");
const said = (a: Answer) => `${a.status} ${a.body?.error?.code} ${a.body?.error?.message}`;

// =============================================================================

console.log("\nSakina safety\n");

const bina = await named("bina", { about: "Дӯзанда", username: `bina_${stamp}` });
const dil = await named("dil");
const xurshed = await named("xurshed");
const yusuf = await named("yusuf");
const binaTablet = await register("bina");

const chatId: string = (await open(dil, bina.id)).body.id;
const sharedId: string = (
  await post("/v1/chats", dil, { kind: "group", title: "Шаршара", member_ids: [bina.id] })
).body.id;

const binaPhone = await connect(bina);
const tablet = await connect(binaTablet);
const dilPhone = await connect(dil);

await write(dilPhone, chatId, "салом");
await write(binaPhone, chatId, "ва алейкум");

const link = (await get("/v1/me/link", bina)).body.token;
/** What `dil` is told about `bina`: her card three ways, and their chat. */
async function view(): Promise<string> {
  const answers = [
    await get(`/v1/people/${bina.id}`, dil),
    await get(`/v1/names/bina_${stamp}`, dil),
    await get(`/v1/links/${link}`, dil),
  ];
  return JSON.stringify([...answers.map((a) => [a.status, a.body]), await summaryOf(dil, chatId)]);
}
const before = await view();

dilPhone.send({ t: "typing", d: { chat_id: chatId } });
const typedBefore = await binaPhone.wait(typingIn(chatId));
let dilTypedAt = Date.now();
check(
  "before a block: a ticket, and typing is passed on",
  typedBefore && (await ticket(dil, chatId)).status === 201,
);

// ---------------------------------------------------------------------------
console.log("\nblocking");

const lists = async (who: Person, id: string): Promise<boolean> =>
  (await get("/v1/blocks", who)).body.blocks.some((b: any) => b.user.id === id);
const emptyBlock = await bare("PUT", `/v1/blocks/${yusuf.id}`, xurshed);
const listedAfter = await lists(xurshed, yusuf.id);
const emptyUnblock = await bare("DELETE", `/v1/blocks/${yusuf.id}`, xurshed);
const listedStill = await lists(xurshed, yusuf.id);
check(
  "block and unblock work as the app sends them, JSON named and nothing in it",
  statuses([emptyBlock, emptyUnblock]) === "204 204" && listedAfter && !listedStill,
  statuses([emptyBlock, emptyUnblock]),
);
const emptyReport = await bare("POST", "/v1/reports", xurshed);
check(
  "a route that needs a body is still 400 without one",
  emptyReport.status === 400,
  `${emptyReport.status}`,
);

const tabletMark = tablet.frames.length;
const dilMark = dilPhone.frames.length;
const blockedNow = await block(bina, dil.id);
const told = await tablet.wait((f) => f.t === "chat" && f.d.id === chatId, tabletMark);
await pause(200);
check(
  "a block answers 204, and the blocker's other device gets the chat with blocked",
  blockedNow.status === 204 && told?.d.blocked === true,
  `status ${blockedNow.status}, blocked ${told?.d.blocked}`,
);
check("the person blocked is sent nothing", dilPhone.frames.length === dilMark);

const again = await block(bina, dil.id);
const bad = [
  await block(bina, bina.id),
  await unblock(bina, bina.id.toUpperCase()),
  await block(bina, randomUUID()),
  await unblock(bina, randomUUID()),
];
check(
  "blocking twice is the same; yourself is 400 and an unknown id 404",
  again.status === 204 && statuses(bad) === "400 400 404 404",
  `${again.status}, ${statuses(bad)}`,
);

// ---------------------------------------------------------------------------
console.log("\nwhat a block stops");

const messagesBefore = await messagesIn(chatId);
const binaMark = binaPhone.frames.length;
const fromBlocked = await write(dilPhone, chatId, "after the block");
const fromBlocker = await write(binaPhone, chatId, "after my block");
await pause(200);
const refusedSend = (r: { answer: any }) =>
  r.answer?.t === "error" &&
  r.answer.d.code === "forbidden" &&
  r.answer.d.message === "this message cannot be sent";
check(
  "writing in their chat is refused to both, with the number of the message",
  refusedSend(fromBlocked) && refusedSend(fromBlocker),
  `${fromBlocked.answer?.d.message ?? fromBlocked.answer?.t} | ${fromBlocker.answer?.d.message ?? fromBlocker.answer?.t}`,
);
check(
  "nothing is stored or delivered",
  (await messagesIn(chatId)) === messagesBefore &&
    !binaPhone.frames.slice(binaMark).some(gotText("after the block")) &&
    !dilPhone.frames.slice(dilMark).some(gotText("after my block")),
);

const tickets = [await ticket(dil, chatId), await ticket(bina, chatId)];
check(
  "no upload ticket for it, for either",
  statuses(tickets) === "403 403" &&
    tickets.every((t) => t.body.error.message === "this message cannot be sent"),
  statuses(tickets),
);

await pause(Math.max(0, dilTypedAt + 2100 - Date.now()));
const marks = [binaPhone.frames.length, dilPhone.frames.length];
dilPhone.send({ t: "typing", d: { chat_id: chatId } });
binaPhone.send({ t: "typing", d: { chat_id: chatId } });
dilTypedAt = Date.now();
await pause(600);
check(
  "typing is not passed on between the two",
  !binaPhone.frames.slice(marks[0]).some(typingIn(chatId)) &&
    !dilPhone.frames.slice(marks[1]).some(typingIn(chatId)),
);

const reopened = [await open(dil, bina.id), await open(bina, dil.id)];
check(
  "the chat that exists is still opened by both, and only the blocker's says blocked",
  reopened.every((r) => r.body.id === chatId) &&
    !("blocked" in reopened[0]!.body) &&
    reopened[1]!.body.blocked === true,
  statuses(reopened),
);

const elsewhere = await Promise.all(
  [dil, bina].map(async (who, i) => {
    const phone = i ? binaPhone : dilPhone;
    const other: string = (await open(who, xurshed.id)).body.id;
    const sent = await write(phone, other, "to someone else");
    return sent.answer?.t === "sent" && (await ticket(who, other)).status === 201;
  }),
);
check("each of them still writes to everybody else", elsewhere.every(Boolean));

// ---------------------------------------------------------------------------
console.log("\nwhat a block leaves as it was");

const after = await view();
check(
  "the blocked person's cards and chat are what they were, can_post included",
  after === before && (await summaryOf(dil, chatId)).can_post === true,
);
const blockerCards = [
  await get(`/v1/people/${dil.id}`, bina),
  await get(`/v1/links/${(await get("/v1/me/link", dil)).body.token}`, bina),
];
check(
  "the blocker's card of them says blocked",
  blockerCards[0]!.body.blocked === true && blockerCards[1]!.body.user?.blocked === true,
  statuses(blockerCards),
);

const inGroup = [binaPhone.frames.length, dilPhone.frames.length];
await write(dilPhone, sharedId, "in the group, one");
await write(binaPhone, sharedId, "in the group, two");
check(
  "in a group both share, both still arrive to both",
  (await binaPhone.wait(gotText("in the group, one"), inGroup[0])) &&
    (await dilPhone.wait(gotText("in the group, two"), inGroup[1])),
);
const readMark = dilPhone.frames.length;
binaPhone.send({ t: "read", d: { chat_id: chatId, up_to_seq: 2 } });
check(
  "read marks still travel",
  await dilPhone.wait((f) => f.t === "read" && f.d.chat_id === chatId, readMark),
);

// ---------------------------------------------------------------------------
console.log("\na new chat");

const sam = await register("sam");
const samBlocked = await block(bina, sam.id);
const attempts = [
  await open(sam, bina.id),
  await open(sam, bina.id.toUpperCase()),
  await open(bina, sam.id),
];
check(
  "a stranger can be blocked, and then no chat is started from either side",
  samBlocked.status === 204 &&
    said(attempts[0]!) === "403 forbidden this chat cannot be started" &&
    said(attempts[1]!) === said(attempts[0]!) &&
    said(attempts[2]!) === "403 forbidden unblock this person first" &&
    (await count(sql`select count(*)::int as n from chat_members where user_id = ${sam.id}`)) === 0,
  attempts.map(said).join(" | "),
);

const samCard = await get(`/v1/people/${sam.id}`, bina);
const binaToSam = await get(`/v1/people/${bina.id}`, sam);
check(
  "the page of a blocked stranger opens for the blocker, and hers not for them",
  samCard.status === 200 && samCard.body.blocked === true && binaToSam.status === 404,
  `${samCard.status} ${binaToSam.status}`,
);

const tom = await register("tom");
const pair = [bina.id, tom.id].sort().join(":");
let settled = false;
let waited = false;
let locked: Promise<Answer> | undefined;
await sql.begin(async (tx) => {
  await tx`select pg_advisory_xact_lock(hashtextextended(${pair}, 0))`;
  locked = block(bina, tom.id).finally(() => (settled = true));
  await pause(500);
  waited = !settled;
});
check(
  "a block takes its turn with the opening of a chat between the two",
  waited && (await locked!).status === 204,
);

// ---------------------------------------------------------------------------
console.log("\nbeing added");

const zarina = await named("zarina");
const firuz = await named("firuz");
const addedMark = [binaPhone.frames.length, tablet.frames.length];

const made = await post("/v1/chats", dil, {
  kind: "group",
  title: "Три",
  member_ids: [xurshed.id, yusuf.id, bina.id],
});
const madeMembers = await get(`/v1/chats/${made.body.id}/members`, dil);
check(
  "a new group leaves out the one who blocked, and says only who",
  made.status === 201 &&
    JSON.stringify(made.body.refused) === JSON.stringify([bina.id]) &&
    made.body.member_count === 3 &&
    !madeMembers.body.members.some((m: any) => m.id === bina.id),
  `status ${made.status}, ${made.body.member_count} members`,
);

const channel = await post("/v1/chats", dil, {
  kind: "channel",
  title: "Канал",
  member_ids: [bina.id.toUpperCase(), xurshed.id],
});
check(
  "so does a new channel",
  channel.status === 201 &&
    JSON.stringify(channel.body.refused) === JSON.stringify([bina.id]) &&
    channel.body.member_count === 2,
  `status ${channel.status}, ${channel.body.member_count} members`,
);

const roomsBefore = await roomsOf(dil);
const alone = await post("/v1/chats", dil, { kind: "group", title: "Ду", member_ids: [bina.id] });
check(
  "a group with nobody left is not created",
  said(alone) === "403 forbidden nobody could be added" && (await roomsOf(dil)) === roomsBefore,
  said(alone),
);

const add = (who: Person, room: string, ids: string[]) =>
  post(`/v1/chats/${room}/members`, who, { user_ids: ids });
const three = await add(dil, made.body.id, [zarina.id, firuz.id, bina.id.toUpperCase()]);
const notice = await sql`select payload from messages
                          where chat_id = ${made.body.id} order by seq desc limit 1`;
check(
  "adding three, one of whom blocked you, adds two, and the notice counts two",
  three.status === 200 &&
    [...three.body.added].sort().join() === [zarina.id, firuz.id].sort().join() &&
    JSON.stringify(three.body.refused) === JSON.stringify([bina.id]) &&
    notice[0]!.payload.meta.count === "2",
  `added ${three.body.added?.length}, count ${notice[0]!.payload.meta?.count}`,
);
const lines = await messagesIn(made.body.id);
const only = [
  await add(dil, made.body.id, [bina.id]),
  await add(dil, channel.body.id, [bina.id]),
];
check(
  "adding only them adds nobody to a group or a channel, and writes no notice",
  only.every((r) => r.body.added.length === 0 && r.body.refused?.[0] === bina.id) &&
    (await messagesIn(made.body.id)) === lines &&
    (await count(sql`select count(*)::int as n from chat_members
                      where user_id = ${bina.id} and chat_id in ${sql([made.body.id, channel.body.id])}`)) === 0,
);
await pause(300);
const rooms = [made.body.id, channel.body.id];
check(
  "the one left out is sent nothing about these rooms",
  ![...binaPhone.frames.slice(addedMark[0]), ...tablet.frames.slice(addedMark[1])].some(
    (f) => rooms.includes(f.d.id) || rooms.includes(f.d.chat_id),
  ),
);
const already = await add(dil, sharedId, [bina.id]);
check(
  "someone already in the room is not named as refused",
  already.status === 200 && already.body.added.length === 0 && !("refused" in already.body),
  JSON.stringify(already.body),
);
const hers = await post("/v1/chats", bina, { kind: "group", title: "Ҳама", member_ids: [dil.id] });
const byOthers = await post("/v1/chats", xurshed, {
  kind: "group",
  title: "Боз",
  member_ids: [bina.id, dil.id],
});
check(
  "the blocker can add them, and anyone else can add the blocker",
  hers.body.member_count === 2 && byOthers.body.member_count === 3 && !("refused" in byOthers.body),
);

// ---------------------------------------------------------------------------
console.log("\nthe block list");

await sql`update users set display_name = ${sam.email}, name_set_at = null where id = ${sam.id}`;
const list = await get("/v1/blocks", bina);
check(
  "newest first, with name, @name, id and time only",
  list.status === 200 &&
    list.body.total === 3 &&
    list.body.blocks.map((b: any) => b.user.id).join() === [tom.id, sam.id, dil.id].join() &&
    list.body.blocks.every(
      (b: any) =>
        keys(b) === "blocked_at,user" &&
        keys(b.user) === "display_name,id,username" &&
        Number.isInteger(b.blocked_at),
    ) &&
    list.body.blocks[1].user.display_name === "",
  `total ${list.body.total}`,
);
// Taken before the blocked person asks for their own list, which is named for what it holds.
const worded = dil.saw.filter((text) => /block/i.test(text));
const answered = dil.saw.length;
const page = await get("/v1/blocks?limit=1&offset=1", bina);
const tooMany = await get("/v1/blocks?limit=201", bina);
const theirs = await get("/v1/blocks", dil);
check(
  "a page at a time, up to 200, and only your own",
  page.body.blocks.length === 1 &&
    page.body.blocks[0].user.id === sam.id &&
    page.body.total === 3 &&
    tooMany.status === 400 &&
    theirs.body.total === 0,
);

check(
  "nothing the blocked person was answered or sent speaks of a block",
  answered > 10 && worded.length === 0,
  `${answered} answers and frames${worded.length ? `; first: ${worded[0]!.slice(0, 120)}` : ""}`,
);

// ---------------------------------------------------------------------------
console.log("\nunblocking");

const unblockMark = tablet.frames.length;
const lifted = [await unblock(bina, dil.id), await unblock(bina, dil.id)];
const toldAgain = await tablet.wait((f) => f.t === "chat" && f.d.id === chatId, unblockMark);
check(
  "unblocking twice is 204, and the other device gets the chat without blocked",
  statuses(lifted) === "204 204" && toldAgain && !toldAgain.d.blocked &&
    !(await summaryOf(bina, chatId)).blocked,
  statuses(lifted),
);
const back = [binaPhone.frames.length, dilPhone.frames.length];
const toBina = await write(dilPhone, chatId, "again, one");
const toDil = await write(binaPhone, chatId, "again, two");
check(
  "writing works again both ways, and tickets with it",
  toBina.answer?.t === "sent" &&
    toDil.answer?.t === "sent" &&
    (await binaPhone.wait(gotText("again, one"), back[0])) &&
    (await dilPhone.wait(gotText("again, two"), back[1])) &&
    statuses([await ticket(dil, chatId), await ticket(bina, chatId)]) === "201 201",
);
await pause(Math.max(0, dilTypedAt + 2100 - Date.now()));
const typedMark = binaPhone.frames.length;
dilPhone.send({ t: "typing", d: { chat_id: chatId } });
check("and typing", await binaPhone.wait(typingIn(chatId), typedMark));
await unblock(bina, sam.id);
const nowOpens = await open(sam, bina.id);
check("a stranger unblocked can start a chat", nowOpens.status === 201, `${nowOpens.status}`);
for (const phone of [binaPhone, tablet, dilPhone]) phone.close();

const restless = await register("restless");
const changes: number[] = [];
for (let i = 0; i < 120; i += 1) {
  changes.push((await (i % 2 ? unblock : block)(restless, tom.id)).status);
}
const past = [await block(restless, tom.id), await unblock(restless, tom.id)];
check(
  "120 changes an hour",
  changes.every((s) => s === 204) && statuses(past) === "429 429",
  statuses(past),
);

// ---------------------------------------------------------------------------
console.log("\nreporting");

const report = (who: Person, target: object, reason = "spam") =>
  post("/v1/reports", who, { reason, target });
const person = (id: string) => ({ kind: "user", id });
const room = (id: string) => ({ kind: "chat", id });
const line = (chat: string, seq: number) => ({ kind: "message", chat_id: chat, seq });
const rowsBy = (who: Person) =>
  count(sql`select count(*)::int as n from reports where reporter_id = ${who.id}`);
const rowFor = async (who: Person, subjectId: string): Promise<any> =>
  (await sql`select * from reports where reporter_id = ${who.id} and subject_id = ${subjectId}`)[0];

const nodir = await named("nodir", { about: "Selling things", username: `nodir_${stamp}` });
const one = await named("one");
const reasons = ["spam", "fraud", "abuse", "other", "sexual", "child_harm"];
const others: Person[] = [];
for (let i = 0; i < reasons.length; i += 1) others.push(await register(`other${i}n`));
const accepted: Answer[] = [];
for (const [i, reason] of reasons.entries()) {
  accepted.push(await report(one, person(others[i]!.id), reason));
}
const unknownReason = await report(one, person(nodir.id), "boring");
check(
  "each of the six reasons is accepted, and no other",
  accepted.every((r) => r.status === 201 && JSON.stringify(r.body) === '{"received":true}') &&
    unknownReason.status === 400,
  `${statuses(accepted)}, then ${unknownReason.status}`,
);

const repeat = await report(one, person(others[0]!.id));
check(
  "the same thing again is 200 with the same body, and still one row",
  repeat.status === 200 && JSON.stringify(repeat.body) === '{"received":true}' &&
    (await rowsBy(one)) === 6,
  `status ${repeat.status}`,
);

const two = await register("two");
const atOnce = await Promise.all(Array.from({ length: 10 }, () => report(two, person(nodir.id))));
check(
  "ten identical reports at once keep one",
  atOnce.filter((r) => r.status === 201).length === 1 &&
    atOnce.filter((r) => r.status === 200).length === 9 &&
    (await rowsBy(two)) === 1,
  statuses(atOnce),
);
const graver = await report(two, person(nodir.id), "child_harm");
check(
  "the same thing for another reason is a report of its own",
  graver.status === 201 && (await rowsBy(two)) === 2,
  `status ${graver.status}`,
);

const eve = await named("eve");
const chat: string = (await open(eve, nodir.id)).body.id;
const evePhone = await connect(eve);
const nodirPhone = await connect(nodir);
const rude = "line one\u001b[31m red\u009b2J \u202etxet\nline two";
const theirSeq = (await write(nodirPhone, chat, rude)).answer.d.seq;
const mySeq = (await write(evePhone, chat, "my own words")).answer.d.seq;

const group = await post("/v1/chats", nodir, {
  kind: "group", title: "Бозор", description: "Фурӯш", member_ids: [eve.id],
});
const notIn = await post("/v1/chats", nodir, {
  kind: "group", title: "Пӯшида", member_ids: [one.id],
});
const closedChannel = await post("/v1/chats", nodir, { kind: "channel", title: "Танҳо мо" });
const openChannel = await post("/v1/chats", nodir, {
  kind: "channel", title: "Эълонҳо", username: `elon_${stamp}`,
});
await pause(200);
const nodirMark = nodirPhone.frames.length;

const hidden = [
  await report(eve, person(randomUUID())),
  await report(eve, room(randomUUID())),
  await report(eve, room(notIn.body.id)),
  await report(eve, room(closedChannel.body.id)),
  await report(eve, room(sharedId)),
  await report(eve, line(notIn.body.id, 1)),
  await report(eve, line(chat, 999)),
  await report(eve, room((await open(one, two.id)).body.id)),
];
check(
  "what you cannot see is 404, all alike",
  hidden.every((r) => said(r) === "404 not_found not found"),
  statuses(hidden),
);
const wrong = [
  await report(eve, person(eve.id)),
  await report(eve, line(chat, mySeq)),
  await report(eve, line(group.body.id, 1)),
  await report(eve, room(chat)),
];
check(
  "yourself, your own message, a server notice and a direct chat as a room are 400",
  statuses(wrong) === "400 400 400 400",
  statuses(wrong),
);

const seen = [
  await report(eve, line(chat, theirSeq), "abuse"),
  await report(eve, person(nodir.id), "fraud"),
  await report(eve, room(group.body.id)),
  await report(eve, room(openChannel.body.id)),
];
check(
  "a message, a person, a group you are in and an open channel can be reported",
  statuses(seen) === "201 201 201 201",
  statuses(seen),
);
await pause(300);
check("the reported side is told nothing", nodirPhone.frames.length === nodirMark);

const messageRow = (await sql`select * from messages where chat_id = ${chat} and seq = ${theirSeq}`)[0]!;
const keptMessage = await rowFor(eve, messageRow.id);
check(
  "a message is kept with its payload, sender, time and chat",
  keptMessage?.snapshot.payload.text === rude &&
    keptMessage.snapshot.sender_id === nodir.id &&
    keptMessage.snapshot.created_at === time(messageRow.created_at) &&
    keptMessage.snapshot.chat_kind === "direct" &&
    keptMessage.snapshot.chat_title === null &&
    keptMessage.chat_id === chat && Number(keptMessage.seq) === theirSeq,
);

const keptPerson = await rowFor(eve, nodir.id);
const keptRoom = await rowFor(eve, group.body.id);
await call("PATCH", "/v1/me", nodir, {
  display_name: "Someone else", about: "Nothing", username: null,
});
await call("PATCH", `/v1/chats/${group.body.id}`, nodir, { title: "Other", description: null });
const laterPerson = await rowFor(eve, nodir.id);
const laterRoom = await rowFor(eve, group.body.id);
check(
  "a person and a room are kept as they were, whatever changes later",
  JSON.stringify(laterPerson.snapshot) === JSON.stringify(keptPerson.snapshot) &&
    keys(laterPerson.snapshot) === "about,display_name,username" &&
    laterPerson.snapshot.display_name === "nodir" &&
    laterPerson.snapshot.username === `nodir_${stamp}` &&
    JSON.stringify(laterRoom.snapshot) === JSON.stringify(keptRoom.snapshot) &&
    keys(laterRoom.snapshot) === "description,kind,title,username" &&
    laterRoom.snapshot.title === "Бозор",
);

await report(eve, person(sam.id));
const unnamed = await rowFor(eve, sam.id);
const snapshots = await sql`select snapshot::text as s from reports`;
check(
  "no email address is in what is kept, not even from an old stored name",
  unnamed.snapshot.display_name === "" && snapshots.every((r) => !r.s.includes("@example.com")),
);

const eager = await register("eager");
const hour: number[] = [];
for (let i = 0; i < 20; i += 1) hour.push((await report(eager, person(nodir.id))).status);
const overHour = await report(eager, person(one.id));
check(
  "twenty reports an hour",
  hour.every((s) => s === 200 || s === 201) && overHour.status === 429 && (await rowsBy(eager)) === 1,
  `${overHour.status}`,
);
const tireless = await register("tireless");
await redis.set(`sakina:limit:report:day:${tireless.id}`, 49, "EX", 600);
const lastOfDay = await report(tireless, person(nodir.id));
const overDay = await report(tireless, person(one.id));
check("and fifty a day", lastOfDay.status === 201 && overDay.status === 429,
  `${lastOfDay.status} ${overDay.status}`);
evePhone.close();
nodirPhone.close();

// ---------------------------------------------------------------------------
console.log("\nthe team's command");

/** `pnpm reports …`, as somebody on the team runs it. */
function reports(...args: string[]): Promise<{ code: number; out: string }> {
  return new Promise((resolve) => {
    execFile(
      "pnpm",
      ["-s", "reports", ...args],
      { cwd: ROOT, env: { ...process.env, DATABASE_URL }, timeout: 20_000, maxBuffer: 8 << 20 },
      (err, stdout, stderr) =>
        resolve({ code: err ? Number((err as any).code ?? 1) : 0, out: stdout + stderr }),
    );
  });
}

const older = await rowFor(one, others[0]!.id);
const newer = await rowFor(one, others[1]!.id);
const harm = await rowFor(one, others[5]!.id);
for (const [row, days] of [[older, 3000], [newer, 2000], [harm, 1]] as const) {
  await sql`update reports set created_at = now() - make_interval(days => ${days}) where id = ${row.id}`;
}
const listed = await reports("list");
const rowsListed = listed.out.split("\n").filter((l) => /^[0-9a-f]{8}-/.test(l));
const at = (row: any) => rowsListed.findIndex((l) => l.startsWith(row.id));
const lastHarm = rowsListed.map((l) => l.includes(" child_harm ")).lastIndexOf(true);
const firstOther = rowsListed.findIndex((l) => !l.includes(" child_harm "));
check(
  "harm to a child comes first, then the oldest",
  listed.code === 0 && lastHarm < firstOther && at(harm) >= 0 && at(harm) < firstOther &&
    at(older) === firstOther && at(newer) === firstOther + 1,
  `places ${at(harm)}, ${at(older)}, ${at(newer)}`,
);
const aboutNodir = rowsListed.find((l) => l.startsWith(keptPerson.id)) ?? "";
check(
  "each line has age, reason, kind and how many people reported it",
  rowsListed[at(older)]?.includes("3000d") && aboutNodir.includes(" fraud ") &&
    aboutNodir.includes(" user ") && aboutNodir.includes("reported by 4") &&
    rowsListed[at(older)]?.includes("reported by 1"),
  aboutNodir.replace(/^\S+\s+/, ""),
);

const shown = await reports("show", keptMessage.id);
check(
  "show prints the snapshot and the ids to act on",
  shown.code === 0 && shown.out.includes("line one") && shown.out.includes("line two") &&
    [nodir.id, eve.id, chat, messageRow.id].every((id) => shown.out.includes(id)),
);
const unfit = /[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/;
check("with control characters taken out of what people wrote", !unfit.test(shown.out));
const shownRoom = await reports("show", keptRoom.id);
check("a room comes with its owner", shownRoom.out.includes(`owner id    ${nodir.id}`));

const closing = await reports("close", older.id, "--by", "Manizha", "--note", "warned the sender");
const closedRow = await rowFor(one, others[0]!.id);
const openNow = await reports("list");
const everything = await reports("list", "--all");
check(
  "close records who, when and the note, and it leaves the open list",
  closing.code === 0 && closedRow.closed_at !== null && closedRow.closed_by === "Manizha" &&
    closedRow.close_note === "warned the sender" && !openNow.out.includes(older.id) &&
    everything.out.includes(older.id),
);
const twice = await reports("close", older.id, "--by", "Other", "--note", "again");
const stillRow = await rowFor(one, others[0]!.id);
check(
  "closing twice says so and changes nothing",
  twice.code === 0 && twice.out.includes("already closed") && stillRow.closed_by === "Manizha" &&
    stillRow.closed_at === closedRow.closed_at,
);
const unknownId = await reports("close", randomUUID(), "--by", "a", "--note", "b");
const unknownShown = await reports("show", "nothing");
const unsigned = await reports("close", newer.id, "--note", "no name");
const flagForName = await reports("close", newer.id, "--by", "--note", "no name");
check(
  "an unknown id, or a close without a name, exits non-zero",
  unknownId.code !== 0 && unknownShown.code !== 0 && unsigned.code !== 0 &&
    flagForName.code !== 0 && flagForName.out.includes("usage:") &&
    (await rowFor(one, others[1]!.id)).closed_at === null,
  `${unknownId.code} ${unknownShown.code} ${unsigned.code} ${flagForName.code}`,
);
const afterClose = await report(one, person(others[0]!.id));
const listedAgain = await reports("list");
const [newRow] = await sql`select id from reports
  where reporter_id = ${one.id} and subject_id = ${others[0]!.id} and closed_at is null`;
check(
  "after it was closed the same report is new, and the closed one stays as it was",
  afterClose.status === 201 && (await rowsBy(one)) === 7 && newRow &&
    listedAgain.out.includes(newRow.id) && !listedAgain.out.includes(older.id),
  `${afterClose.status}`,
);

// ---------------------------------------------------------------------------
console.log("\nwords names may not contain");

// Made up, so that nothing real is in the repository.
const word = `zzq${stamp}`;
const [left, right] = [`vrak${stamp}`, `tol${stamp}`];

const early = await register("early");
const savedEarly = await call("PATCH", "/v1/me", early, {
  display_name: word, username: `${word}_early`,
});
const earlyChannel = await post("/v1/chats", early, {
  kind: "channel", title: `Old ${word}`, username: `old_${stamp}`,
});
check("with no list, nothing is refused",
  savedEarly.status === 200 && earlyChannel.status === 201,
  `${savedEarly.status} ${earlyChannel.status}`);

const dir = await mkdtemp(join(tmpdir(), "sakina-words-"));
const file = join(dir, "words.txt");
await writeFile(file, `# made-up words\n${word.toUpperCase()}\n\n${left} ${right}  # a phrase\n`);
const log: string[] = [];
const app = await buildApp(
  loadEnv({ ...process.env, NODE_ENV: "development", BLOCKED_WORDS_FILE: file }),
  {},
  { write: (chunk) => log.push(chunk) },
);

async function inner(method: "GET" | "POST" | "PATCH", url: string, who: Person, body?: object) {
  const res = await app.inject({
    method,
    url,
    headers: { authorization: `Bearer ${who.token}` },
    ...(body ? { payload: body } : {}),
  });
  return { status: res.statusCode, body: res.body ? JSON.parse(res.body) : null };
}

const writer = await register("writer");
const name = (display_name: string, about?: string) =>
  inner("PATCH", "/v1/me", writer, { display_name, ...(about ? { about } : {}) });
const myself = async () => (await get("/v1/me", writer)).body.user;

/** The same letters in their full-width forms. */
const wide = [...word].map((c) => String.fromCodePoint(c.codePointAt(0)! + 0xfee0)).join("");
await name("Writer");
const refused = [];
/** With a mark that draws nothing between its letters. */
const parted = `${word.slice(0, 3)}\ufff9${word.slice(3)}`;
for (const value of [word, `Анна ${word.toUpperCase()}`, `a_${word}`, `x.${word}!`, wide, parted,
  `${left}_${right}`, `O ${left} - ${right} O`]) {
  refused.push(await name(value, "changed"));
}
check(
  "a listed word or phrase is refused in a name, and nothing else is saved",
  refused.every((r) => said(r) === "400 bad_request this name cannot be used") &&
    (await myself()).display_name === "Writer" && (await myself()).about === null,
  statuses(refused),
);
const passing = [];
for (const value of [`${word}son`, `x${word}`, `${right} ${left}`, left]) {
  passing.push(await name(value));
}
passing.push(await inner("PATCH", "/v1/me", writer, { about: word }));
check("a longer word, the phrase's words apart, and about are not",
  statuses(passing) === "200 200 200 200 200", statuses(passing));

const resaved = await inner("PATCH", "/v1/me", early, {
  display_name: word, about: "new", username: `${word}_early`,
});
check("what is already saved is not checked again", resaved.status === 200, `${resaved.status}`);

const asked = await inner("GET", `/v1/names/${word}_x/status`, writer);
const claimed = await inner("PATCH", "/v1/me", writer, { username: `${word}_x` });
const roomsWritten = await roomsOf(writer);
const claimedByChannel = await inner("POST", "/v1/chats", writer, {
  kind: "channel", title: "Fine", username: word,
});
const longer = await inner("GET", `/v1/names/${word}son/status`, writer);
check(
  "an @name with it is answered exactly as a taken one",
  asked.body.status === "taken" &&
    said(claimed) === `409 conflict @${word}_x is already taken` &&
    said(claimedByChannel) === `409 conflict @${word} is already taken` &&
    (await roomsOf(writer)) === roomsWritten &&
    longer.body.status === "free",
  `${asked.body.status}, ${claimed.status} ${claimedByChannel.status}`,
);

const openTitle = await inner("POST", "/v1/chats", writer, {
  kind: "channel", title: `The ${word}`, username: `shop_${stamp}`,
});
const splitTitle = await inner("POST", "/v1/chats", writer, {
  kind: "channel", title: `The ${word.slice(0, 3)}\u0007${word.slice(3)}`, username: `shop_${stamp}`,
});
const quiet = await inner("POST", "/v1/chats", writer, { kind: "channel", title: `The ${word}` });
check(
  "a title is refused for an open channel, not for a private one",
  [openTitle, splitTitle].every((r) => said(r) === "400 bad_request this name cannot be used") &&
    (await roomsOf(writer)) === roomsWritten + 1 && quiet.status === 201,
  `${openTitle.status} ${splitTitle.status} ${quiet.status}`,
);
const opened = await inner("PATCH", `/v1/chats/${quiet.body.id}`, writer, {
  username: `shop_${stamp}`,
});
const openedRetitled = await inner("PATCH", `/v1/chats/${quiet.body.id}`, writer, {
  username: `shop_${stamp}`, title: "Fine",
});
const retitled = await inner("PATCH", `/v1/chats/${quiet.body.id}`, writer, { title: word });
const titleNow = (await summaryOf(writer, quiet.body.id)).title;
check(
  "nor can a private one be given a public name with it, nor an open one take it",
  said(opened) === "400 bad_request this name cannot be used" &&
    openedRetitled.status === 200 && retitled.status === 400 && titleNow === "Fine",
  `${opened.status} ${openedRetitled.status} ${retitled.status}`,
);
const closedAgain = await inner("PATCH", `/v1/chats/${quiet.body.id}`, writer, {
  username: null, title: word,
});
const kept = await inner("PATCH", `/v1/chats/${earlyChannel.body.id}`, early, {
  title: `Old ${word}`, description: "d",
});
const grouped = await inner("POST", "/v1/chats", writer, {
  kind: "group", title: word, member_ids: [writer.id],
});
check(
  "a channel made private, a title saved before, and group names are not checked",
  closedAgain.status === 200 && kept.status === 200 && grouped.status === 201,
  `${closedAgain.status} ${kept.status} ${grouped.status}`,
);

const secret = `secret-about-${stamp}`;
const hiding = await named("hiding", { about: secret });
const logged = await inner("POST", "/v1/reports", writer, {
  reason: "sexual", target: { kind: "user", id: hiding.id },
});
const loggedRow = await rowFor(writer, hiding.id);
await app.close();
const all = log.join("");
check(
  "the start logs how many words, and a report logs its id and reason",
  logged.status === 201 && log.some((l) => l.includes('"entries":2')) &&
    log.some((l) => l.includes(loggedRow.id) && l.includes('"reason":"sexual"')),
);
check(
  "no log line has a listed word or what was reported",
  log.length > 10 &&
    ![word, left, right, secret].some((w) => all.toLowerCase().includes(w.toLowerCase())),
);

const starts = async (path: string): Promise<string> => {
  try {
    const env = loadEnv({ ...process.env, NODE_ENV: "development", BLOCKED_WORDS_FILE: path });
    await (await buildApp(env)).close();
    return "started";
  } catch (err) {
    return (err as Error).message;
  }
};
await writeFile(join(dir, "other.txt"), Buffer.from([0xf1, 0xeb, 0xee, 0xe2, 0x0a]));
const noStart = [await starts(join(dir, "missing.txt")), await starts(join(dir, "other.txt"))];
check(
  "a file that is missing or not UTF-8 stops the start, naming the setting",
  noStart.every((m) => m.includes("BLOCKED_WORDS_FILE")),
  noStart[0],
);
await rm(dir, { recursive: true, force: true });

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
redis.disconnect();
await sql.end();
process.exit(failures === 0 ? 0 : 1);
