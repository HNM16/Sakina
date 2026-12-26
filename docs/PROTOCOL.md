# Protocol

The wire contract between clients and Sakina. Authoritative for both the
TypeScript schemas in `packages/protocol` and the hand-written Dart mirror in
`apps/mobile/lib/src/models.dart` — when the two disagree, this document and the
zod schemas win.

Transport is JSON over one WebSocket per device. JSON is the M0 choice because it
is debuggable and both languages agree on it for free; protobuf is expected
around M2, once the frame set stops changing and per-megabyte cost starts to
matter. Envelope keys are kept short and payloads flat so that swap stays
mechanical.

## Frames

Every frame is `{ "t": <tag>, "d": <payload> }`.

### Client → server

| `t` | Payload | Notes |
| --- | --- | --- |
| `hello` | `{ v, token, device_id, locale? }` | Must be first. Socket is unauthenticated until `ready`. |
| `send` | `{ client_id, chat_id, payload }` | `client_id` is the idempotency key. |
| `read` | `{ chat_id, up_to_seq }` | A cursor, not per-message flags. |
| `typing` | `{ chat_id }` | Ephemeral, never stored, consumes no seq. |
| `sync` | `{ cursors: [{ chat_id, last_seq }] }` | Reconnect: "send me the diff." |
| `ping` | `{}` | Client-side keepalive, every 25s. |

### Server → client

| `t` | Payload | Notes |
| --- | --- | --- |
| `ready` | `{ user, server_time, chats }` | Handshake complete. |
| `message` | `Message` | Also sent to the sender's *other* devices. |
| `sent` | `{ client_id, chat_id, id, seq, created_at }` | Ack of your own send. |
| `read` | `{ chat_id, user_id, up_to_seq }` | Someone read up to this point. `user_id` may be your own, from another of your devices. |
| `typing` | `{ chat_id, user_id }` | |
| `user` | `PublicUser` | Someone's name or @name changed. See [People](#people). |
| `chat` | `ChatSummary` | A chat appeared or changed; upsert by id. See [The chat list](#the-chat-list). |
| `chat_removed` | `{ chat_id }` | You left, or were removed. |
| `sync` | `{ chat_id, messages, has_more }` | `has_more` → backfill over HTTP. |
| `error` | `{ code, message, ref? }` | `ref` echoes the failing `client_id`, also of a frame that could not be read. |
| `pong` | `{}` | |

A client sends `text`, `media` and `voice` payloads. The other types are written
by the server only. An attachment's `key` (and `thumb_key`) must have been
issued for the chat the message is sent to, and a media `kind` must be the one
its `mime` type says.

Every field has a size: `text` 4096 characters, `caption` 1024, `name` 255,
`mime`, `key` and `thumb_key` 160, `waveform` 128 buckets, and a whole number is
at most 2^53 - 1. NUL and lone surrogates are removed from `text` and `caption`
before storing; `text` must not be empty after that.

Error codes: `bad_frame`, `unauthorized`, `forbidden`, `not_found`,
`rate_limited`, `payload_too_large`, `internal`, `update_required`.

A frame that is not a client frame is answered `bad_frame`. When it is JSON with
a UUID in `d.client_id`, as a message that is too long is, that UUID comes back
in `ref`, so the message can be marked as failed.

### Versions

`hello` carries the protocol version in `v`; left out, it means the present one,
1. A version below the oldest the server speaks (also 1) is answered `error` with
`update_required`, and the socket closes: the app says that it has to be updated
and does not keep trying. A version newer than the server's is `bad_frame`.

A `send` that may not be written is answered `error` with the `client_id` in
`ref`, so the message can be marked as failed. In a direct chat that takes no
messages (see [Blocking](#blocking)) it is `forbidden`, `this message cannot be
sent`.

## Message

```jsonc
{
  "id":         "uuid",   // server-assigned
  "client_id":  "uuid",   // DEVICE-generated, before sending
  "chat_id":    "uuid",
  "sender_id":  "uuid",
  "seq":        1,        // server-assigned, monotonic and gapless PER CHAT
  "payload":    { "type": "text", "text": "Салом!" },
  "created_at": 1754553600000,  // epoch ms, server clock
  "edited_at":  null,
  "deleted_at": null
}
```

Payload types: `text`, `media`, `voice`, `system`, and — reserved, not yet
implemented — `payment` and `service_card`. The set is open by design: payments,
bills and mini-app results arrive as new types on this bus, never as a parallel
system. Adding one must never require touching delivery, sync or storage.

Money in any payload is **integer minor units** (diram, 1/100 TJS) and never a
float.

## The two rules that matter

### 1. Retry with the same `client_id`

The client generates `client_id` before sending and reuses it verbatim on every
retry. The server dedups on `(chat_id, client_id)` and returns the original `seq`
and `id`. It sends the ack even for a duplicate, because a client that is
retrying is a client that never saw the first one.

This is what makes sending safe on a connection that dies mid-request. Generating
a fresh id on retry would silently duplicate the user's message.

### 2. Sync is "everything after seq N"

```
client → { "t":"sync", "d":{"cursors":[{"chat_id":"…","last_seq":7}]} }
server → { "t":"sync", "d":{"chat_id":"…","messages":[…],"has_more":false} }
```

Because `seq` is gapless per chat, the client detects a hole by arithmetic alone
and never needs a separate reconciliation pass. If `has_more` is true, the client
is too far behind to catch up on the socket and backfills over
`GET /v1/chats/:id/messages` instead of dragging history through the connection.

## Delivery lifecycle

```
        write to local SQLite
compose ────────────────────► pending ──── `sent` ack ────► sent
                                 │                            │
                                 │ error frame                │ `read` frame
                                 ▼                            ▼
                              failed                         read
```

The client renders from SQLite at every stage. A message is on screen before the
socket has been touched.

## The chat list

A `ChatSummary` (in `ready`, `GET /v1/chats` and the `chat` frame) also carries
these. All are optional: an older server does not send them.

| Field | Meaning |
| --- | --- |
| `others_read_up_to_seq` | How far the other side has read. In a direct chat the other person; in a group whoever of the other members has read furthest; `null` in a channel. |
| `muted`, `pinned`, `archived` | Your own settings for the chat. |

Your messages up to `others_read_up_to_seq` have been read; a later `read` frame
moves it on. A member counts only once they have read past the point where they
joined, so it is 0 while nobody has.

### Read marks

`read` over the socket and `POST /v1/chats/:id/read` do the same and send the
same `read` frame: to everyone in the chat, and in a channel only to its owner,
its admins and the reader. The device that sent it gets nothing back. Over HTTP
the frame is sent when the read position moves, not when it is repeated.

### Mute, pin and archive

`PATCH /v1/chats/:id/settings` takes at least one of `muted`, `pinned` and
`archived`, all booleans, and answers 200 with the `ChatSummary`. What is left out
stays as it is. Anyone who is not in the chat is answered 403 `forbidden`. 600 an
hour; over that is 429 `rate_limited`.

They belong to the member, not to the chat. Nobody else is told or shown them;
your own other devices get a `chat` frame.

- **Muted** has no length: it is on until turned off. The server sends no
  notification for a muted chat to any of your devices.
- **Archived** ends by itself: the next message brings the chat back, unless it
  is muted, and a muted chat stays. No frame says so: the client sees it in a
  message whose `seq` is above the `last_seq` of the `ChatSummary` that said
  `archived: true`, for a chat that is not muted. Messages up to that one, which
  a `sync` may still bring, leave it in the archive. The next `ChatSummary` has
  `archived: false`. Unmuting an archived chat leaves it archived until the next
  message.
- **Pinned** is kept while a chat is archived, and shows again when it returns.

### Joining a room with a history

Whoever is added to a group or channel, joins one or comes back to one starts
with the history read: `read_up_to_seq` is the last message at that moment. In a
group the notice of their joining follows, and is unread. Adding somebody who is
already in changes nothing for them. Someone who comes back keeps their mute and
loses their pin and their place in the archive.

## Signing out

| Request | Answer |
| --- | --- |
| `POST /v1/auth/logout` | 204. This device. |
| `DELETE /v1/devices/:id` | 204. One of your devices, this one too; 404 for any other id. |
| `DELETE /v1/devices/others` | 204. Every device of the account but the calling one, all or none. |

A device signed out loses its sessions, its notifications and its place in the
device list, and its open socket is closed. When two devices ask for `others` at
the same moment, one of them stays signed in and the other is answered 401.

### Why a sign-in ended

Only a refused `POST /v1/auth/refresh` says why: a phone that is refused anywhere
goes there next. The status, `code` and `message` are as they always were, and
`error` may carry more:

```jsonc
// 401
{ "error": { "code": "unauthorized", "message": "invalid or expired refresh token",
             "reason": "other_device", "at": 1754553600000,
             "device_name": "Samsung A15" } }
```

| `reason` | Meaning |
| --- | --- |
| `you` | This device removed itself with `DELETE /v1/devices/:id`. |
| `other_device` | Signed out from another of your devices. `device_name` is its name, or `null` when it gave none. |
| `banned` | The account is suspended. Said only while that stands, never why or for how long. |
| `expired` | Not used for 90 days. `at` is when it ran out. |

`at` is in epoch milliseconds. The fields are there only when the token presented
is that session's own last one: a token that was never issued, that was already
exchanged for a newer one, or that is from before the device signed in again gets
none, and so does a session that ended any other way. No `reason` means only "sign
in again".

## Language of notifications

The general line of a notification is in the language of the device it goes to.
A device names it as `locale` (`ru`, `tg` or `en`) in any of: the `device` object
of `/v1/auth/otp/verify`, the body of `POST /v1/devices/push-token`, `hello`. A
value that is none of the three is ignored, never refused; a request without one
keeps what was named before. A device that has named none is told in Russian. The
message text is never in a notification.

## Asking for a code

`/v1/auth/otp/request` answers with `resend_after`, the seconds until another code
may be asked for, when there is a wait; it is the same for every address. Asking
sooner is 429 `rate_limited` with `retry_after`, the whole seconds left, in
`error`, and the same number in a `Retry-After` header. The limits for an hour and
a day give neither.

## People

### A person with no name yet

A new account has no name. `display_name` is a string everywhere it appears and
is `""` until the person gives one: in `ready`, chat summaries, member lists,
cards and `GET /v1/me`. **`""` means "no name yet; show the @name or your own
words."** No part of an email address or phone number is ever a name. An account
made before this rule counts as having none until its owner saves one.

### My name, about and @name

`PATCH /v1/me` takes at least one of:

| Field | Rule |
| --- | --- |
| `display_name` | 1 to 64 characters, one line. Needs at least one letter, digit or symbol, otherwise 400 `a name cannot be empty`. |
| `about` | Up to 120 characters, line breaks allowed. Empty or `null` clears it. |
| `username` | 5 to 32 of `a-z`, `0-9` and `_`, starting with a letter; capitals are read as small letters. `null` gives it up. |

Characters are code points, counted after cleaning: NUL, lone surrogates,
control characters and direction marks are taken out, the ends are trimmed, and
in a name a run of spaces and line breaks becomes one space.

The answer is `{ "user": … }`, the same `user` object `GET /v1/me` gives: a
`PublicUser` plus `about` (string or `null`). Everything in one request is saved
or nothing is: when the @name is refused, the name and about are not saved
either. A name may also be refused for its words; see
[Words names may not contain](#words-names-may-not-contain).

### @names

People and channels share one set. `PATCH /v1/me`, `POST /v1/chats` (a channel)
and `PATCH /v1/chats/:id` follow the same rules:

- Capitals are read as small letters, here and in `POST /v1/chats/join`.
- A name that is held by someone else is 409 `conflict`, `@x is already taken`.
  Of several claims made at once, one succeeds. Reserved names are answered the
  same way.
- A name that is changed or given up stops being found and joined at once.
- It is kept for its former holder for 30 days, one name for each holder, so
  that it can be taken back: for everybody else it is taken. Giving up another
  name lets go of the one kept before.
- A name a person gave up is kept for that person and for a channel they
  themselves name, so they can put it on one. A channel's former name is kept
  for that channel only.

`GET /v1/names/:username/status` answers `{ "username", "status" }`: `free` (you
could take it now), `yours`, or `taken`. Reserved and kept names are `taken`, and
it never says by whom. Without `chat_id`, `yours` means your own @name, which a
new channel cannot have until you give it up. Add `?chat_id=` to ask for a
channel you own; anyone else gets 403, its admins too, because only the owner may
change its @name. A name of the wrong shape is 400. Ask once the person has
stopped typing, not on every letter.

### Finding one person

There is no search and no list of strangers. A person or channel is found by the
whole @name, or a person by their own link.

```jsonc
// GET /v1/names/:username
{ "kind": "person", "user": { "id": "uuid", "display_name": "…", "username": "…", "about": null } }
{ "kind": "channel", "chat": { "id": "uuid", "title": "…", "username": "…",
                               "description": null, "member_count": 12 } }
// GET /v1/links/:token   — the person form only; `kind` leaves room for rooms
```

The **card** is exactly `id`, `display_name`, `username` and `about`, and for a
viewer who has [blocked](#blocking) this person also `blocked: true`. The `id`
is what `POST /v1/chats` `{ "kind": "direct", "peer_id" }` takes. Everything
else is 404 `not_found`, all alike: an unknown, kept or reserved name, part of a
name, a replaced or unknown token, a banned or deleted account.

`GET /v1/me/link` answers `{ "token" }`: 128 random bits in base64url, made the
first time it is asked for. The client builds the address around it. `POST
/v1/me/link` answers with a new token, and the old one stops at once.

`GET /v1/people/:id` answers with the card itself, for yourself, for someone who
shares a direct chat or a group with you, for someone a channel's member list
shows you (its owner and admins see everyone; a subscriber sees who runs it),
and for someone you have blocked. Anyone else is the same 404 as an id that does
not exist.

### Hearing about a change

After `PATCH /v1/me` the server sends `{ "t": "user", "d": PublicUser }` to the
person's own devices and to the people they have a direct chat with (the newest
1000 such chats). On your own devices it means "read `GET /v1/me` again": `about`
is not in the frame. Everybody else learns at their next `ready`. A change of
`about` alone goes to the person's own devices only.

### Limits

Counted by account; over one is 429 `rate_limited`.

| What | Allowance |
| --- | --- |
| `PATCH /v1/me` | 60 an hour; with `username` in the body, also 20 a day |
| Name status | 300 an hour |
| `POST /v1/chats` and `PATCH /v1/chats/:id` with a `username` | 20 a day together |
| `POST /v1/chats` for a direct chat that does not exist yet | 50 a day; opening one that exists is not counted here |
| `GET /v1/names/:username` and `GET /v1/links/:token` together | 200 an hour and 1000 a day |
| `POST /v1/me/link` | 20 a day |

## Blocking

A person can stop another from reaching them. The other is never told: nothing
they are sent or answered says there is a block, and their cards, chat summaries
and `can_post` stay as they were.

| Request | Answer |
| --- | --- |
| `PUT /v1/blocks/:userId` | 204. Saying it again changes nothing. No chat is needed. |
| `DELETE /v1/blocks/:userId` | 204, also when there was no block. |
| `GET /v1/blocks?limit=&offset=` | Your own list, newest first; `limit` up to 200, 100 if not given. |

```jsonc
// GET /v1/blocks
{ "blocks": [{ "user": { "id": "uuid", "display_name": "…", "username": "…" },
               "blocked_at": 1754553600000 }],
  "total": 1 }
```

Yourself is 400 `bad_request`, an id nobody has is 404 `not_found`. `PUT` and
`DELETE` together are 120 an hour.

**What the blocker sees.** `blocked: true` on the direct chat's `ChatSummary`
and on the person's card, so the composer can give way to "Unblock". The field is
absent everywhere else. After a `PUT` or a `DELETE` the blocker's own devices are
sent a `chat` frame for the direct chat, if there is one.

**What a block stops**, in both directions unless said otherwise:

| | Answer |
| --- | --- |
| A new direct chat | 403 `forbidden`: `unblock this person first` to the blocker, `this chat cannot be started` to the other. A direct chat that exists is still returned to both. |
| Writing in their direct chat | `error` frame, `forbidden`, `this message cannot be sent`, with `ref`. |
| An upload ticket for it | 403 `forbidden`, `this message cannot be sent`. |
| `typing` in it | Not passed on. It may lag a change by a few seconds. |
| **One direction:** being added to a group or channel by the person you blocked | You are left out. |

A message already on its way when a block is saved may still arrive. One sent
after the 204 does not.

**What it does not change:** groups and channels both are in, history, read
marks, name and about.

### Left out of a room

`POST /v1/chats` (with `member_ids`) and `POST /v1/chats/:id/members` add
everybody else and name whom they left out, with no reason:

```jsonc
// POST /v1/chats/:id/members
{ "added": ["uuid"], "refused": ["uuid"] }
// POST /v1/chats: the chat summary, and "refused" beside it
```

`refused` is absent when nobody was left out, and never names someone who is in
the room already. The notice in the chat counts those who were added. A new group
in which nobody but its owner would be left is 403 `forbidden`, `nobody could be
added`, and is not created.

## Reporting

```jsonc
// POST /v1/reports
{ "reason": "spam", "target": { "kind": "user", "id": "uuid" } }
//                  "target": { "kind": "chat", "id": "uuid" }
//                  "target": { "kind": "message", "chat_id": "uuid", "seq": 7 }
```

`reason` is `spam`, `fraud`, `abuse`, `other`, `sexual` (sexual content) or
`child_harm` (harm to a child). The answer is `{ "received": true }`: 201 when
the report is new, 200 when the same person's report of the same thing for the
same reason is still open. Another reason, or the same thing after the team has
closed the first report, is a new one.

You can report what you can see:

| Target | Who may |
| --- | --- |
| A person | Anyone, by an id they hold. |
| A group | Its members. |
| A channel | Its members; anyone, when it has a public @name. |
| A message | The members of its chat. |

Anything else is 404 `not_found`. Yourself, your own message, a notice written by
the server, and a direct chat as a room are 400 `bad_request`: report the person.

The report keeps the thing as it was at that moment: a message with its payload,
sender and time and the chat's kind and title; a person's name, about and @name;
a room's kind, title, description and @name. Never an email address or a phone
number. Later changes do not alter it. The reported side is told nothing.

20 reports an hour and 50 a day; over that is 429 `rate_limited`.

There is no route for reading or closing reports. The team does that on the
server with `pnpm reports list`, `show` and `close`.

## Words names may not contain

With `BLOCKED_WORDS_FILE` set, these are checked when they are saved: a person's
name, the @name of a person or a channel, and the title of a channel that has a
public @name, also when a private channel is given one. Group names and private
channels are not checked, and what is already saved is not checked again.

| Where | Answer |
| --- | --- |
| A name or a title | 400 `bad_request`, `this name cannot be used` |
| An @name | As a taken one: 409 `conflict`, and `taken` from the status route |

Words are compared whole, after NFKC and lowercasing. Everything that is not a
letter or a digit separates them, `_` too. A word inside a longer word is not a
match.

## HTTP

Small on purpose — HTTP handles only what a socket is bad at.

| Method | Path | Purpose |
| --- | --- | --- |
| `POST` | `/v1/auth/otp/request` | Send a code. Returns `dev_code` in dev mode, and `resend_after`. |
| `POST` | `/v1/auth/otp/verify` | Verify, register device, issue tokens. |
| `POST` | `/v1/auth/refresh` | Rotate. The presented token is revoked. A refusal may say [why](#why-a-sign-in-ended). |
| `POST` | `/v1/auth/logout` | Revoke every session on the device. |
| `DELETE` | `/v1/devices/:id` | Sign another of your devices out (ids from `/v1/me`). |
| `DELETE` | `/v1/devices/others` | Sign out every device but this one. |
| `POST` `DELETE` | `/v1/devices/push-token` | Register this device for notifications, and stop. |
| `GET` | `/v1/me` | Profile and device list. |
| `PATCH` | `/v1/me` | Save your name, about and @name. |
| `GET` `POST` | `/v1/me/link` | The token of your own link; `POST` replaces it. |
| `GET` | `/v1/names/:username/status` | Is this @name free? |
| `GET` | `/v1/names/:username` | The one person or channel with this @name. |
| `GET` | `/v1/links/:token` | The person a link belongs to. |
| `GET` | `/v1/people/:id` | The card of someone you can already see. |
| `PUT` `DELETE` | `/v1/blocks/:userId` | Block and unblock. |
| `GET` | `/v1/blocks` | Whom you have blocked. |
| `POST` | `/v1/reports` | Report a person, a room or a message. |
| `GET` | `/v1/chats` | Chat summaries. |
| `POST` | `/v1/chats` | Create direct or group. Direct is unique per pair. |
| `GET` | `/v1/chats/:id/messages` | Backfill: `after_seq`, `before_seq`, `limit`. |
| `POST` | `/v1/chats/:id/read` | Read cursor, for clients without a socket. Tells the same people as `read`. |
| `PATCH` | `/v1/chats/:id/settings` | Mute, pin and archive, for yourself. |

Errors are `{ "error": { "code", "message" } }`. A refused refresh and a code
asked for too soon carry [further fields](#why-a-sign-in-ended) in `error`.

A request that needs no body may still carry `content-type: application/json`; a
route that needs a body answers 400 without one.

An account may make 1200 requests a minute; past that the answer is 429.

A group holds at most 1000 people, and adding past that is answered 409. A
channel has no limit.

A room's `title` is cleaned like a person's name and its `description` like
`about`; both come back as they were stored. A title in which nothing can be seen
is 400 `a title cannot be empty`. The `name` a device gives itself is cleaned the
same way and cut to 40 characters.

Access tokens are 15-minute JWTs bound to a `device_id`. Refresh tokens are
opaque, stored only as SHA-256 hashes, and rotate on every use — a stolen token
replayed after the legitimate client has rotated fails, which surfaces the theft
instead of granting an indefinitely renewable session.
