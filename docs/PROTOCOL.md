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
| `sync` | `{ cursors: [{ chat_id, last_seq, change_seq?, hide_seq? }] }` | Reconnect: "send me the diff." The last two ask also for what was [changed or deleted](#changing-and-deleting-messages). |
| `ping` | `{}` | Client-side keepalive, every 25s. |

### Server → client

| `t` | Payload | Notes |
| --- | --- | --- |
| `ready` | `{ user, server_time, chats }` | Handshake complete. |
| `message` | `Message` | Also sent to the sender's *other* devices. |
| `sent` | `{ client_id, chat_id, id, seq, created_at }` | Ack of your own send. |
| `read` | `{ chat_id, user_id, up_to_seq }` | Someone read up to this point. `user_id` may be your own, from another of your devices. |
| `typing` | `{ chat_id, user_id }` | |
| `user` | `PublicUser` | Someone's name, @name or photo changed. See [People](#people) and [Photos](#photos). |
| `chat` | `ChatSummary` | A chat appeared or changed; upsert by id. See [The chat list](#the-chat-list). |
| `chat_removed` | `{ chat_id }` | You left, or were removed, or the team took the room down. |
| `sync` | `{ chat_id, messages, has_more, changes?, change_seq?, hide_seq?, more_changes? }` | `has_more` → backfill over HTTP. The optional four answer a cursor that asked for changes. |
| `changed` | `{ message, hide_seq? }` | A message was changed or deleted. See [Changing and deleting messages](#changing-and-deleting-messages). |
| `error` | `{ code, message, ref? }` | `ref` echoes the failing `client_id`, also of a frame that could not be read. |
| `new_sign_in` | `{ id, platform, name, last_seen_at, created_at, signed_in_at }` | Another phone signed in to your account. See [Signing out](#signing-out). |
| `report_closed` | `{ id, outcome, reported_at, closed_at }` | The team has answered one of your reports. See [Reporting](#reporting). |
| `pong` | `{}` | |

A client sends `text`, `media` and `voice` payloads. The other types are written
by the server only. An attachment's `key` (and `thumb_key`) must have been
issued for the chat the message is sent to, and a media `kind` must be the one
its `mime` type says. A `voice` payload has `key`, `duration_ms` and, each
optional, `waveform`, `size` (bytes of the file) and `reply_to_seq` (the message
it answers, as on `text` and `media`). An older app sends neither of the last two.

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
  // "change_seq": 7  — only once changed or deleted
}
```

A deleted message keeps its `id`, `client_id`, `sender_id`, `seq` and
`created_at`: its `payload` is the text `Сообщение удалено` and nothing else, and
`deleted_at` is set. A client that knows of deletion draws nothing in its place,
whatever the text says.

A message the team took down is such a message. It is also sent again as a
`message` frame when it is among the last 50 of its chat, for apps that do not
know `changed`.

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

## Changing and deleting messages

| Request | Answer |
| --- | --- |
| `PATCH /v1/chats/:id/messages/:seq` `{ "text" }` | 200 `{ "message" }`. Your own message: the text, or the caption of a photo, video or file (empty takes it off). |
| `DELETE /v1/chats/:id/messages/:seq?for=everyone` | 200 `{ "message" }`. Your own message, gone for everybody. |
| `DELETE /v1/chats/:id/messages/:seq?for=me` | 200 `{ "message", "hide_seq" }`. Any message of a chat you are in, gone from your own devices. |
| `GET /v1/chats/:id/changes?change_seq=&hide_seq=&up_to_seq=` | 200 `{ "chat_id", "changes", "change_seq", "hide_seq", "more_changes" }`. Members only. |

Saying any of the three changes again is answered the same and changes nothing.
Each request is one send: they have the ceiling of `send` (30 in 10 seconds),
counted over HTTP, and over it is 429 `rate_limited`.

**Changing.**

- Only the author, only words: a `voice` message and a notice have none (400). A
  message cannot be left empty; a caption holds 1024 characters.
- Apps offer it for **48 hours** after `created_at`. The server accepts it for
  49, so that a change made near the end arrives over a slow connection, and then
  answers 403 `too_late`.
- Only while the author may write in the chat: not with a block, after leaving
  the group, or in a channel they may no longer post in (403 `forbidden`, in the
  words a refused `send` has).
- The message keeps its `seq` and `created_at`, and gets `edited_at`; everyone
  shows that it was changed. It does not become unread and no notification is
  sent. The earlier words are not kept, except in a [report](#reporting) made
  before.
- A deleted message cannot be changed (404).

**Deleting for everyone.** Only your own message, in a group or channel too: an
owner or admin cannot delete what others wrote. There is no time limit, and it
works also where you may no longer write: with a block, after leaving a group.
The words, what it answered and the file's description are removed from the
server at once; the number stays. The file is removed too, unless another message
still shows it or a report holds it (an open one, or one of harm to a child); no
address is given out for it meanwhile, and one given out before works for at most
its hour. A notice cannot be deleted (400).

**Deleting for yourself.** Any message, any time. For you it then reads as a
deleted one, in history, `sync` and the chat list; everybody else sees it as it
was and is not told.

**Replies.** A reply keeps `reply_to_seq`. Where it points at a deleted message,
the quote says that the message was deleted.

### Hearing of it

A connected phone gets `changed` with the message as it now is: the members' for
a change or a deletion for everyone (but the device that asked), and your own
other devices, with `hide_seq`, for a deletion for yourself. Nobody hears more
of a message they deleted for themselves.

A phone that was away asks with its `sync`. The server counts, for each chat,
the changes of its messages (`change_seq`) and, for each member, the messages
they deleted for themselves (`hide_seq`). A phone keeps both numbers for every
chat and sends them in the cursor; the answer has each message changed since,
once, as it now is for that member, and the numbers to keep: first what was
changed or deleted for everyone, in the order it happened, then what they deleted
for themselves. Nothing of it expires. `messages` holds what is new, as always;
`changes` holds only messages up to the cursor's `last_seq`. A phone with a hole in
what it holds names the message before the hole.

```
client → { "t":"sync", "d":{"cursors":[{"chat_id":"…","last_seq":7,"change_seq":2,"hide_seq":0}]} }
server → { "t":"sync", "d":{"chat_id":"…","messages":[],"has_more":false,
                            "changes":[{ "seq":3, "deleted_at":…, "change_seq":3, … }],
                            "change_seq":3, "hide_seq":0, "more_changes":false} }
```

What a client does:

- **A chat it holds nothing of:** keep `change_seq` and `hide_seq` from the
  `ChatSummary`, then fetch the history, which is already as things are. A later
  summary does not move the kept numbers: only `changes` and `changed` do.
- **An app updated from one that kept no numbers:** send 0 for both, and get the
  changes alone, not the history.
- **`more_changes`:** ask again with the numbers in the answer, over the socket or
  with `GET …/changes`. A page holds 200.
- **Two copies of one message**, whichever way they come (`message`, `changed`,
  `sync`, history, the answer to its own request), can arrive in either order.
  **Deletion is final:** a copy with `deleted_at` is always applied, and none
  without it ever brings the message back, whatever its `change_seq`. Of two
  others the one with the higher `change_seq` stays (none counts as 0).
- **The kept numbers** move with the numbers of `sync` and `GET …/changes`. A
  `changed` frame, or the answer to its own request, moves one only when it is the
  next (`hide_seq` when there is one, `message.change_seq` otherwise); when it is
  further ahead, `sync`.
- **A change of a message it does not hold** is ignored. If that message is newer
  than all it holds, it is still on its way: `sync` and leave the number.

### What an older app sees

An app that knows nothing of this ignores `changed` and the new fields, and its
`sync` is answered as before. It is never sent an author's change as a
`message`, so it **keeps showing the old text**, also of a message since deleted,
until it is updated. Only a message the server gives it again, as the last line in
a chat summary or in a page of history, shows as it now is: with the new words, or
as `Сообщение удалено` for a deleted one. So does a message changed or deleted
before that app first got it. It counts a deleted message among the unread until
the chat is read. It cannot change or delete.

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
| `unread` | Messages after your read mark, written by others and neither deleted nor deleted by you; up to 1000. A client that counts by `last_seq` also counts the deleted ones. |
| `change_seq`, `hide_seq` | The two numbers of [changes](#changing-and-deleting-messages) so far. |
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

### What new members of a group see

The owner of a group chooses whether people added to it are shown what was
written before they came:

`PATCH /v1/chats/:id` `{ "new_members_see_history": true }` → 200 `ChatSummary`.
Only the owner (403 for anybody else, admins too) and only in a group (400 in a
channel). Everybody in the group gets its `chat` frame, in a large one the first
64 of them.

- **A new group starts closed.** Every member finds the choice as
  `new_members_see_history` in a group's `ChatSummary`.
- **It counts from then on.** It is read when somebody is added. Changing it
  shows nothing more to those who are in, and takes nothing from them. Whoever
  leaves and comes back is added anew.
- **A member who is not shown everything** has `history_after_seq` in their
  `ChatSummary`: for them the group starts after that message. Its `last_seq` and
  `change_seq` still count all of the group.
- **A phone that holds messages of the group up to that one removes them**, also
  from its search. It was away while its owner was taken out and added again: it
  never got `chat_removed`, and changes of those messages are not told to it.
- Nothing up to that message reaches them: not in the list, the history, a `sync`
  or a `changed` frame. No address is given out for its files (404), and to
  delete, change or report it is 404, as if it were not there. Only its own
  writer still changes or deletes it for everyone, as after leaving. A file that
  is sent again later opens for them. Their history ends
  with `has_more: false` at the first message they may see. An answer to an older
  message carries its `reply_to_seq` and nothing of its words.
- A channel is open to whoever joins it.

## Signing out

| Request | Answer |
| --- | --- |
| `POST /v1/auth/logout` | 204. This device. |
| `DELETE /v1/devices/:id` | 204. One of your devices, this one too; 404 for any other id. |
| `DELETE /v1/devices/others` | 204. Every device of the account but the calling one, all or none. |
| `POST /v1/devices/code` | 200. Emails a code for the two `DELETE`s: `{ "expires_in": 600 }`, with `resend_after` and `dev_code` as for [a sign-in code](#asking-for-a-code). Body: `{ "locale"? }`. |

**A phone in its first day.** For 24 hours from its latest sign-in (a token
refresh is not one) a phone signs out a device that signed in before it only with
a fresh code: `{ "code": "123456" }` in the body of the `DELETE`. Without it, or
with a wrong one, the answer is 403 `code_required` and nothing is signed out. No
code is ever asked to sign out this phone itself or one that signed in after it,
and a code that is not needed is left unused.

The code is its own sort: a sign-in code does not serve, and this one signs
nobody in. It serves only the phone that asked for it, lasts 10 minutes and
allows 5 tries (then 429 `rate_limited`), and counts among the codes of an hour
and of a day. The message says that it signs out the other phones.

`devices` in `GET /v1/me` carry `signed_in_at`, `null` for a sign-in from before
it was kept. The phone that asks finds its own `device_id` in `id`. Every other
phone has there an id made for this list, never its `device_id`; `new_sign_in` and
the notification of a sign-in use the same one. It serves in
`DELETE /v1/devices/:id` and nowhere else.

**Hearing of a sign-in.** The account's other devices are sent `new_sign_in` with
the new device when connected, and otherwise a notification whose `data` is
`{ "type": "new_sign_in", "device_id": "…" }`. They signed in earlier, so
signing the new one out from them takes no code.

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

A sign-in to a suspended account is refused with 403 `forbidden`, `this account
has been suspended`, and `reason: "banned"`. On a phone that is itself suspended
the `reason` is the same and the message is `this device is not allowed to use
Sakina`, whoever signs in, so the app's words for it speak of the sign-in and not
of the person. Both are said only after the code has been checked.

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

## Invitations

With invitations required (`REQUIRE_INVITE`), a new account needs an
`invite_code` in `POST /v1/auth/otp/verify`. Somebody who has an account signs in
without one. Spaces, dashes and small letters in the code are read past.

The invitation is looked at before anything is made or spent. When the sign-up is
refused there is no account, and the email or SMS code **stays good for one more
hour, on the same `device_id`**: send the same `identity` and `code` again with a
better `invite_code`. The hour is counted from the first refusal and does not
move. Wrong sign-in codes are still limited to five.

A refusal of the invitation is 403 `forbidden`, and `error.invite` says which:

| `invite` | |
| --- | --- |
| `required` | No code was sent. |
| `unknown` | No such code, or its maker's account is closed. |
| `used` | All its uses are taken. |
| `expired` | It is past its date. |

Every one of these messages contains the word `invite`, which installed apps look
for. An address may send 10 refused codes an hour, and a network 100; over that
is 429 `rate_limited`, and nothing is spent then either. No code sent does not
count.

The answer that makes an account carries `invited_by`, the inviter's
`PublicUser`, when a member made the code and their account is open. So does every
sign-in until the new person has given a name: if the first answer was lost, the
email code is used up, and a new one brings the same `invited_by`. Their
`avatar_key` follows [the rule for photos](#who-sees-a-photo), so it is normally
`null` at that moment.

`POST /v1/auth/invites` answers 201 `{ "code", "remaining_uses" }`: the member's
one invitation, the same one every time it is asked for, with five uses
(`INVITES_PER_USER`; with 0 it is 429 `rate_limited`). When all are taken, the
next request makes a new one. Single-use codes made before still work, and are
handed out until they are taken.
`GET /v1/auth/invites` lists every code of yours, used up ones too.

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
`PublicUser` plus `about` (string or `null`). Your photo is put up and taken down
apart from these; see [Photos](#photos). Everything in one request is saved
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
{ "kind": "person", "user": { "id": "uuid", "display_name": "…", "username": "…",
                              "about": null, "avatar_key": null } }
{ "kind": "channel", "chat": { "id": "uuid", "title": "…", "username": "…",
                               "description": null, "member_count": 12,
                               "avatar_key": null } }
// GET /v1/links/:token   — the person form only; `kind` leaves room for rooms
```

The **card** is exactly `id`, `display_name`, `username`, `about` and
`avatar_key`, and for a viewer who has [blocked](#blocking) this person also
`blocked: true`. `avatar_key` is `null` unless the viewer may see
[the photo](#who-sees-a-photo). The `id`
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
is not in the frame. `avatar_key` in it is `null` for those who may not see
[the photo](#who-sees-a-photo). Everybody else learns at their next `ready`. A change of
`about` alone goes to the person's own devices only.

### Limits

Counted by account; over one is 429 `rate_limited`.

| What | Allowance |
| --- | --- |
| `PATCH /v1/me` | 60 an hour; with `username` in the body, also 20 a day |
| Name status | 300 an hour |
| `POST /v1/chats` and `PATCH /v1/chats/:id` with a `username` | 20 a day together |
| New people reached: see below | 20 a day |
| `GET /v1/names/:username` and `GET /v1/links/:token` together | 200 an hour and 1000 a day |
| `POST /v1/me/link` | 20 a day |
| `PUT` and `DELETE /v1/me/photo` | Counted with `PATCH /v1/me`, 60 an hour |
| `PUT` and `DELETE /v1/chats/:id/photo` | Counted with the other changes of a chat |
| `POST /v1/photos` | 30 an hour, and the bytes count towards the day's uploads |

**New people.** Counted: a direct chat that does not exist yet, also with someone
you share a group with, and adding to a group or channel someone with whom you
have neither a direct chat nor a group. Not counted: answering, opening a chat
that exists, and adding people already known that way. One person reached from two
phones at the same moment is counted once. A request that would pass the limit is
refused whole: 429 `rate_limited` with `retry_after` (seconds) and `left`, how
many new people can still be reached until then.

## Photos

A person and a room (a group or a channel) can each have one photo, in two sizes:
`large`, at most 640 pixels a side and 150 KB, and `small`, at most 160 and
15 KB. The phone makes both, as JPEG files that carry the picture and nothing
about where or how it was taken: see `docs/MEDIA.md`, Photos.

| Request | Answer |
| --- | --- |
| `POST /v1/photos` `{ "size", "small_size" }` | 201 `{ "key", "large": { "url", "method", "headers" }, "small": {…}, "expires_in" }`. Upload both files there. |
| `PUT /v1/me/photo` `{ "key" }` | 200 `{ "user" }`. |
| `DELETE /v1/me/photo` | 200 `{ "user" }`, also when there was none. |
| `PUT /v1/chats/:id/photo` `{ "key" }` | 200 `ChatSummary`. The room's owner and admins; others 403. A direct chat is 400. |
| `DELETE /v1/chats/:id/photo` | 200 `ChatSummary`, also when there was none. |
| `GET /v1/photos/url?key=&size=large\|small` | 200 `{ "key", "size", "url", "expires_in" }`; the address works for an hour. |

A `key` is put up only by the account that asked for it, once both files are
there (400 `upload both files of the photo first` before that). Both are read and
checked then; a pair that does not pass is 400 and is thrown away, so the next
try starts from `POST /v1/photos`. Repeating a `PUT` that was already done answers
as it did.

**A new photo has a new key.** `avatar_key` wherever it appears names the photo
shown now; keep files by key and size, and drop a picture whose key is gone. The
old photo gets no address again and its files are removed, unless an open report,
or a report of harm to a child, holds it.

Your own devices and the people in your direct chats get a `user` frame when your
photo changes; a room's members get its `chat` frame, in a large room the first 64
of them and the others at their next `ready`. The first message you write to
somebody in a direct chat brings them a `user` frame with your photo, if you have
one: from then on they see it.

`avatar_key` is `null` when there is no photo and when the reader may not see it:
the two look the same, and the app draws the letter.

### Who sees a photo

A person's photo is seen by:

- themselves;
- someone they have written to in their direct chat (writing **to** them is not
  enough);
- the others in a group with them that they are both in now, when they made that
  group, or were put into it by somebody they and that person have both written to
  each other.

A channel shows nobody's photo, to readers or admins. A [block](#blocking)
changes nothing here. There is no setting.

A room's picture is seen by its members, and a channel with a public @name shows
its picture to anyone.

The same rule answers `ready`, the chat list, member lists, cards, `user` frames
and `GET /v1/photos/url`, which asks it every time and otherwise answers 404
`photo not found`. A reader who has just become allowed in any other way learns
the key with the next of these.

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
marks, name, about and photo.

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

A deleted message is 404 too: there is nothing left of it. Deleting a message
does not take it out of a report made before: the report keeps the words, and the
file while it is open.

Anything else is 404 `not_found`. Yourself, your own message, a notice written by
the server, and a direct chat as a room are 400 `bad_request`: report the person.

The report keeps the thing as it was at that moment: a message with its payload,
sender and time and the chat's kind and title; a person's name, about and @name;
a room's kind, title, description and @name. Never an email address or a phone
number. Later changes do not alter it. The reported side is told nothing.

20 reports an hour and 50 a day; over that is 429 `rate_limited`.

The team reads, acts on and closes reports on the server with `pnpm reports`;
there is no route for that (see `docs/BANS.md`, Acting on a report).

**The answer.** When a report is closed its reporter learns whether the team
acted, and nothing about what was done or to whom: the `report_closed` frame, and
for later

```jsonc
// GET /v1/reports: your own answered reports, the latest first, at most 50
{ "reports": [{ "id": "uuid", "outcome": "acted",     // or "stays"
                "reported_at": 1754553600000, "closed_at": 1754640000000 }] }
```

`acted` reads "we looked, and acted", `stays` "we looked, and it stays".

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
| `POST` | `/v1/auth/otp/verify` | Verify, register device, issue tokens. May need an [invitation](#invitations). |
| `POST` `GET` | `/v1/auth/invites` | Your invitation, and the codes you have made. |
| `POST` | `/v1/auth/refresh` | Rotate. The presented token is revoked. A refusal may say [why](#why-a-sign-in-ended). |
| `POST` | `/v1/auth/logout` | Revoke every session on the device. |
| `DELETE` | `/v1/devices/:id` | Sign another of your devices out (ids from `/v1/me`). |
| `DELETE` | `/v1/devices/others` | Sign out every device but this one. |
| `POST` | `/v1/devices/code` | A code for signing other devices out, for a phone in its first day. |
| `POST` `DELETE` | `/v1/devices/push-token` | Register this device for notifications, and stop. |
| `GET` | `/v1/me` | Profile and device list. |
| `PATCH` | `/v1/me` | Save your name, about and @name. |
| `PUT` `DELETE` | `/v1/me/photo` | Put your [photo](#photos) up, and take it down. |
| `POST` | `/v1/photos` | Where to upload a photo. |
| `GET` | `/v1/photos/url` | An address for a photo you may see. |
| `PUT` `DELETE` | `/v1/chats/:id/photo` | A room's picture. |
| `GET` `POST` | `/v1/me/link` | The token of your own link; `POST` replaces it. |
| `GET` | `/v1/names/:username/status` | Is this @name free? |
| `GET` | `/v1/names/:username` | The one person or channel with this @name. |
| `GET` | `/v1/links/:token` | The person a link belongs to. |
| `GET` | `/v1/people/:id` | The card of someone you can already see. |
| `PUT` `DELETE` | `/v1/blocks/:userId` | Block and unblock. |
| `GET` | `/v1/blocks` | Whom you have blocked. |
| `POST` | `/v1/reports` | Report a person, a room or a message. |
| `GET` | `/v1/reports` | What the team answered to your reports. |
| `GET` | `/v1/chats` | Chat summaries. |
| `POST` | `/v1/chats` | Create direct or group. Direct is unique per pair. |
| `GET` | `/v1/chats/:id/messages` | Backfill: `after_seq`, `before_seq`, `limit`. |
| `PATCH` `DELETE` | `/v1/chats/:id/messages/:seq` | [Change or delete](#changing-and-deleting-messages) a message. |
| `GET` | `/v1/chats/:id/changes` | What changed since the numbers a phone has. |
| `POST` | `/v1/chats/:id/read` | Read cursor, for clients without a socket. Tells the same people as `read`. |
| `PATCH` | `/v1/chats/:id/settings` | Mute, pin and archive, for yourself. |

Errors are `{ "error": { "code", "message" } }`. A refused refresh, a suspended
account, a code asked for too soon and the limit on new people carry
[further fields](#why-a-sign-in-ended) in `error`, and a refused invitation
carries [`invite`](#invitations).

A request that needs no body may still carry `content-type: application/json`; a
route that needs a body answers 400 without one.

An account may make 1200 requests a minute; past that the answer is 429.
`GET /v1/me` and the requests that sign phones out are counted for each phone by
itself, 1200 too, and so is connecting to the socket: however much one phone asks
for, another can still connect and sign it out.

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
