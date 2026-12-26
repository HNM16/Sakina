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
| `arrival/code` | A | default, wrong, wait, sending, offline | Enter six digits; sends itself |
| `arrival/invite` | A | default, error | A friend's invite code, when the server asks for one |
| `arrival/name` | B | default, filled, sending | Say what people should call you. Picture optional |
| `arrival/restoring` | B | default, offline | A returning person's chats are coming back |
| `arrival/first-list` | B | default, offline | No chats yet: find or invite someone |
| `arrival/notifications` | B | sheet | Asked after the first message is sent, not before |
| `arrival/ended` | B | default | This phone was signed out, and why |

## Conversations

| Id | By | States | Job |
| --- | --- | --- | --- |
| `conversations/list` | A | default, loading, offline, swiped, selecting | See who needs you |
| `conversations/search` | A | default, results, none | Find a person, a chat, a word |
| `conversations/archive` | A | default, empty | Chats put aside |
| `conversations/row-menu` | A | sheet | Pin, mute, mark read, archive, delete |
| `conversations/forward` | A | sheet: default, chosen | Send a message on to someone |
| `conversations/viewer` | A | default, loading, failed | One photo, full screen, saved or sent on |
| `conversations/chat` | B | default (Оча), group, channel, saved, new, loading, offline, failed, recording, replying | Talk |
| `conversations/message-menu` | B | sheet: mine, theirs, failed | Reply, copy, forward, edit, delete |
| `conversations/attach` | B | sheet | Photo, camera, video, file |
| `conversations/send-photo` | B | default | See it, say something, know what it costs |
| `conversations/delete-message` | B | dialog: mine, theirs | For me, or for everyone |
| `conversations/late` | B | sheet | It is night where they are: now, or in the morning |

`conversations/chat?id=oila` opens that chat; the state follows from the id when
none is given.

## People and discovery

| Id | By | States | Job |
| --- | --- | --- | --- |
| `people/new-chat` | A | default, results, none, offline | Find someone and write to them |
| `people/person` | A | default, stranger, blocked | Who is this, and what can I do |
| `people/room` | A | owner, member, channel | A group or channel: who is in it, how it is set |
| `people/add` | A | default, chosen | Choose people for a group |
| `people/create-group` | A | default, filled | Name it, see who is in it |
| `people/create-channel` | A | default, filled, taken | Name it, give it a link |
| `people/invite` | A | default | One link and its QR, for a room or for the app |
| `people/leave` | A | dialog: group, channel, owner | Leave, knowing what that means |
| `people/calls` | B | default, empty, offline | Who called, and call back on purpose |
| `people/call` | B | calling, incoming, talking, weak, ended, no-answer | The call itself |
| `people/explore` | B | default, results, none, offline | Channels worth following, and finding things |
| `people/channel` | B | default, joined | Read before joining |
| `people/join` | B | sheet: group, channel, expired | What an invite link opens |

## You and settings

| Id | By | States | Job |
| --- | --- | --- | --- |
| `you/profile` | A | default, unnamed, offline | Who you are, and every setting one tap away |
| `you/edit` | A | default, saving | Name, about, picture |
| `you/username` | A | default, checking, free, taken, short | A name people can find you by |
| `you/qr` | A | default | Hold up the phone and be added |
| `you/appearance` | A | default, largest | Theme and text size, seen on two messages |
| `you/language` | A | default | Change language |
| `you/sign-out` | A | dialog: default, unsent | Leave this phone, knowing what is deleted |
| `you/data` | B | default, near, unlimited | What this month cost, and what loads by itself |
| `you/storage` | B | default, clearing, cleared | What is on the phone, and free it |
| `you/notifications` | B | default, off | What may make a sound |
| `you/privacy` | B | default | Who sees what |
| `you/blocked` | B | default, empty | People you stopped |
| `you/devices` | B | default, one | Where you are signed in |
| `you/about` | B | default | Who makes this, version, where the data is |
