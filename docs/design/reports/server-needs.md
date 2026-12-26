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
| 3 | **Done, server. Invitations that work** | The invite is looked at before the account is made and before the email code is spent; a refused sign-up keeps the proven address for an hour on that phone. `error.invite` says `required`, `unknown`, `used` or `expired`, within a limit on tries. The answer that makes an account carries `invited_by`, and so does a sign-in before the new person has a name. `POST /v1/auth/invites` gives a member one code with five uses, and a new one when all are taken. See `docs/PROTOCOL.md`, Invitations. Whether invitations come back is for the owner. The inviter's photo in `invited_by` is normally `null` (row 4's rule) | `arrival/invite`, `arrival/first-list`, `people/invite` (app), `people/join` | small | The app shows the code field and resends, as before. It does not read `invite` or `invited_by` |
| 4 | **Done, server. A picture for a person and a room** | `POST /v1/photos`, `PUT` and `DELETE /v1/me/photo` and `/v1/chats/:id/photo`, `GET /v1/photos/url`. The phone makes 640 px and 160 px JPEG files without metadata; the server checks both. A person's photo is seen by those they have written to and by group members under the rule in `docs/PROTOCOL.md`, Photos: the closed choice, until the owner decides who sees photos. Rules of who may add you to a group are row 14 | `arrival/name`, `you/edit`, every row and header | medium | The app does not call these yet: the coloured letter. Hide "Добавить фото" |
| 5 | **Done, server. Change and delete a message**, for me and for everyone, and tell phones that were away | `PATCH` and `DELETE /v1/chats/:id/messages/:seq` (`for=me` or `everyone`), a `changed` frame, and `sync` cursors with `change_seq` and `hide_seq`, so a phone that was away gets each change once. Words change for 48 hours (403 `too_late` after 49), only your own; deleting for everyone has no time limit; an open report keeps the file. `unread` in the chat summary leaves deleted messages out. See `docs/PROTOCOL.md`, Changing and deleting messages | `conversations/message-menu`, `conversations/delete-message`, `conversations/chat` | medium | The app calls none of it: Reply and Copy only. An installed app keeps showing the old text of what others changed or deleted |
| 6 | **Last seen, the other person's clock, and who may see them** | A socket's presence is known for push only and is sent to nobody. No time zone is stored | headers in `conversations/chat`, `people/person`, `people/room`, `people/new-chat`; `conversations/late`; `people/call-late`; `you/privacy` | medium | The @name under the name, or nothing. Hide `conversations/late` and those rows of `you/privacy` |
| 7 | **Notifications that are ours. In part: the reader's language and mute are done.** Open: a Firebase project and an Apple key; a name on the alert; kinds, night and lock screen | The worker sends one general line, "new message", in the language each phone named (Russian when none), and nothing for a chat its owner muted. See `docs/PROTOCOL.md`, Language of notifications. The app does not send its language yet | `arrival/notifications`, `you/notifications` | medium, plus accounts only the owner can open | `you/notifications` shows the first switch only. The rest is work on the phone **after** the alert carries what it needs |
| 8 | **Done, server. Voice messages, finished.** Size in bytes, and what it answers | `VoicePayload` takes an optional `size` and `reply_to_seq`. The size is what the phone says, as for other files | voice bubbles, `you/data` (price of "voice"), reply to a voice | small | Length without a size. The price in `you/data` counted from the length |
| 9 | **Done, server. Two ticks, for sure.** The other side's read point in the chat list | `others_read_up_to_seq` in every chat summary; `POST /v1/chats/:id/read` now tells the others too. See `docs/PROTOCOL.md`, The chat list | `conversations/list`, `conversations/chat`, `conversations/message-menu` | small | The app does not read it yet: one tick until a `read` arrives while the app is open. It also has to look at `user_id` in a `read` frame before changing its own unread count |
| 10 | **Done, server. Mute, pin, archive**, kept on the account | `PATCH /v1/chats/:id/settings`; `muted`, `pinned` and `archived` in the chat summary | `conversations/list`, `row-menu`, `archive`, `people/person`, `people/room` | small | The app does not call it yet, so they stay on one phone |
| 11 | **Block, report and acting on a report: done, server. Delete my account: open** | `PUT` and `DELETE /v1/blocks/:userId`, `GET /v1/blocks`, `POST /v1/reports`; names and open channel titles can be checked against a word list. With `pnpm reports` the team opens a reported file, takes down a message or a room, clears a name, @name, about, photo or title, closes an account for a time or for good and opens it again, and every action is logged with who and why. The reporter hears `report_closed` and reads `GET /v1/reports`: `acted` or `stays`, nothing else. Closed accounts are told at sign-in. Deleting old closed reports is built and **switched off**, for the owner and the lawyer. See `docs/PROTOCOL.md`, Blocking and Reporting, and `docs/BANS.md`, Acting on a report. Nothing deletes an account: what it removes is for the owner to decide | `you/blocked`, `people/person`, `conversations/chat` (blocked), `people/report`, `people/add` (refused); `you/delete-account` still waits | medium | The app does not call block or report yet, reads no answer, and `people/report` has no words for two of the six reasons (sexual content, harm to a child). Both shops need all three before they accept the app |
| 12 | **Done, server. Sign out another device, say why a phone was signed out, and tell of a new sign-in** | `DELETE /v1/devices/:id` and `DELETE /v1/devices/others`; a refused refresh carries `reason`, `at` and `device_name`. For its first 24 hours a phone signs out an earlier one only with a code from `POST /v1/devices/code` (403 `code_required` without). The other phones get `new_sign_in` or a notification. `devices` carry `signed_in_at`, and name every phone but the one that asks by an id made for the list. See `docs/PROTOCOL.md`, Signing out. The city of a device is row 22 | `you/devices`, `you/device`, `arrival/ended` | small | The app calls neither and does not read the reason: the list, to read, and `arrival/ended` says only that the sign-in is over. No screen yet asks for the code or has the "it was not me" button |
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
Rows 3, 4 and 8 are done on the server since 26 December 2026; `arrival/invite`
and `arrival/name` wait for the app.
