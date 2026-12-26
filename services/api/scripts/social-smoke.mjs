#!/usr/bin/env node
/**
 * Groups, channels and attachments — the parts that are easy to get subtly
 * wrong and impossible to notice until someone posts in a channel they should
 * not be able to post in.
 *
 *   node services/api/scripts/social-smoke.mjs
 *
 * Needs api :4000 with STORAGE_PROVIDER=local, and the gateway :4001. Postgres
 * and Redis up.
 *
 * The questions that matter:
 *   - can a subscriber post in a channel? (they must not, at every entry point)
 *   - does removing someone actually stop them reading?
 *   - can a member of chat A fetch chat B's photo with a stolen key?
 *   - does the mime allowlist hold, and does the size limit hold?
 *   - does a full upload round trip return the same bytes?
 *   - are mute, pin and archive the member's own, on all their devices?
 *   - does somebody who joins start with the history read?
 */
import { randomUUID } from "node:crypto";
import http from "node:http";
import WebSocket from "ws";

const API = process.env.API_URL ?? "http://127.0.0.1:4000";
const GATEWAY = process.env.WS_URL ?? "ws://127.0.0.1:4001/ws";

let failures = 0;
function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

async function raw(path, options = {}) {
  const res = await fetch(`${API}${path}`, {
    ...options,
    headers: {
      ...(options.body && !options.rawBody ? { "content-type": "application/json" } : {}),
      ...(options.headers ?? {}),
    },
  });
  const text = res.headers.get("content-type")?.includes("json") ? await res.text() : null;
  return { status: res.status, body: text ? JSON.parse(text) : null, res };
}

async function api(path, options = {}) {
  const { status, body } = await raw(path, options);
  if (status >= 400) {
    throw new Error(`${path} -> ${status} ${JSON.stringify(body)}`);
  }
  return body;
}

const auth = (session) => ({ authorization: `Bearer ${session.tokens.access_token}` });

async function register(email) {
  const deviceId = randomUUID();
  const identity = { kind: "email", value: email };
  const { dev_code } = await api("/v1/auth/otp/request", {
    method: "POST",
    body: JSON.stringify({ identity, locale: "ru" }),
  });
  const session = await api("/v1/auth/otp/verify", {
    method: "POST",
    body: JSON.stringify({
      identity,
      code: dev_code,
      device: { device_id: deviceId, platform: "android", name: "Test handset" },
    }),
  });
  return { ...session, deviceId };
}

const stamp = Date.now().toString().slice(-8);

console.log("\nSakina groups, channels and media\n");

// ---------------------------------------------------------------------------
console.log("setup");
const owner = await register(`owner${stamp}@example.com`);
const member = await register(`member${stamp}@example.com`);
const outsider = await register(`outsider${stamp}@example.com`);
check("three users registered", !!owner.user.id && !!member.user.id && !!outsider.user.id);

// ---------------------------------------------------------------------------
console.log("\ngroups");

const group = await api("/v1/chats", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({
    kind: "group",
    title: "Оилаи мо",
    member_ids: [member.user.id],
    description: "Гурӯҳи оилавӣ",
  }),
});
check("group created", group.kind === "group", `"${group.title}"`);
check("creator is the owner", group.role === "owner");
check("both people are members", group.member_count === 2, `count=${group.member_count}`);
check("everyone in a group may post", group.can_post === true);
check("Tajik title survived the round trip", group.title === "Оилаи мо");

const memberChats = await api("/v1/chats", { headers: auth(member) });
const asMember = memberChats.chats.find((c) => c.id === group.id);
check("the other person sees the group", !!asMember);
check("they are a plain member", asMember?.role === "member");
check("but they can still post", asMember?.can_post === true);

// A member may add someone; that is what makes it a group and not a channel.
await api(`/v1/chats/${group.id}/members`, {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({ user_ids: [outsider.user.id] }),
});
const afterAdd = await api("/v1/chats", { headers: auth(outsider) });
check("a member can add someone", afterAdd.chats.some((c) => c.id === group.id));

const members = await api(`/v1/chats/${group.id}/members`, { headers: auth(owner) });
check("member list is complete and ordered", members.total === 3, `total=${members.total}`);
check("the owner is first", members.members[0]?.role === "owner");

// Renaming is an admin action.
const renameByMember = await raw(`/v1/chats/${group.id}`, {
  method: "PATCH",
  headers: auth(outsider),
  body: JSON.stringify({ title: "Nope" }),
});
check("a plain member cannot rename the group", renameByMember.status === 403,
  `status ${renameByMember.status}`);

await api(`/v1/chats/${group.id}`, {
  method: "PATCH",
  headers: auth(owner),
  body: JSON.stringify({ title: "Оилаи калон" }),
});
const renamed = (await api("/v1/chats", { headers: auth(owner) })).chats.find(
  (c) => c.id === group.id,
);
check("the owner can rename it", renamed?.title === "Оилаи калон");

// Removing, and leaving.
await api(`/v1/chats/${group.id}/members/${outsider.user.id}`, {
  method: "DELETE",
  headers: auth(owner),
});
const removedView = await api("/v1/chats", { headers: auth(outsider) });
check("a removed member loses the chat", !removedView.chats.some((c) => c.id === group.id));

const readAfterRemoval = await raw(`/v1/chats/${group.id}/messages`, {
  method: "GET",
  headers: auth(outsider),
});
check("and cannot read its history", readAfterRemoval.status === 403,
  `status ${readAfterRemoval.status}`);

const removeOwner = await raw(`/v1/chats/${group.id}/members/${owner.user.id}`, {
  method: "DELETE",
  headers: auth(member),
});
check("a member cannot remove the owner", removeOwner.status === 403,
  `status ${removeOwner.status}`);

// ---------------------------------------------------------------------------
console.log("\nchannels");

const handle = `news_${stamp}`;
const channel = await api("/v1/chats", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({
    kind: "channel",
    title: "Хабарҳои Душанбе",
    username: handle,
    description: "Расмӣ",
  }),
});
check("channel created", channel.kind === "channel", `@${channel.username}`);
check("the owner may post", channel.can_post === true);
check("it starts with one member", channel.member_count === 1);

const joined = await api("/v1/chats/join", {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({ username: handle }),
});
check("anyone can join by handle", joined.id === channel.id);
check("a subscriber may NOT post", joined.can_post === false);
check("they are a plain member", joined.role === "member");

// The check that matters. A subscriber must be refused at every entry point,
// not just have the composer hidden.
const subscriberUpload = await raw("/v1/media/upload", {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({
    chat_id: channel.id,
    name: "x.jpg",
    mime: "image/jpeg",
    size: 1000,
  }),
});
check("a subscriber cannot even get an upload ticket", subscriberUpload.status === 403,
  `status ${subscriberUpload.status}`);

const takenHandle = await raw("/v1/chats", {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({ kind: "channel", title: "Copycat", username: handle }),
});
check("a handle cannot be taken twice", takenHandle.status === 409,
  `status ${takenHandle.status}`);

const badHandle = await raw("/v1/chats", {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({ kind: "channel", title: "X", username: "Хабар" }),
});
check("a Cyrillic handle is refused", badHandle.status === 400, `status ${badHandle.status}`);

// Promotion, and who may grant it.
const selfPromote = await raw(`/v1/chats/${channel.id}/role`, {
  method: "POST",
  headers: auth(member),
  body: JSON.stringify({ user_id: member.user.id, role: "admin" }),
});
check("a subscriber cannot promote themselves", selfPromote.status === 403,
  `status ${selfPromote.status}`);

await api(`/v1/chats/${channel.id}/role`, {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({ user_id: member.user.id, role: "admin" }),
});
const promoted = (await api("/v1/chats", { headers: auth(member) })).chats.find(
  (c) => c.id === channel.id,
);
check("the owner can promote a subscriber to admin", promoted?.role === "admin");
check("and then they can post", promoted?.can_post === true);

const demoteOwner = await raw(`/v1/chats/${channel.id}/role`, {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({ user_id: owner.user.id, role: "member" }),
});
check("the owner cannot demote themselves by accident", demoteOwner.status === 400,
  `status ${demoteOwner.status}`);

// ---------------------------------------------------------------------------
console.log("\nmedia");

const photo = Buffer.from(
  // A real 1x1 PNG, so the bytes that come back can be compared exactly.
  "89504e470d0a1a0a0000000d4948445200000001000000010802000000907753" +
    "de0000000c4944415408d763f8cfc000000301010018dd8db00000000049454e44ae426082",
  "hex",
);

const ticket = await api("/v1/media/upload", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({
    chat_id: group.id,
    name: "суратҳо.png",
    mime: "image/png",
    size: photo.length,
  }),
});
check("upload ticket issued", !!ticket.url && ticket.method === "PUT");
check("the server decided the kind", ticket.kind === "image", ticket.kind);
check("the key is namespaced by chat", ticket.key.startsWith(`chat/${group.id}/image/`));
check("the filename is NOT in the key", !ticket.key.includes("сурат"));

const put = await fetch(ticket.url, {
  method: "PUT",
  headers: ticket.headers,
  body: photo,
});
check("the bytes uploaded", put.status === 204, `status ${put.status}`);

const urlResponse = await api(
  `/v1/media/url?key=${encodeURIComponent(ticket.key)}&chat_id=${group.id}`,
  { headers: auth(owner) },
);
check("a download URL was issued", !!urlResponse.url);

const fetched = await fetch(urlResponse.url);
const got = Buffer.from(await fetched.arrayBuffer());
check("the same bytes came back", got.equals(photo), `${got.length} bytes`);
check("it is served as an attachment, never inline",
  (fetched.headers.get("content-disposition") ?? "").startsWith("attachment"));
check("with nosniff", fetched.headers.get("x-content-type-options") === "nosniff");

// A member of another chat must not be able to read this key.
const stolen = await raw(
  `/v1/media/url?key=${encodeURIComponent(ticket.key)}&chat_id=${channel.id}`,
  { headers: auth(owner) },
);
check("a key cannot be claimed for a different chat", stolen.status === 403,
  `status ${stolen.status}`);

const byOutsider = await raw(
  `/v1/media/url?key=${encodeURIComponent(ticket.key)}&chat_id=${group.id}`,
  { headers: auth(outsider) },
);
check("a removed member cannot fetch the chat's media", byOutsider.status === 403,
  `status ${byOutsider.status}`);

const html = await raw("/v1/media/upload", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({ chat_id: group.id, name: "p.html", mime: "text/html", size: 100 }),
});
check("text/html is refused outright", html.status === 400, `status ${html.status}`);

const svg = await raw("/v1/media/upload", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({ chat_id: group.id, name: "p.svg", mime: "image/svg+xml", size: 100 }),
});
check("so is SVG — it is a script container", svg.status === 400, `status ${svg.status}`);

const huge = await raw("/v1/media/upload", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({
    chat_id: group.id,
    name: "big.mp4",
    mime: "video/mp4",
    size: 512 * 1024 * 1024,
  }),
});
check("an oversized video is refused before upload", huge.status === 400,
  `status ${huge.status}`);

const exe = await api("/v1/media/upload", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({
    chat_id: group.id,
    name: "app.apk",
    mime: "application/vnd.android.package-archive",
    size: 5000,
  }),
});
check("an unknown type is a file, not an image", exe.kind === "file", exe.kind);

const forged = await raw("/v1/media/upload", {
  method: "POST",
  headers: auth(outsider),
  body: JSON.stringify({ chat_id: group.id, name: "x.png", mime: "image/png", size: 10 }),
});
check("a non-member cannot get an upload ticket", forged.status === 403,
  `status ${forged.status}`);

const traversal = await raw(
  `/v1/media/url?key=${encodeURIComponent("chat/../../etc/passwd")}&chat_id=${group.id}`,
  { headers: auth(owner) },
);
check("a traversal key is rejected", traversal.status === 400 || traversal.status === 403,
  `status ${traversal.status}`);

const tampered = urlResponse.url.replace(/sig=([0-9a-f]{8})/, "sig=deadbeef");
const tamperedFetch = await fetch(tampered);
check("a tampered signature is rejected", tamperedFetch.status === 403,
  `status ${tamperedFetch.status}`);

// ---------------------------------------------------------------------------
console.log("\nrules of a room");

const post = (path, session, body) =>
  raw(path, { method: "POST", headers: auth(session), body: JSON.stringify(body) });
const patch = (path, session, body) =>
  raw(path, { method: "PATCH", headers: auth(session), body: JSON.stringify(body) });
const remove = (chatId, session, userId) =>
  raw(`/v1/chats/${chatId}/members/${userId}`, { method: "DELETE", headers: auth(session) });
const summaryOf = async (session, chatId) =>
  (await api("/v1/chats", { headers: auth(session) })).chats.find((c) => c.id === chatId);

const first = await register(`first${stamp}@example.com`);
const second = await register(`second${stamp}@example.com`);
const room = await api("/v1/chats", {
  method: "POST",
  headers: auth(owner),
  body: JSON.stringify({ kind: "channel", title: "Room", username: `room_${stamp}` }),
});
for (const who of [first, second]) await post("/v1/chats/join", who, { username: room.username });

const seenBySecond = await api(`/v1/chats/${room.id}/members`, { headers: auth(second) });
const summaryForSecond = await summaryOf(second, room.id);
const shown = [...seenBySecond.members, ...summaryForSecond.members].map((m) => m.id);
check("subscribers are not shown to each other",
  !shown.includes(first.user.id) && shown.includes(second.user.id) && shown.includes(owner.user.id));
check("the count stays exact for a subscriber",
  summaryForSecond.member_count === 3 && seenBySecond.total === 3,
  `count=${summaryForSecond.member_count} total=${seenBySecond.total}`);

for (const who of [first, second]) {
  await post(`/v1/chats/${room.id}/role`, owner, { user_id: who.user.id, role: "admin" });
}
const handleByAdmin = await patch(`/v1/chats/${room.id}`, first, { username: `mine_${stamp}` });
const titleByAdmin = await patch(`/v1/chats/${room.id}`, first, { title: "Room 2" });
check("only the owner changes the handle",
  handleByAdmin.status === 403 && titleByAdmin.status === 200,
  `handle ${handleByAdmin.status}, title ${titleByAdmin.status}`);

const adminByAdmin = await remove(room.id, first, second.user.id);
const adminByOwner = await remove(room.id, owner, second.user.id);
check("only the owner removes an admin",
  adminByAdmin.status === 403 && adminByOwner.status === 204,
  `admin ${adminByAdmin.status}, owner ${adminByOwner.status}`);

await post("/v1/chats/join", second, { username: room.username });
const returned = await summaryOf(second, room.id);
check("someone who comes back is a plain member",
  returned.role === "member" && returned.can_post === false, returned.role);

const seqBefore = (await summaryOf(owner, group.id)).last_seq;
const nobody = await remove(group.id, owner, second.user.id);
const seqAfter = (await summaryOf(owner, group.id)).last_seq;
check("removing nobody writes nothing", nobody.status === 204 && seqAfter === seqBefore,
  `seq ${seqBefore} -> ${seqAfter}`);

const opened = await Promise.all(
  Array.from({ length: 10 }, (_, i) =>
    post("/v1/chats", i % 2 ? first : second, {
      kind: "direct",
      peer_id: i % 2 ? second.user.id : first.user.id,
    }),
  ),
);
check("two people share one chat, even opened at once",
  new Set(opened.map((r) => r.body?.id)).size === 1 && opened.every((r) => r.status === 201),
  `${new Set(opened.map((r) => r.body?.id)).size} chat(s)`);

await post(`/v1/chats/${group.id}/read`, owner, { up_to_seq: 1_000_000 });
const readTo = await summaryOf(owner, group.id);
check("a read cursor stops at the last message",
  readTo.last_seq > 0 && readTo.read_up_to_seq === readTo.last_seq,
  `read ${readTo.read_up_to_seq} of ${readTo.last_seq}`);

const reservedNew = await post("/v1/chats", first, {
  kind: "channel", title: "X", username: "sakina_support",
});
const reservedRename = await patch(`/v1/chats/${room.id}`, owner, { username: "admin" });
check("a handle that speaks for Sakina is reserved",
  reservedNew.status === 409 && reservedRename.status === 409,
  `create ${reservedNew.status}, rename ${reservedRename.status}`);

const resembling = await post("/v1/chats", first, {
  kind: "channel", title: "X", username: `sakina_${stamp}`,
});
check("a name that only resembles one is free", resembling.status === 201,
  `status ${resembling.status}`);

const claims = await Promise.all(
  Array.from({ length: 8 }, () =>
    post("/v1/chats", owner, { kind: "channel", title: "X", username: `claim_${stamp}` }),
  ),
);
const claimed = claims.filter((c) => c.status === 201).length;
check("a handle goes to one channel, even claimed at once",
  claimed === 1 && claims.filter((c) => c.status === 409).length === 7,
  claims.map((c) => c.status).join(" "));

const typed = "  Китобхона\n\u202e \u0007 нав \u2066 ";
const typedAbout = "Якум\r\nдуюм\u202e\u0000 ";
const tidy = await post("/v1/chats", first, {
  kind: "channel", title: typed, description: typedAbout, username: `tidy_${stamp}`,
});
const tidyGroup = await post("/v1/chats", first, {
  kind: "group", title: "X", member_ids: [second.user.id],
});
const retitled = await patch(`/v1/chats/${tidyGroup.body.id}`, first, {
  title: typed, description: typedAbout,
});
const written = (await raw(`/v1/chats/${tidyGroup.body.id}/messages`, { headers: auth(first) })).body;
check("a title is kept on one line and a description in lines, with nothing that cannot be seen",
  [tidy.body, retitled.body].every(
    (c) => c?.title === "Китобхона нав" && c.description === "Якум\nдуюм",
  ) && written.messages.at(-1).payload.meta.title === "Китобхона нав",
  JSON.stringify([tidy.body?.title, retitled.body?.title, retitled.body?.description]));

const unseen = [];
for (const title of [" ", "\u200b", "\u202e\n", "\u3164\u2800"]) {
  unseen.push(await post("/v1/chats", first, { kind: "channel", title }));
  unseen.push(await patch(`/v1/chats/${tidyGroup.body.id}`, first, { title }));
}
const loud = await patch(`/v1/chats/${tidyGroup.body.id}`, first, { title: "!!!" });
check("a title in which nothing can be seen is refused; punctuation is enough",
  unseen.every((r) => r.status === 400) && loud.body?.title === "!!!",
  `${unseen.map((r) => r.status).join(" ")}, then ${loud.status}`);

const history = await raw(`/v1/chats/${group.id}/messages?after_seq=1e300`, { headers: auth(owner) });
const page = await raw(`/v1/chats/${group.id}/members?offset=1e300`, { headers: auth(owner) });
const cursor = await post(`/v1/chats/${group.id}/read`, owner, { up_to_seq: 1e300 });
check("a number too large to count is refused",
  history.status === 400 && page.status === 400 && cursor.status === 400,
  `after_seq ${history.status}, offset ${page.status}, up_to_seq ${cursor.status}`);

// ---------------------------------------------------------------------------
console.log("\nuploads");

const bytes = Buffer.alloc(200_000, 7);
const ticketFor = (size) =>
  api("/v1/media/upload", {
    method: "POST",
    headers: auth(owner),
    body: JSON.stringify({ chat_id: group.id, name: "a.zip", mime: "application/zip", size }),
  });
const downloadOf = async (key) =>
  (await api(`/v1/media/url?key=${encodeURIComponent(key)}&chat_id=${group.id}`, {
    headers: auth(owner),
  })).url;
const putTo = async (url, headers, body) =>
  (await fetch(url, { method: "PUT", headers, body, duplex: "half" })).status;
const stored = async (key) => {
  const res = await fetch(await downloadOf(key));
  return res.status === 200 ? Buffer.from(await res.arrayBuffer()) : res.status;
};

const bounded = await ticketFor(bytes.length);
const tooLong = Buffer.alloc(bytes.length + 1, 7);
const announced = await putTo(bounded.url, bounded.headers, tooLong);
// A stream has no content-length, so only counting what arrives can stop it.
const unannounced = await putTo(bounded.url, bounded.headers, new Blob([tooLong]).stream());
const left = await stored(bounded.key);
check("an upload takes no more than was declared",
  announced === 403 && unannounced === 400 && left === 404,
  `announced ${announced}, unannounced ${unannounced}, stored ${left.length ?? left}`);

const once = await ticketFor(bytes.length);
const firstPut = await putTo(once.url, once.headers, bytes);
const samePut = await putTo(once.url, once.headers, bytes);
check("the same upload twice is fine", firstPut === 204 && samePut === 204,
  `${firstPut}, ${samePut}`);
const otherPut = await putTo(once.url, once.headers, Buffer.alloc(bytes.length, 8));
const shorterPut = await putTo(once.url, once.headers, bytes.subarray(1));
const kept = await stored(once.key);
check("a key is written once",
  otherPut === 409 && shorterPut === 409 && Buffer.isBuffer(kept) && kept.equals(bytes),
  `other bytes ${otherPut}, fewer bytes ${shorterPut}`);

const readOnly = await putTo(`${await downloadOf(once.key)}&max=${bytes.length}`, once.headers, bytes);
check("a download link cannot write", readOnly === 403, `status ${readOnly}`);

const unsigned = await ticketFor(bytes.length);
const bare = await putTo(unsigned.url.split("?")[0], unsigned.headers, bytes);
const forgedSig = await putTo(unsigned.url.replace(/sig=[0-9a-f]{8}/, "sig=deadbeef"),
  unsigned.headers, bytes);
check("an unsigned upload is refused",
  bare === 403 && forgedSig === 403 && (await stored(unsigned.key)) === 404,
  `no signature ${bare}, wrong signature ${forgedSig}`);

const broken = await ticketFor(bytes.length);
await new Promise((resolve) => {
  const req = http.request(broken.url, {
    method: "PUT",
    headers: { ...broken.headers, "content-length": bytes.length },
  });
  req.on("error", () => {});
  req.on("close", resolve);
  req.write(bytes.subarray(0, bytes.length / 2), () => setTimeout(() => req.destroy(), 200));
});
await new Promise((resolve) => setTimeout(resolve, 200));
const half = await stored(broken.key);
const again = await putTo(broken.url, broken.headers, bytes);
const whole = await stored(broken.key);
check("an upload cut off halfway can be sent again",
  half === 404 && again === 204 && Buffer.isBuffer(whole) && whole.equals(bytes),
  `half stored ${half.length ?? half}, again ${again}`);

const resent = await ticketFor(bytes.length);
const earlier = http.request(resent.url, {
  method: "PUT",
  headers: { ...resent.headers, "content-length": bytes.length },
});
earlier.on("error", () => {});
const earlierClosed = new Promise((resolve) => earlier.on("close", () => resolve(true)));
earlier.write(bytes.subarray(0, bytes.length / 2));
await new Promise((resolve) => setTimeout(resolve, 200));
const later = await putTo(resent.url, resent.headers, bytes);
const letGo = await Promise.race([
  earlierClosed,
  new Promise((resolve) => setTimeout(() => resolve(false), 2000)),
]);
earlier.destroy();
const arrived = await stored(resent.key);
check("the newest upload of a key takes over",
  later === 204 && letGo && Buffer.isBuffer(arrived) && arrived.equals(bytes),
  `later ${later}, earlier ${letGo ? "closed" : "still open"}`);

const badPath = `${API}/v1/media/%25E0%25A4?exp=9999999999&max=10&sig=x`;
const badPut = await putTo(badPath, {}, "x");
const badGet = (await fetch(badPath)).status;
check("a malformed link is refused", badPut === 403 && badGet === 403,
  `put ${badPut}, get ${badGet}`);

// ---------------------------------------------------------------------------
console.log("\nas the installed app sends it");

/** JSON named, a length of zero and no body. `fetch` leaves the length off a DELETE. */
const emptyDelete = (path, session) =>
  new Promise((resolve, reject) => {
    const headers = { ...auth(session), "content-type": "application/json", "content-length": "0" };
    http
      .request(`${API}${path}`, { method: "DELETE", headers }, (res) => {
        res.resume().on("end", () => resolve(res.statusCode));
      })
      .on("error", reject)
      .end();
  });
const isIn = async (chatId, userId) =>
  (await api(`/v1/chats/${chatId}/members`, { headers: auth(owner) })).members.some(
    (m) => m.id === userId,
  );

const leaving = (
  await post("/v1/chats", owner, { kind: "group", title: "Leaving", member_ids: [member.user.id] })
).body;
const wasIn = await isIn(leaving.id, member.user.id);
const leftStatus = await emptyDelete(`/v1/chats/${leaving.id}/members/${member.user.id}`, member);
check("a member leaves a group, with JSON named and nothing sent",
  wasIn && leftStatus === 204 && !(await isIn(leaving.id, member.user.id)),
  `status ${leftStatus}`);
const tokenStatus = await emptyDelete("/v1/devices/push-token", member);
check("and turns notifications off the same way", tokenStatus !== 400, `status ${tokenStatus}`);

// ---------------------------------------------------------------------------
console.log("\nmute, pin and archive");

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** A signed-in socket that keeps every frame it is sent. */
async function connect(session) {
  const socket = new WebSocket(GATEWAY);
  const frames = [];
  socket.on("message", (raw) => frames.push(JSON.parse(raw.toString())));
  await new Promise((resolve, reject) => socket.once("open", resolve).once("error", reject));
  socket.send(JSON.stringify({
    t: "hello",
    d: { v: 1, token: session.tokens.access_token, device_id: session.deviceId },
  }));
  /** The first frame that fits, or null when none came in time. */
  const next = async (fits, ms = 3000) => {
    for (const deadline = Date.now() + ms; Date.now() < deadline; await sleep(20)) {
      const found = frames.find(fits);
      if (found) return found.d;
    }
    return null;
  };
  const ready = await next((f) => f.t === "ready");
  return {
    frames,
    ready,
    next,
    close: () => socket.close(),
    /** Sends a message and waits until the server has it. */
    async say(chatId, text) {
      const clientId = randomUUID();
      socket.send(JSON.stringify({
        t: "send",
        d: { client_id: clientId, chat_id: chatId, payload: { type: "text", text } },
      }));
      return next((f) => f.t === "sent" && f.d.client_id === clientId);
    },
  };
}

const set = (chatId, session, body) => patch(`/v1/chats/${chatId}/settings`, session, body);
/** The three settings as one word, such as "muted+pinned" or "". */
const marks = (chat) => ["muted", "pinned", "archived"].filter((k) => chat?.[k] === true).join("+");
const marksOf = async (session, chatId) => marks(await summaryOf(session, chatId));

const phone = await register(`twin${stamp}@example.com`);
const tablet = await register(`twin${stamp}@example.com`);
const friend = await register(`friend${stamp}@example.com`);
const den = await api("/v1/chats", {
  method: "POST",
  headers: auth(phone),
  body: JSON.stringify({ kind: "group", title: "Den", member_ids: [friend.user.id] }),
});

const fresh = await summaryOf(phone, den.id);
check("a chat starts with all three off",
  fresh.muted === false && fresh.pinned === false && fresh.archived === false);

const phoneWs = await connect(phone);
const tabletWs = await connect(tablet);
const friendWs = await connect(friend);
const answered = await set(den.id, phone, { muted: true, pinned: true, archived: true });
const told = await tabletWs.next((f) => f.t === "chat" && f.d.id === den.id);
await sleep(400);
check("a setting made on one device is on the other",
  answered.status === 200 && marks(answered.body) === "muted+pinned+archived" &&
    marks(told) === "muted+pinned+archived" &&
    (await marksOf(tablet, den.id)) === "muted+pinned+archived",
  `answer ${answered.status}, frame "${marks(told)}"`);
check("the device that made it is not sent it again",
  !phoneWs.frames.some((f) => f.t === "chat" && f.d.id === den.id));
check("the other members hear and see nothing",
  !friendWs.frames.some((f) => f.t === "chat" && f.d.id === den.id) &&
    (await marksOf(friend, den.id)) === "");

const stranger = await set(den.id, outsider, { muted: true });
const nothing = await set(den.id, phone, {});
const notBoolean = await set(den.id, phone, { muted: "yes" });
check("only a member, and only booleans",
  stranger.status === 403 && nothing.status === 400 && notBoolean.status === 400,
  `${stranger.status} ${nothing.status} ${notBoolean.status}`);

await set(den.id, phone, { muted: false, pinned: false, archived: false });
check("each can be turned off again", (await marksOf(tablet, den.id)) === "");

await set(den.id, phone, { pinned: true, archived: true });
const putAway = await marksOf(phone, den.id);
await friendWs.say(den.id, "салом");
const broughtBack = await marksOf(phone, den.id);
check("an archived chat comes back with the next message, still pinned",
  putAway === "pinned+archived" && broughtBack === "pinned",
  `"${putAway}" then "${broughtBack}"`);

await set(den.id, phone, { muted: true });
check("muting one that has come back leaves it in the list",
  (await marksOf(phone, den.id)) === "muted+pinned");

await set(den.id, phone, { pinned: false, archived: true });
await friendWs.say(den.id, "боз");
const stayed = await marksOf(phone, den.id);
check("a muted chat stays in the archive", stayed === "muted+archived", `"${stayed}"`);
const unmuted = await set(den.id, phone, { muted: false });
const afterUnmute = await marksOf(phone, den.id);
await friendWs.say(den.id, "ва боз");
const afterNext = await marksOf(phone, den.id);
check("unmuted, it stays there until the next message",
  marks(unmuted.body) === "archived" && afterUnmute === "archived" && afterNext === "",
  `"${afterUnmute}" then "${afterNext}"`);
for (const ws of [phoneWs, tabletWs, friendWs]) ws.close();

const fidget = await register(`fidget${stamp}@example.com`);
const toys = (await post("/v1/chats", fidget, { kind: "channel", title: "Toys" })).body;
const flips = [];
for (let i = 0; i < 601; i += 1) {
  flips.push((await set(toys.id, fidget, { pinned: i % 2 === 0 })).status);
}
check("six hundred changes an hour",
  flips.slice(0, 600).every((status) => status === 200) && flips[600] === 429,
  `${flips.filter((status) => status === 200).length} taken, then ${flips[600]}`);

// ---------------------------------------------------------------------------
console.log("\njoining a room with a history");

const keeper = await register(`keeper${stamp}@example.com`);
const regular = await register(`regular${stamp}@example.com`);
const joiner = await register(`joiner${stamp}@example.com`);
const hall = await api("/v1/chats", {
  method: "POST",
  headers: auth(keeper),
  body: JSON.stringify({ kind: "group", title: "Hall", member_ids: [regular.user.id] }),
});
const keeperWs = await connect(keeper);
for (const text of ["як", "ду", "се"]) await keeperWs.say(hall.id, text);

const unreadOf = (chat) => chat.last_seq - chat.read_up_to_seq;
const add = (who) => post(`/v1/chats/${hall.id}/members`, keeper, { user_ids: [who.user.id] });
await add(joiner);
const arrivedAt = await summaryOf(joiner, hall.id);
check("somebody added has only the notice of it unread",
  unreadOf(arrivedAt) <= 1 && arrivedAt.last_seq >= 5 && arrivedAt.others_read_up_to_seq === 0,
  `${unreadOf(arrivedAt)} unread of ${arrivedAt.last_seq}`);

await post(`/v1/chats/${hall.id}/read`, regular, { up_to_seq: 2 });
await add(regular);
const unmoved = await summaryOf(regular, hall.id);
check("adding somebody already in does not move their place",
  unmoved.read_up_to_seq === 2, `read ${unmoved.read_up_to_seq}`);

await set(hall.id, joiner, { muted: true, pinned: true, archived: true });
await remove(hall.id, keeper, joiner.user.id);
for (const text of ["чор", "панҷ"]) await keeperWs.say(hall.id, text);
// Refused, and not written: the mute is kept for when they return.
const away = await set(hall.id, joiner, { muted: false });
await add(joiner);
const cameBack = await summaryOf(joiner, hall.id);
check("somebody who comes back has only the notice unread",
  unreadOf(cameBack) <= 1, `${unreadOf(cameBack)} unread`);
check("and keeps their mute, not their pin or archive",
  away.status === 403 && marks(cameBack) === "muted", `"${marks(cameBack)}"`);
keeperWs.close();

const press = (await post("/v1/chats", keeper, {
  kind: "channel", title: "Press", username: `press_${stamp}`,
})).body;
const pressWs = await connect(keeper);
for (const text of ["як", "ду"]) await pressWs.say(press.id, text);
pressWs.close();
const subscribed = (await post("/v1/chats/join", joiner, { username: press.username })).body;
check("joining a channel starts with nothing unread",
  subscribed.last_seq >= 2 && unreadOf(subscribed) === 0,
  `${unreadOf(subscribed)} unread of ${subscribed.last_seq}`);

console.log(
  failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) failed.\n`,
);
process.exit(failures === 0 ? 0 : 1);
