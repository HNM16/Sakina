#!/usr/bin/env node
/**
 * The sign-in paths, and — the reason this file exists — proof that the ways
 * around SMS do not quietly become ways around having an account at all.
 *
 * Email is a far weaker identity than a phone number. One Gmail mailbox can be
 * written an unbounded number of ways, and every variant reaches the same
 * inbox. If each variant got its own account, "10,000 users" would mean
 * nothing. So the checks below are mostly about one question: does the server
 * recognise the same person?
 *
 *   node services/api/scripts/auth-smoke.mjs
 *
 * Expects the API and the gateway running with:
 *   TEST_IDENTITIES="qa@sakina.tj:000000"
 * and the same DATABASE_URL here as there.
 */
import { randomUUID } from "node:crypto";
import { createServer } from "node:http";
import { bansRepo, hashToken, HttpEmailProvider, sessionsRepo, usersRepo } from "@sakina/core";
import { createDb } from "@sakina/db";
import WebSocket from "ws";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const DATABASE =
  process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";

let failures = 0;

function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function call(method, path, { body, token, headers } = {}) {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...headers,
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

const post = (path, body) => call("POST", path, { body });
const email = (value) => ({ kind: "email", value });
const me = (token) => call("GET", "/v1/me", { token });
const refresh = (token) => post("/v1/auth/refresh", { refresh_token: token });

async function requestCode(identity) {
  const requested = await post("/v1/auth/otp/request", { identity, locale: "tg" });
  return requested.body?.dev_code;
}

const verify = (identity, code, deviceId) =>
  post("/v1/auth/otp/verify", {
    identity,
    code,
    device: deviceId ? { ...device(), device_id: deviceId } : device(),
  });

/** How many answers came back with each status, as "200x1 401x4". */
function tally(responses) {
  const counts = {};
  for (const { status } of responses) counts[status] = (counts[status] ?? 0) + 1;
  return Object.entries(counts)
    .map(([status, n]) => `${status}x${n}`)
    .join(" ");
}

function device(name = "Test device") {
  return { device_id: randomUUID(), platform: "android", name };
}

/** Full signup/sign-in round trip. Returns the user id, or the error. */
async function signIn(email, { deviceId, invite, name } = {}) {
  const identity = { kind: "email", value: email };
  const requested = await post("/v1/auth/otp/request", { identity, locale: "tg" });
  if (requested.status !== 200) return { error: requested.body?.error, status: requested.status };

  const code = requested.body.dev_code;
  const verified = await post("/v1/auth/otp/verify", {
    identity,
    code,
    device: deviceId ? { ...device(name), device_id: deviceId } : device(name),
    ...(invite ? { invite_code: invite } : {}),
  });

  if (verified.status !== 200) return { error: verified.body?.error, status: verified.status };
  return {
    userId: verified.body.user.id,
    user: verified.body.user,
    isNew: verified.body.is_new_user,
    tokens: verified.body.tokens,
  };
}

/** A signed-in socket that keeps every frame it is sent. */
async function connect(token, deviceId) {
  const socket = new WebSocket(GATEWAY);
  const frames = [];
  socket.on("message", (raw) => frames.push(JSON.parse(raw.toString())));
  await new Promise((resolve, reject) => socket.once("open", resolve).once("error", reject));
  socket.send(JSON.stringify({ t: "hello", d: { v: 1, token, device_id: deviceId } }));
  const closed = new Promise((resolve) => socket.once("close", () => resolve(true)));
  const next = async (tag) => {
    for (const deadline = Date.now() + 5000; Date.now() < deadline; ) {
      const found = frames.find((f) => f.t === tag);
      if (found) return found.d;
      await new Promise((resolve) => setTimeout(resolve, 20));
    }
    return null;
  };
  return {
    next,
    close: () => socket.close(),
    isClosedWithin: (ms) =>
      Promise.race([closed, new Promise((resolve) => setTimeout(() => resolve(false), ms))]),
  };
}

const health = await (await fetch(`${API}/health`)).json();
console.log(`\nSakina auth smoke test`);
console.log(
  `  email=${health.email_provider}  dev_mode=${health.otp_dev_mode}  invite_only=${health.invite_only}\n`,
);

// --- the core requirement -------------------------------------------------
console.log("one person, one account");

const stamp = Date.now().toString().slice(-8);
const base = `nekruztest${stamp}`;
// A realistic dotted variant. Note: consecutive dots are not a valid address at
// all, so the interesting case is single dots in plausible places.
const dottedVariant = `ne.kruz.test${stamp}`;

const first = await signIn(`${base}@gmail.com`);
check("a new address creates an account", first.isNew === true, first.error?.message);

// Gmail ignores dots entirely. Without canonicalisation this is a free
// second account.
const dotted = await signIn(`${dottedVariant}@gmail.com`);
check(
  "Gmail dot variants resolve to the SAME account",
  dotted.userId === first.userId && dotted.isNew === false,
  dotted.userId === first.userId ? "" : "created a duplicate",
);

const plusTagged = await signIn(`${base}+sakina@gmail.com`);
check(
  "plus-tagged addresses resolve to the SAME account",
  plusTagged.userId === first.userId && plusTagged.isNew === false,
);

const googlemail = await signIn(`${base}@googlemail.com`);
check(
  "googlemail.com resolves to the SAME account as gmail.com",
  googlemail.userId === first.userId && googlemail.isNew === false,
);

const shouty = await signIn(`${base.toUpperCase()}@GMAIL.COM`);
check("case is ignored", shouty.userId === first.userId && shouty.isNew === false);

const combined = await signIn(`${dottedVariant.toUpperCase()}+beta@GoogleMail.com`);
check(
  "all tricks combined still resolve to the SAME account",
  combined.userId === first.userId && combined.isNew === false,
);

// Yandex and Mail.ru matter more than Gmail for this audience.
const yandexBase = `farrukh.test${stamp}`;
const yandex = await signIn(`${yandexBase}@yandex.ru`);
const yandexAlias = await signIn(`${yandexBase.replace(".", "-")}+tag@ya.ru`);
check(
  "ya.ru and yandex.ru with dot/hyphen swap are the SAME account",
  yandexAlias.userId === yandex.userId && yandexAlias.isNew === false,
);

// --- and it must not over-merge -------------------------------------------
console.log("\ndistinct people stay distinct");

const other = await signIn(`someone.else${stamp}@gmail.com`);
check("a genuinely different address gets its own account", other.userId !== first.userId);

// Dots are meaningless at Gmail but MEANINGFUL almost everywhere else.
// Stripping them globally would merge two strangers and lock one out.
const corpA = await signIn(`a.b${stamp}@example.com`);
const corpB = await signIn(`ab${stamp}@example.com`);
check(
  "dots are NOT stripped on non-Gmail domains",
  // Both must exist AND differ. Without the first clause, two signups blocked
  // by a rate limit would both be `undefined` and read as a pass.
  !!corpA.userId && !!corpB.userId && corpA.userId !== corpB.userId,
  !corpA.userId || !corpB.userId
    ? `signup blocked (${corpA.error?.code ?? corpA.status}/${corpB.error?.code ?? corpB.status})`
    : corpA.userId === corpB.userId
      ? "merged two different people"
      : "",
);

// --- disposable addresses -------------------------------------------------
console.log("\nthrowaway addresses");

const disposable = await signIn(`whoever${stamp}@mailinator.com`);
check(
  "known disposable domains are refused",
  disposable.status === 403,
  disposable.error?.message ?? `status ${disposable.status}`,
);

// --- reserved test identities ---------------------------------------------
console.log("\nreserved test identity (App Store review, and building abroad)");

const reserved = await post("/v1/auth/otp/verify", {
  identity: { kind: "email", value: "qa@sakina.tj" },
  code: "000000",
  device: device("Reviewer"),
});
check(
  "reserved identity + correct code signs in with nothing sent",
  reserved.status === 200,
  `status ${reserved.status}`,
);

const reservedWrong = await post("/v1/auth/otp/verify", {
  identity: { kind: "email", value: "qa@sakina.tj" },
  code: "999999",
  device: device("Reviewer"),
});
check(
  "reserved identity + WRONG code is refused",
  reservedWrong.status === 401,
  `status ${reservedWrong.status}`,
);

const guessing = await post("/v1/auth/otp/verify", {
  identity: { kind: "email", value: `stranger${stamp}@gmail.com` },
  code: "000000",
  device: device("Attacker"),
});
check(
  "a reserved code does NOT work on any other address",
  guessing.status === 401,
  `status ${guessing.status}`,
);

// --- per-device signup ceiling --------------------------------------------
console.log("\ncost per account");

const sharedDevice = randomUUID();
const results = [];
for (let i = 0; i < 5; i += 1) {
  results.push(await signIn(`farm${stamp}n${i}@gmail.com`, { deviceId: sharedDevice }));
}
const created = results.filter((r) => r.isNew).length;
const blocked = results.filter((r) => r.status === 429).length;
check(
  "one device cannot farm unlimited accounts",
  // Must have created some and then been stopped — "0 created, 5 blocked" would
  // mean a different limit fired first and this one was never exercised.
  created > 0 && created <= 3 && blocked > 0,
  `${created} created, ${blocked} blocked`,
);

const turnedAway = `farm${stamp}n${results.findIndex((r) => r.status === 429)}@gmail.com`;
const elsewhere = await signIn(turnedAway);
check("a refused signup leaves no account", elsewhere.isNew === true, elsewhere.error?.message);

const rushDevice = randomUUID();
const rushers = Array.from({ length: 8 }, (_, i) => email(`rush${stamp}n${i}@gmail.com`));
const rushCodes = await Promise.all(rushers.map(requestCode));
const rush = await Promise.all(rushers.map((who, i) => verify(who, rushCodes[i], rushDevice)));
check(
  "one device creates three accounts, even all at once",
  tally(rush) === "200x3 429x5",
  tally(rush),
);

const member = await signIn(`host${stamp}@example.com`);
const asked = await Promise.all(
  Array.from({ length: 12 }, () =>
    call("POST", "/v1/auth/invites", { token: member.tokens?.access_token }),
  ),
);
const held = await call("GET", "/v1/auth/invites", { token: member.tokens?.access_token });
check(
  "a member has one invitation with five uses, even asked at once",
  tally(asked) === "201x12" && new Set(asked.map((a) => a.body.code)).size === 1 &&
    held.body?.invites?.length === 1 && held.body.invites[0].remaining_uses === 5,
  tally(asked),
);

// --- codes ----------------------------------------------------------------
console.log("\ncodes");

const guessed = email(`guess${stamp}@example.com`);
const real = await requestCode(guessed);
const wrong = real === "111111" ? "222222" : "111111";
const guesses = await Promise.all(Array.from({ length: 20 }, () => verify(guessed, wrong)));
const tooLate = await verify(guessed, real);
check(
  "a code allows five guesses, even all at once",
  tally(guesses) === "401x5 429x15" && tooLate.status === 429,
  `${tally(guesses)}, then ${tooLate.status}`,
);

const single = email(`once${stamp}@example.com`);
const onceCode = await requestCode(single);
const uses = await Promise.all(Array.from({ length: 5 }, () => verify(single, onceCode)));
const again = await verify(single, onceCode);
check(
  "a code signs in once, even all at once",
  tally(uses) === "200x1 401x4" && again.status === 401,
  `${tally(uses)}, then ${again.status}`,
);

const renewed = email(`renew${stamp}@example.com`);
const older = await requestCode(renewed);
let newer = await requestCode(renewed);
while (newer === older) newer = await requestCode(renewed);
const beforeUse = await verify(renewed, older);
const current = await verify(renewed, newer);
const afterUse = await verify(renewed, older);
check(
  "only the newest code counts",
  beforeUse.status === 401 && current.status === 200 && afterUse.status === 401,
  `${beforeUse.status} ${current.status} ${afterUse.status}`,
);

const outside = { "x-forwarded-for": "203.0.113.5" };
const remote = await call("POST", "/v1/auth/otp/request", {
  body: { identity: email(`outside${stamp}@example.com`), locale: "tg" },
  headers: outside,
});
const remoteInbox = await call("GET", "/v1/auth/dev/inbox", { headers: outside });
check(
  "a code is shown only on this network",
  remote.status === 200 && remote.body.dev_code === undefined && remoteInbox.status === 404,
  `request ${remote.status}, inbox ${remoteInbox.status}`,
);

// --- addresses -------------------------------------------------------------
console.log("\naddresses");

const outlook = await signIn(`provider${stamp}@outlook.com`);
const hotmail = await signIn(`provider${stamp}@hotmail.com`);
check(
  "mailboxes at different domains of one provider stay distinct people",
  outlook.isNew === true && hotmail.isNew === true && outlook.userId !== hotmail.userId,
);

const subdomain = await signIn(`whoever${stamp}@inbox.mailinator.com`);
const deeper = await signIn(`whoever${stamp}@a.b.mailinator.com`);
check(
  "a throwaway domain includes its subdomains",
  subdomain.status === 403 && deeper.status === 403,
  `${subdomain.status ?? "signed up"}, ${deeper.status ?? "signed up"}`,
);

const phone = { kind: "phone", value: `+9929${stamp}` };
const byPhone = await verify(phone, await requestCode(phone));
check(
  "a new phone account has no name",
  byPhone.status === 200 && byPhone.body.user.display_name === "",
  JSON.stringify(byPhone.body?.user?.display_name ?? byPhone.status),
);

// --- what others see of a new account --------------------------------------
console.log("\nthe address stays private");

// Words that nothing but this address contains.
const word = () =>
  Array.from({ length: 9 }, () => "bdfgkmnprstvz"[Math.floor(Math.random() * 13)]).join("");
const words = [word(), word()];
const hiddenDevice = randomUUID();
const viewerDevice = randomUUID();
const hidden = await signIn(`${words[0]}.${words[1]}@example.com`, { deviceId: hiddenDevice });
const viewer = await signIn(`viewer${stamp}@example.com`, { deviceId: viewerDevice });

const viewerSocket = await connect(viewer.tokens.access_token, viewerDevice);
await viewerSocket.next("ready");
const room = await call("POST", "/v1/chats", {
  token: hidden.tokens.access_token,
  body: { kind: "group", title: "Room", member_ids: [viewer.userId] },
});
const chatFrame = await viewerSocket.next("chat");
viewerSocket.close();
const direct = await call("POST", "/v1/chats", {
  token: viewer.tokens.access_token,
  body: { kind: "direct", peer_id: hidden.userId },
});

/** Every way a person reaches a phone, each with the name it carries. */
async function namesSeen() {
  const token = viewer.tokens.access_token;
  const list = await call("GET", "/v1/chats", { token });
  const members = await call("GET", `/v1/chats/${room.body.id}/members`, { token });
  const card = await call("GET", `/v1/people/${hidden.userId}`, { token });
  const socket = await connect(token, viewerDevice);
  const ready = await socket.next("ready");
  socket.close();
  const ownSocket = await connect(hidden.tokens.access_token, hiddenDevice);
  const ownReady = await ownSocket.next("ready");
  ownSocket.close();
  const own = await me(hidden.tokens.access_token);

  const of = (people) => people?.find((p) => p.id === hidden.userId)?.display_name;
  const names = {
    "chat list": of(list.body?.chats.find((c) => c.id === direct.body.id)?.members),
    "member list": of(members.body?.members),
    "ready frame": of(ready?.chats.find((c) => c.id === room.body.id)?.members),
    "person card": card.body?.display_name,
    "own ready frame": ownReady?.user.display_name,
    "own profile": own.body?.user.display_name,
  };
  return { names, seen: JSON.stringify([list.body, members.body, card.body, ready]) };
}

/** Which of them do not say "no name", and whether the address shows. */
function leaks({ names, seen }) {
  const named = Object.entries(names).filter(([, name]) => name !== "");
  const shown = words.filter((w) => seen.includes(w));
  return [...named.map(([where, name]) => `${where}: ${name}`), ...shown].join(", ");
}

const atSignUp = [hidden.user.display_name, JSON.stringify(chatFrame), JSON.stringify(direct.body)];
check(
  "signing up gives nobody a piece of the address",
  atSignUp[0] === "" &&
    chatFrame?.members.length === 2 &&
    words.every((w) => !atSignUp[1].includes(w) && !atSignUp[2].includes(w)),
);
const fresh = await namesSeen();
check("a new account has no name anywhere", leaks(fresh) === "", leaks(fresh));

// An account made before this rule still holds a name taken from its address.
const { sql } = createDb(DATABASE, { max: 1 });
await sql`update users set display_name = ${words.join(".")} where id = ${hidden.userId}`;
const longStanding = await namesSeen();
await sql.end();
check("a stored placeholder is never sent", leaks(longStanding) === "", leaks(longStanding));

// --- sessions --------------------------------------------------------------
console.log("\nsessions");

const { sql: clock } = createDb(DATABASE, { max: 1 });
/**
 * Puts a phone's latest sign-in this many hours back. One signed in for more
 * than a day signs others out without a code.
 */
const settle = (deviceId, hours = 25) =>
  clock`update devices set signed_in_at = now() - make_interval(hours => ${hours}) where id = ${deviceId}`;

const lost = await signIn(`lost${stamp}@example.com`);
const answer = await refresh(lost.tokens.refresh_token);
const repeat = await refresh(lost.tokens.refresh_token);
const stillIn = await me(repeat.body?.access_token);
check(
  "a repeated refresh gets the same answer",
  answer.status === 200 &&
    repeat.status === 200 &&
    repeat.body.refresh_token === answer.body.refresh_token &&
    stillIn.status === 200,
  `${answer.status} ${repeat.status}`,
);

const onwards = await refresh(answer.body?.refresh_token);
const stale = await refresh(lost.tokens.refresh_token);
const further = await refresh(onwards.body?.refresh_token);
check(
  "the chain goes on after a repeat",
  onwards.status === 200 &&
    onwards.body.refresh_token !== answer.body.refresh_token &&
    stale.status === 401 &&
    further.status === 200,
  `next ${onwards.status}, old ${stale.status}, after ${further.status}`,
);

const eager = await signIn(`eager${stamp}@example.com`);
const together = await Promise.all(
  Array.from({ length: 10 }, () => refresh(eager.tokens.refresh_token)),
);
const distinct = new Set(together.map((r) => r.body?.refresh_token));
check(
  "refreshes arriving together agree",
  tally(together) === "200x10" && distinct.size === 1,
  `${tally(together)}, ${distinct.size} different token(s)`,
);

const leaver = await signIn(`leaver${stamp}@example.com`);
const out = await post("/v1/auth/logout", { refresh_token: leaver.tokens.refresh_token });
const meAfter = await me(leaver.tokens.access_token);
const refreshAfter = await refresh(leaver.tokens.refresh_token);
check(
  "signing out ends the session",
  out.status === 204 && meAfter.status === 401 && refreshAfter.status === 401,
  `${out.status} ${meAfter.status} ${refreshAfter.status}`,
);

const firstPhone = randomUUID();
const secondPhone = randomUUID();
const kept = await signIn(`phones${stamp}@example.com`, { deviceId: firstPhone });
const dropped = await signIn(`phones${stamp}@example.com`, { deviceId: secondPhone });
const stranger = await signIn(`stranger.two${stamp}@example.com`);

const notTheirs = await call("DELETE", `/v1/devices/${firstPhone}`, {
  token: stranger.tokens.access_token,
});
const untouched = await me(kept.tokens.access_token);
check(
  "someone else's phone cannot",
  notTheirs.status === 404 && untouched.status === 200,
  `${notTheirs.status} ${untouched.status}`,
);

const removed = await call("DELETE", `/v1/devices/${secondPhone}`, {
  token: kept.tokens.access_token,
});
const goneMe = await me(dropped.tokens.access_token);
const goneRefresh = await refresh(dropped.tokens.refresh_token);
const stays = await me(kept.tokens.access_token);
check(
  "another of your phones can be signed out",
  removed.status === 204 &&
    goneMe.status === 401 &&
    goneRefresh.status === 401 &&
    stays.status === 200,
  `${removed.status} ${goneMe.status} ${goneRefresh.status} ${stays.status}`,
);

const outcomes = [];
let desk;
for (let round = 0; round < 8; round++) {
  // An address may ask for five codes an hour, so four rounds to an account.
  const who = `busy${stamp}n${Math.floor(round / 4)}@example.com`;
  if (round % 4 === 0) desk = await signIn(who);
  const deviceId = randomUUID();
  let newest = (await signIn(who, { deviceId })).tokens.refresh_token;
  let signedOut = false;
  const refreshing = (async () => {
    while (!signedOut) {
      const next = await refresh(newest);
      if (next.status !== 200) return;
      newest = next.body.refresh_token;
    }
  })();
  const gone = await call("DELETE", `/v1/devices/${deviceId}`, {
    token: desk.tokens.access_token,
  });
  signedOut = true;
  await refreshing;
  outcomes.push({ status: gone.status === 204 ? (await refresh(newest)).status : gone.status });
}
check("signing a phone out holds while it refreshes", tally(outcomes) === "401x8", tally(outcomes));

// --- why a sign-in ended ----------------------------------------------------
console.log("\nwhy a sign-in ended");

/** One account on one more phone, with what a test needs to speak for it. */
async function phoneOf(who, name, deviceId = randomUUID()) {
  const session = await signIn(who, { deviceId, name });
  return { ...session, deviceId, access: session.tokens.access_token, token: session.tokens.refresh_token };
}
const refused = async (token) => (await refresh(token)).body?.error ?? {};
const others = (phone) => call("DELETE", "/v1/devices/others", { token: phone.access });
const signOut = (from, deviceId) => call("DELETE", `/v1/devices/${deviceId}`, { token: from.access });
/** Code and message as ever, and nothing beside them. */
const saysNothing = (error) =>
  error.code === "unauthorized" &&
  error.message === "invalid or expired refresh token" &&
  Object.keys(error).sort().join(" ") === "code message";

const owner3 = `three${stamp}@example.com`;
const desk3 = await phoneOf(owner3, "Desk phone");
const pocket = await phoneOf(owner3, "Pocket");
const shelf = await phoneOf(owner3, "Shelf");
const [deskLine, pocketLine, shelfLine] = [
  await connect(desk3.access, desk3.deviceId),
  await connect(pocket.access, pocket.deviceId),
  await connect(shelf.access, shelf.deviceId),
];
for (const line of [deskLine, pocketLine, shelfLine]) await line.next("ready");

const sweptFrom = Date.now();
const swept = await others(desk3);
const sweptTo = Date.now();
const closedBoth = (await pocketLine.isClosedWithin(2000)) && (await shelfLine.isClosedWithin(2000));
const after = [await me(desk3.access), await me(pocket.access), await me(shelf.access)];
const listed = after[0].body?.devices.map((d) => d.id);
check(
  "every other device can be signed out at once",
  swept.status === 204 && closedBoth && !(await deskLine.isClosedWithin(200)) &&
    after.map((r) => r.status).join(" ") === "200 401 401" &&
    listed?.length === 1 && listed[0] === desk3.deviceId,
  `${swept.status}, then ${after.map((r) => r.status).join(" ")}`,
);
deskLine.close();

const why = await refused(pocket.token);
check(
  "a phone signed out from another hears which, and when",
  why.code === "unauthorized" &&
    why.message === "invalid or expired refresh token" &&
    why.reason === "other_device" &&
    why.device_name === "Desk phone" &&
    why.at >= sweptFrom - 2000 && why.at <= sweptTo + 2000,
  JSON.stringify(why),
);
const elsewhereSaid = [
  (await me(shelf.access)).body?.error,
  (await post("/v1/auth/logout", { refresh_token: shelf.token })).body?.error,
];
check(
  "only a refused refresh says why",
  elsewhereSaid.every((e) => e && !("reason" in e) && !("at" in e) && !("device_name" in e)),
  JSON.stringify(elsewhereSaid),
);
check("a token never issued gets no reason", saysNothing(await refused(randomUUID())));

const turning = await phoneOf(owner3, "Turning");
const newest = (await refresh(turning.token)).body.refresh_token;
await signOut(desk3, turning.deviceId);
const [spent, latest] = [await refused(turning.token), await refused(newest)];
check(
  "a token already replaced gets no reason",
  saysNothing(spent) && latest.reason === "other_device",
  `${spent.reason ?? "none"}, then ${latest.reason}`,
);

await phoneOf(owner3, "Turning", turning.deviceId);
check("nor does one from before the phone signed in again", saysNothing(await refused(newest)));

const nameless = await phoneOf(owner3, undefined);
const unnamedId = randomUUID();
const unnamedDesk = await signIn(owner3, { deviceId: unnamedId, name: "unknown" });
await settle(unnamedId);
await call("DELETE", `/v1/devices/${nameless.deviceId}`, { token: unnamedDesk.tokens.access_token });
const bySomething = await refused(nameless.token);
check(
  "a device with no name is null",
  bySomething.reason === "other_device" && bySomething.device_name === null,
  JSON.stringify(bySomething),
);

const wordy = await phoneOf(owner3, `  Desk\n\u202e\u0007 phone ${"x".repeat(80)}`);
await settle(wordy.deviceId);
await call("DELETE", `/v1/devices/${desk3.deviceId}`, { token: wordy.access });
const byWordy = await refused(desk3.token);
check(
  "the name of a device is one line, cut short, with nothing that cannot be seen",
  byWordy.device_name === `Desk phone ${"x".repeat(29)}`,
  JSON.stringify(byWordy.device_name),
);

const own = await phoneOf(owner3, "Own");
await signOut(own, own.deviceId.toUpperCase());
const byItself = await refused(own.token);
check(
  "a phone that removed itself hears it was this one",
  byItself.reason === "you" && typeof byItself.at === "number" && !("device_name" in byItself),
  JSON.stringify(byItself),
);

const { sql: store, db } = createDb(DATABASE, { max: 4 });
const idle = await phoneOf(`idle${stamp}@example.com`, "Idle");
const ranOut = new Date(Date.now() - 86_400_000);
await store`update sessions set expires_at = ${ranOut.toISOString()} where refresh_token_hash = ${hashToken(idle.token)}`;
const unused = await refused(idle.token);
const busyPhone = await phoneOf(`idle${stamp}@example.com`, "Busy");
await settle(busyPhone.deviceId);
await others(busyPhone);
const unusedStill = await refused(idle.token);
check(
  "a session left unused has expired, whatever happens to it later",
  unused.reason === "expired" && unused.at === ranOut.getTime() &&
    unusedStill.reason === "expired" && unusedStill.at === ranOut.getTime(),
  `${unused.reason}, then ${unusedStill.reason}`,
);

const barred = await phoneOf(`barred${stamp}@example.com`, "Barred");
await bansRepo.banUserAndDevices(db, barred.userId, { reason: "kept to ourselves" });
const whileBanned = await refused(barred.token);
check(
  "a banned account hears that, and nothing about why",
  whileBanned.reason === "banned" &&
    Object.keys(whileBanned).sort().join(" ") === "at code message reason",
  JSON.stringify(whileBanned),
);
await bansRepo.liftBans(db, "user", barred.userId, "test");
check("once the ban is lifted nothing is said", saysNothing(await refused(barred.token)));

// A ban that finds the session still open ends it at the refresh.
const late = await phoneOf(`late${stamp}@example.com`, "Late");
await store`insert into bans (subject, subject_id, reason) values ('user', ${late.userId}, 'test')`;
const foundOut = await refused(late.token);
check("a ban met at the refresh is said too", foundOut.reason === "banned", JSON.stringify(foundOut));

const duels = [];
let account;
for (let round = 0; round < 8; round++) {
  if (round % 4 === 0) account = `duel${stamp}n${round / 4}@example.com`;
  const a = await phoneOf(account, "A");
  const b = await phoneOf(account, "B");
  await settle(a.deviceId, 26);
  await settle(b.deviceId);
  await Promise.all([others(a), others(b)]);
  const left = [await me(a.access), await me(b.access)].filter((r) => r.status === 200).length;
  duels.push(left);
}
check(
  "two phones asking at once leave one signed in",
  duels.every((left) => left === 1),
  duels.join(" "),
);

// A sign-in saves the phone and then makes its session. The others are signed
// out between the two here, step by step, so that nothing is left to timing.
const caller = await phoneOf(`listed${stamp}@example.com`, "Caller");
await settle(caller.deviceId);
const arriving = randomUUID();
await usersRepo.upsertDevice(db, {
  deviceId: arriving,
  userId: caller.userId,
  platform: "android",
  name: "Arriving",
});
await usersRepo.retireOtherDevices(db, caller.userId, caller.deviceId);
await sessionsRepo.createSession(db, caller.userId, arriving);
const inList = (await me(caller.access)).body?.devices.map((d) => d.name) ?? [];
check(
  "a phone that is signed in is in the device list",
  inList.includes("Arriving"),
  `${inList.length} listed`,
);

/** How many connections to this database are waiting for another. */
async function waitingNow() {
  const [{ n }] = await store`
    select count(*)::int as n from pg_stat_activity
    where datname = current_database() and cardinality(pg_blocking_pids(pid)) > 0`;
  return n;
}
/** Until that many wait, or until `sooner` settles. False when neither came. */
async function untilWaiting(count, sooner) {
  let over = false;
  const settled = () => (over = true);
  sooner?.then(settled, settled);
  for (const deadline = Date.now() + 5000; Date.now() < deadline; ) {
    if (over || (await waitingNow()) >= count) return true;
    await new Promise((resolve) => setTimeout(resolve, 20));
  }
  return false;
}
/**
 * Holds one device row, starts `run`, which has to wait there, does `meanwhile`
 * and lets go. Nothing is left to timing.
 */
async function whileHeld(deviceId, run, meanwhile) {
  let release;
  const released = new Promise((resolve) => (release = resolve));
  let holder;
  await new Promise((resolve) => {
    holder = store.begin(async (tx) => {
      await tx`select id from devices where id = ${deviceId} for no key update`;
      resolve();
      await released;
    });
  });
  const running = run().then(
    () => "done",
    (err) => err.message,
  );
  const waited = await untilWaiting(1);
  const seen = await meanwhile();
  release();
  await holder;
  return { waited, seen, ended: await running };
}
/** Two more devices of an account. The one with the higher id is saved first. */
async function pairOf(userId) {
  const [low, high] = [randomUUID(), randomUUID()].sort();
  for (const deviceId of [high, low]) {
    await usersRepo.upsertDevice(db, { deviceId, userId, platform: "android", name: "Pair" });
  }
  return [low, high];
}

// A sign-in that begins while the others are being signed out comes after them.
const [early] = await pairOf(caller.userId);
const newcomer = randomUUID();
let signingIn;
const sweep = await whileHeld(
  early,
  () => usersRepo.retireOtherDevices(db, caller.userId, caller.deviceId),
  async () => {
    await usersRepo.upsertDevice(db, {
      deviceId: newcomer,
      userId: caller.userId,
      platform: "android",
      name: "Newcomer",
    });
    signingIn = sessionsRepo.createSession(db, caller.userId, newcomer);
    return untilWaiting(2, signingIn);
  },
);
await signingIn;
const newcomerIn = await sessionsRepo.isSessionLive(db, caller.userId, newcomer);
const newcomerListed = (await me(caller.access)).body?.devices.some((d) => d.name === "Newcomer");
check(
  "a phone signing in while the others are signed out stays, and is listed",
  sweep.waited && sweep.seen && sweep.ended === "done" && newcomerIn && newcomerListed === true,
  `${newcomerIn ? "signed in" : "signed out"}, ${newcomerListed ? "listed" : "not listed"}`,
);

// Whatever takes several device rows takes them in the order of their ids: while
// the first is held here, it waits there and has not touched the second.
async function inOrder([low, high], run) {
  const { waited, seen, ended } = await whileHeld(low, run, () =>
    store`select id from devices where id = ${high} for update nowait`.then(
      () => true,
      () => false,
    ),
  );
  const detail = `waited ${waited}, second row free ${seen}, ${ended}`;
  return { ok: waited && seen && ended === "done", detail };
}

const pushPair = await pairOf(caller.userId);
const pushToken = `token-${randomUUID()}`;
const moveTo = (deviceId) =>
  usersRepo.setPushToken(db, { deviceId, userId: caller.userId, token: pushToken, provider: "fcm" });
await moveTo(pushPair[1]);
const moving = await inOrder(pushPair, () => moveTo(pushPair[0]));
const holders = await store`select id from devices where push_token = ${pushToken}`;
check(
  "a push token moving takes device rows in order",
  moving.ok && holders.length === 1 && holders[0].id === pushPair[0],
  moving.detail,
);
const sweeping = await inOrder(await pairOf(caller.userId), () =>
  usersRepo.retireOtherDevices(db, caller.userId, caller.deviceId),
);
check("so does signing out all others", sweeping.ok, sweeping.detail);
const banning = await inOrder(await pairOf(caller.userId), () =>
  bansRepo.banUserAndDevices(db, caller.userId, { reason: "test" }),
);
check("and so does a ban", banning.ok, banning.detail);
await store.end();

// --- signing out from a new phone -------------------------------------------
console.log("\nsigning out from a new phone");
{

const signOutCode = (phone) => call("POST", "/v1/devices/code", { token: phone.access, body: {} });
const signOutWith = (from, deviceId, code) =>
  call("DELETE", `/v1/devices/${deviceId}`, { token: from.access, body: { code } });
const answerOf = (r) => `${r.status} ${r.body?.error?.code ?? ""}`.trim();
const answers = (all) => all.map(answerOf).join(", ");
const askedFor = (r) => r.status === 403 && r.body.error.code === "code_required";
const stillSignedIn = async (phone) => (await me(phone.access)).status === 200;
/** The id under which `phone` is shown the one with this name. */
const idFor = async (phone, name) =>
  (await me(phone.access)).body?.devices?.find((d) => d.name === name)?.id;

const guarded = `guard${stamp}@example.com`;
const elder = await phoneOf(guarded, "Elder");
const elderLine = await connect(elder.access, elder.deviceId);
await elderLine.next("ready");
const newest1 = await phoneOf(guarded, "Newest");
const told = await elderLine.next("new_sign_in");
check(
  "the other phones are told of a sign-in",
  told?.id && told.id === (await idFor(elder, "Newest")) && told.name === "Newest" && told.platform === "android" &&
    typeof told.signed_in_at === "number",
  JSON.stringify(told),
);
const newestLine = await connect(newest1.access, newest1.deviceId);
await newestLine.next("ready");
await new Promise((resolve) => setTimeout(resolve, 300));
check("and the one that signed in is not", (await newestLine.next("error")) === null);
elderLine.close();
newestLine.close();
const times = (await me(newest1.access)).body.devices.map((d) => d.signed_in_at);
check("the device list says when each signed in",
  times.length === 2 && times.every((t) => typeof t === "number"), JSON.stringify(times));

const bare = [await signOut(newest1, elder.deviceId), await others(newest1)];
check(
  "a phone signed in today is asked for a code to sign out an earlier one",
  bare.every(askedFor) && (await stillSignedIn(elder)),
  answers(bare),
);
const signInCode = await requestCode(email(guarded));
const withSignInCode = await signOutWith(newest1, elder.deviceId, signInCode);
check("a sign-in code does not do", askedFor(withSignInCode) && (await stillSignedIn(elder)),
  answerOf(withSignInCode));
const sentCode = await signOutCode(newest1);
const asSignIn = await verify(email(guarded), sentCode.body?.dev_code);
check(
  "the sign-out code does not sign in",
  sentCode.status === 200 && sentCode.body.expires_in === 600 && asSignIn.status === 401,
  `${sentCode.status} ${asSignIn.status}`,
);
const third = await phoneOf(guarded, "Third");
const borrowed = await signOutWith(third, elder.deviceId, sentCode.body.dev_code);
check("it serves only the phone that asked for it",
  askedFor(borrowed) && (await stillSignedIn(elder)), answerOf(borrowed));
const newerGone = await signOutWith(newest1, third.deviceId, sentCode.body.dev_code);
const elderGone = await signOutWith(newest1, elder.deviceId, sentCode.body.dev_code);
check(
  "a code that is not needed is left for the sign-out that needs it",
  newerGone.status === 204 && elderGone.status === 204 && !(await stillSignedIn(elder)),
  answers([newerGone, elderGone]),
);

const home = await phoneOf(`home${stamp}@example.com`, "Home");
const today = await phoneOf(`home${stamp}@example.com`, "Today");
const homeShown = await idFor(today, "Home");
check(
  "a phone is shown its own id, and the others by an id that signs nobody in",
  (await idFor(today, "Today")) === today.deviceId && (await idFor(home, "Home")) === home.deviceId &&
    !!homeShown && homeShown !== home.deviceId,
);
await signIn(`elsewhere${stamp}@example.com`, { deviceId: homeShown });
check("a sign-in with an id from that list leaves every phone signed in", await stillSignedIn(home));
const byShown = [
  await signOut(today, homeShown),
  await signOutWith(today, homeShown, (await signOutCode(today)).body.dev_code),
];
check(
  "and that id signs the phone out, with the code where one is needed",
  askedFor(byShown[0]) && byShown[1].status === 204 && !(await stillSignedIn(home)),
  answers(byShown),
);

const crowded = `crowd${stamp}@example.com`;
const calm = await phoneOf(crowded, "Calm");
const busy = await phoneOf(crowded, "Busy");
let lastOfBusy = 0;
for (let i = 0; i < 26; i += 1) {
  const batch = Array.from({ length: 50 }, () => call("GET", "/v1/chats", { token: busy.access }));
  lastOfBusy = (await Promise.all(batch)).at(-1).status;
}
const busyShown = await idFor(calm, "Busy");
const outOfTurn = busyShown ? await signOut(calm, busyShown) : null;
check(
  "however many requests one phone has made, another can still sign it out",
  lastOfBusy === 429 && outOfTurn?.status === 204 && !(await stillSignedIn(busy)),
  `${lastOfBusy}, ${outOfTurn?.status}`,
);

const swept1 = `sweep${stamp}@example.com`;
const before = await phoneOf(swept1, "Before");
const after1 = await phoneOf(swept1, "After");
const forAll = (await signOutCode(after1)).body.dev_code;
const allGone = await call("DELETE", "/v1/devices/others", {
  token: after1.access,
  body: { code: forAll },
});
check("the code signs out all the others too",
  allGone.status === 204 && !(await stillSignedIn(before)), answerOf(allGone));

const tried = `tried${stamp}@example.com`;
const target = await phoneOf(tried, "Target");
const guesser = await phoneOf(tried, "Guesser");
const right = (await signOutCode(guesser)).body.dev_code;
const wrongCode = right === "111111" ? "222222" : "111111";
for (let i = 0; i < 5; i += 1) await signOutWith(guesser, target.deviceId, wrongCode);
const tooLate = await signOutWith(guesser, target.deviceId, right);
check("five wrong tries end a sign-out code",
  tooLate.status === 429 && (await stillSignedIn(target)), answerOf(tooLate));

// Two sign-in codes and one for signing out have gone to this address.
const more = [];
for (let i = 0; i < 8; i += 1) more.push(await signOutCode(guesser));
check("sign-out codes count among the codes of an hour",
  tally(more) === "200x7 429x1", tally(more));

const days = `days${stamp}@example.com`;
const old1 = await phoneOf(days, "Old");
const day = await phoneOf(days, "Day");
await settle(old1.deviceId, 48);
await settle(day.deviceId, 23);
await clock`update devices set created_at = now() - interval '10 days' where id = ${day.deviceId}`;
const at23 = await signOut(day, old1.deviceId);
const refreshedDay = (await refresh(day.token)).body.access_token;
const afterRefresh = await signOut({ access: refreshedDay }, old1.deviceId);
check(
  "the day is counted from the latest sign-in, not from a refresh or the first one",
  askedFor(at23) && askedFor(afterRefresh),
  answers([at23, afterRefresh]),
);
await settle(day.deviceId, 25);
const at25 = await signOut(day, old1.deviceId);
check("after a day no code is asked", at25.status === 204, answerOf(at25));

const mailed = [];
const sink = createServer((req, res) => {
  let body = "";
  req.on("data", (chunk) => (body += chunk));
  req.on("end", () => {
    mailed.push(JSON.parse(body));
    res.end("{}");
  });
});
await new Promise((resolve) => sink.listen(0, "127.0.0.1", resolve));
const provider = new HttpEmailProvider({ url: `http://127.0.0.1:${sink.address().port}/` });
const { buildApp } = await import("../dist/app.js");
const { loadEnv } = await import("../dist/env.js");
const inner = await buildApp(loadEnv(process.env), { email: provider });
const mailedFor = await phoneOf(`mail${stamp}@example.com`, "Mail");
for (const locale of ["ru", "tg", "en"]) {
  await inner.inject({
    method: "POST",
    url: "/v1/devices/code",
    headers: { authorization: `Bearer ${mailedFor.access}` },
    payload: { locale },
  });
}
await inner.close();
sink.close();
const plainly = [
  "С этим кодом выходят из Сакины на других ваших телефонах",
  "Бо ин рамз аз Сакина дар телефонҳои дигаратон мебароянд",
  "This code signs out your other phones",
];
check(
  "the message with the code says what the code does, in each language",
  mailed.length === 3 && mailed.every((m, i) => m.text.includes(plainly[i])),
  mailed.map((m) => m.subject).join(" | "),
);
await clock.end();
}

// --- what a request may carry ----------------------------------------------
console.log("\nrequests");

const sendRaw = (type, body) =>
  fetch(`${API}/v1/auth/refresh`, { method: "POST", headers: { "content-type": type }, body });
const unreadable = [
  await sendRaw("application/json", "{"),
  await sendRaw("application/json", ""),
  await sendRaw("text/csv", "a,b"),
  await sendRaw("application/json", JSON.stringify("x".repeat(2_000_000))),
];
const odd = await call("POST", "/v1/chats", {
  token: desk.tokens.access_token,
  body: { kind: "group", title: "a\u0000b", member_ids: [] },
});
check(
  "a request that cannot be read is refused",
  tally(unreadable) === "400x2 413x1 415x1" && odd.status === 400,
  `${tally(unreadable)}, then ${odd.status}`,
);

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
process.exit(failures === 0 ? 0 : 1);
