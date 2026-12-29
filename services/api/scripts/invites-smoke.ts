/**
 * Signing up by invitation.
 *
 *   pnpm test:invites
 *
 * Needs the same DATABASE_URL and REDIS_URL as the other suites. It starts an
 * API of its own inside this process with REQUIRE_INVITE on, so the one under
 * test needs no setting.
 *
 * The questions that matter:
 *   - is a proven address kept while its owner looks for a code?
 *   - does a refused sign-up leave nothing behind, and a good one say who invited?
 *   - does one invitation give exactly as many accounts as it has uses?
 */
import { randomInt, randomUUID } from "node:crypto";
import { signupRepo } from "@sakina/core";
import { createDb } from "@sakina/db";
import { buildApp } from "../src/app.js";
import { loadEnv } from "../src/env.js";

const DATABASE_URL = process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina";
const { db, sql } = createDb(DATABASE_URL, { max: 3 });

let failures = 0;
function check(label: string, condition: unknown, detail = ""): void {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}
const stamp = Date.now().toString().slice(-8);

const api = await buildApp(
  loadEnv({
    ...process.env,
    NODE_ENV: "development",
    REQUIRE_INVITE: "true",
    OTP_DEV_MODE: "true",
    OTP_RESEND_COOLDOWN_SECONDS: "0",
  }),
  { email: { name: "quiet", sendOtp: async () => {} } },
  { write: () => {} },
);

async function call(
  method: "GET" | "POST" | "PATCH",
  url: string,
  body?: object,
  token?: string,
  from = "127.0.0.1",
) {
  const res = await api.inject({
    method,
    url,
    remoteAddress: from,
    ...(token ? { headers: { authorization: `Bearer ${token}` } } : {}),
    ...(body ? { payload: body } : {}),
  });
  // Test code reads whatever shape the route answers with.
  return { status: res.statusCode, body: res.body ? (res.json() as any) : null };
}

/** An address that has asked for a code, and the phone it asked from. */
async function asking(label: string, deviceId: string = randomUUID(), from?: string) {
  const address = `${label}.invite${stamp}@example.com`;
  const identity = { kind: "email" as const, value: address };
  const sent = await call("POST", "/v1/auth/otp/request", { identity, locale: "ru" });
  const code: string = sent.body.dev_code;
  const verify = (invite?: string, device = deviceId, given = code) =>
    call(
      "POST",
      "/v1/auth/otp/verify",
      {
        identity,
        code: given,
        device: { device_id: device, platform: "android", name: "Test handset" },
        ...(invite ? { invite_code: invite } : {}),
      },
      undefined,
      from,
    );
  return { address, code, deviceId, verify };
}

const accounts = async (address: string): Promise<number> =>
  (await sql`select count(*)::int as n from identities where canonical = ${address}`)[0]!.n;
const codeRow = async (address: string) =>
  (
    await sql`select consumed_at, attempts, expires_at, proven_at from otp_codes
              where canonical = ${address} order by created_at desc limit 1`
  )[0]!;
const usesLeft = async (code: string): Promise<number> =>
  (await sql`select remaining_uses from invite_codes where code = ${code}`)[0]!.remaining_uses;
const why = (a: { status: number; body: any }) => `${a.status} ${a.body?.error?.invite ?? ""}`;

console.log("\nSakina invitations\n");

// The first member comes in by a code the team made.
const teamCode = await signupRepo.createInvite(db, { uses: 20 });
const founder = await asking("founder");
const founded = await founder.verify(teamCode);
check(
  "a code the team made names nobody as inviter",
  founded.status === 200 && founded.body.is_new_user && !("invited_by" in founded.body),
  `${founded.status}`,
);
const member = founded.body.tokens.access_token;
await call("PATCH", "/v1/me", { display_name: "Нигора" }, member);

// --- held while the code is looked for -----------------------------------------

const zarina = await asking("zarina");
const none = await zarina.verify();
const held = await codeRow(zarina.address);
const minutes = (new Date(held.expires_at).getTime() - Date.now()) / 60_000;
check(
  "without an invitation no account is made and the email code is not spent",
  why(none) === "403 required" && none.body.error.code === "forbidden" &&
    none.body.error.message.includes("invite") && (await accounts(zarina.address)) === 0 &&
    held.consumed_at === null,
  why(none),
);
check("the proven address is held for an hour", minutes > 55 && minutes <= 60, `${minutes}`);

const expired = await signupRepo.createInvite(db, { expiresAt: new Date(Date.now() - 1000) });
const spent = await signupRepo.createInvite(db);
await sql`update invite_codes set remaining_uses = 0 where code = ${spent}`;
const refused = [
  await zarina.verify("NOSUCHCD"),
  await zarina.verify(spent),
  await zarina.verify(expired),
];
check(
  "a wrong, a used and an expired code are each told apart",
  refused.map(why).join() === "403 unknown,403 used,403 expired" &&
    refused.every((r) => r.body.error.message.includes("invite")),
  refused.map(why).join(),
);
const later = await codeRow(zarina.address);
check(
  "trying again does not move the end of the wait",
  String(later.expires_at) === String(held.expires_at),
);
const elsewhere = await zarina.verify(teamCode, randomUUID());
check(
  "a held code is good only on the phone that proved it",
  elsewhere.status === 401 && (await accounts(zarina.address)) === 0,
  `${elsewhere.status}`,
);
for (let i = 0; i < 6; i += 1) await zarina.verify();
const mine = await call("POST", "/v1/auth/invites", undefined, member);
const code: string = mine.body.code;
const joined = await zarina.verify(` ${code.slice(0, 4).toLowerCase()}-${code.slice(4)} `);
check(
  "the same email code then makes the account, however the invite code is typed",
  joined.status === 200 && joined.body.is_new_user && (await accounts(zarina.address)) === 1,
  why(joined),
);
check(
  "the answer says who invited",
  joined.body?.invited_by?.id === founded.body.user.id &&
    joined.body.invited_by.display_name === "Нигора" && joined.body.invited_by.avatar_key === null,
  JSON.stringify(joined.body?.invited_by),
);
const twice = await zarina.verify(code);
check("and is then used up", twice.status === 401 && (await usesLeft(code)) === 4);

// --- the tries ------------------------------------------------------------------

const guesser = await asking("guesser");
const tries = [];
for (let i = 0; i < 11; i += 1) tries.push((await guesser.verify(`NOSUCH${i + 10}`)).status);
const right = await guesser.verify(teamCode);
check(
  "one address may be wrong about ten invite codes an hour",
  tries.join() === [...Array(10).fill(403), 429].join() && right.status === 429 &&
    (await accounts(guesser.address)) === 0 && (await codeRow(guesser.address)).consumed_at === null,
  `${tries.join()} then ${right.status}`,
);

// An address of our own network, so that the code is shown, and new to every run.
const network = `10.${randomInt(256)}.${randomInt(256)}.${randomInt(1, 255)}`;
const homes = await Promise.all([...Array(11).keys()].map((i) => asking(`home${i}`, undefined, network)));
const misses = [];
for (const home of homes.slice(0, 10)) {
  for (let i = 0; i < 10; i += 1) misses.push((await home.verify("NOSUCHCD")).status);
}
const fromThere = await homes[10]!.verify(teamCode);
const fromElsewhere = await (await asking("faraway")).verify(teamCode);
check(
  "one network may be wrong about a hundred",
  misses.every((s) => s === 403) && fromThere.status === 429 && fromElsewhere.status === 200,
  `${fromThere.status} there, ${fromElsewhere.status} elsewhere`,
);

const wrong = await asking("wrong");
const other = wrong.code === "111111" ? "222222" : "111111";
const guesses = [];
for (let i = 0; i < 5; i += 1) guesses.push((await wrong.verify(code, wrong.deviceId, other)).status);
check(
  "five wrong email codes still close it, and the invite is not looked at",
  guesses.join() === "401,401,401,401,401" && (await wrong.verify(code)).status === 429 &&
    (await usesLeft(code)) === 4,
  guesses.join(),
);

// --- one invitation, five uses --------------------------------------------------

const atOnce = await Promise.all(
  Array.from({ length: 8 }, () => call("POST", "/v1/auth/invites", undefined, member)),
);
const listed = await call("GET", "/v1/auth/invites", undefined, member);
check(
  "a member has one invitation, however often and at once it is asked for",
  atOnce.every((a) => a.status === 201 && a.body.code === code && a.body.remaining_uses === 4) &&
    listed.body.invites.length === 1,
  `${new Set(atOnce.map((a) => a.body.code)).size} code(s)`,
);

const friends = await Promise.all([0, 1, 2, 3, 4].map((i) => asking(`friend${i}`)));
const arrivals = await Promise.all(friends.map((f) => f.verify(code)));
const statuses = arrivals.map((a) => a.status).sort().join();
const lost = arrivals.findIndex((a) => a.status !== 200);
check(
  "its five uses make five accounts, also when more arrive at once",
  statuses === "200,200,200,200,403" && why(arrivals[lost]!) === "403 used" &&
    (await accounts(friends[lost]!.address)) === 0 && (await usesLeft(code)) === 0,
  statuses,
);
const next = await call("POST", "/v1/auth/invites", undefined, member);
check(
  "the next one asked for is new",
  next.body.code !== code && next.body.remaining_uses === 5,
  JSON.stringify(next.body),
);

const closed = await signupRepo
  .memberInvite(db, founded.body.user.id, 0)
  .then(() => "made", (err: { code?: string }) => err.code);
check("with no uses allowed, members get no invitation", closed === "rate_limited", `${closed}`);

// Somebody whose code was taken in the same moment has lost nothing.
const single = await signupRepo.createInvite(db);
const pair = await Promise.all([asking("first"), asking("second")]);
const raced = await Promise.all(pair.map((p) => p.verify(single)));
const loser = pair[raced.findIndex((a) => a.status !== 200)]!;
const retried = await loser.verify(next.body.code);
check(
  "whoever lost the race for a last use goes on with the same email code",
  raced.map(why).sort().join() === "200 ,403 used" && retried.status === 200,
  `${raced.map(why).join()} then ${why(retried)}`,
);

// --- members need none ----------------------------------------------------------

const back = await asking("zarina", zarina.deviceId);
const signedIn = await back.verify();
const usedAgain = await back.verify();
check(
  "somebody with an account signs in without a code, once per email code",
  signedIn.status === 200 && !signedIn.body.is_new_user && usedAgain.status === 401,
  `${signedIn.status} ${usedAgain.status}`,
);
await call("PATCH", "/v1/me", { display_name: "Зарина" }, signedIn.body.tokens.access_token);
const named = await (await asking("zarina", zarina.deviceId)).verify();
check(
  "who invited is said until they have a name, so also after a lost answer",
  signedIn.body.invited_by?.id === founded.body.user.id && named.status === 200 &&
    !("invited_by" in named.body),
  JSON.stringify(named.body.invited_by),
);

console.log(failures === 0 ? "\nall good\n" : `\n${failures} failed\n`);
await api.close();
await sql.end();
process.exit(failures === 0 ? 0 : 1);
