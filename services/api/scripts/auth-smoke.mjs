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
 * Expects the API running with:
 *   TEST_IDENTITIES="qa@sakina.tj:000000"
 */
import { randomUUID } from "node:crypto";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";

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
async function signIn(email, { deviceId, invite } = {}) {
  const identity = { kind: "email", value: email };
  const requested = await post("/v1/auth/otp/request", { identity, locale: "tg" });
  if (requested.status !== 200) return { error: requested.body?.error, status: requested.status };

  const code = requested.body.dev_code;
  const verified = await post("/v1/auth/otp/verify", {
    identity,
    code,
    device: deviceId ? { ...device(), device_id: deviceId } : device(),
    ...(invite ? { invite_code: invite } : {}),
  });

  if (verified.status !== 200) return { error: verified.body?.error, status: verified.status };
  return {
    userId: verified.body.user.id,
    isNew: verified.body.is_new_user,
    tokens: verified.body.tokens,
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
  "a member holds five unused invites, even asked at once",
  tally(asked) === "201x5 429x7" && held.body?.invites?.length === 5,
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
  "a phone account shows four digits",
  byPhone.body?.user?.display_name === `•••• ${stamp.slice(-4)}`,
  byPhone.body?.user?.display_name ?? `status ${byPhone.status}`,
);

// --- sessions --------------------------------------------------------------
console.log("\nsessions");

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
