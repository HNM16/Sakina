/**
 * Does a ban survive someone coming back with a new address?
 *
 * The scenario this exists to prove:
 *   1. someone signs up and behaves badly
 *   2. they are banned
 *   3. they delete the app, reinstall it, and register a brand-new email
 *   4. the server recognises the hardware and refuses
 *
 * Further down, what a ban, an invite, a session and the limits promise. It reads
 * the database and Redis directly, so give it the server's DATABASE_URL,
 * REDIS_URL and OTP_PEPPER.
 *
 * Run with the API up:
 *   pnpm --filter=@sakina/api exec tsx scripts/ban-smoke.ts
 */
import {
  bansRepo,
  chatsRepo,
  clientAddress,
  DomainError,
  hashToken,
  HttpEmailProvider,
  HttpSmsProvider,
  issueOtp,
  networkForLog,
  networkOf,
  returnLimit,
  SESSIONS_CHANNEL,
  signupRepo,
  takeLimit,
  usersRepo,
} from "@sakina/core";
import { createDb } from "@sakina/db";
import { Redis } from "ioredis";
import { randomUUID } from "node:crypto";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { buildApp } from "../src/app.js";
import { loadEnv } from "../src/env.js";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina@127.0.0.1:5432/sakina";
const PEPPER = process.env.OTP_PEPPER ?? "dev-only-pepper-change-me-please";
const REDIS_URL = process.env.REDIS_URL ?? "redis://127.0.0.1:6379";

const { db, sql } = createDb(DATABASE_URL);
const redis = new Redis(REDIS_URL);

let failures = 0;

function check(label: string, condition: boolean, detail = ""): void {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function call(method: string, path: string, body?: unknown, token?: string) {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : null,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

const post = (path: string, body: unknown) => call("POST", path, body);
const me = async (token: string) => (await call("GET", "/v1/me", undefined, token)).status;
const refresh = (token: string) => post("/v1/auth/refresh", { refresh_token: token });

/**
 * One sign-in. `androidId` stands in for Settings.Secure.ANDROID_ID — the value
 * that stays put across an uninstall/reinstall. `deviceId` is the per-install
 * UUID, so a fresh one models a reinstall.
 */
async function signIn(
  email: string,
  androidId: string | null,
  options: { source?: string; pushToken?: string } = {},
) {
  const deviceId = randomUUID();
  const identity = { kind: "email", value: email };
  const requested = await post("/v1/auth/otp/request", { identity, locale: "tg" });
  if (requested.status !== 200) return { status: requested.status, error: requested.body?.error };

  const verified = await post("/v1/auth/otp/verify", {
    identity,
    code: requested.body.dev_code,
    device: {
      device_id: deviceId,
      platform: "android",
      name: "Test handset",
      ...(options.pushToken ? { push_token: options.pushToken } : {}),
      ...(androidId
        ? { attestation: { source: options.source ?? "android_id", value: androidId } }
        : {}),
    },
  });

  if (verified.status !== 200) return { status: verified.status, error: verified.body?.error };
  return {
    status: 200,
    userId: verified.body.user.id as string,
    deviceId,
    access: verified.body.tokens.access_token as string,
    refresh: verified.body.tokens.refresh_token as string,
  };
}

/** A signed-in account on its own install, with no hardware identifier. */
async function account(name: string) {
  const signedIn = await signIn(`${name}${stamp}@example.com`, null);
  if (signedIn.status !== 200) throw new Error(`sign-in failed for ${name}: ${signedIn.status}`);
  return signedIn as Required<typeof signedIn>;
}

/** An account row and nothing else, for checks made on the repositories. */
async function bareUser(name: string): Promise<string> {
  const value = `${name}${stamp}@example.com`;
  const { user } = await usersRepo.resolveIdentity(db, {
    kind: "email",
    value,
    canonical: value,
  });
  return user.id;
}

/** The refusal's words, or "" when it went through. */
async function refusal(work: Promise<unknown>): Promise<string> {
  try {
    await work;
    return "";
  } catch (err) {
    return (err as Error).message;
  }
}

/** Moves the moment a refresh token was spent into the past. */
async function ageSpentToken(token: string, seconds: number): Promise<void> {
  await sql`update sessions set revoked_at = revoked_at - make_interval(secs => ${seconds})
            where refresh_token_hash = ${hashToken(token)}`;
}

async function liveSessions(userId: string): Promise<number> {
  const rows = await sql`select count(*)::int as n from sessions
                         where user_id = ${userId} and revoked_at is null`;
  return rows[0]!.n as number;
}

async function holdersOf(pushToken: string): Promise<string[]> {
  const rows = await sql`select id from devices where push_token = ${pushToken}`;
  return rows.map((row) => row.id as string);
}

const stamp = Date.now().toString().slice(-8);
// One physical phone, three different accounts attempted from it.
const handset = `ssaid-${randomUUID()}`;

console.log("\nSakina ban-evasion test\n");

console.log("setup");
const original = await signIn(`troll${stamp}@example.com`, handset);
check("account created on the handset", original.status === 200, original.error?.message);

console.log("\nban");
const banned = await bansRepo.banUserAndDevices(db, original.userId!, {
  reason: "spam (test)",
});
check("the account was banned", banned.users.includes(original.userId!));
check("the handset was banned with it", banned.devices.length === 1, `${banned.devices.length} device(s)`);

console.log("\nevasion attempts");

const sameAccount = await signIn(`troll${stamp}@example.com`, handset);
check(
  "the banned account cannot sign back in",
  sameAccount.status === 403,
  `status ${sameAccount.status}`,
);

// The actual question: brand-new email, app reinstalled (new device_id), same
// physical phone.
const newEmail = await signIn(`brandnew${stamp}@example.com`, handset);
check(
  "a NEW email on the SAME handset is refused, and the app can say so in its own words",
  newEmail.status === 403 && newEmail.error?.reason === "banned" &&
    newEmail.error.message === "this device is not allowed to use Sakina",
  newEmail.error?.message ?? `status ${newEmail.status}`,
);

const secondNewEmail = await signIn(`another${stamp}@example.com`, handset);
check(
  "and again, with a third address",
  secondNewEmail.status === 403,
  `status ${secondNewEmail.status}`,
);

console.log("\nlimits, stated honestly");

// A factory reset issues a new SSAID. Nothing can prevent this, and pretending
// otherwise would be the wrong thing to write down.
const afterFactoryReset = await signIn(`reset${stamp}@example.com`, `ssaid-${randomUUID()}`);
check(
  "a factory reset (new SSAID) DOES get through — expected",
  afterFactoryReset.status === 200,
  "the ceiling for everyone, Snapchat included",
);

// The web client has no such identifier at all. Missing attestation must not
// block sign-in, only leave the device untracked.
const noAttestation = await signIn(`webuser${stamp}@example.com`, null);
check(
  "a client with no attestation can still sign in",
  noAttestation.status === 200,
  `status ${noAttestation.status}`,
);

console.log("\ncollateral");

const innocent = await signIn(`innocent${stamp}@example.com`, `ssaid-${randomUUID()}`);
check(
  "an unrelated device is unaffected",
  innocent.status === 200,
  `status ${innocent.status}`,
);

console.log("\nlifting");
await bansRepo.liftBans(db, "device", banned.devices[0]!, "appeal upheld (test)");
await bansRepo.liftBans(db, "user", original.userId!, "appeal upheld (test)");

const afterLift = await signIn(`troll${stamp}@example.com`, handset);
check("lifting the ban restores access", afterLift.status === 200, `status ${afterLift.status}`);

// --- what a ban reaches ------------------------------------------------------
console.log("\nwhat a ban reaches");

const twice = [await account("ended"), await account("ended")];
await bansRepo.banUserAndDevices(db, twice[0]!.userId, { reason: "ends sessions (test)" });
const during = [await me(twice[0]!.access), await me(twice[1]!.access)];
// Lifted again, so only the ending of the sessions can refuse them now.
await bansRepo.liftBans(db, "user", twice[0]!.userId, "lifted (test)");
const lifted = [
  await me(twice[0]!.access),
  await me(twice[1]!.access),
  (await refresh(twice[0]!.refresh)).status,
  (await refresh(twice[1]!.refresh)).status,
];
check(
  "a ban ends every session at once",
  during.every((status) => status === 401) && lifted.every((status) => status === 401),
  `${during.join(" ")} then ${lifted.join(" ")}`,
);

const sharedHandset = `ssaid-${randomUUID()}`;
const loud = await signIn(`loud${stamp}@example.com`, sharedHandset);
const beside = await signIn(`beside${stamp}@example.com`, sharedHandset);
const listener = new Redis(REDIS_URL);
await listener.subscribe(SESSIONS_CHANNEL);
const heard = new Promise<string[]>((resolve) => {
  const giveUp = setTimeout(() => resolve([]), 3000);
  listener.on("message", (_channel: string, message: string) => {
    const { user_ids } = JSON.parse(message) as { user_ids: string[] };
    if (!user_ids.includes(loud.userId!)) return;
    clearTimeout(giveUp);
    resolve(user_ids);
  });
});
await bansRepo.banUserAndDevices(db, loud.userId!, { reason: "announced (test)" }, redis);
const announced = await heard;
check(
  "a ban is announced to open sockets",
  announced.includes(loud.userId!) && announced.includes(beside.userId!),
  `${announced.length} account(s) named`,
);
listener.disconnect();

// Each round, a second sign-in while the ban is made: the same account on another
// phone, or a new account on the same handset.
let leftOver = 0;
for (let round = 0; round < 16; round++) {
  const handset = `ssaid-${randomUUID()}`;
  const address = `turn${round}x${stamp}@example.com`;
  const target = await signIn(address, handset);
  const [arriving] = await Promise.all([
    round % 2 ? signIn(address, null) : signIn(`next${address}`, handset),
    new Promise((resolve) => setTimeout(resolve, round)).then(() =>
      bansRepo.banUserAndDevices(db, target.userId!, { reason: "takes turns (test)" }),
    ),
  ]);
  leftOver += await liveSessions(target.userId!);
  if (arriving.userId && arriving.userId !== target.userId) {
    leftOver += await liveSessions(arriving.userId);
  }
}
check("a ban and a sign-in take turns", leftOver === 0, `${leftOver} session(s) left`);

const weak = `vendor-${randomUUID()}`;
const one = await signIn(`weakone${stamp}@example.com`, weak, { source: "ios_vendor_id" });
const two = await signIn(`weaktwo${stamp}@example.com`, weak, { source: "ios_vendor_id" });
const narrow = await bansRepo.banUserAndDevices(db, one.userId!, { reason: "weak (test)" });
check(
  "a weak identifier does not carry a ban to others",
  narrow.users.length === 1 && narrow.devices.length === 0 && (await me(two.access!)) === 200,
  `${narrow.users.length} account(s), ${narrow.devices.length} device(s)`,
);

// --- invites -----------------------------------------------------------------
console.log("\ninvites");

const guests = await Promise.all(Array.from({ length: 8 }, (_, i) => bareUser(`guest${i}x`)));
const shared = await signupRepo.createInvite(db, { uses: 3 });
const answers = await Promise.all(
  guests.map((id) => refusal(signupRepo.redeemInvite(db, shared, id))),
);
const entered = answers.filter((text) => text === "").length;
check(
  "an invite lets in as many as it says, even all at once",
  entered === 3 && answers.filter((text) => text.includes("used up")).length === 5,
  `${entered} of 8 got in`,
);

const maker = await bareUser("maker");
const theirs = await signupRepo.createInvite(db, { createdBy: maker });
const latecomer = await bareUser("latecomer");
await bansRepo.banUserAndDevices(db, maker, { reason: "invites (test)" });
const unknown = await refusal(signupRepo.redeemInvite(db, "NOSUCHCD", latecomer));
const whileBanned = await refusal(signupRepo.redeemInvite(db, theirs, latecomer));
await bansRepo.liftBans(db, "user", maker, "lifted (test)");
const onceLifted = await refusal(signupRepo.redeemInvite(db, theirs, latecomer));
check(
  "an invite from a banned account does not work",
  whileBanned !== "" && whileBanned === unknown && onceLifted === "",
  whileBanned || "it was accepted",
);

// --- refresh tokens ----------------------------------------------------------
console.log("\nrefresh tokens");

const copied = await account("copied");
const second = await refresh(copied.refresh);
const third = await refresh(second.body.refresh_token);
// Inside the repeat window, but its successor has been used.
await ageSpentToken(copied.refresh, 60);
const replayed = await refresh(copied.refresh);
const holder = await refresh(third.body.refresh_token);
check(
  "a spent token that turns up later signs the phone out",
  third.status === 200 &&
    replayed.status === 401 &&
    holder.status === 401 &&
    (await me(third.body.access_token)) === 401 &&
    (await liveSessions(copied.userId)) === 0,
  `replay ${replayed.status}, newest ${holder.status}`,
);

const patient = await account("patient");
const lost = await refresh(patient.refresh);
await ageSpentToken(patient.refresh, 60);
const soon = await refresh(patient.refresh);
await ageSpentToken(patient.refresh, 120);
const late = await refresh(patient.refresh);
check(
  "a refresh can be repeated only for a short while",
  soon.status === 200 &&
    soon.body.refresh_token === lost.body.refresh_token &&
    late.status === 401 &&
    (await liveSessions(patient.userId)) === 0,
  `after a minute ${soon.status}, after three ${late.status}`,
);

// --- push tokens -------------------------------------------------------------
console.log("\npush tokens");

const register = (who: { access: string; deviceId: string }, token: string) =>
  call(
    "POST",
    "/v1/devices/push-token",
    { device_id: who.deviceId, token, provider: "fcm" },
    who.access,
  );

const passed = `push-${randomUUID()}`;
const before = await account("pushone");
const after = await account("pushtwo");
await register(before, passed);
await register(after, passed);
const afterRegistering = await holdersOf(passed);
const atSignIn = await signIn(`pushthree${stamp}@example.com`, null, { pushToken: passed });
const afterSignIn = await holdersOf(passed);
const crowd = await Promise.all(Array.from({ length: 6 }, (_, i) => account(`crowd${i}x`)));
const contested = `push-${randomUUID()}`;
await Promise.all(crowd.map((who) => register(who, contested)));
const atOnce = await holdersOf(contested);
check(
  "a push token belongs to one device",
  afterRegistering.join() === after.deviceId &&
    afterSignIn.join() === atSignIn.deviceId &&
    atOnce.length === 1,
  `${afterRegistering.length}, ${afterSignIn.length}, ${atOnce.length} holder(s)`,
);

// --- limits ------------------------------------------------------------------
console.log("\nlimits");

const five = [{ key: `smoke:${randomUUID()}`, max: 5, windowSeconds: 60 }];
const takes = await Promise.all(
  Array.from({ length: 20 }, () => refusal(takeLimit(redis, five, "over"))),
);
const taken = takes.filter((text) => text === "").length;
check("a limit holds however many ask at once", taken === 5, `${taken} of 20`);

const single = [{ key: `smoke:${randomUUID()}`, max: 1, windowSeconds: 60 }];
await takeLimit(redis, single, "over");
await returnLimit(redis, single);
const afterReturn = await refusal(takeLimit(redis, single, "over"));
const beyond = await refusal(takeLimit(redis, single, "over"));
check("a use can be given back", afterReturn === "" && beyond === "over");

const closed = [{ key: `smoke:${randomUUID()}`, max: 1, windowSeconds: 60 }];
await returnLimit(redis, closed);
const afterClosed = [
  await refusal(takeLimit(redis, closed, "over")),
  await refusal(takeLimit(redis, closed, "over")),
];
check(
  "a use given back after its window changes nothing",
  afterClosed[0] === "" && afterClosed[1] === "over",
);

const caller = "198.51.100.7";
check(
  "a forwarded address counts only from our own proxy",
  clientAddress("203.0.113.9", caller, 1) === "203.0.113.9" &&
    clientAddress("127.0.0.1", caller, 1) === caller &&
    clientAddress("127.0.0.1", `192.0.2.1, ${caller}`, 1) === caller &&
    clientAddress("127.0.0.1", caller, 0) === "127.0.0.1",
);

check(
  "an IPv6 home counts as one",
  networkOf("2001:db8:1:2:aaaa::1") === networkOf("2001:db8:1:2::2") &&
    networkOf("2001:db8:1:2::1") !== networkOf("2001:db8:1:3::1") &&
    networkOf("::ffff:203.0.113.9") === "203.0.113.9",
);

const logged = [
  "203.0.113.77",
  "::ffff:203.0.113.77",
  "2001:db8:ab:cd:1:2:3:4",
  "2001:db8::1",
  "unknown",
].map(networkForLog);
check(
  "the log carries a network",
  logged.join(" ") ===
    "203.0.113.0/24 203.0.113.0/24 2001:db8:ab::/48 2001:db8:0::/48 unknown",
  logged.join(" "),
);

// --- the code message --------------------------------------------------------
console.log("\nthe code message");

// A stand-in for the sender's endpoint that keeps what it is asked to send.
const outbox: { to: string; text: string }[] = [];
const sink = createServer((req, res) => {
  let body = "";
  req.on("data", (chunk) => (body += chunk));
  req.on("end", () => {
    outbox.push(JSON.parse(body));
    res.writeHead(200).end();
  });
});
await new Promise<void>((resolve) => sink.listen(0, "127.0.0.1", resolve));
const sinkUrl = `http://127.0.0.1:${(sink.address() as AddressInfo).port}/send`;

const warnings = {
  ru: "Никому не говорите этот код, даже если пишут от имени Сакины.",
  tg: "Ин рамзро ба ҳеҷ кас нагӯед, ҳатто агар аз номи Сакина нависанд.",
  en: "Do not tell anyone this code, even if they say they are from Sakina.",
};
const mailer = new HttpEmailProvider({ url: sinkUrl });
for (const [locale, warning] of Object.entries(warnings)) {
  await mailer.sendOtp("someone@example.com", "314159", locale);
  const lines = outbox.at(-1)!.text.split("\n");
  const code = lines.findIndex((line) => line.includes("314159"));
  const minutes = lines.findIndex((line) => / 10 /.test(line));
  check(
    `the ${locale} email says under the code to tell nobody`,
    code >= 0 && lines[code + 1] === warning && minutes > code + 1,
    lines[code + 1],
  );
}
await new HttpSmsProvider({ url: sinkUrl }).sendOtp("+992900000000", "314159");
check("the text message is as it was", outbox.at(-1)!.text === "Sakina: 314159", outbox.at(-1)!.text);
sink.close();

// --- asking again too soon ----------------------------------------------------
console.log("\nasking again too soon");

/** The refusal of one more code, or null when it was sent. */
const askAgain = (address: string) =>
  issueOtp(db, "email", address, PEPPER, { resendCooldownSeconds: 60 }).then(
    () => null,
    (err: unknown) => {
      if (err instanceof DomainError) return err;
      throw err;
    },
  );
const sentAgo = (address: string, seconds: number) =>
  sql`update otp_codes set created_at = now() - make_interval(secs => ${seconds})
      where canonical = ${address}`;

const eager = `eager${stamp}@example.com`;
const sent = await askAgain(eager);
const hurried = await askAgain(eager);
await sentAgo(eager, 45);
const later = await askAgain(eager);
const [leftAtOnce, leftLater] = [hurried, later].map((err) => Number(err?.extra?.retry_after));
check(
  "a second request says how many seconds are left",
  sent === null && hurried?.code === "rate_limited" && leftAtOnce! >= 55 && leftAtOnce! <= 60 &&
    leftLater! >= 10 && leftLater! <= 15,
  `${leftAtOnce} at once, ${leftLater} after 45 s`,
);
await sql`insert into otp_codes (kind, canonical, code_hash, expires_at, created_at)
          select 'email', ${eager}, 'x', now(), now() - interval '5 minutes'
          from generate_series(1, 10)`;
await sentAgo(eager, 300);
const spent = await askAgain(eager);
check(
  "the limit for the hour gives no number",
  spent?.code === "rate_limited" && spent.extra === undefined,
  spent?.message,
);

// An API of its own, with a cooldown: the one under test runs without.
const api = await buildApp(
  loadEnv({
    ...process.env,
    NODE_ENV: "development",
    OTP_RESEND_COOLDOWN_SECONDS: "45",
    TEST_IDENTITIES: "reserved@sakina.tj:483920",
  }),
  { email: { name: "quiet", sendOtp: async () => {} } },
  { write: () => {} },
);
const request = async (value: string) => {
  const res = await api.inject({
    method: "POST",
    url: "/v1/auth/otp/request",
    payload: { identity: { kind: "email", value }, locale: "ru" },
  });
  return { status: res.statusCode, body: res.json(), header: res.headers["retry-after"] };
};
const asked = await request(`hasty${stamp}@example.com`);
const tooSoon = await request(`hasty${stamp}@example.com`);
const reserved = await request("reserved@sakina.tj");
const wait = tooSoon.body.error?.retry_after;
check(
  "the answer says when another code may be asked for",
  asked.status === 200 && asked.body.resend_after === 45 && reserved.body.resend_after === 45,
  `${asked.body.resend_after}, ${reserved.body.resend_after}`,
);
check(
  "the refusal carries retry_after and Retry-After",
  tooSoon.status === 429 && tooSoon.body.error.code === "rate_limited" &&
    Number.isInteger(wait) && wait >= 1 && wait <= 45 && tooSoon.header === String(wait),
  `${tooSoon.status}, ${wait}, header ${tooSoon.header}`,
);
await api.close();

// --- groups ------------------------------------------------------------------
console.log("\ngroups");

const limit = chatsRepo.GROUP_MEMBER_LIMIT;
// The owner, a group filled to one short of the limit, and a few at the door.
const inserted = await sql`insert into users (display_name)
                           select ${`filler${stamp}`} from generate_series(1, ${limit + 3})
                           returning id`;
const everyone = inserted.map((row) => row.id as string);
const [owner, ...rest] = everyone as [string, ...string[]];
let groupId = "";
try {
  ({ chatId: groupId } = await chatsRepo.createGroupChat(db, owner, "limit", []));
  await chatsRepo.addMembers(db, groupId, rest.slice(0, limit - 2), owner);
  const atTheDoor = rest.slice(limit - 2);
  const squeezed = await Promise.all(
    atTheDoor.map((id) => refusal(chatsRepo.addMembers(db, groupId, [id], owner))),
  );
  const oneMore = await refusal(chatsRepo.addMembers(db, groupId, atTheDoor, owner));
  const already = await refusal(chatsRepo.addMembers(db, groupId, [rest[0]!], owner));
  const members = await sql`select count(*)::int as n from chat_members
                            where chat_id = ${groupId} and left_at is null`;
  check(
    "a group holds its limit and no more",
    squeezed.filter((text) => text === "").length === 1 &&
      oneMore.includes("at most") &&
      already === "" &&
      members[0]!.n === limit,
    `${members[0]!.n} in a group of at most ${limit}`,
  );

  const summary = (await chatsRepo.listChatsForUser(db, owner)).find((c) => c.id === groupId);
  check(
    "a chat list carries a sample and an exact count",
    summary?.member_count === limit &&
      summary.members.length <= chatsRepo.MEMBER_PREVIEW_LIMIT &&
      summary.members.some((m) => m.id === owner),
    `${summary?.members.length} of ${summary?.member_count}`,
  );
} finally {
  if (groupId) await sql`delete from chats where id = ${groupId}`;
  await sql`delete from users where id in ${sql(everyone)}`;
}

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
redis.disconnect();
await sql.end();
process.exit(failures === 0 ? 0 : 1);
