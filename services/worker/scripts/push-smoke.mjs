#!/usr/bin/env node
/**
 * Does a closed app actually get notified?
 *
 * Push is the one delivery path that cannot be tested through the socket,
 * because its entire reason for existing is that the socket is gone. So this
 * drives the real thing: real gateway, real Redis presence, real queue, real
 * worker — with the push provider swapped for one that records instead of
 * calling Google and Apple.
 *
 * The questions that matter:
 *   - does an offline device get a push?
 *   - does an ONLINE device get left alone? (a notification for a message
 *     already on screen is the fastest way to make people mute an app)
 *   - does the sender get pushed for their own message? (it must not)
 *   - is message text kept out of the payload?
 *   - is a dead token retired instead of retried forever?
 *   - does a muted chat stay quiet?
 *   - is the notification in the language of the phone it goes to?
 *
 *   node services/worker/scripts/push-smoke.mjs
 *
 * Needs api :4000, gateway :4001, worker :4003 with PUSH_PROVIDER=console, and
 * the servers' REDIS_URL here.
 */
import WebSocket from "ws";
import { randomUUID } from "node:crypto";
import { enqueuePush } from "@sakina/core";
import { Redis } from "ioredis";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const WS_URL = process.env.WS_URL ?? "ws://127.0.0.1:4001/ws";
const WORKER = process.env.WORKER_URL ?? "http://127.0.0.1:4003";
const REDIS_URL = process.env.REDIS_URL ?? "redis://127.0.0.1:6379";

let failures = 0;
function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function api(path, options = {}) {
  const res = await fetch(`${API}${path}`, {
    ...options,
    headers: { "content-type": "application/json", ...(options.headers ?? {}) },
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${path} -> ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

/**
 * `signIn` and `token` are the language named at sign-in and with the push
 * token. Left out, the phone never names one there.
 */
async function register(email, pushToken, { signIn, token: withToken } = {}) {
  const deviceId = randomUUID();
  const identity = { kind: "email", value: email };

  const { dev_code } = await api("/v1/auth/otp/request", {
    method: "POST",
    body: JSON.stringify({ identity, locale: "tg" }),
  });

  const { user, tokens } = await api("/v1/auth/otp/verify", {
    method: "POST",
    body: JSON.stringify({
      identity,
      code: dev_code,
      device: {
        device_id: deviceId,
        platform: "android",
        name: "Test handset",
        ...(signIn ? { locale: signIn } : {}),
      },
    }),
  });

  if (pushToken) {
    await api("/v1/devices/push-token", {
      method: "POST",
      headers: { authorization: `Bearer ${tokens.access_token}` },
      body: JSON.stringify({
        device_id: deviceId,
        token: pushToken,
        provider: "fcm",
        ...(withToken ? { locale: withToken } : {}),
      }),
    });
  }

  return { user, tokens, deviceId, pushToken };
}

function connect(session, locale) {
  const socket = new WebSocket(WS_URL);
  return new Promise((resolve, reject) => {
    socket.on("error", reject);
    socket.on("message", (raw) => {
      const frame = JSON.parse(raw.toString());
      if (frame.t === "ready") resolve({ socket, send: (f) => socket.send(JSON.stringify(f)) });
    });
    socket.on("open", () => {
      socket.send(
        JSON.stringify({
          t: "hello",
          d: {
            v: 1,
            token: session.tokens.access_token,
            device_id: session.deviceId,
            ...(locale === undefined ? {} : { locale }),
          },
        }),
      );
    });
  });
}

const pushes = async () => (await (await fetch(`${WORKER}/dev/pushes`)).json()).pushes;
const forToken = (list, token) => list.filter((p) => p.token === token);
const settle = (ms = 1200) => new Promise((r) => setTimeout(r, ms));

const stamp = Date.now().toString().slice(-8);

console.log("\nSakina push smoke test\n");

const health = await (await fetch(`${WORKER}/health`)).json();
check("worker is up", health.ok === true, `provider=${health.push_provider}`);
if (health.push_provider !== "console") {
  console.log("\n  ! needs PUSH_PROVIDER=console to inspect what was sent\n");
  process.exit(1);
}

// --- setup ----------------------------------------------------------------
console.log("\nsetup");

const aliceToken = `fcm-alice-${stamp}`;
const bobToken = `fcm-bob-${stamp}`;

const alice = await register(`alice${stamp}@example.com`, aliceToken);
const bob = await register(`bob${stamp}@example.com`, bobToken, { signIn: "tg" });
check("two users with push tokens registered", !!alice.user.id && !!bob.user.id);

const me = await api("/v1/me", {
  headers: { authorization: `Bearer ${bob.tokens.access_token}` },
});
check("the token is attached to the device", me.devices.length === 1);

const chat = await api("/v1/chats", {
  method: "POST",
  headers: { authorization: `Bearer ${alice.tokens.access_token}` },
  body: JSON.stringify({ kind: "direct", peer_id: bob.user.id }),
});
check("chat created", chat.kind === "direct");

// --- the core case: recipient is offline ----------------------------------
console.log("\nrecipient offline (the whole point)");

const aliceWs = await connect(alice);
// Bob never connects — his app is closed, exactly like a phone in a pocket.

const before = (await pushes()).length;
aliceWs.send({
  t: "send",
  d: {
    client_id: randomUUID(),
    chat_id: chat.id,
    payload: { type: "text", text: "Салом! Ту дар куҷо?" },
  },
});
await settle();

const afterOffline = await pushes();
const bobPushes = forToken(afterOffline, bobToken);
check("the offline recipient got a push", bobPushes.length === 1, `${bobPushes.length} push(es)`);
check(
  "the sender did NOT get a push for their own message",
  forToken(afterOffline, aliceToken).length === 0,
);
check("exactly one push was sent in total", afterOffline.length - before === 1);

// --- the payload ----------------------------------------------------------
console.log("\npayload");

const push = bobPushes[0];
check("it carries the chat id", push?.data?.chat_id === chat.id);
check("it carries the seq so the client can sync", push?.data?.seq === "1");
check(
  "it does NOT carry the message text",
  !JSON.stringify(push).includes("Ту дар куҷо"),
  "content stays out of Google and Apple's hands",
);
check("the body is generic", push?.body === "Паёми нав", push?.body);
check("it collapses per chat", push?.collapseKey === chat.id);

// --- the other core case: recipient is online -----------------------------
console.log("\nrecipient online");

const bobWs = await connect(bob);
await settle(400);

const beforeOnline = (await pushes()).length;
aliceWs.send({
  t: "send",
  d: { client_id: randomUUID(), chat_id: chat.id, payload: { type: "text", text: "Паёми дуюм" } },
});
await settle();

const afterOnline = await pushes();
check(
  "an online device is NOT pushed — it already has the message",
  afterOnline.length === beforeOnline,
  `${afterOnline.length - beforeOnline} unwanted push(es)`,
);

// --- and back offline again -----------------------------------------------
console.log("\nrecipient goes offline again");

bobWs.socket.close();
// Presence is cleared on disconnect, so the next message should push again.
await settle(600);

aliceWs.send({
  t: "send",
  d: { client_id: randomUUID(), chat_id: chat.id, payload: { type: "text", text: "Паёми сеюм" } },
});
await settle();

check(
  "pushes resume once the app closes",
  forToken(await pushes(), bobToken).length === 2,
  `${forToken(await pushes(), bobToken).length} total for Bob`,
);

// --- dead tokens ----------------------------------------------------------
console.log("\ndead tokens");

// The console provider treats a "dead-" prefix as unregistered, so the
// retirement path is exercised rather than discovered in production.
const ghost = await register(`ghost${stamp}@example.com`, `dead-${stamp}`);
const ghostChat = await api("/v1/chats", {
  method: "POST",
  headers: { authorization: `Bearer ${alice.tokens.access_token}` },
  body: JSON.stringify({ kind: "direct", peer_id: ghost.user.id }),
});

aliceWs.send({
  t: "send",
  d: { client_id: randomUUID(), chat_id: ghostChat.id, payload: { type: "text", text: "salom" } },
});
await settle();

const ghostMe = await api("/v1/me", {
  headers: { authorization: `Bearer ${ghost.tokens.access_token}` },
});
check("a device with a dead token still exists", ghostMe.devices.length === 1);

// Second message: the token was retired after the first failure, so nothing
// more should be attempted against it.
const beforeRetry = (await pushes()).length;
aliceWs.send({
  t: "send",
  d: { client_id: randomUUID(), chat_id: ghostChat.id, payload: { type: "text", text: "boz" } },
});
await settle();
check(
  "a retired token is not retried",
  (await pushes()).length === beforeRetry,
  "unregistered is authoritative",
);

// --- whose phone it is ------------------------------------------------------
console.log("\nwhose phone it is");

/** A new account with a push token, and a direct chat from Alice to it. */
async function contact(name, token = `fcm-${name}-${stamp}`, languages = {}) {
  const who = await register(`${name}${stamp}@example.com`, token, languages);
  const thread = await api("/v1/chats", {
    method: "POST",
    headers: { authorization: `Bearer ${alice.tokens.access_token}` },
    body: JSON.stringify({ kind: "direct", peer_id: who.user.id }),
  });
  return { ...who, chatId: thread.id };
}

async function tell(who, text) {
  aliceWs.send({
    t: "send",
    d: { client_id: randomUUID(), chat_id: who.chatId, payload: { type: "text", text } },
  });
  await settle();
}

const sentTo = async (token) => forToken(await pushes(), token).length;

// The old network goes quiet without closing: the phone connects again while
// the server still holds the first socket, which only ends afterwards.
const nomad = await contact("nomad");
const oldLine = await connect(nomad);
oldLine.socket._socket.pause();
const newLine = await connect(nomad);
const oldEnded = new Promise((resolve) => oldLine.socket.once("close", resolve));
oldLine.socket._socket.resume();
await oldEnded;
await settle(600);
await tell(nomad, "куҷоӣ?");
const wrongly = await sentTo(nomad.pushToken);
check("a phone that changed networks is still online", wrongly === 0, `${wrongly} unwanted push(es)`);
newLine.socket.close();

const shared = `fcm-shared-${stamp}`;
const previous = await contact("previous", shared);
const current = await contact("current", shared);
await tell(previous, "як");
const forPrevious = await sentTo(shared);
await tell(current, "ду");
const forCurrent = (await sentTo(shared)) - forPrevious;
check(
  "a push token belongs to one account",
  forPrevious === 0 && forCurrent === 1,
  `${forPrevious} for the earlier account, ${forCurrent} for the later one`,
);

const departed = await contact("departed");
await tell(departed, "пеш");
const whileIn = await sentTo(departed.pushToken);
await api("/v1/auth/logout", {
  method: "POST",
  body: JSON.stringify({ refresh_token: departed.tokens.refresh_token }),
});
await tell(departed, "баъд");
const onceOut = (await sentTo(departed.pushToken)) - whileIn;
check(
  "a phone that signed out is not notified",
  whileIn === 1 && onceOut === 0,
  `${whileIn} signed in, ${onceOut} after`,
);

// --- the reader's language ----------------------------------------------------
console.log("\nlanguage");

/** The body of the next notification a closed phone gets. */
async function heard(who) {
  const earlier = await sentTo(who.pushToken);
  await tell(who, "салом");
  return forToken(await pushes(), who.pushToken)[earlier]?.body;
}

const silent = await contact("silent");
const english = await contact("english", undefined, { signIn: "en" });
const byToken = await contact("bytoken", undefined, { token: "tg" });
const bodies = [await heard(silent), await heard(english), await heard(byToken)];
check(
  "each phone is told in its own language, Russian when it named none",
  bodies.join(" | ") === "Новое сообщение | New message | Паёми нав",
  bodies.join(" | "),
);

/** Opens the app, saying `locale` or nothing, and closes it again. */
async function visit(who, locale) {
  const line = await connect(who, locale);
  line.socket.close();
  await settle(600);
}
await visit(silent, "en");
const afterHello = await heard(silent);
await visit(silent, undefined);
const afterSilence = await heard(silent);
check(
  "hello names it too, and saying nothing keeps it",
  afterHello === "New message" && afterSilence === "New message",
  `${afterHello} | ${afterSilence}`,
);

const refusedLine = await Promise.race([
  visit(silent, "uz").then(() => false),
  settle(4000).then(() => true),
]);
const afterStrange = await heard(silent);
const unknownAtSignIn = await register(`uzbek${stamp}@example.com`, `fcm-uzbek-${stamp}`, {
  signIn: "uz",
  token: "uz",
});
check(
  "a language we do not speak is ignored, never refused",
  !refusedLine && afterStrange === "New message" && !!unknownAtSignIn.user.id,
  `${afterStrange}`,
);

// --- mute ---------------------------------------------------------------------
console.log("\nmute");

const muter = await register(`muter${stamp}@example.com`, `fcm-muter-${stamp}`, { signIn: "en" });
const other = await register(`other${stamp}@example.com`, `fcm-other-${stamp}`);
const choir = await api("/v1/chats", {
  method: "POST",
  headers: { authorization: `Bearer ${alice.tokens.access_token}` },
  body: JSON.stringify({ kind: "group", title: "Choir", member_ids: [muter.user.id, other.user.id] }),
});
const mute = (muted) =>
  api(`/v1/chats/${choir.id}/settings`, {
    method: "PATCH",
    headers: { authorization: `Bearer ${muter.tokens.access_token}` },
    body: JSON.stringify({ muted }),
  });
const counts = async () => [await sentTo(muter.pushToken), await sentTo(other.pushToken)];
const gained = async (tallies) => (await counts()).map((n, i) => n - tallies[i]).join(" and ");
const say = () => tell({ chatId: choir.id }, "суруд");

let tallies = await counts();
await mute(true);
await say();
const whileMuted = await gained(tallies);
check("a muted chat is quiet for that person only", whileMuted === "0 and 1", whileMuted);

tallies = await counts();
await mute(false);
await say();
const onceUnmuted = await gained(tallies);
check("and speaks again once unmuted", onceUnmuted === "1 and 1", onceUnmuted);
const groupBodies = [
  forToken(await pushes(), muter.pushToken).at(-1)?.body,
  forToken(await pushes(), other.pushToken).at(-1)?.body,
];
check(
  "a group notification is in each language too",
  groupBodies.join(" | ") === "New message in a group | Новое сообщение в группе",
  groupBodies.join(" | "),
);

// A job as the gateway would have queued it before the chat was muted.
const queue = new Redis(REDIS_URL);
await mute(true);
tallies = await counts();
await enqueuePush(queue, {
  chat_id: choir.id,
  seq: 1,
  message_id: randomUUID(),
  sender_id: alice.user.id,
  recipient_ids: [muter.user.id, other.user.id],
  is_group: true,
  queued_at: Date.now() - 60_000,
});
await settle();
const queued = await gained(tallies);
check("mute is looked at when the push is sent", queued === "0 and 1", queued);

// --- a message deleted before it was delivered ------------------------------
console.log("\na message deleted before it was delivered");
await mute(false);

/** Sends to the choir and returns the job a slow queue would still hold. */
async function said() {
  const clientId = randomUUID();
  const ack = new Promise((resolve) => {
    const seen = (raw) => {
      const frame = JSON.parse(raw.toString());
      if (frame.t !== "sent" || frame.d.client_id !== clientId) return;
      aliceWs.socket.off("message", seen);
      resolve(frame.d);
    };
    aliceWs.socket.on("message", seen);
  });
  aliceWs.send({
    t: "send",
    d: { client_id: clientId, chat_id: choir.id, payload: { type: "text", text: "суруд" } },
  });
  const sent = await ack;
  await settle();
  return {
    chat_id: choir.id,
    seq: sent.seq,
    message_id: sent.id,
    sender_id: alice.user.id,
    recipient_ids: [muter.user.id, other.user.id],
    is_group: true,
    queued_at: Date.now(),
  };
}
const erase = (who, job, whom) =>
  api(`/v1/chats/${choir.id}/messages/${job.seq}?for=${whom}`, {
    method: "DELETE",
    headers: { authorization: `Bearer ${who.tokens.access_token}` },
  });
/** What each phone gets when the job is taken from the queue now. */
async function late(job) {
  const tallies = await counts();
  await enqueuePush(queue, job);
  await settle();
  return gained(tallies);
}

const stays = await said();
const stillThere = await late(stays);
const gone = await said();
await erase(alice, gone, "everyone");
const forNobody = await late(gone);
const hiddenByOne = await said();
await erase(muter, hiddenByOne, "me");
const forTheOther = await late(hiddenByOne);
await queue.quit();
check(
  "no push for a message deleted before it got there, or by the one it was for",
  stillThere === "1 and 1" && forNobody === "0 and 0" && forTheOther === "0 and 1",
  `${stillThere}; ${forNobody}; ${forTheOther}`,
);

// --- a sign-in on another phone -------------------------------------------
console.log("\na sign-in on another phone");

const owner = `owner${stamp}@example.com`;
const firstToken = `fcm-first-${stamp}`;
const secondToken = `fcm-second-${stamp}`;
const firstOfOwner = await register(owner, firstToken, { signIn: "en" });
const second = await register(owner, secondToken);
await settle();
const notices = forToken(await pushes(), firstToken);
const ownerList = (
  await api("/v1/me", { headers: { authorization: `Bearer ${firstOfOwner.tokens.access_token}` } })
).devices;
const secondShown = ownerList.find((d) => d.id !== firstOfOwner.deviceId)?.id;
check(
  "a phone that was there before is notified of it, by the id its device list has",
  notices.length === 1 && notices[0].data.type === "new_sign_in" &&
    ownerList.length === 2 && secondShown !== second.deviceId &&
    notices[0].data.device_id === secondShown && !("chat_id" in notices[0].data) &&
    notices[0].body === "Signed in on a new phone",
  `${notices.length} push(es): ${notices[0]?.body}`,
);
check("and the one that signed in is not", forToken(await pushes(), secondToken).length === 0);

aliceWs.socket.close();

const finalHealth = await (await fetch(`${WORKER}/health`)).json();
console.log(
  `\nworker: processed=${finalHealth.processed} sent=${finalHealth.sent} ` +
    `skippedOnline=${finalHealth.skippedOnline} retired=${finalHealth.retired}`,
);
check("the worker skipped at least one online device", finalHealth.skippedOnline >= 1);
check("the worker retired the dead token", finalHealth.retired >= 1);

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
process.exit(failures === 0 ? 0 : 1);
