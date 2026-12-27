#!/usr/bin/env node
/**
 * My name, about and @name, and finding one person.
 *
 *   node services/api/scripts/people-smoke.mjs
 *
 * Needs api :4000 and gateway :4001, with the same DATABASE_URL and REDIS_URL
 * here as there: a ban, a deleted account, the passing of thirty days and a
 * day's worth of searches are set up directly.
 *
 * The questions that matter:
 *   - is one @name ever held by two, people or channels?
 *   - can anyone be found by less than a whole @name or their own link?
 *   - does a card carry more of a person than it says?
 *   - does a stranger learn anything from an account number?
 */
import { randomUUID } from "node:crypto";
import { urlForLog } from "@sakina/core";
import { createDb } from "@sakina/db";
import { Redis } from "ioredis";
import WebSocket from "ws";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.GATEWAY_URL ?? "ws://127.0.0.1:4001/ws";
const { sql } = createDb(
  process.env.DATABASE_URL ?? "postgres://sakina:sakina@localhost:5432/sakina",
  { max: 1 },
);
const redis = new Redis(process.env.REDIS_URL ?? "redis://localhost:6379");

let failures = 0;
function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function call(method, path, who, body) {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(who ? { authorization: `Bearer ${who.token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

const get = (path, who) => call("GET", path, who);
const post = (path, who, body) => call("POST", path, who, body);
const patch = (path, who, body) => call("PATCH", path, who, body);

const stamp = Date.now().toString().slice(-8);
/** An @name of this run. */
const at = (word) => `${word}_${stamp}`;

async function register(word, deviceId = randomUUID()) {
  const identity = { kind: "email", value: `${word}${stamp}@example.com` };
  const requested = await post("/v1/auth/otp/request", null, { identity, locale: "ru" });
  const verified = await post("/v1/auth/otp/verify", null, {
    identity,
    code: requested.body.dev_code,
    device: { device_id: deviceId, platform: "android", name: "Test handset" },
  });
  if (verified.status !== 200) throw new Error(`sign-in ${verified.status}`);
  return { id: verified.body.user.id, token: verified.body.tokens.access_token, deviceId };
}

const save = (who, body) => patch("/v1/me", who, body);
const mine = async (who) => (await get("/v1/me", who)).body.user;
const find = (who, name) => get(`/v1/names/${encodeURIComponent(name)}`, who);
const statusOf = async (who, name, chatId) =>
  (await get(`/v1/names/${name}/status${chatId ? `?chat_id=${chatId}` : ""}`, who)).body?.status;
const channelOf = (who, username, title = "Channel") =>
  post("/v1/chats", who, { kind: "channel", title, username });

/** The keys of an object as one string, whatever order they came in. */
const keys = (object) => Object.keys(object ?? {}).sort().join(",");
const CARD = "about,avatar_key,display_name,id,username";
const same = (responses) => new Set(responses.map((r) => JSON.stringify(r))).size === 1;
const statuses = (responses) => responses.map((r) => r.status).join(" ");

/** How many answers came back with each status, as "200x1 409x9". */
function tally(responses) {
  const counts = {};
  for (const { status } of responses) counts[status] = (counts[status] ?? 0) + 1;
  return Object.entries(counts)
    .map(([status, n]) => `${status}x${n}`)
    .join(" ");
}

/** `count` requests, a few at a time. */
async function repeat(count, request) {
  const results = [];
  for (let from = 0; from < count; from += 20) {
    const batch = Array.from({ length: Math.min(20, count - from) }, (_, i) => request(from + i));
    results.push(...(await Promise.all(batch)));
  }
  return results;
}

console.log("\nSakina people\n");

const anna = await register("anna");
const bek = await register("bek");

// ---------------------------------------------------------------------------
console.log("my profile");

const before = await mine(anna);
check("a new account has no name, about or @name",
  before.display_name === "" && before.about === null && before.username === null);

const saved = await save(anna, {
  display_name: "Анна", about: "Дӯзанда", username: at("Anna"),
});
const after = await mine(anna);
check("name, about and @name are saved and read back",
  saved.status === 200 && after.display_name === "Анна" && after.about === "Дӯзанда" &&
    after.username === at("anna") && JSON.stringify(saved.body.user) === JSON.stringify(after),
  `status ${saved.status}, @${after.username}`);

await save(anna, { display_name: "  Анна \n\n\t Раҳимова‮\u0000\ud800\u0007  " });
const cleaned = (await mine(anna)).display_name;
check("a name is cleaned to one line", cleaned === "Анна Раҳимова", JSON.stringify(cleaned));

const empties = [];
for (const display_name of ["", "   \n ", "‮‏", "​ㅤ⠀", "...", "\u0000"]) {
  empties.push(await save(anna, { display_name }));
}
check("a name with no letter, digit or symbol is empty",
  empties.every((r) => r.status === 400 && r.body.error.message === "a name cannot be empty") &&
    (await mine(anna)).display_name === "Анна Раҳимова",
  statuses(empties));

const name64 = await save(anna, { display_name: `  ${"😀".repeat(64)}  ` });
const name65 = await save(anna, { display_name: "a".repeat(65) });
check("a name holds 64 characters and not 65, counted as code points",
  name64.status === 200 && name65.status === 400, `${name64.status} ${name65.status}`);

const about120 = await save(anna, { about: `  ${"ӣ".repeat(120)}  ` });
const about121 = await save(anna, { about: "ӣ".repeat(121) });
check("about holds 120 characters and not 121",
  about120.status === 200 && about121.status === 400, `${about120.status} ${about121.status}`);

await save(anna, { about: "one\r\ntwo\u2028three\u0000‮" });
const lines = (await mine(anna)).about;
await save(anna, { about: " \n " });
const blank = (await mine(anna)).about;
await save(anna, { about: "x" });
await save(anna, { about: null });
check("about keeps its line breaks; blank or null clears it",
  lines === "one\ntwo\nthree" && blank === null && (await mine(anna)).about === null,
  JSON.stringify([lines, blank]));

const nothing = await save(anna, {});
const short = await save(anna, { username: "ann" });
const cyrillic = await save(anna, { username: "аннушка" });
check("an empty change and a wrong shape are refused",
  nothing.status === 400 && short.status === 400 && cyrillic.status === 400,
  `${nothing.status} ${short.status} ${cyrillic.status}`);

await save(anna, { display_name: "Анна", about: "Дӯзанда" });
await save(bek, { display_name: "Бек", username: at("bek") });
const refused = await save(bek, { display_name: "Other", about: "Other", username: at("anna") });
const bekNow = await mine(bek);
check("a refused @name leaves the rest unsaved too",
  refused.status === 409 && bekNow.display_name === "Бек" && bekNow.about === null &&
    bekNow.username === at("bek"),
  `status ${refused.status}, name ${bekNow.display_name}`);

// ---------------------------------------------------------------------------
console.log("\none set of names");

const room = await channelOf(anna, at("room"), "Китобхона");
const personTakesChannel = await save(bek, { username: at("room") });
const channelTakesPerson = await channelOf(bek, at("anna"));
const spare = await channelOf(bek, at("spare"));
const renameToPerson = await patch(`/v1/chats/${spare.body.id}`, bek, {
  username: at("anna"), title: "Renamed",
});
const spareNow = (await get("/v1/chats", bek)).body.chats.find((c) => c.id === spare.body.id);
check("a person cannot take a channel's name, nor a channel a person's",
  room.status === 201 && personTakesChannel.status === 409 &&
    channelTakesPerson.status === 409 && renameToPerson.status === 409 &&
    spareNow.title === "Channel",
  `${personTakesChannel.status} ${channelTakesPerson.status} ${renameToPerson.status}`);

const words = (r, name) =>
  `${r.status} ${r.body.error?.code} ${r.body.error?.message.replace(name, "")}`;
const takenWords = words(personTakesChannel, at("room"));
const reserved = [
  [await save(bek, { username: "Sakina_Support" }), "sakina_support"],
  [await save(bek, { username: "sakinasupport" }), "sakinasupport"],
  [await save(bek, { username: "support_sakina" }), "support_sakina"],
  [await channelOf(bek, "helpdesk"), "helpdesk"],
  [await patch(`/v1/chats/${spare.body.id}`, bek, { username: "admin" }), "admin"],
];
check("Sakina stays a person's name", (await statusOf(bek, at("sakina_rahimova"))) === "free");
check("a reserved name is answered word for word like a taken one",
  reserved.every(([r, name]) => words(r, name) === takenWords),
  reserved.map(([r, name]) => words(r, name)).join(" | "));

const crowd = [];
for (let i = 0; i < 10; i += 1) crowd.push(await register(`crowd${i}n`));
for (const who of crowd) await save(who, { display_name: "Before" });
const rush = await Promise.all(
  crowd.map((who) => save(who, { display_name: "After", username: at("rush") })),
);
const rushNames = await Promise.all(crowd.map(async (who) => (await mine(who)).display_name));
check("of ten claiming one free name at once, one gets it",
  tally(rush) === "200x1 409x9" &&
    rush.every((r) => r.status === 200 || r.body.error.code === "conflict"),
  tally(rush));
check("and the nine keep the name they had",
  rushNames.filter((n) => n === "After").length === 1, rushNames.join(" "));

const both = await Promise.all([
  save(crowd[0], { username: at("both") }),
  channelOf(crowd[1], at("both")),
  save(crowd[2], { username: at("both") }),
  channelOf(crowd[3], at("both")),
]);
check("people and channels claiming at once: one gets it",
  both.filter((r) => r.status < 300).length === 1 && both.filter((r) => r.status === 409).length === 3,
  statuses(both));

// ---------------------------------------------------------------------------
console.log("\ngiving a name up");

await save(anna, { username: at("first") });
await save(anna, { username: at("second") });
const gone = await find(bek, at("first"));
const forOther = await statusOf(bek, at("first"));
const forHolder = await statusOf(anna, at("first"));
const grab = await save(bek, { username: at("first") });
check("a changed name stops being found at once", gone.status === 404, `status ${gone.status}`);
check("it is taken for others and free for its former holder",
  forOther === "taken" && forHolder === "free" && grab.status === 409,
  `${forOther} ${forHolder} ${grab.status}`);

const takeBack = await save(anna, { username: at("first") });
check("who can take it back",
  takeBack.status === 200 && (await find(bek, at("first"))).body?.user?.id === anna.id &&
    (await statusOf(bek, at("second"))) === "taken" &&
    (await statusOf(anna, at("second"))) === "free",
  `status ${takeBack.status}`);

await save(anna, { username: at("third") });
check("one name is kept for each: the one before is let go",
  (await statusOf(bek, at("first"))) === "taken" && (await statusOf(bek, at("second"))) === "free");

await save(anna, { username: null });
const given = await find(bek, at("third"));
check("a name given up is kept the same way",
  (await mine(anna)).username === null && given.status === 404 &&
    (await statusOf(bek, at("third"))) === "taken" &&
    (await statusOf(anna, at("third"))) === "free" &&
    (await statusOf(bek, at("first"))) === "free",
  `find ${given.status}`);

await sql`update handles set released_at = now() - interval '29 days' where name = ${at("third")}`;
const day29 = await statusOf(bek, at("third"));
await sql`update handles set released_at = now() - interval '31 days' where name = ${at("third")}`;
const day31 = await statusOf(bek, at("third"));
const claimedLate = await save(bek, { username: at("third") });
check("kept for thirty days, then anyone's",
  day29 === "taken" && day31 === "free" && claimedLate.status === 200,
  `${day29} ${day31} ${claimedLate.status}`);

await patch(`/v1/chats/${room.body.id}`, anna, { username: at("moved") });
const oldJoin = await post("/v1/chats/join", bek, { username: at("room") });
const oldForOther = await statusOf(bek, at("room"));
const oldForRoom = await statusOf(anna, at("room"), room.body.id);
const oldForOwner = await statusOf(anna, at("room"));
const roomBack = await patch(`/v1/chats/${room.body.id}`, anna, { username: at("room") });
check("a channel's former name is kept for that channel alone",
  oldJoin.status === 404 && oldForOther === "taken" && oldForRoom === "free" &&
    oldForOwner === "taken" && roomBack.status === 200,
  `${oldJoin.status} ${oldForOther} ${oldForRoom} ${oldForOwner} ${roomBack.status}`);

const keeper = await register("keeper");
await save(keeper, { username: at("held") });
const heldStatus = await statusOf(keeper, at("held"));
const heldChannel = await channelOf(keeper, at("held"));
check("your own @name is yours, and a new channel cannot have it while you do",
  heldStatus === "yours" && heldChannel.status === 409, `${heldStatus} ${heldChannel.status}`);

await save(keeper, { username: at("shop") });
await save(keeper, { username: null });
const shopForOther = await channelOf(bek, at("shop"));
const shopAsked = await statusOf(keeper, at("shop"));
const shop = await channelOf(keeper, at("shop"), "Shop");
const shopFound = await find(bek, at("shop"));
const shopAfter = await statusOf(keeper, at("shop"));
check("a name you gave up can go on a new channel of yours, and on nobody else's",
  shopForOther.status === 409 && shopAsked === "free" && shop.status === 201 &&
    shopFound.body?.kind === "channel" && shopFound.body.chat.id === shop.body.id &&
    shopAfter === "taken",
  `${shopForOther.status} ${shopAsked} ${shop.status} ${shopFound.body?.kind} ${shopAfter}`);

const stall = (await post("/v1/chats", keeper, { kind: "channel", title: "Stall" })).body;
await save(keeper, { username: at("stall") });
await save(keeper, { username: null });
const stallForOther = await patch(`/v1/chats/${spare.body.id}`, bek, { username: at("stall") });
const stallAsked = await statusOf(keeper, at("stall"), stall.id);
const stallNamed = await patch(`/v1/chats/${stall.id}`, keeper, { username: at("stall") });
const stallFound = await find(bek, at("stall"));
const stallAfter = await statusOf(keeper, at("stall"));
check("and on a channel you already own",
  stallForOther.status === 409 && stallAsked === "free" && stallNamed.status === 200 &&
    stallFound.body?.chat?.id === stall.id && stallAfter === "taken",
  `${stallForOther.status} ${stallAsked} ${stallNamed.status} ${stallAfter}`);

await save(keeper, { username: at("mine") });
await save(keeper, { username: null });
const renamed = await patch(`/v1/chats/${stall.id}`, keeper, { username: at("stall2") });
const mineForOther = await statusOf(bek, at("mine"));
const mineForOwner = await statusOf(keeper, at("mine"));
check("a channel changing its name leaves its owner's kept name kept",
  renamed.status === 200 && mineForOther === "taken" && mineForOwner === "free",
  `${renamed.status} ${mineForOther} ${mineForOwner}`);

// A server of the previous version writes the column and nothing else.
await sql`update chats set username = ${at("column")} where id = ${spare.body.id}`;
const byColumn = await save(anna, { username: at("column") });
check("a name written by the previous server version is not given out twice",
  byColumn.status === 409 && (await statusOf(anna, at("column"))) === "taken",
  `status ${byColumn.status}`);

// ---------------------------------------------------------------------------
console.log("\nis it free");

await save(anna, { username: at("anna") });
const answers = [
  await get(`/v1/names/${at("nobody")}/status`, bek),
  await get(`/v1/names/${at("anna")}/status`, anna),
  await get(`/v1/names/${at("anna").toUpperCase()}/status`, bek),
  await get("/v1/names/moderator/status", bek),
];
check("free, yours, taken, and reserved is taken",
  answers.map((r) => r.body.status).join(" ") === "free yours taken taken",
  answers.map((r) => r.body.status).join(" "));
check("never by whom", answers.every((r) => keys(r.body) === "status,username"));
const misshapen = await get("/v1/names/ab/status", bek);
check("a wrong shape is refused", misshapen.status === 400, `status ${misshapen.status}`);

const typed = await statusOf(bek, at("Typed"));
const typedMade = await channelOf(bek, at("Typed"));
const typedJoin = await post("/v1/chats/join", anna, { username: at("TYPED") });
const typedMoved = await patch(`/v1/chats/${typedMade.body.id}`, bek, { username: at("Typed2") });
check("capital letters are read as small ones for a channel too",
  typed === "free" && typedMade.status === 201 && typedMade.body.username === at("typed") &&
    typedJoin.body?.id === typedMade.body.id && typedMoved.body?.username === at("typed2"),
  `${typed} ${typedMade.status} ${typedJoin.status} ${typedMoved.status}`);

const cara = await register("cara");
await post("/v1/chats/join", cara, { username: at("room") });
const roomStatus = `/v1/names/${at("room")}/status?chat_id=${room.body.id}`;
const byOwner = await get(roomStatus, anna);
const bySubscriber = await get(roomStatus, cara);
const byOutsider = await get(roomStatus, bek);
await post(`/v1/chats/${room.body.id}/role`, anna, { user_id: cara.id, role: "admin" });
const byAdmin = await get(roomStatus, cara);
check("asked for a channel only by its owner, who alone may change it",
  byOwner.body.status === "yours" && byAdmin.status === 403 &&
    bySubscriber.status === 403 && byOutsider.status === 403,
  statuses([byOwner, byAdmin, bySubscriber, byOutsider]));
await post(`/v1/chats/${room.body.id}/role`, anna, { user_id: cara.id, role: "member" });

// ---------------------------------------------------------------------------
console.log("\nfinding by @name");

await save(anna, { about: "Дӯзанда" });
const person = await find(bek, at("anna").toUpperCase());
check("the whole @name finds the person",
  person.body?.kind === "person" && person.body.user.id === anna.id &&
    person.body.user.display_name === "Анна" && person.body.user.about === "Дӯзанда",
  `status ${person.status}`);
check("the card is id, name, @name, about and photo, nothing else",
  keys(person.body) === "kind,user" && keys(person.body.user) === CARD, keys(person.body?.user));

const channel = await find(bek, at("room"));
check("a channel is found the same way",
  channel.body?.kind === "channel" && channel.body.chat.id === room.body.id &&
    channel.body.chat.member_count === 2 &&
    keys(channel.body.chat) === "avatar_key,description,id,member_count,title,username",
  keys(channel.body?.chat));

const banned = await register("banned");
await save(banned, { username: at("banned") });
const bannedToken = (await get("/v1/me/link", banned)).body.token;
await sql`insert into bans (subject, subject_id, reason) values ('user', ${banned.id}, 'test')`;
const deleted = await register("deleted");
await save(deleted, { username: at("deleted") });
const deletedToken = (await get("/v1/me/link", deleted)).body.token;
await sql`update users set deleted_at = now() where id = ${deleted.id}`;
const missing = [];
for (const name of [
  at("anna").slice(0, -1), "anna_", `${at("anna")}x`, "ann", "%", at("nobody"),
  at("second"), at("first"), "support", at("banned"), at("deleted"),
]) {
  missing.push(await find(bek, name));
}
check("part of a name, unknown, given up, reserved, banned, deleted: one 404",
  missing.every((r) => r.status === 404) && same(missing), statuses(missing));

const unsigned = await get(`/v1/names/${at("anna")}`);
check("only for someone signed in", unsigned.status === 401, `status ${unsigned.status}`);

// ---------------------------------------------------------------------------
console.log("\nmy link");

const firstAsks = await Promise.all(Array.from({ length: 8 }, () => get("/v1/me/link", anna)));
const token = firstAsks[0].body.token;
check("one token, however often it is asked for",
  same(firstAsks) && (await get("/v1/me/link", anna)).body.token === token);
const bekToken = (await get("/v1/me/link", bek)).body.token;
check("at least 128 random bits in base64url",
  /^[A-Za-z0-9_-]{22,}$/.test(token) && Buffer.from(token, "base64url").length >= 16 &&
    token !== bekToken && !anna.id.replaceAll("-", "").includes(token),
  `${token.length} characters`);

const byLink = await get(`/v1/links/${token}`, bek);
check("the link gives the same card",
  byLink.body?.kind === "person" && byLink.body.user.id === anna.id &&
    keys(byLink.body) === "kind,user" && keys(byLink.body.user) === CARD,
  keys(byLink.body?.user));

const fresh = (await post("/v1/me/link", anna)).body.token;
const old = await get(`/v1/links/${token}`, bek);
const invented = await get(`/v1/links/${"A".repeat(22)}`, bek);
const renewed = await get(`/v1/links/${fresh}`, bek);
check("a replaced link stops at once, like an invented one",
  fresh !== token && old.status === 404 && same([old, invented]) &&
    renewed.body?.user?.id === anna.id && (await get("/v1/me/link", anna)).body.token === fresh,
  `${old.status} ${invented.status} ${renewed.status}`);

const slashed = await get(`/v1/links/${fresh}/`, bek);
check("an address with no route is the same 404", same([slashed, invented]),
  `status ${slashed.status}`);

const nul = await get("/v1/links/%00", bek);
check("and so is a token no link could have", same([nul, invented]), `status ${nul.status}`);

const written = [
  `/v1/links/${fresh}`, `/v1/links/${fresh}/`, `/v1//links//${fresh}?x=1`, `/v1/links/x/${fresh}`,
  `/v1/LINKS/${fresh}`, `/v1/%6Cinks/${fresh}`, `/v1/links%2F${fresh}`, `/v1/links?t=${fresh}`,
  `/v1/%6Cinks/${fresh}?x=%zz`, `/v1/media/a?exp=1&sig=${fresh}`,
].map(urlForLog);
check("the log is given no token, however the address is written",
  written.every((url) => !url.includes(fresh)) &&
    urlForLog("/v1/chats/1/messages?limit=5") === "/v1/chats/1/messages?limit=5",
  written.join(" "));

const ofBanned = await get(`/v1/links/${bannedToken}`, bek);
const ofDeleted = await get(`/v1/links/${deletedToken}`, bek);
check("the link of a banned or deleted account is the same 404",
  [bannedToken, deletedToken].every((t) => t.length === fresh.length) &&
    same([ofBanned, ofDeleted, invented]),
  statuses([ofBanned, ofDeleted]));

const chat = await post("/v1/chats", bek, { kind: "direct", peer_id: renewed.body.user.id });
check("a chat can be started with the id found", chat.status === 201, `status ${chat.status}`);

// ---------------------------------------------------------------------------
console.log("\nopening a person from a chat");

const dan = await register("dan");
const eva = await register("eva");
const stranger = await register("stranger");
const open = (viewer, id) => get(`/v1/people/${id}`, viewer);

const direct = await open(anna, bek.id);
const self = await open(stranger, stranger.id);
check("a direct chat opens the card, from either side, and your own",
  direct.status === 200 && keys(direct.body) === CARD && direct.body.display_name === "Бек" &&
    (await open(bek, anna.id)).status === 200 && self.status === 200,
  statuses([direct, self]));

const unknown = await open(stranger, randomUUID());
const unrelated = await open(stranger, anna.id);
const garbled = await open(stranger, "1");
check("a stranger gets the same 404 as for an unknown id",
  unrelated.status === 404 && same([unrelated, unknown, garbled]),
  statuses([unrelated, unknown, garbled]));

const group = await post("/v1/chats", dan, { kind: "group", title: "G", member_ids: [eva.id] });
const inGroup = [await open(dan, eva.id), await open(eva, dan.id)];
await call("DELETE", `/v1/chats/${group.body.id}/members/${eva.id}`, eva);
const left = [await open(dan, eva.id), await open(eva, dan.id)];
check("a shared group opens it, until one of them leaves",
  statuses(inGroup) === "200 200" && statuses(left) === "404 404",
  `${statuses(inGroup)}, then ${statuses(left)}`);

await post("/v1/chats/join", dan, { username: at("room") });
await post("/v1/chats/join", eva, { username: at("room") });
const seen = [
  await open(dan, anna.id), // a subscriber is shown who runs the channel
  await open(anna, dan.id), // who runs it is shown everyone
  await open(dan, eva.id), // subscribers are not shown to each other
];
check("in a channel, only whom the member list shows you",
  statuses(seen) === "200 200 404", statuses(seen));

// ---------------------------------------------------------------------------
console.log("\ntelling phones");

/** A signed-in socket that keeps every frame it is sent. */
async function connect(who) {
  const socket = new WebSocket(GATEWAY);
  const frames = [];
  socket.on("message", (raw) => frames.push(JSON.parse(raw.toString())));
  await new Promise((resolve, reject) => socket.once("open", resolve).once("error", reject));
  socket.send(JSON.stringify({
    t: "hello", d: { v: 1, token: who.token, device_id: who.deviceId },
  }));
  const wait = async (matches) => {
    for (const deadline = Date.now() + 3000; Date.now() < deadline; ) {
      const found = frames.find(matches);
      if (found) return found;
      await new Promise((resolve) => setTimeout(resolve, 20));
    }
    return null;
  };
  await wait((f) => f.t === "ready");
  return { frames, wait, close: () => socket.close() };
}

const second = await register("anna"); // the same address on another phone
const groupOnly = await register("grouponly");
await post("/v1/chats", anna, { kind: "group", title: "G2", member_ids: [groupOnly.id] });
const sockets = await Promise.all([second, bek, groupOnly, stranger].map(connect));
await save(anna, { display_name: "Анна Нав" });
const told = (f) => f.t === "user" && f.d.id === anna.id && f.d.display_name === "Анна Нав";
const [ownFrame, contactFrame] = await Promise.all([sockets[0].wait(told), sockets[1].wait(told)]);
await new Promise((resolve) => setTimeout(resolve, 300));
check("your other phone and a direct contact are told of a new name",
  second.id === anna.id && ownFrame !== null && contactFrame !== null);
check("the frame is what a chat list says of a person",
  keys(contactFrame?.d) === "avatar_key,display_name,id,kind,username", keys(contactFrame?.d));
check("a group member without a direct chat, and a stranger, are not",
  [sockets[2], sockets[3]].every((s) => !s.frames.some((f) => f.t === "user")));

const framesOf = (socket) => socket.frames.filter((f) => f.t === "user").length;
const [ownBefore, contactBefore] = [framesOf(sockets[0]), framesOf(sockets[1])];
await save(anna, { about: "Нав" });
await sockets[0].wait(() => framesOf(sockets[0]) > ownBefore);
await new Promise((resolve) => setTimeout(resolve, 300));
check("a change of about alone is told to your other phone, not to a contact",
  framesOf(sockets[0]) === ownBefore + 1 && framesOf(sockets[1]) === contactBefore,
  `${framesOf(sockets[0]) - ownBefore} ${framesOf(sockets[1]) - contactBefore}`);
for (const s of sockets) s.close();

// ---------------------------------------------------------------------------
console.log("\nlimits");

const busy = await register("busy");
const changes = await repeat(61, () => save(busy, { about: "x" }));
check("sixty profile changes an hour", tally(changes) === "200x60 429x1", tally(changes));

const renamer = await register("renamer");
const renames = [];
for (let i = 0; i < 21; i += 1) {
  renames.push(await save(renamer, { username: at(i % 2 ? "odd" : "even") }));
}
const stillSaves = await save(renamer, { about: "x" });
check("twenty @name changes a day; the rest of the profile still saves",
  tally(renames) === "200x20 429x1" && stillSaves.status === 200,
  `${tally(renames)}, then ${stillSaves.status}`);

const opener = await register("opener");
const quietRoom = await channelOf(opener, undefined);
const channelNames = await repeat(24, (i) =>
  i % 2
    ? channelOf(opener, at(`shelf${i}n`))
    : patch(`/v1/chats/${quietRoom.body.id}`, opener, { username: at(`shelf${i}n`) }),
);
const held = await sql`select 1 from handles h join chats c on c.id = h.chat_id
                        where c.created_by = ${opener.id} and h.released_at is null`;
const unnamedRoom = await channelOf(opener, undefined);
const retitledRoom = await patch(`/v1/chats/${quietRoom.body.id}`, opener, { title: "Y" });
const ownName = await save(opener, { username: at("opener") });
check("twenty @names a day for one's channels, new and changed together; all else goes on",
  channelNames.filter((r) => r.status < 300).length === 20 &&
    channelNames.filter((r) => r.status === 429).length === 4 && held.length <= 20 &&
    statuses([unnamedRoom, retitledRoom, ownName]) === "201 200 200",
  `${tally(channelNames)}, then ${statuses([unnamedRoom, retitledRoom, ownName])}`);

const asker = await register("asker");
const asks = await repeat(301, () => get(`/v1/names/${at("nobody")}/status`, asker));
check("three hundred name checks an hour", tally(asks) === "200x300 429x1", tally(asks));

const seeker = await register("seeker");
const finds = await repeat(200, (i) =>
  i % 2 ? find(seeker, at("nobody")) : get(`/v1/links/${fresh}`, seeker),
);
const overName = await find(seeker, at("anna"));
const overLink = await get(`/v1/links/${fresh}`, seeker);
check("two hundred finds an hour, names and links together",
  finds.every((r) => r.status !== 429) && overName.status === 429 && overLink.status === 429,
  `${tally(finds)}, then ${overName.status} ${overLink.status}`);

const daily = await register("daily");
await redis.set(`sakina:limit:find:day:${daily.id}`, 999, "EX", 600);
const lastOfDay = await find(daily, at("anna"));
const pastDay = await find(daily, at("anna"));
check("and a thousand a day", lastOfDay.status === 200 && pastDay.status === 429,
  `${lastOfDay.status} ${pastDay.status}`);

const greeter = await register("greeter");
const greet = (who) => post("/v1/chats", greeter, { kind: "direct", peer_id: who.id });
await redis.set(`sakina:limit:new-people:${greeter.id}`, 19, "EX", 600);
const greeted = [await greet(anna), await greet(bek), await greet(anna)];
const answered = await post("/v1/chats", bek, { kind: "direct", peer_id: greeter.id });
check("twenty new people a day are written to first; a chat that exists still opens",
  statuses(greeted) === "201 429 201" && greeted[2].body.id === greeted[0].body.id &&
    answered.status === 201,
  `${statuses(greeted)}, ${answered.status}`);

{
  const [host, friend, mate, other] = [
    await register("host"), await register("friend"), await register("mate"), await register("other"),
  ];
  const [first, second] = [await register("first"), await register("second")];
  const group = (who, members) => post("/v1/chats", who, {
    kind: "group", title: "Group", member_ids: members.map((m) => m.id),
  });
  const channel = (who, members, username) => post("/v1/chats", who, {
    kind: "channel", title: "News", username, member_ids: members.map((m) => m.id),
  });
  const add = (who, chat, members) => post(`/v1/chats/${chat.body.id}/members`, who, {
    user_ids: members.map((m) => m.id),
  });
  const direct = (who, peer) => post("/v1/chats", who, { kind: "direct", peer_id: peer.id });
  const chatCount = async (who) => (await get("/v1/chats", who)).body.chats.length;
  const used = (who, n) => redis.set(`sakina:limit:new-people:${who.id}`, n, "EX", 600);

  await group(mate, [host, other]);
  await direct(host, friend);
  await used(host, 19);

  const had = await chatCount(host);
  const tooMany = await group(host, [first, second]);
  check("a request that would pass the limit is refused whole, and says what is left",
    tooMany.status === 429 && tooMany.body.error.code === "rate_limited" &&
      tooMany.body.error.left === 1 && tooMany.body.error.retry_after > 0 &&
      tooMany.body.error.retry_after <= 600 && (await chatCount(host)) === had,
    JSON.stringify(tooMany.body?.error));

  const room = await group(host, [friend, mate]);
  const known = [room, await channel(host, [friend, other])];
  check("adding people already known from a chat or a group is not counted",
    statuses(known) === "201 201", statuses(known));

  const pair = await register("pair");
  const countOf = () => redis.get(`sakina:limit:new-people:${pair.id}`);
  const both = await Promise.all([1, 2, 3, 4].map(() => direct(pair, second)));
  const afterDirect = Number(await countOf());
  const den = await group(pair, [second]);
  await Promise.all([1, 2, 3, 4].map(() => add(pair, den, [first])));
  const afterAdd = Number(await countOf());
  check("one person reached from several phones at the same moment is counted once",
    new Set(both.map((r) => r.body.id)).size === 1 && afterDirect === 1 && afterAdd === 2,
    `${statuses(both)}, ${afterDirect} then ${afterAdd} counted`);

  await redis.set(`sakina:limit:channel-name:${host.id}`, 20, "EX", 600);
  const noName = await channel(host, [first], at("fresh"));
  const counted = Number(await redis.get(`sakina:limit:new-people:${host.id}`));
  check("another limit that refuses a request leaves the new people uncounted",
    noName.status === 429 && counted === 19, `${noName.status}, ${counted} counted`);

  await redis.del(`sakina:limit:channel-name:${host.id}`);
  const taken = await channel(host, [first], at("room"));
  const lastOne = await add(host, room, [first]);
  check("a refused @name gives the count back, and the last new person is added",
    taken.status === 409 && lastOne.status === 200, `${taken.status} ${lastOne.status}`);

  const over = [
    await add(host, room, [second]),
    await group(host, [second]),
    await channel(host, [second]),
    await direct(host, second),
    await direct(host, mate),
  ];
  check("past twenty nobody new is reached: not by a group, a channel or a first message",
    statuses(over) === "429 429 429 429 429", statuses(over));
  const still = [
    await add(host, room, [friend, first]),
    await channel(host, [first]),
    await direct(host, friend),
    await direct(second, host),
  ];
  check("those known are still added and written to, and others may still write",
    still.map((r) => r.status).join(" ") === "200 201 201 201",
    statuses(still));
}

const relinker = await register("relinker");
const links = [];
for (let i = 0; i < 21; i += 1) links.push(await post("/v1/me/link", relinker));
check("twenty new links a day", tally(links) === "200x20 429x1", tally(links));

await sql.end();
redis.disconnect();
console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) FAILED.\n`);
process.exit(failures === 0 ? 0 : 1);
