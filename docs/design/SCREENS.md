# Every screen

The contract between departments. Link to these ids with `go:`, and build exactly
these ids. A department may add states, or a small sheet of its own, and lists it
here. `A` and `B` are the two employees.

Screens that need something the server does not have yet say so in `needs:`. They
are designed because this is the whole app, and the list tells engineering what
to build. A screen may not pretend in front of a real user: until the server can
do it, it does not ship.

## Arrival

| Id | By | States | Job |
| --- | --- | --- | --- |
| `arrival/language` | A | default | Pick a language, each named in itself |
| `arrival/address` | A | default, error, sending, offline | Give an email address |
| `arrival/code` | A | default, again, wrong, wait, expired, sending, offline, banned | Enter six digits; sends itself |
| `arrival/invite` | A | default, error, sending, offline | A friend's invite code, when the server asks for one |
| `arrival/name` | B | default, filled, sending, offline | Say what people should call you. Picture optional |
| `arrival/restoring` | B | default, offline | A returning person's chats are coming back |
| `arrival/first-list` | B | default, invited, offline | No chats yet: find or invite someone |
| `arrival/notifications` | B | sheet | Asked after the first message is sent, not before |
| `arrival/ended` | B | unknown, device, idle | This phone was signed out, and why if the server says |
| `arrival/update` | B | default | This build is too old for the server: get the new one |

## Conversations

| Id | By | States | Job |
| --- | --- | --- | --- |
| `conversations/list` | A | default, loading, empty, offline, swiped, selecting | See who needs you |
| `conversations/search` | A | default, results, none, here, none-here | Find a person, a chat, a word |
| `conversations/archive` | A | default, empty | Chats put aside |
| `conversations/row-menu` | A | sheet | Pin, mute, mark read, archive, delete |
| `conversations/delete-chat` | A | dialog | What is lost, and what the other person keeps |
| `conversations/forward` | A | sheet: default, chosen | Send a message on to someone |
| `conversations/viewer` | A, video B | default, loading, failed, video, playing, video-loading, video-failed | One photo or video, full screen, saved or sent on |
| `conversations/chat` | B | default (Оча), group, channel, saved, new, loading, offline, failed, recording, replying, evening, blocked, readonly (only admins write), removed, uploading, video, recorded (left in the middle), no-mic, too-long | Talk |
| `conversations/message-menu` | B | sheet: mine, theirs, failed, waiting | Reply, copy, forward, edit, delete |
| `conversations/attach` | B | sheet | Photo, camera, video, file |
| `conversations/send-photo` | B | default, file, too-big | See it, say something, know what it costs |
| `conversations/delete-message` | B | dialog: mine, theirs | For me, or for everyone |
| `conversations/late` | B | sheet | It is night where they are: now, or in the morning (text, voice, photo, file) |
| `conversations/no-mic` | B | sheet | The microphone is not allowed: where to allow it |

`conversations/chat?id=oila` opens that chat; the state follows from the id when
none is given.

## People and discovery

| Id | By | States | Job |
| --- | --- | --- | --- |
| `people/new-chat` | A | default, results, none, offline, first | Find someone and write to them |
| `people/scan` | B | default, denied, other | Read the QR code on someone's phone |
| `people/person` | A | default, stranger, blocked, in-room, offline | Who is this, and what can I do |
| `people/room` | A | owner, member, channel, own-channel, offline | A group or channel: who is in it, how it is set |
| `people/room-who` | A | sheet: write, add, history, rename | One question about a group: everyone, or admins; for history, what new members see |
| `people/add` | A | default, chosen, to-group, refused | Choose people for a group |
| `people/create-group` | A | default, filled, edit, offline | Name it, see who is in it; rename it later |
| `people/create-channel` | A | default, filled, checking, taken, offline, edit | Name it, give it a link; change it later |
| `people/invite` | A | default (group), channel, app | One link and its QR, for a room or for the app |
| `people/leave` | A | dialog: group, channel, owner, delete | Leave, or delete your own channel, knowing what that means |
| `people/calls` | B | default, empty, offline, on-call (a call goes on: the bar) | Who called, and call back on purpose |
| `people/call` | B | calling, incoming, talking, weak, lost, ended, no-answer | The call itself; left with Back, it goes on under a bar on every other page |
| `people/call-late` | B | sheet | It is night there: a voice message, or call anyway |
| `people/explore` | B | default, results, none, offline, loading | Channels worth following, and finding things |
| `people/channel` | B | default, joined, loading, offline | Read before joining |
| `people/join` | B | sheet: group, channel, loading, offline, expired | What an invite link opens |
| `people/report` | B | sheet: default, chosen, offline | Tell somebody about a stranger, a channel or a message (`?id=`) |

## You and settings

| Id | By | States | Job |
| --- | --- | --- | --- |
| `you/profile` | A | default, unnamed, no-handle, offline | Who you are, and every setting one tap away |
| `you/edit` | A | default, saving, failed | Name, about, picture |
| `you/username` | A | default, checking, free, taken, short, offline | A name people can find you by |
| `you/qr` | A | default | Hold up the phone and be added |
| `you/appearance` | A | default, largest | Theme and text size, seen on two messages |
| `you/language` | A | default | Change language |
| `you/sign-out` | A | dialog: default, unsent | Leave this phone, knowing what is deleted |
| `you/delete-account` | A | dialog: default, code, wrong, offline | Delete the account, knowing what goes and what stays; a code from the email last |
| `you/data` | B | default, near, over, unlimited | What this month cost, and what loads by itself |
| `you/data-limit` | B | sheet | How much of the plan Sakina may use in a month |
| `you/storage` | B | default, clearing, cleared | What is on the phone, and free it |
| `you/storage-limit` | B | sheet | How much to keep on the phone |
| `you/notifications` | B | default, off, denied | What may make a sound |
| `you/privacy` | B | default | Who sees what |
| `you/privacy-choice` | B | sheet: seen, groups | Everyone, people I chat with, or nobody |
| `you/blocked` | B | default, empty | People you stopped |
| `you/devices` | B | default, one, offline | Where you are signed in |
| `you/device` | B | sheet: one, others, offline | Sign out somewhere else |
| `you/about` | B | default | Who makes this, version, where the data is |
