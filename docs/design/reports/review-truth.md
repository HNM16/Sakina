# Review: is it true, and can it be built

Written 26 December 2026 by the truth reviewer. Two questions of every screen: does
it say anything the app cannot know, do or keep; and does it add up, across
departments and against what the server and the phone really do. What the server
lacks is in [`server-needs.md`](server-needs.md).

**What I did.** Read every screen's code, the kit and the runtime; read the server,
the gateway, the push worker, the protocol and the database schema; looked at every
night picture, and about thirty of my own by day; walked sign-up as a new person,
sign-in as a returning one, sending a photo with and without a network, adding,
renaming, leaving and joining rooms, and the privacy and room rules.
**What I did not do.** Run the server, use a real phone, listen with a screen reader,
or judge the Russian and Tajik as language. Shop rules are from memory, not looked up.

## Would I put this in front of the owner?

Not today. After F1 yes, with the list of what is not there yet beside it. It is an
honest design: most of what the server lacks is already written down by the people
who drew it. What is wrong is mostly at the seams between departments.

## Must not be shown like this

**F1. A new person is shown as somebody else.** The prototype opens at sign-up. I
signed up as "Рустам" with an invite. The profile then said `@nekruz_r`, "Дар Маскав,
то баҳор", 34 of 200 MB used, 212 MB stored, 3 devices, and the Calls tab held seven
calls with strangers. The first thing the owner will do is type his own name.
`screens/arrival/a-flow.js:28`.

## Clearly wrong

| # | Screen | What a person sees, and why it is wrong |
| --- | --- | --- |
| F2 | `people/room` channel, own-channel | "Кто подписан, видят только админы канала." The server gives any subscriber the whole list (`routes/chats.ts:207`) and puts the first 64 in the chat list. `needs` does not mention it. And the admin's own page shows no list either |
| F3 | nowhere | No way to delete an account. Apple and Google both require one inside the app when accounts are made inside it. No line about it anywhere in `docs/` either |
| F4 | nowhere | No way to report a person, a message or an open channel. `people-brief.md:190` leaves it out until somebody reads reports. Both shops ask for it wherever strangers can write; `docs/BACKLOG.md` I2 asks too |
| F5 | `conversations/chat` group | I set "Кто пишет: Админы" in a group where I am not one. The chat still offers the field and the microphone. Once the rule exists the server will refuse whatever is sent |
| F6 | `you/privacy`, `conversations/chat`, `people/room` | "Кто не видит вас, того не видите и вы." I chose «Никто»; Оча was still "в сети". And the usual answer is «Мои собеседники», yet Алишер, "Вы ещё не писали друг другу", is shown "в сети" |
| F7 | `conversations/attach` and every media screen | "Фото или видео", and there is no video: no bubble, no still, no player, no line in the bill or in storage. The server takes 64 MB of it and the app we already have sends and plays it |
| F8 | `conversations/chat` after sending a photo | 3,1 MB leaves with a small clock and nothing else: no "how much has gone", no way to stop it. `docs/BACKLOG.md` B4 and B5 call it money |
| F9 | `conversations/send-photo`, `chat` | Nothing for a file over 100 MB, a video over 64, a photo over 12; nothing for a message over 4096 letters (I sent 5000). The server refuses all of them, the last one without saying which message |
| F10 | `conversations/chat` group | The server writes a line when a group is made, renamed, and when people come and go. The design has words for one of them. I added, renamed, joined: no line. `people/leave` promises "Остальные увидят, что вы вышли". Somebody who is removed while reading gets nothing |
| F11 | `conversations/chat` with Оча | Calls says two missed at 12:38. The chat with her has nothing between 09:02 and 12:40. `LESSONS.md`, People 5: most people will look for a missed call there. No reason is given for leaving it out |
| F12 | `people/call`, `you/data` | 4:12 is shown as 1,3 MB. A phone sends and receives: 40 kbps each way is 36 MB an hour (`docs/CALLS.md`), so 2,5. The brief calls 36 "the server's side" and halves it. The bill has no line for calls, though the people brief says it is there. The calls in the sample list, 53 minutes, would cost about 32 MB: as much as the whole month shown |
| F13 | `you/notifications` | `needs` says "The rest is decided on the phone". It is not. The push is one general line, always in Tajik, that names nobody and ignores mute. "Если выключить, видно только имя" cannot happen until the alert is changed |
| F14 | `arrival/ended` | Both states give a reason. The server only says "invalid or expired", and a lost answer on a bad network ends the same way (the old token is already dead). There is no page for "we do not know why" |
| F15 | `you/devices`, `you/device`, `arrival/ended` | "Lenovo IdeaPad, Windows". There is no Sakina for Windows, and a browser cannot tell a laptop's name |
| F16 | `people/join`, `people/invite` | Three untrue sentences. "Приглашает Зарина": the link belongs to the group and is the same for all, so nobody knows who sent it; the code prints the owner. "Кто откроет ссылку, сразу окажется в группе": it asks first. "Её заменили": a mistyped link looks the same |
| F17 | `people/add`, `people/join` | A person who is added reads everything written before them (`getHistory` has no start). I joined Тӯйи Мадина and read this morning's messages. Nobody is told, neither the one who adds nor the ones who wrote |
| F18 | `you/profile` | Every new account has no @name, and without it nobody can find you. The page does not say so. The only warning is two pages down, in `you/username` |
| F19 | `you/profile` unnamed | "Без имени. Так вас видят в чатах." They see the start of your email address. That is the one fact that would make a person add a name |
| F20 | `conversations/chat` with a person | Search inside a chat exists, and a chat with one person has no door to it: the header holds only the phone |
| F21 | the frame | Calls and channels are not built, and the briefs say their buttons are then not shown. Nobody has drawn that app: two tabs, a chat header with nothing in it, and no way left to start a channel, because the only one is in Explore |
| F22 | `you/device` | "Ваши чаты исчезнут оттуда." Only when that phone is next online. A stolen phone in flight mode keeps them, and this is the page a person opens then |
| F23 | `arrival/restoring` | Counts "4 из 11" for four seconds. The server sends all chats in one answer. And "Скачиваем только сообщения" is not so: `needs` says messages come when a chat is opened. Someone who does this at home on Wi-Fi and gets on a plane finds empty chats |
| F24 | `conversations/chat`, microphone | The camera has a page for "not allowed". The microphone, asked for on the first voice message, has no words |
| F25 | `arrival/code` | A blocked phone or account is refused here. The brief says "no words yet" |
| F26 | the frame | A phone with an old version is told "unsupported" and cut off. It will look like no network for ever |

## Better, not needed

- **F27. `needs` is short on ten screens.** The other person's clock: `people/person`,
  `people/room`, `people/new-chat`, `people/add`, `conversations/chat`. Mute:
  `people/person`, `people/room`. A picture outside a chat: `you/edit`. Push:
  `arrival/notifications`, which has no `needs` at all. A personal token: `you/qr`
  (with no @name the code draws `sakina.tj/+me`). The size of a voice message and
  what it answers: `conversations/chat`.
- **F28. One thing, two names.** «Выйти из канала» in the row's menu, «Отписаться» on
  its page. «Участников: 7» in the chat, «7 участников» on the page. «Имя пользователя»
  in Profile and Search, «@имя» in New chat. «Администраторы» in the kit, «админы»
  everywhere else. In Tajik, Save is «Нигоҳ доштан» and «Захира кардан», and copying is
  «нусха бардоштан» and «нусха гирифтан».

Not worth a number:

- In a group two ticks and "Прочитано" need one meaning. I would take "at least one
  person has read it", as Telegram does, and write it in the brief.
- `conversations/search` looks only at what the phone holds, and says so. After signing
  in again that is almost nothing. A later line, "older messages are not here", would help.
- "Без сжатия, 3,1 МБ" and "Обычное, 240 КБ" must be measured after the photo is made
  smaller. At today's settings (2048 px, quality 82) many will be larger than that (a guess, not measured).
- `people/invite`, app: the chat that is "already there" needs the code to survive the
  install. Android can carry it, an iPhone cannot, so the code line must stay.
- Systems says `screens/you/b.css:23-24` can go. They can: the kit pads sheet titles now.
- `K.snack` and `V.snack` both hide themselves; harmless, but one is enough.

## Against LESSONS.md

Followed: address, code, name in order; the code that sends itself; 48 px left to
reply; hold 400 ms; the clip on the right side of each platform; hold, slide and lock
for voice; five minutes make a group; the unread line and the round button; a row in
Calls opens the chat; three room rules; one link with "replace"; the storage button
that says how much; the place of a device called a guess; data near the top.
Refused with a reason: a short tap on the microphone records with the hand free.
Also refused with a reason: a "less motion" row (the phone's own setting is obeyed).
Refused without one: the call in the chat (F11).

## Can Flutter do it

Yes, on both, with nothing strange. Worth knowing before the estimate:

- A file name cut in the middle: Flutter has no such text. A small widget that measures.
- The softened preview needs a picture to soften. `thumb_key` is a second download; a
  1 KB preview inside the message is better and is a new field.
- Per-kind sound on Android is a channel per kind, and after the first run the phone's
  settings own it. The switches in `you/notifications` have to show the phone's answer.
- "Без Wi-Fi" is our own count of bytes by kind of network. With a VPN on, Android may
  not say which it is.
- The snack that takes its own room, the reply drag and the swipe are ordinary work.

## What must not be lost

1. Three ticks and no invented fourth; sizes before every download; "Нет связи.
   Обновлено в 12:58".
2. `you/about`: "на сервере Сакина технически может их прочитать". It is exactly what the
   code does: messages lie in the database as plain text. `ARCHITECTURE.md` also promises
   encryption on the disk; the page rightly does not mention it, because no code does it.
3. No search over strangers, and the namesake warning.
4. The sign-in numbers: five tries, ten minutes, sixty seconds, ninety days, and the
   letters a code never has. All match the server.
