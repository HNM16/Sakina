# Telegram's API, read for Sakina

Read 2026-12-26 from `core.telegram.org`. Notes in our own words.

**Sources.** "api/x" means `https://core.telegram.org/api/x`. The pages carry no
revision date; each is as served that day. The layer history there stops at
layer 225. Dates for features come from `telegram.org/evolution`.

**How to read the entries.** *How* is what the page says. *Why* is our
inference, because these pages rarely give a reason. *Sakina* is **copy** (the
idea, not the code), **simplify** or **skip**, compared with our code as it
stood that day. **bug** means found by reading, not reproduced.

Short paths: `server.ts` = `services/gateway/src/server.ts`; `frames.ts`,
`message.ts`, `http.ts` = `packages/protocol/src/`; `messages.ts`, `chats.ts`,
`sessions.ts` = `packages/core/src/repo/`; `storage.ts` = `packages/core/src/`;
`schema.ts` = `packages/db/src/`; `media.ts`, `chat routes` =
`services/api/src/routes/{media,chats}.ts`; `*.dart` = `apps/mobile/lib/src/`.

Corrected the same day by the senior, who re-read some fifteen claims against the
pages; see the end.

`features-technical.md` reads the client side from TDLib and Android. This file
reads the server's published contract.

## Updates and catching up (api/updates)

**How.** Every change to stored messages (new, edit, delete, pin) advances a
counter called `pts`, separate from message ids. There is one for all private
chats and small groups together, and one per channel or large group. A client
applies an update only when its own `pts` plus the number of events equals the
new `pts`; on a gap it may wait half a second, then asks for the difference,
which comes in slices. A client too far behind is told so and starts again from
the current state.

**Why.** *Inferred:* a message id can say what exists but not what changed. A
separate counter lets one catch-up call carry edits and deletions of old
messages.

**Sakina.** We have `seq` per chat, gapless, taken in the insert transaction
(`messages.ts:64-134`), and `sync` returns messages after it (`frames.ts:54-62`,
`server.ts:281-298`). That covers new messages only. `edited_at` and
`deleted_at` exist (`message.ts:166-167`, `schema.ts:379-380`), but no frame
announces either, and a phone that already holds `seq` 40 will never hear that
40 changed. **Copy**: a second per-chat counter for changes (decision 1).
**Skip** the account-wide box and Telegram's five kinds of sequence.

Also **copy**: "too far behind, reset this chat" as an explicit answer. Today
`has_more` makes the phone fetch the newest 100 (`chat_repository.dart:394-396`),
which can leave a hole that nothing refills.

## Sending, retry and order (api/updates, api/invoking)

**How.** The sender attaches a random 64-bit id to each send. The server
remembers used ids without an expiry, per account and per chat, and answers a
repeat from any of that account's sessions with the original message.
The link between that id and the message id also travels as an ordinary update,
so it survives a lost reply. Requests run in any order unless the client chains
them, and the docs name a long offline queue as the case for chaining.

**Why.** *Inferred:* a dropped connection must neither duplicate a message nor
leave a delivered one marked failed.

**Sakina.** **Have it**: `client_id`, unique per chat (`messages.ts:56-61`,
`schema.ts:386`). Three gaps.

- The key omits the sender, and the lookup runs before the membership check
  (`messages.ts:60-61,150-161`). Ids are visible to chat members, so scope it to
  `(chat_id, sender_id, client_id)`, as Telegram does.
- Frames are handled concurrently (`server.ts:66-88`), so a flushed queue can
  get `seq` out of typing order. **Copy** ordering: handle one socket's sends in
  turn.
- **bug:** an offline send sits in two queues (`socket_client.dart:165-171`,
  `chat_repository.dart:258-268`) and goes twice. Both copies count against 30
  sends per 10 seconds (`server.ts:188,336-343`), so a long queue is rejected and
  marked failed.

## Drafts (api/drafts)

**How.** A draft is saved on the server per chat and pushed to the account's
other devices; the chat list carries it. Sending can clear it in the same call.

**Why.** *Inferred:* start on a phone, finish on a computer.

**Sakina.** We have none. **Simplify**: keep drafts on the phone and show them
in the chat list. Sync them when there is a web client people type into.

## Reactions (api/reactions)

**How.** A message carries a count per emoji, the viewer's own picks and a few
recent reactors; in groups the full list is a separate paged call. Limits on
reactions per user and distinct reactions per message come from server
configuration. Clients re-poll every 15–30 seconds, but only for visible messages
that other people sent and that already have reactions. Authors can limit reaction notifications to contacts or turn them off.

**Why.** *Inferred:* counts stay the same size however big the audience is.

**Sakina.** We have none. **Copy** the shape: counts plus "mine", delivered as
chat changes, one reaction per person. **Skip** custom and paid reactions, and
polling.

## Read state and views (api/views)

**How.** Reading is reported as "up to id N", batched: sent after the position
has held still for three seconds, or at once on leaving the app. Voice and round
video are marked played separately, when playback starts, by listing their ids
instead of "up to N". Channels count views per
post, queued and flushed within five seconds, at most 100 ids a call. That
page describes no "delivered to device" state for ordinary chats.

**Why.** *Inferred:* one number per chat is cheap; "heard" differs from "seen";
a channel needs a total, not a list of readers.

**Sakina.** **Have it**: a cursor (`frames.ts:43-47`, `chats.ts:398-410`).
**Copy** batching and "voice played". Faults:

- **bug:** `read` is sent to every member (`server.ts:248-256`) and the phone
  saves it as its own cursor without looking at `user_id`
  (`chat_repository.dart:359-363`).
- The same broadcast, and `typing` (`server.ts:263-272`), show channel
  subscribers each other's ids. Neither path checks the chat kind.
- `up_to_seq` is not capped at the chat's last `seq` (`chats.ts:406-409`).

## Scheduled messages (api/scheduled-messages)

**How.** A send with a future time goes into a per-chat queue on the server,
with its own ids. At that time it becomes an ordinary message with a new id, and
the queue entry is removed. A special value means "when the recipient is next
online". Repeating schedules are a paid feature (layer 217).

**Why.** *Inferred:* it must fire while the phone is off, and must not take a
position in history before it is sent.

**Sakina.** **Skip** for launch. It can be added later: a separate table, with
`seq` assigned at send time.

## Pinned messages (api/pin)

**How.** A chat can have many pins. Pinning marks the message and emits a
sequenced update; chat info holds only the latest, and the full list is a
filtered search. In a private chat a pin can be for one side only.

**Why.** *Inferred:* the banner needs one id; the list is rarely opened.

**Sakina.** **Simplify**: pins for both sides, as a chat change (decision 1),
with the latest in `ChatSummary` (`message.ts:190-219`). **Skip** one-sided
pins.

## Folders, pinned chats (api/folders)

**How.** A folder is a stored rule: kinds of chat to include, muted, read or
archived ones to leave out, plus chats explicitly added, removed or pinned.
Definitions sync between devices; a folder of public chats can be shared by
link.

**Why.** *Inferred:* a rule stays right as chats arrive; a fixed list goes stale.

**Sakina.** **Skip** folders. Do pin, mute and archive first, as per-member
columns. `muted_until` already exists (`schema.ts:353`) but nothing we searched
in `services` or `packages/core` reads it, so a chat cannot be muted.

## Search and filters (api/search, api/offsets)

**How.** The server searches one chat or all of them, by text, sender, date and
type (photos, files, links, voice, pinned and more), and can return counts alone.
Lists page by "from this id, this many", and an unchanged page can be skipped by
sending a hash of the ids already held.

**Why.** *Inferred:* phones do not hold all history, and the media gallery is a
type filter over messages rather than a second store.

**Sakina.** We have no search, and history pages by `seq` (`http.ts:222-226`).
**Copy** type filters for the chat's media and files screen. **Simplify** text
search to the phone first; server search needs a collation or index choice that
handles ғ ӣ қ ӯ ҳ ҷ. **Skip** hashes.

## Usernames and links (api/invites, api/links)

**How.** A public name resolves to a person, group or channel. Links come as
`t.me/...` and `tg:` pairs with a published grammar: a name, optionally with
text to prefill, a message id, or `+` and an invite hash. The same `+` also opens
a phone number, so the client has to guess which it was given. In the subdomain
form, a list of reserved words is not read as a name.

**Why.** *Inferred:* one namespace means `@name` is never ambiguous, and a link
can be printed once and work for years.

**Sakina.** Names are unique in two separate tables (`schema.ts:81,338`), so a
person and a channel can both be `@somon`. Only channels can be joined by name,
through a POST with no URL form (`chat routes:161-171`). **Copy** one namespace
with reserved words, and fix the URL shapes (decision 4). `ChatUsername`
(`http.ts:132-136`) is already a sound character rule.

## Invite links (api/invites)

**How.** A chat can have many links, each with its own title, expiry, use limit
and optional admin approval, and each can be revoked. A link can be checked
first, showing name, picture and size before joining.

**Why.** *Inferred:* a leaked link is revoked without moving the group, and
people should see where they are going.

**Sakina.** We have signup invite codes (`schema.ts:269-280`) and no chat links.
Private groups grow only when a member adds someone (`chat routes:224-240`).
**Copy** revocable random links with a preview. **Simplify** to one link per
chat, admins only. **Skip** paid links.

## Channels and discussion (api/channel, api/discussion)

**How.** A large group and a channel are the same object with a flag. A channel
can be linked to a group; each post is copied into it, and the comments are the
reply thread under that copy. The post carries the comment count and a few
recent commenters.

**Why.** *Inferred:* comments reuse all group machinery, moderation included.

**Sakina.** We have `direct`, `group`, `channel` (`schema.ts:304`), with the
posting right enforced in the statement that takes `seq` (`messages.ts:69-87`).
**Skip** comments for launch. Telegram's way can be added later without
reshaping anything, provided `reply_to_seq` (`message.ts:69`) can grow a thread
root. **Skip** basic groups and migration: it is a cost Telegram pays for having
started with two kinds of group.

## Files (api/files, api/file-references)

**How.** Uploads go in equal parts of up to 512 KB under a client-chosen id, and
downloads ask for byte ranges, so both resume. A stored file has its own id and
can be sent to other chats without uploading again. It comes with a reference
that expires and is renewed by refetching the message that showed it. Up to ten
photos or files can be sent as one group.

**Why.** *Inferred:* weak links break large transfers; the expiring reference
means access follows from still being able to see the message.

**Sakina.** One presigned PUT (`media.ts:37-70`), a signed GET good for an hour
(`media.ts:98-99`), membership checked at both. **Copy** resume, as S3 multipart
above a few MB and HTTP Range on download. The key is
`chat/<chatId>/<kind>/<uuid>` (`storage.ts:53-55`) and access requires that
prefix (`media.ts:91-93`), so forwarding a photo to another chat means uploading
it again (decision 3). We also saw no check that a sent `key` belongs to the
chat it is sent to (`message.ts:92`, `messages.ts:122-132`). **Skip** albums at
first, parallel connections and data centres.

## Stripped thumbnails and media attributes (api/files, constructor/documentAttributeAudio)

**How.** A very low resolution preview travels inside the message itself and
is shown until a real size arrives. The server makes several sizes, from 100 to 2560
pixels. A voice message is an audio file flagged as voice, with duration in
seconds and a waveform of 5-bit values.

**Why.** *Inferred:* the list and the chat look right with no extra request.

**Sakina.** We send `thumb_key`, a second request (`message.ts:99-105`).
**Copy** the inline preview, kept to a small byte limit. Our waveform
(128 values of 0–31, `message.ts:116-117`) is already the same idea. **Skip**
server transcoding and multiple video qualities.

## Notifications and push (api/push-updates)

**How.** A device registers its token and repeats that at least daily. A push
carries a type key and arguments, which the app turns into words in its own
language, plus ids. For FCM and Apple VoIP it can be encrypted with a key the
device supplies. Silent service pushes remove notifications after messages are
read or deleted elsewhere; muted chats get an occasional badge refresh. With
previews off there are "no text" variants.

**Why.** *Inferred:* useful text without a fetch, without Google or Apple
reading it, and no stale notifications.

**Sakina.** A generic localised alert plus ids, never text (`docs/PUSH.md`,
`packages/core/src/push.ts:62-65`). That is a sound start. **Copy** the
clear-on-read push and mute. Encrypted text in the push is worth testing: on a
weak link, a fetch-then-show notification can arrive still saying only "new
message". **Skip** the other dozen token types.

## Calls (api/calls)

**How.** The server rings all the callee's devices, the first to accept wins, and
the two ends exchange keys through it. Media goes over WebRTC, through relays or
directly, as the privacy setting allows. A client may ask the user to rate a call
and upload diagnostics.

**Why.** *Inferred:* direct paths reveal IP addresses, hence the setting.

**Sakina.** No call frames yet; `docs/CALLS.md` covers the plan. **Copy**
first-device-wins, a relay-only option and the rating. **Skip** group calls and
live streams.

## Login, sessions, QR, password, passkeys (api/auth, qr-login, srp, passkeys)

**How.** The server picks how the code arrives: a message to a signed-in device,
SMS, a call, a missed call or email. Each session is listed with device, place
and last activity; a new one is announced to the others, who can reject it.
A new device can show a QR code, renewed about every 30 seconds, that a
signed-in phone approves. An optional second password is checked without being
sent (SRP), and a passkey replaces the code but not that password. A login code
forwarded or screenshotted is invalidated.

**Why.** *Inferred:* SMS costs money and can be intercepted, and recycled or
swapped SIMs are a real way to lose an account.

**Sakina.** Email or phone codes, 15-minute tokens and rotating refresh tokens
(`sessions.ts:30-61`, `packages/core/src/tokens.ts:10`). `GET /me` lists devices
(`routes/me.ts:6-31`), but we saw no route to end another one. The gateway checks
the token once, at `hello` (`server.ts:103-145`), so a revoked device keeps its
open socket. **Copy** "end other sessions" that closes sockets, the new-login
notice, and a second password before launch, since phone numbers get
reassigned and SIMs swapped. **Copy** QR login when the web client is real.
**Skip** passkeys for now, and SRP: use an audited password scheme, do not
write one.

## Rate limits and errors (api/errors)

**How.** Errors have a numeric class and a stable name. A flood error says how
many seconds to wait, and so does slow mode in a group. A public machine-readable
list maps every error to text.

**Why.** *Inferred:* a client told when to retry does not hammer, and can show a
countdown.

**Sakina.** `rate_limited` with English prose and no delay (`frames.ts:157-165`,
`server.ts:188-190`); the phone marks the message failed
(`chat_repository.dart:376-389`). The limit is per socket, so reconnecting resets
it (`server.ts:336-343`). **Copy** `retry_after`, limits per user in Redis, and
client-side strings keyed by code. Retry automatically, without a red mark.

## End-to-end chats (api/end-to-end)

**How.** A secret chat is a separate one-to-one chat whose key lives on one
device of each side. Its messages go through their own queue, are deleted from
the server once acknowledged or after seven days, and are ordered by a counter
the server does not control. Keys are renewed after 100 messages or a week.
Files are encrypted with one-off keys.

**Why.** *Inferred:* binding to a device avoids syncing keys, and cloud chats
keep history, search and multi-device.

**Sakina.** Planned as opt-in (`docs/ARCHITECTURE.md`, "Encryption"). **Copy**
the separation, with libsignal rather than Telegram's own protocol. **Skip**
group secrecy.

## Versions (api/layers, api/invoking)

**How.** Each schema change gets a layer number. The client declares its layer
when it connects, and the server keeps answering old clients in their own.

**Why.** *Inferred:* people do not update, and stores approve slowly.

**Sakina.** `hello` must carry exactly `v: 1`, or the socket is closed
(`server.ts:107-111`). The first bump would cut off every installed app
(decision 2).

## Added in the last year, and whether to care

Layer numbers are from api/layers, which gives no dates; the pairing with dates
from `telegram.org/evolution` is ours.

| Added | Layer, date | Sakina |
| --- | --- | --- |
| Live stories, repeating scheduled messages | 217, 2025-11-19 | Skip |
| Passkeys | 219, 2025-12-12 | Watch |
| Member tags; private-chat content protection | 223, about 2026-03-01 | Skip |
| Read metrics (time and share of a post seen), AI editor | 224, about 2026-03-31 | Skip |
| Bots as guests in chats, reaction moderation | 225, about 2026-05 | Skip; bot moderation later |

The same layers also carry many gift, auction and paid features: skip all.
Evolution lists June–August 2026 releases (rich text, communities) that the layer
page does not yet cover, so we did not read their protocol. Stories were not
studied; nothing here depends on them.

## Six decisions to settle before launch

Each one is written into stored data, installed apps or printed links.

1. **A change counter per chat.** Give every edit, delete, reaction, pin and
   membership change a gapless number, keep tombstones, and make `sync` mean
   "changes after N", with a "reset this chat" answer. Keep `seq` as the
   message's permanent position. Without this, each new feature invents its own
   catch-up, and old installs never learn of deletions.
2. **Version negotiation and unknown content.** The server accepts a range of
   versions. Clients ignore unknown frames, fields and change types, and draw an
   unknown message type as "update the app". Test that with an old build before
   the first release, because it cannot be added to phones already out.
3. **Media is its own object.** Store a file row (id, owner, size, type,
   preview, waveform) and let messages refer to it. Grant access to anyone who
   can see a message that uses it, not by a chat id in the path. This also
   settles forwarding, saved messages, deletion and storage quotas.
4. **One namespace and permanent link shapes.** One table of names for people,
   groups and channels, with reserved words. Fix now, on a domain we will keep:
   `/name`, `/name/seq` for a post, `/+token` for an invite. Make a token
   impossible to read as a phone number (at least one letter), because Telegram
   uses `+` for both and we may want phone links later. Links on posters cannot be
   migrated.
5. **Channels are a different delivery class.** No member-wide read or typing
   fan-out, no reader list, view totals only, and catch-up when opened instead
   of a push to every socket. Today every send loads all member ids and puts
   them in one Redis envelope (`server.ts:214-222`). Decide what clients may
   assume before the first large channel.
6. **What the server is allowed to read.** Cloud chats stay readable, so search,
   drafts and sync work. Private chats are a separate chat kind bound to one
   device, with no server history, search or preview, ordered by the sender's
   counter. Settle this, including the legal side, before the privacy text is
   written and before features assume every message has a server `seq`.

Cheap now, so do them without debate: scope `client_id` by sender, keep one
socket's sends in order, send the offline queue once, add `retry_after`, stop
other people's `read` from moving your cursor, and close sockets on revoke.

## What we could not see

How Telegram's server is built, its real limits and timings (configuration is
served to signed-in clients), and whether it behaves as documented. Typing
notices, stories and group calls were not read closely.

## Corrections, 2026-12-26

Which messages are re-polled for reactions; how "played" is reported; what `+`
means in a link, and so decision 4; the scope of the random id. Read again and
unchanged: the half-second wait and the difference call, reading after three
seconds, views in five seconds and 100 ids, 512 KB parts, ten files to a group,
100 to 2560 px sizes, 5-bit waveform, daily token renewal, the rare push for muted
chats, 30-second QR codes, passkey not replacing the password, cancelled login
codes, secret chat keys and seven days, repeats for Premium only, layers 217 to
225.
