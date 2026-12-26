#!/usr/bin/env node
/**
 * M0 definition of done, as an executable check.
 *
 * Two users register, open a direct chat and exchange a message. Then the
 * awkward cases that a messenger on Tajik mobile data actually hits: a retry of
 * a message whose ack never arrived, and a client that went offline and has to
 * catch up.
 *
 * Usage (with the stack running):
 *   node services/gateway/scripts/e2e-smoke.mjs
 */
import WebSocket from "ws";
import { randomUUID } from "node:crypto";
import { createRequire } from "node:module";
import { Worker } from "node:worker_threads";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const WS_URL = process.env.WS_URL ?? "ws://127.0.0.1:4001/ws";

let failures = 0;

function check(label, condition, detail = "") {
  const mark = condition ? "✓" : "✗";
  if (!condition) failures += 1;
  console.log(`  ${mark} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function api(path, options = {}) {
  const res = await fetch(`${API}${path}`, {
    ...options,
    headers: { "content-type": "application/json", ...(options.headers ?? {}) },
  });
  const text = await res.text();
  const body = text ? JSON.parse(text) : null;
  if (!res.ok) throw new Error(`${path} -> ${res.status} ${text}`);
  return body;
}

async function register(email, deviceName) {
  const deviceId = randomUUID();
  const identity = { kind: "email", value: email };

  const { dev_code } = await api("/v1/auth/otp/request", {
    method: "POST",
    body: JSON.stringify({ identity, locale: "tg" }),
  });
  if (!dev_code) throw new Error("API is not in OTP dev mode; cannot run smoke test");

  const { user, tokens } = await api("/v1/auth/otp/verify", {
    method: "POST",
    body: JSON.stringify({
      identity,
      code: dev_code,
      device: { device_id: deviceId, platform: "android", name: deviceName },
    }),
  });

  return { user, tokens, deviceId };
}

/**
 * A socket wrapper that lets a test await a specific frame type. `open` says
 * hello and returns without waiting for the answer.
 */
function open(session) {
  const socket = new WebSocket(WS_URL);
  const inbox = [];
  const waiters = [];

  const client = {
    socket,
    inbox,
    send: (frame) => socket.send(JSON.stringify(frame)),
    close: () => socket.close(),
    /** Every frame of `type` that nobody has awaited yet. */
    of: (type) => inbox.filter((f) => f.t === type),
    closed: new Promise((resolve) => socket.on("close", resolve)),
    /** Resolves with the next frame of `type` matching `predicate`. */
    next(type, predicate = () => true, timeoutMs = 5000) {
      const existing = inbox.findIndex((f) => f.t === type && predicate(f));
      if (existing !== -1) return Promise.resolve(inbox.splice(existing, 1)[0]);

      return new Promise((resolve, reject) => {
        const timer = setTimeout(() => {
          const i = waiters.indexOf(waiter);
          if (i !== -1) waiters.splice(i, 1);
          reject(new Error(`timed out waiting for "${type}" frame`));
        }, timeoutMs);
        const waiter = { type, predicate, resolve, timer };
        waiters.push(waiter);
      });
    },
  };

  socket.on("message", (raw) => {
    const frame = JSON.parse(raw.toString());
    const i = waiters.findIndex((w) => w.type === frame.t && w.predicate(frame));
    if (i !== -1) {
      const [waiter] = waiters.splice(i, 1);
      clearTimeout(waiter.timer);
      waiter.resolve(frame);
    } else {
      inbox.push(frame);
    }
  });

  return new Promise((resolve, reject) => {
    socket.on("error", reject);
    socket.on("open", () => {
      client.send({
        t: "hello",
        d: { v: 1, token: session.tokens.access_token, device_id: session.deviceId },
      });
      resolve(client);
    });
  });
}

async function connect(session) {
  const client = await open(session);
  return { ...client, ready: await client.next("ready") };
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const suffix = Date.now().toString().slice(-7);
const emailA = `alice${suffix}@example.com`;
const emailB = `bob${suffix}@example.com`;

console.log("\nSakina M0 smoke test\n");

// --- registration ---------------------------------------------------------
console.log("auth");
const alice = await register(emailA, "Alice Android");
const bob = await register(emailB, "Bob Android");
check("two users registered via email + OTP", !!alice.user.id && !!bob.user.id);
check("users are distinct", alice.user.id !== bob.user.id);

// --- chat creation --------------------------------------------------------
console.log("\nchats");
const chat = await api("/v1/chats", {
  method: "POST",
  headers: { authorization: `Bearer ${alice.tokens.access_token}` },
  body: JSON.stringify({ kind: "direct", peer_id: bob.user.id }),
});
check("direct chat created", chat.kind === "direct");
check("chat has both members", chat.members.length === 2, `${chat.members.length} members`);

const again = await api("/v1/chats", {
  method: "POST",
  headers: { authorization: `Bearer ${alice.tokens.access_token}` },
  body: JSON.stringify({ kind: "direct", peer_id: bob.user.id }),
});
check("reopening a direct chat returns the same thread", again.id === chat.id);

// --- realtime delivery ----------------------------------------------------
console.log("\nrealtime");
const aliceWs = await connect(alice);
const bobWs = await connect(bob);
check("both clients received `ready`", !!aliceWs.ready && !!bobWs.ready);
check(
  "`ready` carries the chat list",
  aliceWs.ready.d.chats.some((c) => c.id === chat.id),
);

const clientId = randomUUID();
// Tajik Cyrillic on the wire — the alphabet the app actually has to carry.
const tajikText = "Салом! Ту чӣ хел? Ин аввалин паём дар Сакина аст. 🇹🇯";

aliceWs.send({
  t: "send",
  d: { client_id: clientId, chat_id: chat.id, payload: { type: "text", text: tajikText } },
});

const ack = await aliceWs.next("sent");
check("sender got an ack with a server-assigned seq", ack.d.seq === 1, `seq=${ack.d.seq}`);

const delivered = await bobWs.next("message");
check("recipient received the message", delivered.d.id === ack.d.id);
check("Tajik Cyrillic survived the round trip", delivered.d.payload.text === tajikText);
check("recipient sees the same seq", delivered.d.seq === ack.d.seq);

// --- idempotency ----------------------------------------------------------
console.log("\nidempotency (the flaky-network case)");
// Alice's ack was lost on a bad connection, so the client retries the exact
// same client_id. The user must not end up having sent it twice.
aliceWs.send({
  t: "send",
  d: { client_id: clientId, chat_id: chat.id, payload: { type: "text", text: tajikText } },
});
const reack = await aliceWs.next("sent");
check("retry returns the original seq, not a new one", reack.d.seq === ack.d.seq);
check("retry returns the original message id", reack.d.id === ack.d.id);

await new Promise((r) => setTimeout(r, 300));
check(
  "retry produced no duplicate for the recipient",
  bobWs.inbox.filter((f) => f.t === "message").length === 0,
  `${bobWs.inbox.filter((f) => f.t === "message").length} extra message frames`,
);

// --- offline catch-up -----------------------------------------------------
console.log("\noffline catch-up (the airplane-mode case)");
bobWs.close();
await new Promise((r) => setTimeout(r, 200));

for (const text of ["Паёми дуюм", "Паёми сеюм"]) {
  aliceWs.send({
    t: "send",
    d: { client_id: randomUUID(), chat_id: chat.id, payload: { type: "text", text } },
  });
  await aliceWs.next("sent");
}

const bobBack = await connect(bob);
bobBack.send({ t: "sync", d: { cursors: [{ chat_id: chat.id, last_seq: 1 }] } });
const synced = await bobBack.next("sync");
check("reconnect returned the missed messages", synced.d.messages.length === 2, `got ${synced.d.messages.length}`);
check(
  "missed messages are in seq order",
  synced.d.messages[0].seq === 2 && synced.d.messages[1].seq === 3,
);
check("no more history pending", synced.d.has_more === false);

// --- read receipts --------------------------------------------------------
console.log("\nread receipts");
bobBack.send({ t: "read", d: { chat_id: chat.id, up_to_seq: 3 } });
const receipt = await aliceWs.next("read");
check("sender was told the message was read", receipt.d.up_to_seq === 3);
check("receipt identifies the reader", receipt.d.user_id === bob.user.id);

// --- authorization --------------------------------------------------------
console.log("\nauthorization");
const mallory = await register(`mallory${suffix}@example.com`, "Mallory");
const malloryWs = await connect(mallory);
malloryWs.send({
  t: "send",
  d: { client_id: randomUUID(), chat_id: chat.id, payload: { type: "text", text: "let me in" } },
});
const denied = await malloryWs.next("error");
check("non-member cannot post to a chat", denied.d.code === "forbidden", denied.d.message);

const histRes = await fetch(`${API}/v1/chats/${chat.id}/messages`, {
  headers: { authorization: `Bearer ${mallory.tokens.access_token}` },
});
check("non-member cannot read history over HTTP", histRes.status === 403, `status ${histRes.status}`);

const noAuth = await fetch(`${API}/v1/chats`);
check("unauthenticated request is rejected", noAuth.status === 401, `status ${noAuth.status}`);

// --- history over HTTP ----------------------------------------------------
console.log("\nhistory");
const history = await api(`/v1/chats/${chat.id}/messages?limit=50`, {
  headers: { authorization: `Bearer ${bob.tokens.access_token}` },
});
check("history returns all three messages", history.messages.length === 3, `got ${history.messages.length}`);
check(
  "history is gapless and ordered",
  history.messages.every((m, i) => m.seq === i + 1),
);

aliceWs.close();
bobBack.close();
malloryWs.close();

// ---------------------------------------------------------------------------
// The rules of the socket. Each block uses accounts of its own, so that one
// block's spent allowance is never another's.
// ---------------------------------------------------------------------------

/** A new account for one block of checks. */
const person = (name) => register(`${name}.${suffix}@example.com`, name);

/** An HTTP call signed by `session`, for calls that may have no body. */
async function call(session, method, path, body) {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      authorization: `Bearer ${session.tokens.access_token}`,
      ...(body ? { "content-type": "application/json" } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

const directChat = (from, to) =>
  call(from, "POST", "/v1/chats", { kind: "direct", peer_id: to.user.id });

/** The frame, or null when none came in time: a check reports it rather than dying. */
const awaited = (client, type, predicate, timeoutMs = 3000) =>
  client.next(type, predicate, timeoutMs).catch(() => null);

const closedWithin = (client, ms) =>
  Promise.race([client.closed.then(() => true), sleep(ms).then(() => false)]);

/** True when the socket still answers. */
async function answers(client) {
  client.send({ t: "ping", d: {} });
  return !!(await awaited(client, "pong"));
}

/** Sends one message frame and returns its client_id. */
function post(client, chatId, payload, clientId = randomUUID()) {
  client.send({ t: "send", d: { client_id: clientId, chat_id: chatId, payload } });
  return clientId;
}

const words = (text) => ({ type: "text", text });
const acked = (client, id) => awaited(client, "sent", (f) => f.d.client_id === id);
const refused = (client, id) => awaited(client, "error", (f) => f.d.ref === id);

// --- a socket and its session ----------------------------------------------
console.log("\nsessions");

const leaver = await person("leaver");
const leaverWs = await connect(leaver);
await call(leaver, "POST", "/v1/auth/logout", { refresh_token: leaver.tokens.refresh_token });
const leftInTime = await closedWithin(leaverWs, 2000);
check(
  "signing out closes the socket at once",
  leftInTime && leaverWs.of("error").some((f) => f.d.code === "unauthorized"),
);

const stale = await open(leaver);
const staleClosed = await closedWithin(stale, 2000);
check(
  "a session that ended cannot say hello",
  staleClosed &&
    stale.of("ready").length === 0 &&
    stale.of("error").some((f) => f.d.code === "unauthorized"),
);

const deskPhone = await person("twophones");
const lostPhone = await person("twophones");
const deskWs = await connect(deskPhone);
const lostWs = await connect(lostPhone);
await call(deskPhone, "DELETE", `/v1/devices/${lostPhone.deviceId}`);
const lostClosed = await closedWithin(lostWs, 2000);
check(
  "signing out another phone closes its socket",
  lostClosed && (await answers(deskWs)),
);
for (const ws of [leaverWs, stale, deskWs, lostWs]) ws.close();

const caller = await person("caller");
const calls = [];
// Enough of them that two windows in a row could not let them all in.
for (let i = 0; i < 150; i++) {
  const ws = await open(caller);
  calls.push(await Promise.race([
    ws.next("ready").then(() => "in", () => "none"),
    ws.next("error").then((f) => f.d.code, () => "none"),
  ]));
  ws.close();
}
const letIn = calls.filter((c) => c === "in").length;
const callersOther = await open(await person("caller"));
const otherIn = await callersOther.next("ready").then(() => true, () => false);
callersOther.close();
check(
  "handshakes are counted by phone: another one of the account still connects",
  otherIn && letIn >= 10 && letIn < 150 &&
    calls.filter((c) => c === "rate_limited").length === 150 - letIn,
  `${letIn} of 150 let in`,
);

// --- how much one socket is read --------------------------------------------
console.log("\nvolume");

// Padded, so that one read from the network cannot hold the whole flood.
const paddedPing = JSON.stringify({ t: "ping", d: {} }) + " ".repeat(80);

const burst = await connect(await person("burst"));
for (let i = 0; i < 200; i++) burst.send({ t: "ping", d: {} });
for (let i = 0; i < 50 && burst.of("pong").length < 200; i++) await sleep(100);
check("a burst is answered in full", burst.of("pong").length === 200, `${burst.of("pong").length} of 200`);

const talker = await person("talker");
const hearer = await person("hearer");
const quiet = await directChat(talker, hearer);
const talkerWs = await connect(talker);
const hearerWs = await connect(hearer);

const heavy = await connect(await person("heavy"));
const murmur = await connect(await person("murmur"));
const floodStart = performance.now();
for (let i = 0; i < 3000; i++) heavy.socket.send(paddedPing);
for (let i = 0; i < 3000; i++) murmur.socket.pong(Buffer.alloc(100));
murmur.send({ t: "ping", d: {} });

// One more account sends without a pause, from a thread of its own so that
// its work does not delay the clock below.
const pest = await person("pest");
const flooder = new Worker(
  `const { workerData, parentPort } = require("node:worker_threads");
   const WebSocket = require(workerData.ws);
   const socket = new WebSocket(workerData.url);
   socket.on("open", () => socket.send(workerData.hello));
   socket.on("message", (raw) => {
     if (JSON.parse(raw).t !== "ready") return;
     parentPort.postMessage("ready");
     setInterval(() => {
       if (socket.bufferedAmount > 1e6) return;
       for (let i = 0; i < 3000; i++) socket.send('{"t":"ping","d":{}}');
     }, 5);
   });`,
  {
    eval: true,
    workerData: {
      ws: createRequire(import.meta.url).resolve("ws"),
      url: WS_URL,
      hello: JSON.stringify({
        t: "hello",
        d: { v: 1, token: pest.tokens.access_token, device_id: pest.deviceId },
      }),
    },
  },
);
await new Promise((resolve) => flooder.once("message", resolve));
await sleep(500);
const waits = [];
for (let i = 0; i < 8; i++) {
  const t0 = performance.now();
  const id = post(talkerWs, quiet.id, words(`ҳанӯз ${i}`));
  const arrived = await awaited(hearerWs, "message", (f) => f.d.client_id === id, 5000);
  waits.push(arrived ? performance.now() - t0 : Infinity);
  await sleep(150);
}
await flooder.terminate();
const worst = Math.max(...waits);
check("others are not kept waiting meanwhile", worst < 500, `worst ${Math.round(worst)} ms`);

await sleep(Math.max(0, 2000 - (performance.now() - floodStart)));
const early = heavy.of("pong").length;
const controlEarly = murmur.of("pong").length;
while (
  (heavy.of("pong").length < 3000 || murmur.of("pong").length < 1) &&
  performance.now() - floodStart < 25_000
) {
  await sleep(100);
}
const all = heavy.of("pong").length;
check(
  "a flood waits its turn",
  early < 3000 && all === 3000 && heavy.socket.readyState === heavy.socket.OPEN,
  `${early} within 2 s, ${all} within 25 s`,
);
check(
  "control frames are counted like any other",
  controlEarly === 0 && murmur.of("pong").length === 1,
  `${controlEarly} answered within 2 s, ${murmur.of("pong").length} within 25 s`,
);
for (const ws of [burst, heavy, murmur, talkerWs, hearerWs]) ws.close();

// --- the same news ----------------------------------------------------------
console.log("\nrepeats");

const author = await person("author");
const viewer = await person("viewer");
const story = await directChat(author, viewer);
const authorWs = await connect(author);
const viewerWs = await connect(viewer);
await acked(authorWs, post(authorWs, story.id, words("як")));

const readUpTo = (seq) => viewerWs.send({ t: "read", d: { chat_id: story.id, up_to_seq: seq } });
for (let i = 0; i < 10; i++) readUpTo(1);
await sleep(700);
check(
  "the same read is passed on once",
  authorWs.of("read").length === 1,
  `${authorWs.of("read").length} notices for 10 reads`,
);
authorWs.inbox.length = 0;

await acked(authorWs, post(authorWs, story.id, words("ду")));
readUpTo(2);
const newer = await awaited(authorWs, "read", (f) => f.d.up_to_seq === 2);
check("a newer read is passed on", !!newer);

const type = () => viewerWs.send({ t: "typing", d: { chat_id: story.id } });
for (let i = 0; i < 5; i++) type();
await sleep(700);
const atOnce = authorWs.of("typing").length;
await sleep(1600);
type();
await sleep(500);
check(
  "typing is passed on once in two seconds",
  atOnce === 1 && authorWs.of("typing").length === 2,
  `${atOnce} for 5 at once, ${authorWs.of("typing").length} after a pause`,
);
authorWs.close();
viewerWs.close();

// --- what a client may write ------------------------------------------------
console.log("\nwhat a client may write");

const writer = await person("writer");
const reader = await person("reader");
const third = await person("third");
const page = await directChat(writer, reader);
const elsewhere = await directChat(writer, third);
const writerWs = await connect(writer);
const readerWs = await connect(reader);

const attachment = (chatId, extra = {}) => ({
  type: "media",
  kind: "image",
  key: `chat/${chatId}/image/${randomUUID()}.png`,
  mime: "image/png",
  size: 10,
  ...extra,
});
const voice = (chatId) => ({
  type: "voice",
  key: `chat/${chatId}/file/${randomUUID()}.ogg`,
  duration_ms: 900,
});

const forged = [
  { type: "system", event: "member_added", meta: {} },
  { type: "payment", transaction_id: randomUUID(), amount_minor: 100, currency: "TJS", status: "completed" },
  { type: "service_card", service_id: "bill", title: "Барқ" },
];
const forgedAnswers = [];
for (const payload of forged) forgedAnswers.push(await refused(writerWs, post(writerWs, page.id, payload)));
const ownPicture = await acked(writerWs, post(writerWs, page.id, attachment(page.id)));
const ownVoice = await acked(writerWs, post(writerWs, page.id, voice(page.id)));
check(
  "clients write only text, attachments and voice",
  forgedAnswers.every((f) => f?.d.code === "forbidden") && !!ownPicture && !!ownVoice,
);

const answering = { ...voice(page.id), size: 48_213, reply_to_seq: ownPicture?.d.seq };
const spoken = await acked(writerWs, post(writerWs, page.id, answering));
const heard = await awaited(readerWs, "message", (f) => f.d.seq === spoken?.d.seq);
const badSize = await refused(writerWs, post(writerWs, page.id, { ...voice(page.id), size: -1 }));
check(
  "a voice message carries its size and which message it answers",
  heard?.d.payload.size === 48_213 && heard.d.payload.reply_to_seq === ownPicture?.d.seq &&
    badSize?.d.code === "bad_frame",
  JSON.stringify([heard?.d.payload.size, heard?.d.payload.reply_to_seq, badSize?.d.code]),
);

const borrowed = await refused(writerWs, post(writerWs, page.id, attachment(elsewhere.id)));
const borrowedVoice = await refused(writerWs, post(writerWs, page.id, voice(elsewhere.id)));
const borrowedPreview = await refused(
  writerWs,
  post(writerWs, page.id, attachment(page.id, { thumb_key: attachment(elsewhere.id).key })),
);
check(
  "an attachment belongs to the chat it is sent in",
  !!borrowed && !!borrowedVoice && !!borrowedPreview,
);

const disguised = await refused(
  writerWs,
  post(writerWs, page.id, attachment(page.id, { mime: "video/mp4" })),
);
check("an attachment is the kind it says", disguised?.d.code === "bad_frame");

const longMime = (length) => "image/png;".padEnd(length, "x");
const fits = await acked(
  writerWs,
  post(writerWs, page.id, attachment(page.id, { mime: longMime(160) })),
);
const oversized = [
  () => post(writerWs, page.id, attachment(page.id, { mime: longMime(161) })),
  () => post(writerWs, page.id, { ...words("x"), reply_to_seq: 1e300 }),
  () => writerWs.send({ t: "read", d: { chat_id: page.id, up_to_seq: 1e300 } }),
  () => writerWs.send({ t: "sync", d: { cursors: [{ chat_id: page.id, last_seq: 1e300 }] } }),
];
let turnedAway = 0;
for (const attempt of oversized) {
  attempt();
  if (await awaited(writerWs, "error", (f) => f.d.code === "bad_frame", 1500)) turnedAway += 1;
}
check("every field has a size", !!fits && turnedAway === oversized.length, `${turnedAway} of ${oversized.length} turned away`);

const smudged = post(writerWs, page.id, words("Са\u0000лом\ud800!"));
const kept = await awaited(readerWs, "message", (f) => f.d.client_id === smudged);
check("a pasted control mark does not lose the message", kept?.d.payload.text === "Салом!");

const mine = post(writerWs, page.id, words("махфӣ"));
const first = await acked(writerWs, mine);
post(writerWs, page.id, words("махфӣ"), mine);
const second = await acked(writerWs, mine);
post(readerWs, page.id, words("?"), mine);
const other = await refused(readerWs, mine);
check(
  "a retry is answered only to its sender",
  !!first && second?.d.id === first.d.id && other?.d.code === "forbidden" &&
    !readerWs.of("sent").some((f) => f.d.client_id === mine),
);

readerWs.send({
  t: "sync",
  d: { cursors: [page.id, page.id, page.id.toUpperCase()].map((id) => ({ chat_id: id, last_seq: 0 })) },
});
await sleep(800);
check(
  "one page per chat, however often it is named",
  readerWs.of("sync").length === 1,
  `${readerWs.of("sync").length} page(s)`,
);
writerWs.close();
readerWs.close();

// --- the send allowance -----------------------------------------------------
console.log("\nallowance");

const spender = await person("spender");
const spenderToo = await person("spender");
const sink = await directChat(spender, await person("sink"));
const phones = [await connect(spender), await connect(spenderToo)];
for (const phone of phones) {
  for (let i = 0; i < 20; i++) post(phone, sink.id, words(`${i}`));
}
const tally = () => ({
  sent: phones.reduce((n, p) => n + p.of("sent").length, 0),
  held: phones.reduce((n, p) => n + p.of("error").filter((f) => f.d.code === "rate_limited").length, 0),
});
for (let i = 0; i < 50 && tally().sent + tally().held < 40; i++) await sleep(100);
check(
  "the send allowance is the account's, not the socket's",
  tally().sent === 30 && tally().held === 10,
  `${tally().sent} sent, ${tally().held} held back`,
);
for (const phone of phones) phone.close();

// --- who hears of whom ------------------------------------------------------
console.log("\nwho hears of whom");

const host = await person("host");
const stayer = await person("stayer");
const goer = await person("goer");
const circle = await call(host, "POST", "/v1/chats", {
  kind: "group",
  title: "Ҳамсояҳо",
  member_ids: [stayer.user.id, goer.user.id],
});
const hostWs = await connect(host);
const stayerWs = await connect(stayer);
const goerWs = await connect(goer);
const before = post(hostWs, circle.id, words("пеш"));
const heardBefore = await awaited(goerWs, "message", (f) => f.d.client_id === before);
await call(host, "DELETE", `/v1/chats/${circle.id}/members/${goer.user.id}`);
const toldSo = await awaited(goerWs, "chat_removed", (f) => f.d.chat_id === circle.id);
const after = post(hostWs, circle.id, words("баъд"));
const heardByStayer = await awaited(stayerWs, "message", (f) => f.d.client_id === after);
await sleep(500);
check(
  "someone removed receives nothing more",
  !!heardBefore && !!toldSo && !!heardByStayer &&
    !goerWs.of("message").some((f) => f.d.client_id === after),
);
for (const ws of [hostWs, stayerWs, goerWs]) ws.close();

const editor = await person("editor");
const fanOne = await person("fanone");
const fanTwo = await person("fantwo");
const channel = await call(editor, "POST", "/v1/chats", {
  kind: "channel",
  title: "Хабарҳо",
  member_ids: [fanOne.user.id, fanTwo.user.id],
});
const editorWs = await connect(editor);
const fanOneWs = await connect(fanOne);
const fanTwoWs = await connect(fanTwo);
const news = post(editorWs, channel.id, words("хабар"));
const issue = await awaited(fanOneWs, "message", (f) => f.d.client_id === news);
fanOneWs.send({ t: "read", d: { chat_id: channel.id, up_to_seq: issue?.d.seq ?? 0 } });
fanOneWs.send({ t: "typing", d: { chat_id: channel.id } });
const editorSaw = await awaited(editorWs, "read", (f) => f.d.user_id === fanOne.user.id);
await sleep(500);
const listed = fanTwoWs.ready.d.chats.find((c) => c.id === channel.id);
const namesFanOne = fanTwoWs.inbox.filter(
  (f) => (f.t === "read" || f.t === "typing") && f.d.user_id === fanOne.user.id,
);
check(
  "a subscriber is not told about other subscribers",
  !!editorSaw && !!listed && !listed.members.some((m) => m.id === fanOne.user.id) && namesFanOne.length === 0,
  `${namesFanOne.length} notice(s) reached the other subscriber`,
);
for (const ws of [editorWs, fanOneWs, fanTwoWs]) ws.close();

// --- the other side's read point --------------------------------------------
console.log("\nread point");

const chatsOf = async (session) => (await call(session, "GET", "/v1/chats")).chats;
const theirs = async (session, chatId) =>
  (await chatsOf(session)).find((c) => c.id === chatId)?.others_read_up_to_seq;
const readyChat = (client, chatId) => client.ready.d.chats.find((c) => c.id === chatId);
const markRead = (session, chatId, seq) =>
  call(session, "POST", `/v1/chats/${chatId}/read`, { up_to_seq: seq });

const teller = await person("teller");
const listener = await person("listener");
const pair = await directChat(teller, listener);
let tellerWs = await connect(teller);
for (const text of ["як", "ду", "се"]) await acked(tellerWs, post(tellerWs, pair.id, words(text)));
const unreadYet = await theirs(teller, pair.id);
const listenerWs = await connect(listener);
// The same account on a second phone.
const listenerDeskWs = await connect(await person("listener"));
listenerWs.send({ t: "read", d: { chat_id: pair.id, up_to_seq: 2 } });
await awaited(tellerWs, "read", (f) => f.d.up_to_seq === 2);
tellerWs.close();
tellerWs = await connect(teller);
const afterRestart = readyChat(tellerWs, pair.id)?.others_read_up_to_seq;
const inList = await theirs(teller, pair.id);
check(
  "the other person's read point is in the chat list after a restart",
  unreadYet === 0 && afterRestart === 2 && inList === 2,
  `before ${unreadYet}, ready ${afterRestart}, list ${inList}`,
);

await markRead(listener, pair.id, 3);
const overHttp = await awaited(tellerWs, "read", (f) => f.d.up_to_seq === 3);
await sleep(400);
check(
  "a read sent over HTTP reaches the other side's socket",
  overHttp?.d.chat_id === pair.id && overHttp.d.user_id === listener.user.id &&
    listenerDeskWs.of("read").some((f) => f.d.up_to_seq === 3) && listenerWs.of("read").length === 0,
  `${listenerDeskWs.of("read").length} on the reader's other phone, ${listenerWs.of("read").length} on the one that read`,
);
tellerWs.inbox.length = 0;
await markRead(listener, pair.id, 3);
await markRead(listener, pair.id, 1);
await sleep(500);
check(
  "a read that moves nothing is told to nobody",
  tellerWs.of("read").length === 0 && (await theirs(teller, pair.id)) === 3,
);
for (const ws of [tellerWs, listenerWs, listenerDeskWs]) ws.close();

const chair = await person("chair");
const keen = await person("keen");
const slow = await person("slow");
const newcomer = await person("newcomer");
const club = await call(chair, "POST", "/v1/chats", {
  kind: "group",
  title: "Клуб",
  member_ids: [keen.user.id, slow.user.id],
});
const chairWs = await connect(chair);
for (const text of ["як", "ду", "се"]) await acked(chairWs, post(chairWs, club.id, words(text)));
await markRead(keen, club.id, 3);
await markRead(slow, club.id, 2);
const furthest = await theirs(chair, club.id);
const forKeen = await theirs(keen, club.id);
check(
  "in a group it is the furthest of the others",
  furthest === 3 && forKeen === 2,
  `the chair sees ${furthest}, the furthest reader sees ${forKeen}`,
);
chairWs.inbox.length = 0;
await call(chair, "POST", `/v1/chats/${club.id}/members`, { user_ids: [newcomer.user.id] });
const notice = await awaited(chairWs, "message", (f) => f.d.payload.type === "system");
const afterJoin = await theirs(chair, club.id);
// Up to where they joined, or short of it: nothing for anyone else to hear.
await markRead(newcomer, club.id, 1);
const newcomerWs = await connect(newcomer);
newcomerWs.send({ t: "read", d: { chat_id: club.id, up_to_seq: 2 } });
await sleep(700);
check(
  "somebody who has just joined has read nothing",
  !!notice && afterJoin === furthest && (await theirs(chair, club.id)) === furthest &&
    !chairWs.of("read").some((f) => f.d.user_id === newcomer.user.id),
  `${furthest} before, ${afterJoin} after`,
);
newcomerWs.send({ t: "read", d: { chat_id: club.id, up_to_seq: notice?.d.seq ?? 0 } });
const counted = await awaited(chairWs, "read", (f) => f.d.user_id === newcomer.user.id);
check(
  "and counts once they read further",
  !!counted && (await theirs(chair, club.id)) === notice?.d.seq,
);
for (const ws of [chairWs, newcomerWs]) ws.close();

const herald = await person("herald");
const subOne = await person("subone");
const subTwo = await person("subtwo");
const wire = await call(herald, "POST", "/v1/chats", {
  kind: "channel",
  title: "Эълонҳо",
  member_ids: [subOne.user.id, subTwo.user.id],
});
const heraldWs = await connect(herald);
const subTwoWs = await connect(subTwo);
const bulletin = await acked(heraldWs, post(heraldWs, wire.id, words("эълон")));
await markRead(subOne, wire.id, bulletin?.d.seq ?? 0);
const heraldHeard = await awaited(heraldWs, "read", (f) => f.d.user_id === subOne.user.id);
await sleep(500);
check(
  "in a channel a read reaches its admins and no other subscriber",
  !!heraldHeard && !subTwoWs.of("read").some((f) => f.d.user_id === subOne.user.id),
);
const channelPoints = [await theirs(herald, wire.id), await theirs(subTwo, wire.id)];
check("a channel has no read point", channelPoints.every((p) => p === null), JSON.stringify(channelPoints));
for (const ws of [heraldWs, subTwoWs]) ws.close();

// --- a frame that cannot be read --------------------------------------------
console.log("\nrefused frames and old apps");

const longWinded = await person("longwinded");
const audience = await directChat(longWinded, await person("audience"));
const longWs = await connect(longWinded);
const tooLong = post(longWs, audience.id, words("а".repeat(4097)));
const marked = await refused(longWs, tooLong);
longWs.send({ t: "send", d: { client_id: "not-a-number", chat_id: audience.id, payload: words("x") } });
const unmarked = await awaited(longWs, "error", (f) => f.d.code === "bad_frame" && !f.d.ref);
check(
  "a refused message comes back with its number",
  marked?.d.code === "bad_frame" && !!unmarked,
  marked ? `ref ${marked.d.ref === tooLong}` : "no ref",
);
longWs.close();

/** Says hello as `extra` has it and reports the first answer, and whether the line closed. */
async function greet(extra) {
  const who = await person("greeter");
  const socket = new WebSocket(WS_URL);
  const answer = new Promise((resolve) =>
    socket.once("message", (raw) => resolve(JSON.parse(raw.toString()))),
  );
  const ended = new Promise((resolve) => socket.once("close", () => resolve(true)));
  await new Promise((resolve) => socket.once("open", resolve));
  socket.send(JSON.stringify({
    t: "hello",
    d: { ...extra, token: who.tokens.access_token, device_id: who.deviceId },
  }));
  const first = await Promise.race([answer, sleep(3000).then(() => null)]);
  const closed = await Promise.race([ended, sleep(500).then(() => false)]);
  socket.close();
  return { t: first?.t, code: first?.d.code, closed };
}

const tooOld = await greet({ v: 0 });
check(
  "an app too old is told to update, and closed",
  tooOld.code === "update_required" && tooOld.closed,
  `${tooOld.code ?? tooOld.t}`,
);
const unsaid = await greet({});
const present = await greet({ v: 1 });
const ahead = await greet({ v: 2 });
check(
  "the present version works, said or not",
  unsaid.t === "ready" && present.t === "ready" && ahead.code === "bad_frame" && ahead.closed,
  `${unsaid.t} ${present.t} ${ahead.code}`,
);

// --- the door ---------------------------------------------------------------
// Last: it fills the doorway for this address.
console.log("\nstrangers");

await sleep(500);
const strangers = Array.from({ length: 110 }, () => {
  const socket = new WebSocket(WS_URL);
  socket.on("error", () => {});
  return socket;
});
await sleep(1500);
const waiting = strangers.filter((s) => s.readyState === WebSocket.OPEN).length;
for (const socket of strangers) socket.close();
await sleep(500);
const afterwards = await connect(await person("latecomer")).catch(() => null);
check(
  "strangers at the door are limited",
  waiting <= 100 && waiting >= 90 && !!afterwards,
  `${waiting} of 110 left waiting`,
);
afterwards?.close();

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
process.exit(failures === 0 ? 0 : 1);
