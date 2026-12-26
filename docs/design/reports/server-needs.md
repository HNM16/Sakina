# What the design needs from the server

Written 26 December 2026 by the truth reviewer, from the `needs` line of every
screen, checked against `services/api`, `services/gateway`, `services/worker`,
`packages/protocol`, `packages/core` and `packages/db`. Read in the code; nothing
was run against a live server.

Size is a guess for one engineer, server only: **small** is a day or two,
**medium** is up to a week, **large** is more, or needs somebody outside the team.
The order is what unlocks the most people doing the most ordinary thing.

## The table

| # | What is missing | Where it stands today | Screens that wait for it | Size | What the screen shows until then |
| --- | --- | --- | --- | --- | --- |
| 1 | **Done, server.** Save my name, about and @name | `PATCH /v1/me`, `GET /v1/names/:username/status`, one set of names for people and channels, `about`. A new account has no name (`display_name` is `""`). See `docs/PROTOCOL.md`, People. The picture is row 4 | `arrival/name`, `you/edit`, `you/username`, `you/profile`, `people/create-channel` | small | The app does not call these yet. It shows a blank title for a person with no name |
| 2 | **Done, server.** Find one person by exact @name, and by a personal link | `GET /v1/names/:username`, `GET /v1/me/link` and `POST` to replace it, `GET /v1/links/:token`, `GET /v1/people/:id`; `POST /v1/chats` takes the id found | `people/new-chat`, `people/scan`, `people/person`, `you/qr`, `arrival/first-list` | small | The app does not call these yet. Rooms have no links (row 13) |
| 3 | **Invitations that work.** Check the invite before the account is made; hold the proven address while the person looks for the code; return who invited; one code with five uses; separate answers for wrong, used and expired | The account and the email code are spent before the invite is looked at, so anyone refused gets in on a second try. All refusals are the same `forbidden` | `arrival/invite`, `arrival/first-list`, `people/invite` (app), `people/join` | small | Run the test build with `REQUIRE_INVITE` off and hide `arrival/invite` and the code line |
| 4 | **A picture for a person and a room** | `avatar_key` exists on both; nothing writes it, and files can only be stored inside a chat (`chat/<id>/…`) | `arrival/name`, `you/edit`, every row and header | medium | The coloured letter. Hide "Добавить фото" |
| 5 | **Change and delete a message**, for me and for everyone, and tell phones that were away | `edited_at` and `deleted_at` exist; no frame, no route, and `sync` only sends new messages, so an edit made while a phone was off would never arrive. A report keeps a message's text but not its file, so deleting has to leave the file of a reported message until the report is closed | `conversations/message-menu`, `conversations/delete-message`, `conversations/chat` | medium | Reply and Copy only |
| 6 | **Last seen, the other person's clock, and who may see them** | A socket's presence is known for push only and is sent to nobody. No time zone is stored | headers in `conversations/chat`, `people/person`, `people/room`, `people/new-chat`; `conversations/late`; `people/call-late`; `you/privacy` | medium | The @name under the name, or nothing. Hide `conversations/late` and those rows of `you/privacy` |
| 7 | **Notifications that are ours. In part: the reader's language and mute are done.** Open: a Firebase project and an Apple key; a name on the alert; kinds, night and lock screen | The worker sends one general line, "new message", in the language each phone named (Russian when none), and nothing for a chat its owner muted. See `docs/PROTOCOL.md`, Language of notifications. The app does not send its language yet | `arrival/notifications`, `you/notifications` | medium, plus accounts only the owner can open | `you/notifications` shows the first switch only. The rest is work on the phone **after** the alert carries what it needs |
| 8 | **Voice messages, finished.** Size in bytes, and what it answers | `VoicePayload` has a length and a waveform; no size and no `reply_to_seq` | voice bubbles, `you/data` (price of "voice"), reply to a voice | small | Length without a size. The price in `you/data` counted from the length |
| 9 | **Done, server. Two ticks, for sure.** The other side's read point in the chat list | `others_read_up_to_seq` in every chat summary; `POST /v1/chats/:id/read` now tells the others too. See `docs/PROTOCOL.md`, The chat list | `conversations/list`, `conversations/chat`, `conversations/message-menu` | small | The app does not read it yet: one tick until a `read` arrives while the app is open. It also has to look at `user_id` in a `read` frame before changing its own unread count |
| 10 | **Done, server. Mute, pin, archive**, kept on the account | `PATCH /v1/chats/:id/settings`; `muted`, `pinned` and `archived` in the chat summary | `conversations/list`, `row-menu`, `archive`, `people/person`, `people/room` | small | The app does not call it yet, so they stay on one phone |
| 11 | **Block and report: done, server. Delete my account: open** | `PUT` and `DELETE /v1/blocks/:userId`, `GET /v1/blocks`, `POST /v1/reports`; the team reads and closes reports with `pnpm reports`; names and open channel titles can be checked against a word list. See `docs/PROTOCOL.md`, Blocking and Reporting. **The team can read and close a report but not yet act on one from the command line:** banning is a function with no command, nothing takes a room or a message down, and the command shows the key of a reported picture, not the picture. Nothing deletes an account: what it removes is for the owner to decide | `you/blocked`, `people/person`, `conversations/chat` (blocked), `people/report`, `people/add` (refused); `you/delete-account` still waits | medium | The app does not call block or report yet, and `people/report` has no words for two of the six reasons (sexual content, harm to a child). Both shops need all three before they accept the app |
| 12 | **Done, server. Sign out another device, and say why a phone was signed out** | `DELETE /v1/devices/:id` and `DELETE /v1/devices/others`; a refused refresh carries `reason`, `at` and `device_name`. See `docs/PROTOCOL.md`, Signing out. The city of a device is row 22 | `you/devices`, `you/device`, `arrival/ended` | small | The app calls neither and does not read the reason: the list, to read, and `arrival/ended` says only that the sign-in is over |
| 13 | **Links into a room.** One per room, replaceable; a page behind it with the name and who is there; web pages and app links on the domain | Channels can be joined by name. Groups cannot be joined at all | `people/invite`, `people/join`, "Ссылка и QR-код" | medium, and the domain | Members add people by hand. Hide the link rows on groups |
| 14 | **Rules of a room.** Who writes, adds, renames; who may add me to groups; a channel that hides its subscribers | Fixed: any member of a group adds, only admins rename. Any subscriber can read the full list of subscribers, and gets the first 64 with the chat list | `people/room`, `people/room-who`, `people/add` (refused), `you/privacy` | small | The three rows without a way to change them. **No sentence about who sees subscribers** |
| 15 | **Hand a group over; delete a channel; a group of one** | An owner can leave a group with nobody in charge. Nothing deletes a room. A group needs one other person | `people/leave` (owner, delete), `people/create-group` | small | The owner has no "leave". The button waits for one person |
| 16 | **Forward, with the source kept** | No field for it, and a file can only be opened from the chat it was sent to, so the server has to copy it | `conversations/forward`, `viewer`, `message-menu` | medium | Not shown |
| 17 | **Delete a chat on my side** | Nothing | `conversations/delete-chat` | small | Not shown |
| 18 | **Small previews.** The softened picture before a download, and a still for a video | `thumb_key` exists and nothing fills it. It is a second download; a tiny preview inside the message (about 1 KB) would cost less and needs a new field | every photo and video | small on the server, medium on the phone | A plain tile with the size |
| 19 | **Open channels to look through.** Search, last post time, reading before joining | You can join if you know the name | the whole `people/explore` tab, `people/channel` | medium | No Explore tab |
| 20 | **Send in the morning** | Nothing | `conversations/late`, "Уйдёт утром" | medium | Not shown |
| 21 | **Calls** | `docs/CALLS.md` is a plan | `people/calls`, `people/call`, `people/call-late`, every phone button, a line in the chat, a line in `you/data` | large | No Calls tab and no phone buttons |
| 22 | **The city of a device** | Not stored | `you/devices` | small | Name, kind of phone and last use |

## Four small repairs that are not features

**All four done on the server, 26 December 2026.** A refused frame brings back
`ref`; whoever joins starts with the history read; the refusal carries
`retry_after`; an app too old is told `update_required`. The app has yet to use
the last two. What was asked, as written then:

1. A refused message (too long, for example) comes back without the number of the
   message it refuses, so the phone cannot mark it and it stays "sending" for ever.
   `services/gateway/src/server.ts:69`: read `ref` from the raw frame before giving up.
2. A person who joins a room with a history starts with everything unread:
   `chat_members.read_up_to_seq` begins at 0. Set it to the room's last number on joining.
3. "A code was already sent" should say how many seconds are left.
4. A phone that is too old is told `bad_frame`. Give it a code of its own, so the
   app can say "update Sakina" and not try for ever.

## A first test build with no server work at all

These screens can be true today. **But two people could not find each other**: the
only way to start a chat is a 36-character id. Rows 1 and 2 are the price of a build
worth handing out; with them, everything here works between real people.
Rows 1 and 2 are done on the server since 26 December 2026; what is left is the app
calling them.

| Ships as drawn | Ships with something taken out |
| --- | --- |
| `arrival/language`, `arrival/address`, `arrival/code` | `arrival/restoring`: the list only, without the count |
| `conversations/attach`, `conversations/send-photo` | `arrival/first-list`: needs 1 and 2 to be of any use |
| `conversations/search` (what is on the phone) | `arrival/ended`: "sign in again", without a reason |
| `people/create-channel` (asked for once, refused if taken) | `conversations/list`: without pin and archive, or kept on the phone |
| `you/appearance`, `you/language` | `conversations/chat`: text, photo, file, reply, retry. No clock, no last seen, no edit, no call |
| `you/data`, `you/data-limit` | `conversations/viewer`: Save, without Forward |
| `you/storage`, `you/storage-limit` | `conversations/message-menu`: Reply and Copy |
| `you/sign-out` | `people/create-group`: with at least one other person |
| `you/about`, once the owner has filled it in | `people/room`, `people/add`, `people/leave`: groups and channels, rules to read only, no link on a group |
| | `people/person`: the name, shared groups, Write |
| | `you/devices`: to read, without the city |
| | `you/profile`: without Notifications and Privacy |

Not in that build: `arrival/invite`, `arrival/name`*, `arrival/notifications`,
`conversations/late`, `forward`, `delete-message`, `delete-chat`, `archive`*;
`people/new-chat`*, `scan`, `invite`, `join`, `explore`, `channel`, all calls;
`you/edit`*, `username`*, `qr`*, `notifications`, `privacy`, `blocked`, `device`.
Those with a star arrive with rows 1, 2 and 10.
