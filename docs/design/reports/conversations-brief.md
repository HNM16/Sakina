# Conversations: the brief

For employees A and B, from the manager of Conversations. The screen list is
[`SCREENS.md`](../SCREENS.md); this says how each one is built. Where this and the
kit's own comment disagree, the kit is right. If something is missing here, ask.
Do not invent a word, a destination or a colour.

**Who it is for.** Nekruz has twenty minutes on a break, in the sun, with his gloves
off. His mother sends voice messages and pictures of bread. His sister runs the
family group. His grandfather uses the largest text and only ever listens and
speaks. Every screen below names the one of them it has to work for.

**What we are proud of here.** Sending never leaves you guessing. You always see who
is speaking. Every picture says what it costs. And at night the app knows it is
night over there. Nothing else needs to be clever.

## 1. The ground you both stand on

### Files

| File | Whose | What |
| --- | --- | --- |
| `0-words.js` | manager | Every word, in three languages. Use `c.t('conversations.…')` |
| `0-shared.js`, `0-shared.css` | manager | The missing sample chats and the few functions you share. Read its comment first |
| `a-*.js`, `a.css` | A | One file per screen or two: `a-list.js`, `a-search.js`, `a-send.js` |
| `b-*.js`, `b.css` | B | Start with `b-chat.js`, then `b-over.js` for the sheets and `b-photo.js` |

All in `docs/design/app/screens/conversations/`. Class names start with
`conversations-`. `const V = window.Sakina.conversations` below means the shared
functions. A never calls B's code and B never calls A's: you meet in
`Sakina.world`, through `V`.

### Links between you

| Link | Means |
| --- | --- |
| `conversations/chat?id=ocha` | Open that chat |
| `conversations/chat?id=oila&at=4` | Open it, go to message 4 and tint it for a moment |
| `conversations/message-menu?chat=oila&m=5` | The menu of that message |
| `conversations/delete-message?chat=oila&m=5` | |
| `conversations/forward?chat=ocha&m=8` | Send that message on |
| `conversations/viewer?chat=ocha&m=8` | That photo |
| `conversations/attach?chat=ocha`, `conversations/send-photo?chat=ocha` | |
| `conversations/late?chat=ocha&now=21:40` | |
| `conversations/row-menu?id=ocha`, `conversations/delete-chat?id=ocha` | |
| `conversations/search?chat=oila` | Search inside one chat only |

A message's number is its place in `world.messages[chat]`. When a parameter is
missing, use the default named under the screen, because the checker opens screens
without any.

### Four things that will catch you

1. **Closing a sheet or a dialog draws the page under it again.** Anything you keep
   only in the page is lost: text being typed, what is being replied to, the scroll
   position, what is selected. Keep it in a variable at the top of your file and
   draw from that.
2. **`mount` runs at every drawing.** Listeners on `el` are fine. Listeners on
   `document` go once, at the top of your file, and look the page up with
   `document.querySelector('#phone > .page:not(.leaving)[data-screen="…"]')`.
3. **The checker photographs states without touching anything**, one after another
   on the same page. So change the world only when a person does something.
   `Sakina.state.solo` is set while a screen is being photographed or shown alone.
4. **A finger is not a mouse.** Test gestures with touch: Playwright with
   `hasTouch: true, isMobile: true`, and `Input.dispatchTouchEvent` through
   `context.newCDPSession(page)`. `V.hold` already passes with both. After a
   drag with a mouse the kit logs one error, `reading 'classList'`. It is harmless,
   reported to Systems, and not yours.

### Decided for every screen

- **Built in Tajik at 360 wide first**, then 320, then `--ts: 1.5`, then Russian.
- **One action at most in the header of a chat.** «20 дақиқа пеш, он ҷо
  15:07» is 181px wide and the Russian is 204. One button leaves 208, two leave 160.
- **Sheets that are menus** use `row({ leadIcon, title, act })`. The kit keeps
  `leadIcon` for settings; a menu is the other place an icon helps a slow reader.
  Delete is last and `danger: true`.
- **A name is never declined.** «У Оча» is wrong in Russian. The words are written
  around this, so do not join a name to a sentence yourself.
- **Times are this phone's times.** Someone else's clock is always marked «там».
- **iOS** differs only where a screen below says so. The kit already draws the back
  arrow, the paperclip on the left, centred titles and the bottom inset.
- **`needs:`** is given for each screen. Copy it into the definition.

## 2. Employee A

### `conversations/list`

`tab: 'chats'`. States: `default`, `loading`, `offline`, `swiped`, `selecting`.
`why:` "See who needs you, and answer them first."
`needs:` "Pin and archive on the server; last message, unread count and read ticks
kept current."

**Job.** Nekruz pulls the phone out and knows in one second whether home needs him.

**Top to bottom**

1. `header({ title: kit.tab.chats, large: true, actions })`: `search` to
   `conversations/search`; then `edit_square`, `only: 'ios'`, label
   `conversations.new_chat`, to `people/new-chat`.
2. The archive line, only when `world.chats` has something archived:
   `row({ leadIcon: 'archive', title: conversations.archive, go: 'conversations/archive' })`
   in a `conversations-archive` box. Give its icon a 52px wide centred cell and the
   row a 12px gap, so the word starts exactly where the names start. No number: a
   number here reads as unread.
3. Chats that are not archived, pinned first, otherwise in the order of `world.chats`.
4. `fab({ label: conversations.new_chat, go: 'people/new-chat' })`.

**One row**, with `kit.row`:

| Part | What |
| --- | --- |
| `lead`, `title` | `avatar(entity)`, `V.name(c, id)` |
| `meta` | `kit.when(chat.time)` |
| own tick | Just left of the time, for my last message: `schedule`, `check` or `done_all` at 16. Not in Saved. The kit has no slot for it, so replace `<span class="row-meta t-num">` in the finished row with `<span class="row-meta t-num conversations-when">` plus the icon with its `kit.tick.*` label. The class is `inline-flex`, centred, gap 3 |
| `pre` | `error` with `tone: 'loss'` if my last message failed. Otherwise the icon from `V.preview` |
| `who` | Draft: `conversations.draft`. Else in a group: the first word of the author's name, or `conversations.you`. Never for a person or a channel |
| `sub` | The draft if there is one, else `V.preview(...).text` |
| `trail`, `unread`, `muted`, `pinned` | `badge(unread, { muted })` and the flags |
| `go` | `conversations/chat?id=…` |
| `swipe` | `{ icon: 'archive', label: conversations.to_archive, act: 'archive', id }` |

**What each touch does**

- Tap opens the chat. Never anything else.
- Drag left past a third: `V.setChat(id, { archived: true })`, draw again with the
  scroll position kept, `snack({ text: conversations.archived, undo })`. The words
  say where it went, because "my chat is gone" is the fear.
- Hold (`V.hold(el, '.row.chat', …)`) opens `conversations/row-menu?id=…`.

**States**

- `loading`: header, `skeleton({ rows: 8 })`, FAB. No archive line. This is a new phone
  before the first sync, so never show "no chats" here.
- `offline`: `kit.header(…) + kit.banner()`, all rows as they were. No retry button,
  it comes back by itself.
- `swiped`: `mahalla` with `open: true`. A muted channel is what people really put away.
- `selecting`: `mahalla` and `umed` chosen. Reached from the row menu. Header drawn by
  hand as `<header class="hd">`: `iconButton close` (label `kit.cancel`), an h1
  `t-title` with `conversations.picked`, then `mark_chat_read` (label
  `conversations.mark_read`) and `archive` (label `conversations.to_archive`). No FAB, no
  archive line. **Rows must not move or change height**: draw the very same rows and
  swap only the picture for `<span class="av conversations-picked">` with a `check`
  at 24, in `--accent` and `--on-accent`; add `room` to the class for a group or
  channel, so its shape stays square. Catch the click on `el` before it reaches the
  link. Give each row `role="checkbox"` and `aria-checked`. When nothing is left
  chosen, choosing ends. No delete here.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `new_chat` | Новый чат | Сӯҳбати нав | New chat |
| `you` | Вы | Шумо | You |
| `draft` | Черновик | Сиёҳнавис | Draft |
| `archive` | Архив | Бойгонӣ | Archive |
| `to_archive` | В архив | Ба бойгонӣ | Archive |
| `archived` | Чат в архиве, в начале списка | Сӯҳбат дар бойгонӣ, дар аввали рӯйхат | Archived, at the top of the list |
| `picked` | Выбрано: {n} | Интихобшуда: {n} | {n} selected |

**The ordinary version:** a card per chat with grey circles, filter pills on top and
a coloured dot for "online". **Ours:** a very good plain list. The only colour is in
people's pictures and in what is unread.

### `conversations/row-menu`

Sheet over `conversations/list`. Default `id`: `ocha`. `needs:` "Pin and archive on the
server, and a way to set mute: the column is there, the request is not."

**Job.** The brigade group is noisy at night; Nekruz quiets it without opening it.

`sheet({ title: name })`, then rows in this order. Each acts through `V.setChat`,
closes the sheet, and the list shows the result. No snack, except for archive.

1. `keep` pin, or `keep_off` unpin
2. `notifications_off` mute, or `notifications` unmute
3. `mark_chat_read` mark as read, only when there is something unread
4. `archive`, or `unarchive` with `conversations.from_archive`
5. `select_all` select several: closes the sheet, the list is in `selecting` with this one chosen
6. The last, in `danger`. A person: `delete`, `conversations.delete_chat`, to
   `conversations/delete-chat?id=…`. A group: `logout`, `conversations.leave_group`, to
   `people/leave?id=…&state=group`. A channel: `logout`, `conversations.leave_channel`,
   to `people/leave?id=…&state=channel`. Saved messages: no mute and no last row.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `pin` | Закрепить вверху | Дар боло часпондан | Pin to the top |
| `unpin` | Открепить | Аз боло гирифтан | Unpin |
| `mute` | Выключить звук | Садоро хомӯш кардан | Mute |
| `unmute` | Включить звук | Садоро фаъол кардан | Unmute |
| `mark_read` | Отметить прочитанным | Чун хондашуда қайд кардан | Mark as read |
| `pick_more` | Выбрать несколько | Якчандто интихоб кардан | Select several |
| `delete_chat` | Удалить чат | Сӯҳбатро нест кардан | Delete chat |
| `leave_group` | Выйти из группы | Аз гурӯҳ баромадан | Leave the group |
| `leave_channel` | Выйти из канала | Аз канал баромадан | Leave the channel |

**The ordinary version:** the same six words for every kind of chat, so a family
group says "delete". The audit found our app telling people they had left when
they had not. **Ours:** the last row says what will really happen.

### `conversations/delete-chat` (added)

Dialog over `conversations/list`, default `id`: `shahlo`. `needs:` "Deleting a chat for
one side." People only; groups and channels go to `people/leave`.

`dialog({ title: conversations.delete_chat_q, body: conversations.delete_chat_body with
name })`. Buttons: `danger` `conversations.delete_chat`, then plain `kit.cancel`.
Delete: `V.setChat(id, { removed: true })`, close, `snack({ text:
conversations.chat_deleted })`, no undo.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `delete_chat_q` | Удалить чат? | Сӯҳбат нест карда шавад? | Delete this chat? |
| `delete_chat_body` | {name}. Все сообщения исчезнут с ваших устройств, вернуть их будет нельзя. У собеседника они останутся. | {name}. Ҳамаи паёмҳо аз дастгоҳҳои шумо нест мешаванд, онҳоро баргардондан мумкин намешавад. Дар телефони ҳамсӯҳбататон мемонанд. | {name}. All messages disappear from your devices and cannot be brought back. The other person keeps theirs. |
| `chat_deleted` | Чат удалён | Сӯҳбат нест шуд | Chat deleted |

**The ordinary version:** "Are you sure?" **Ours:** says what is lost, where, and
that the other person keeps theirs.

### `conversations/search`

States: `default`, `results` (query «бобо»), `none` (query «самолёт»). `needs:`
"Nothing: it reads what is stored on the phone, so it also works offline."

**Job.** His mother looks for the address someone sent last month.

**Top to bottom**

1. `<header class="hd">`: the back `iconButton` for the platform, then
   `field({ kind: 'search', value, placeholder: kit.search })` in a box that fills the
   rest with 8px on the right. The field has focus when a person arrives, not when
   photographed. With `chat=` the placeholder is `conversations.search_here`.
2. `default`: `section({ title: conversations.recent })` with the first five chats that
   are not archived, as one-line rows. With `chat=`: nothing under the field.
3. `results`: `section` `conversations.people_chats`, one-line rows, matched by name or
   username; then `section` `conversations.messages`, newest first, as chat rows: the
   chat's picture and name, `who` in a group, the line, `meta: V.when(c, chat, i)`. Leave
   out a section that is empty. With `chat=`, messages only. Archived chats are
   searched too.
4. `none`: `empty` with `conversations.none_title`, `none_body`, and one filled button
   `conversations.find_person` to `people/new-chat`.

It searches while you type; redraw only the body, or the field loses focus.
Compare with `V.fold` on both sides, so that «чамшед» finds Ҷамшед: half of our
people type Tajik on a Russian keyboard. The found letters are weight 600 in
`--ink` (`conversations-hit`), never coloured. To mark them, pass `sub` with
`\u0001` and `\u0002` around the match and replace those two in the finished row.
If the match starts past the 24th letter, begin the line 10 letters before it with «…».

A person's row goes to `conversations/chat?id=…`, a message to `…&at=<number>`.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `recent` | Недавние | Сӯҳбатҳои охирин | Recent |
| `people_chats` | Люди и чаты | Одамон ва сӯҳбатҳо | People and chats |
| `messages` | Сообщения | Паёмҳо | Messages |
| `search_here` | Поиск в чате | Ҷустуҷӯ дар сӯҳбат | Search this chat |
| `none_title` | «{q}» не нашлось | «{q}» ёфт нашуд | Nothing for “{q}” |
| `none_body` | Мы искали в чатах на этом телефоне. Нового человека можно найти по имени пользователя. | Мо дар сӯҳбатҳои ҳамин телефон ҷустем. Одами навро бо номи корбарӣ ёфтан мумкин аст. | We looked through the chats on this phone. New people can be found by username. |
| `find_person` | Найти человека | Одамеро ёфтан | Find a person |

**The ordinary version:** a row of filter chips and "Try different keywords".
**Ours:** letters are forgiven, and the empty answer offers the next step.

### `conversations/archive`

States: `default` (`sinf`, `jamshed`), `empty`. `needs:` "Archive on the server."

**Job.** Zarina put the school group away and wants it back in June.

`header({ back: true, title: conversations.archive })`, then
`section({ children: rows, foot: conversations.archive_foot })`. Rows exactly as in the
list, so share the function. The swipe is `{ icon: 'unarchive', label:
conversations.from_archive, act: 'unarchive', id }`: back to the list, then
`snack({ text: conversations.unarchived, undo })`. Hold opens the same row menu.
`empty`: `empty` with a plain button `conversations.to_chats`, `back: true`; it also
appears after the last chat leaves.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `from_archive` | Вернуть | Аз бойгонӣ | Unarchive |
| `unarchived` | Чат снова в списке | Сӯҳбат боз дар рӯйхат аст | The chat is back in the list |
| `archive_foot` | Когда в чате напишут, он сам вернётся в список. Чаты без звука остаются здесь. | Вақте дар сӯҳбат нависанд, он худаш ба рӯйхат бармегардад. Сӯҳбатҳои бе садо ҳамин ҷо мемонанд. | When someone writes, the chat returns to the list by itself. Muted chats stay here. |
| `archive_empty_title` | В архиве ничего нет | Бойгонӣ холӣ аст | The archive is empty |
| `archive_empty_body` | Сюда можно убрать чат, который пока не нужен: в списке потяните его влево. | Сӯҳбатеро, ки ҳоло лозим нест, ба ин ҷо гузоштан мумкин аст: дар рӯйхат онро ба чап кашед. | Put a chat here when you do not need it for now: drag it left in the list. |
| `to_chats` | К чатам | Ба сӯҳбатҳо | Back to chats |

**The ordinary version:** an illustration of a box. **Ours:** one sentence that
answers the only question here: will I miss something?

### `conversations/forward`

Sheet over `conversations/chat?id=ocha`. States: `default`, `chosen` (`zarina`).
Default message: `chat=ocha`, `m=8`. `needs:` "Forwarding, with the source kept."

**Job.** His sister sends mother's bread to the family group, and to nobody else.

**Top to bottom:** `sheet({ title: conversations.forward })`.

1. `quote({ author, text, icon })` of the message, from `V.preview`, 16px at the sides.
2. `field({ kind: 'search', placeholder: conversations.to_whom })`: hides rows that do
   not match (`V.fold`). None left: `conversations.no_such_chat` in `t-sub ink-2`.
3. `checkRow({ name: 'conversations-forward', value: id, lead: avatar 40, title, sub })`:
   Saved first, then the chats as listed. Leave out archived chats and channels. `sub`
   only for a group: its member count, which is what stops a private photo going to
   seven people. Reset `Sakina.prefs['conversations-forward']` each time the sheet is drawn.
4. `actions`: nothing chosen: a disabled filled button `conversations.choose_whom`.
   Chosen: `conversations.to_names` in `t-sub ink-2`, one line, and the filled button
   `kit.send`. Listen for `sakina:pref`.

Send: for each, `V.say(id, copy)` with `state: 'sent'`, the same text, photo, voice or
file (photo and file with `state: 'here'`), and `fwd:` the person it came from, unless
that is me. Close, then `snack`: `conversations.sent_one` or `sent_many`. Stay where
you were.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `forward` | Переслать | Бозфиристодан | Forward |
| `forwarded` | Переслано | Бозфиристода | Forwarded |
| `to_whom` | Кому | Ба кӣ | To |
| `choose_whom` | Выберите, кому | Интихоб кунед, ба кӣ | Choose who gets it |
| `to_names` | Кому: {names} | Ба кӣ: {names} | To: {names} |
| `sent_one` | Отправлено: {name} | Фиристода шуд: {name} | Sent: {name} |
| `sent_many` | Отправлено в чаты: {n} | Ба {n} сӯҳбат фиристода шуд | Sent to {n} chats |
| `no_such_chat` | Такого чата нет | Чунин сӯҳбат нест | No such chat |

**The ordinary version:** round faces in a grid and a send button on each, so one
slip sends it. **Ours:** choosing and sending are two steps, and the button has the
name above it.

### `conversations/viewer`

`kind: 'full'`. States: `default`, `loading`, `failed`. Default photo: `chat=ocha`, `m=8`.
`needs:` "Forwarding, for one of the two buttons."

**Job.** His mother wants to see the picture, large, and nothing else. In the water
notice Nekruz has to read the names of the streets.

**Top to bottom.** Ground `--viewer`, words and icons `--on-viewer`, in both themes.

1. `header({ back: true, title: V.name(c, from), subtitle: 'Сегодня, 12:40' })` (from
   `V.day` and the time) and one action: `zoom_in`, label `conversations.zoom_in`.
2. The photo at full width, no corners, in the middle, `state: 'here'`, with
   `key: 'p|ocha-8'` (chat and number), which is the key the chat uses, so a photo
   downloaded in one place is here in the other. Tapping it, or the zoom button, makes
   it 2.5 times wider inside a box that scrolls both ways (`data-scroll-x`, centred);
   again, and it fits. The icon becomes `fullscreen_exit`, `conversations.zoom_out`.
3. Below: the caption in `t-body`, then two equal buttons, `conversations.save` and
   `conversations.forward` (to `conversations/forward?chat=…&m=…`), on `--snack` with
   `--on-snack` and only 8px at the sides: «Бозфиристодан» is 123px wide and breaks in two with more.

Save: `snack({ text: conversations.photo_saved })`. `loading`: the kit's photo in that
state and no buttons; they appear when it is here (watch for `.photo.here`). `failed`:
the kit's failed photo with `conversations.photo_failed` in place of the caption.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `save` | Сохранить | Захира кардан | Save |
| `photo_saved` | Фото в галерее телефона | Акс дар галереяи телефон | Saved to the phone’s gallery |
| `zoom_in` | Увеличить | Калон кардан | Zoom in |
| `zoom_out` | Уменьшить | Хурд кардан | Zoom out |
| `photo_failed` | Связь прервалась. Нажмите на фото, чтобы скачать ещё раз. | Алоқа канда шуд. Барои аз нав боргирӣ кардан аксро пахш кунед. | The connection dropped. Tap the photo to download it again. |

**The ordinary version:** a blurred copy of the photo as background, and five round
buttons over the picture. **Ours:** black, the picture, two words.

## 3. Employee B

### `conversations/chat`

States: `default`, `group`, `channel`, `saved`, `new`, `loading`, `offline`, `failed`,
`recording`, `replying`, and `evening` (added, for `conversations/late`).
`why:` "Talk."
`needs:` "Read ticks, last seen, voice messages, edit, delete, forward and send-later
on the server. Text, photos, files and replies exist; retry is work in the app."

**Job.** Everybody's. Nekruz writes with one thumb. Mother holds the button and speaks.
Grandfather listens. Nobody has to wonder whether it arrived.

#### Which chat, which state

An explicit `state` wins. Without one the state follows from the id: a group, a
channel, saved, or a person; a person with no messages is `new`. Without an id:

| State | Chat | What is different |
| --- | --- | --- |
| `default` | `ocha` | Two unread, a photo not yet downloaded |
| `group` | `oila` | Names, a waiting message, a failed one |
| `channel` | `mahalla` | No composer |
| `saved` | `saved` | Only me |
| `new` | `alisher` | No messages |
| `loading` | `ocha` | `skeleton({ kind: 'bubbles', rows: 6 })` |
| `offline` | `ocha` | Banner, one message of mine waiting |
| `failed` | `ocha` | The history did not load |
| `recording` | `ocha` | `composer({ state: 'recording', seconds: 7 })`, counting on |
| `replying` | `oila` | Answering message 4 |
| `evening` | `ocha` | 21:40 here, 23:40 there, a message typed and not sent |

`brigada` has 14 unread and is the one to test scrolling with. People and discovery links
here too: `?id=…&state=recording` has to start recording in any chat, and a group or
channel they just made has no messages. Draw `systemLine` with `conversations.group_made`
or `channel_made`, never the `new` state, which is for one person.

#### Top to bottom

1. **Header.** `header({ back: true, lead: avatar(e, { size: 40 }), title: V.name(c, id),
   subtitle, go, actions: [one] })`.

   | Chat | Subtitle | `go` | Action |
   | --- | --- | --- | --- |
   | Person | `kit.seen(p)` and `V.clock(c, p)`, joined with «, » | `people/person?id=…` | `call`, `people/call?id=…&state=calling`; at night there (`V.night`) `people/call-late?id=…` |
   | Group | `conversations.members`, then `V.clock(c, room)` if any | `people/room?id=…` | `search`, `conversations/search?chat=…` |
   | Channel | `conversations.subscribers` | `people/room?id=…&state=channel` | `search`, the same |
   | Saved | `conversations.only_you` | none | `search`, the same |

   The clock in the family group is ours: «Соати чанд?» «Соати 7, бо вақти мо» is a real
   exchange in this chat. `V.clock` shows it only when most of the others live by it.
2. **Banner**, offline only: `kit.banner()` after the header.
3. **The thread**, `ground: 'chat'`. `dayLine`, `unreadLine`, `systemLine`
   (`conversations.joined`, `{who}` is the name) and `bubble`. Leave out `gone` messages
   before calling `kit.chains`, and remember each one's real number.
4. **The foot**: the round button (below), then `kit.composer()`. A channel that is not
   mine (`owner` and `admins` in `world`) has instead one full-width plain button, `conversations.unmute` or `mute`, that flips
   `V.setChat(id, { muted })`: where nobody can write, a useful button beats a sentence.

**One bubble**

- `id: '<chat>-<number>'`, for example `ocha-8`. The number alone is not enough: the kit
  remembers downloads by this id, and two chats would share one.
- In a group pass `author: name` and `picture: entity` on every message that is not
  mine. The kit then names each run once. Nowhere else.
- `reply`: `{ author: V.name(…), ...V.preview(…) }` of the original. If the original is
  gone: `{ author, text: conversations.original_gone }`.
- `fwd`: `reply: { author: conversations.forwarded, text: V.name(c, m.fwd) }`. The source
  stays visible; it slows rumours.
- `photo`: add `go: 'conversations/viewer?chat=…&m=…'`. The kit downloads it on the
  first tap and opens the viewer on the next. `file`: add `act: 'open-file'`, which says
  `conversations.file_opens` in a snack.
- In Saved no `state`, so no ticks: nobody else reads it. In a channel `swipe: false`.
- My message that waits (`state: 'sending'`) for the network or for morning gets
  `offline: true`, so it does not breathe for hours.
- **The note.** Under the last of my waiting messages, one line in `t-sub ink-2`, right
  aligned, 2px below (`conversations-note`): `conversations.waits_network` or
  `conversations.waits_morning`.

#### What you keep for each chat

`const views = {}`, one per chat id: `draft`, `reply` (a number), `editing` (a number),
`top` (scroll position, or `null` when at the newest), `line` (draw the unread line),
`tonight` (`'morning'` or `'now'`). `render` draws from it and `mount` restores it.

#### What it does when touched

1. **Typing.** The kit turns the mic into send. Keep the text in `draft` and in the row
   (`V.chat(id).draft`), so it survives a sheet, a photo and leaving the chat.
2. **Sending.** `const n = V.say(id, { text, reply })`, then after 900 ms
   `V.set(id, n, { state: 'sent' })`. Empty the field, drop the reply, go to the newest,
   keep the keyboard: set the value to `''`, send an `input` event, focus. Redraw the
   composer only if a reply or an edit was showing. With a mouse, Enter sends and
   Shift+Enter breaks the line; on a phone Enter breaks the line.
3. **One tick.** Listen once, at the top of your file, to `conversations:changed`. For a
   new message append the bubble and redraw the one before it, whose corner changes. For
   a change replace that bubble. When it becomes `sent`, `kit.light()` on the new
   `.bubble`, and only then. Do not redraw the whole thread for these two: it would stop a
   voice message that is playing. For anything else, redraw it all.
4. **A failed one.** The kit draws «Не отправлено. Повторить» under it. Bind `retry`:
   state `sending`, then `sent`. It never disappears by itself.
5. **Reply by dragging left.** Bind `reply`; the kit does the gesture. Put
   `composer({ reply, value: draft })` in the foot, focus the field. `cancel-reply` takes
   it away and keeps the text. A photo or a voice message sent now carries the reply too.
6. **Tapping a quote** goes to the original: in the middle of the screen, and its bubble
   takes `--theirs-in` or `--mine-in` for 900 ms (`conversations-found`). `at=` does the
   same. In `mount` give quotes inside bubbles `role="button"` and `tabindex="0"`.
7. **Tapping or holding a message** opens `conversations/message-menu?chat=…&m=…`. A tap
   on a button, a link or a quote inside it is not a tap on the message. For the hold use
   `V.hold(el, '.msg', …)`. Give each `.bubble` `tabindex="0"`; Enter opens the menu.
   System lines and day lines do nothing.
8. **The paperclip** (`attach`) goes to `conversations/attach?chat=…`.
9. **Downloading offline.** In `offline`, bind `download` and answer with a snack,
   `conversations.no_download`. A download that works without a network is a lie.

#### Where it opens, and the way back down

- If the chat has unread messages and they do not fit, the unread line sits 8px under the
  header. Otherwise at the newest. If the person was here before and scrolled up, where
  they were.
- When a person opens it (not when photographed), set `unread: 0` with `V.setChat`. Keep
  drawing the line, above the message it was first put above, until they go back to the list.
- More than 160px from the newest, one round button appears: 48px,
  `keyboard_arrow_down`, on `--pressed` with a 2px ring of `--chat`, 8px from the right
  and 8px above the composer. It belongs to the foot (`position: absolute; bottom: 100%`),
  so it stays above the composer when that grows. On its top edge `badge(n)`: unread
  messages still below the screen. The number only goes down as you scroll. Label
  `conversations.to_newest_n`, or `to_newest` without a number. A tap goes to the end,
  smoothly unless motion is reduced. One button only.
- When the composer grows while you are at the newest, stay at the newest: a
  `ResizeObserver` on the body does it.

#### Speaking

Both ways use one button, and nothing on screen has to explain it:

- **Hold it, speak, let go**: it is sent. This is Telegram's habit.
- **Tap it, speak, press send**: hands free, with `kit.cancel` beside the time.
  `LESSONS.md` suggests that a short tap only says "hold to record". We go further
  because a hold is hard for his grandfather and impossible with a screen reader.
  Under 0.7 s still sends nothing.

| Then | What happens |
| --- | --- |
| Finger down on the mic | Starts at once. The field and the clip are hidden; the mic stays under the finger, filled, on `--accent`. In their place: a filled `mic`, the time, and `conversations.slide_cancel`, which moves left with the finger at half its speed |
| Up before 0.7 s, or the phone interrupts | Goes on hands free: `composer({ state: 'recording', seconds })`. Bind `cancel-record` and `send` |
| Up after that | Sent |
| Left by 35% of the width, at most 140px | Cancelled at once, a 10 ms buzz, nothing sent. The composer comes back with its text |
| Up by 64px | Hands free. Works for those who know it; no floating padlock |
| Keyboard or screen reader (`event.detail === 0`) | Hands free |

A voice message is `V.say(id, { voice: { seconds, size }, reply })`, with about 2 КБ a
second. Leaving the chat stops the recording.

I tried this with touch and with a mouse. Four things make it work:

- **Keep the mic button in the page while the finger is on it.** Hide what is beside it
  and insert the strip before it. Redraw the composer only after the finger is up.
- `touch-action: none` on the mic, and `mic.setPointerCapture(event.pointerId)`.
- After the finger lifts, swallow the next click for 350 ms. The new send button appears
  exactly under the finger, and without this a short tap sends.
- `.rec { flex: none }` while held, and let the hint take two lines: at 320 in Tajik the
  time was squeezed into a column of digits.

#### The quiet states

- `new`: at the bottom, just above the field where the first word is typed: the picture at
  96, `conversations.new_title` as `t-title`, then in `t-body ink-2` «@alisher_usto» and,
  if you share a group, `conversations.new_common`. It answers "is this the right
  Alisher?". The field has focus. No greeting button and no sticker: he knows what to say.
- `loading`: the header is complete, because we know who it is. The composer works.
- `failed`: `empty` with `load_failed_title`, `load_failed_body` and a plain `kit.retry`
  button that shows the skeleton for 900 ms and then the messages. The composer works.
- `offline`: add «Расидам, ҳамааш хуб», 13:02, waiting, with its note. Sending here adds
  another waiting one, and the note moves under it.
- `evening`: `world.now` is 21:40 while you build the header (put it back afterwards), last
  seen is `1h`, no unread line, and the field holds «Оча, пул фиристодам. Фардо занг
  мезанам». Send opens `conversations/late`.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `call` | Позвонить | Занг задан | Call |
| `members` | Участников: {n} | {n} аъзо | {n} members |
| `subscribers` | Подписчиков: {n} | {n} обуначӣ | {n} subscribers |
| `only_you` | Видите только вы | Танҳо шумо мебинед | Only you can see this |
| `joined` | {who} теперь в группе | {who} акнун дар гурӯҳ аст | {who} is now in the group |
| `group_made` | Группа создана | Гурӯҳ сохта шуд | Group created |
| `channel_made` | Канал создан | Канал сохта шуд | Channel created |
| `to_newest` | К новым сообщениям | Ба паёмҳои нав | To the newest messages |
| `to_newest_n` | К новым сообщениям: {n} | Ба паёмҳои нав: {n} | To the newest messages: {n} |
| `new_title` | Вы ещё не писали друг другу | Шумо ҳанӯз ба ҳамдигар нанавиштаед | You have not written to each other yet |
| `new_common` | Вы оба в группе «{room}». | Ҳардуятон дар гурӯҳи «{room}» ҳастед. | You are both in “{room}”. |
| `load_failed_title` | Сообщения не загрузились | Паёмҳо бор нашуданд | Messages did not load |
| `load_failed_body` | Проверьте связь и попробуйте ещё раз. Писать можно уже сейчас. | Алоқаро санҷед ва аз нав кӯшиш кунед. Навиштан ҳозир ҳам мумкин аст. | Check your connection and try again. You can still write. |
| `waits_network` | Уйдёт, когда появится связь | Баробари пайдо шудани алоқа меравад | Will go when you are back online |
| `no_download` | Нет связи. Скачать можно позже. | Алоқа нест. Дертар боргирӣ кунед. | No connection. You can download it later. |
| `editing` | Изменить сообщение | Таҳрири паём | Edit message |
| `original_gone` | Сообщение удалено | Паём нест шудааст | Message deleted |
| `slide_cancel` | Влево, чтобы отменить | Барои бекор ба чап кашед | Slide left to cancel |
| `file_opens` | Это образец. В приложении файл откроет ваш телефон. | Ин намуна аст. Дар барнома файлро телефонатон мекушояд. | This is a sample. In the app, your phone opens the file. |

**The ordinary version:** two people called Alex, identical bubbles, a green dot, and a
composer with five icons. **Ours:** four kinds of chat that look like one thing, real
clocks, a failure in words under the message that failed, and two controls beside the
field.

### `conversations/message-menu`

Sheet over `conversations/chat?id=oila`. States: `mine` (message 5), `theirs` (2),
`failed` (9), `waiting` (8, added). Without a state it follows from the message.
`needs:` "Forward, edit and delete on the server."

**Job.** His sister wants to correct the time she just wrote, before anyone reads it.

`sheet({ title })`: the author's name, or `conversations.your_message`. Then the message
itself in `t-body two`, or its icon and `V.preview` text. Then in `t-sub ink-2`: day and
time, and for mine the state in words: «Сегодня, 08:44. Прочитано» (`kit.tick.*`,
`kit.not_sent`). This is where a person learns what the ticks mean. For someone whose clock
differs: «Сегодня, 08:12, там 10:12» (`V.shift`, `kit.there`). Then the rows:

| Row | Icon | `mine` | `theirs` | `failed` | `waiting` | Does |
| --- | --- | --- | --- | --- | --- | --- |
| `kit.retry` | `refresh` | | | first | | Sends again |
| `conversations.send_now` | `send` | | | | first, only if waiting for morning | Sends now |
| `kit.reply` | `reply` | yes | yes | | | Closes; the composer answers it |
| `conversations.copy` | `content_copy` | text | text | text | text | Copies; snack `conversations.copied` only if it worked |
| `conversations.forward` | `forward` | yes | yes | | | `conversations/forward?…` |
| `conversations.edit` | `edit` | text | | text | text | Closes; `composer({ reply: { author: conversations.editing, text }, value: text })` |
| `conversations.delete` | `delete`, danger | yes | yes | yes | yes | `mine`, `theirs`: the dialog. `failed`, `waiting`: gone at once, snack `conversations.message_deleted` with undo, because nobody has it yet |

"Text" means only when the message has text. No copy on a photo without words: today that
button does nothing. In a channel only copy and forward. After an edit is sent:
`edited: true`; a failed or waiting one is sent anew. `cancel-reply` during an edit brings
the earlier draft back. `navigator.clipboard` does not exist on a `file://` page, so fall
back to a hidden textarea and `document.execCommand('copy')`.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `your_message` | Ваше сообщение | Паёми шумо | Your message |
| `copy` | Копировать | Нусха бардоштан | Copy |
| `copied` | Скопировано | Нусха бардошта шуд | Copied |
| `edit` | Изменить | Таҳрир кардан | Edit |
| `delete` | Удалить | Нест кардан | Delete |
| `message_deleted` | Сообщение удалено | Паём нест шуд | Message deleted |

**The ordinary version:** the chat blurs, the bubble floats up, six emoji bounce above
it. **Ours:** a sheet that repeats the message, so a hand covering the screen cannot
hide which one you touched.

### `conversations/delete-message`

Dialog over `conversations/chat?id=oila`. States: `mine` (5), `theirs` (2). `needs:`
"Delete for me and delete for everyone."

**Job.** Nekruz wrote the wrong sum. It has to be gone from her phone too, and he must be
sure which of the two he pressed.

- `mine`: `conversations.delete_q`, body `delete_mine_body`. Three buttons: `danger`
  `delete_all` in a group or `delete_both` with one person; plain `delete_only_me`; plain
  `kit.cancel`. Only the one that reaches other phones is red.
- `theirs`: `delete_q`, body `delete_theirs_body`. `danger` `conversations.delete`, then
  `kit.cancel`. In Saved, the same with `delete_mine_body`.

Then `V.set(chat, m, { gone: true })` and close. No snack: the message is visibly gone.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `delete_q` | Удалить сообщение? | Паём нест карда шавад? | Delete this message? |
| `delete_mine_body` | Вернуть его будет нельзя. | Онро баргардондан мумкин намешавад. | It cannot be brought back. |
| `delete_theirs_body` | Оно исчезнет только с ваших устройств. | Он танҳо аз дастгоҳҳои шумо нест мешавад. | It disappears only from your devices. |
| `delete_both` | Удалить у обоих | Барои ҳарду нест кардан | Delete for both of you |
| `delete_all` | Удалить у всех | Барои ҳама нест кардан | Delete for everyone |
| `delete_only_me` | Удалить только у меня | Танҳо барои ман нест кардан | Delete only for me |

**The ordinary version:** a checkbox "also delete for everyone" that nobody notices.
**Ours:** two buttons that each say whose phone.

### `conversations/attach`

Sheet over `conversations/chat?id=ocha`. `needs:` "Nothing."

**Job.** Mother has a tray of bread cooling and one clean finger.

`sheet({ title: kit.attach })` and three rows: `photo_library`
`conversations.photo_or_video`, `photo_camera` `conversations.camera`, `description`
`kit.file`. The first two go to `conversations/send-photo?chat=…`, the third to the same
with `&state=file`. On a real phone each opens the phone's own picker or camera first. So
we ask for no access to all her photos, load no wall of thumbnails on a slow phone, and
have nothing to pretend here. SCREENS names photo and video apart; the phone's picker
holds both, so one row does.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `photo_or_video` | Фото или видео | Акс ё видео | Photo or video |
| `camera` | Снять на камеру | Бо камера гирифтан | Use the camera |

**The ordinary version:** a grid of eight coloured circles. **Ours:** three lines.

### `conversations/send-photo`

States: `default`, `file` (added). Default chat `ocha`. `needs:` "Nothing; the server's
limits are in `docs/MEDIA.md`."

**Job.** Nekruz sends a picture of the finished wall and knows what it costs him, and her.

**Top to bottom**

1. `header({ back: true, lead: avatar 40, title: name, subtitle: kit.photo })`. The picture
   and its shape say who gets it. A group: `conversations.members` as the subtitle.
2. The photo (`art: 'non'`, `state: 'here'`), 16px at the sides, full width, 8px from the
   top.
3. `section({ foot: conversations.size_foot })` with two `radioRow`, name
   `conversations-size`: `normal` with `size_normal` (240 КБ) and `size_normal_sub`, chosen;
   `full` with `size_full` (3,1 МБ) and `size_full_sub`. Sizes through `kit.size()`.
4. Foot on `--bar`: `field({ name: 'caption', placeholder: conversations.caption })`, then
   the filled button `conversations.send_size`. Its number follows the choice at once.

Send: `V.say(chat, { photo: { art, size, w: 4, h: 3, alt, state: 'here' }, text, reply })`,
`c.back()`, then one tick as with text. No question about large files: the size is on the
button. `file`: in place of the photo the line `kit.file({ name: 'рӯйхат_бозор.pdf', size:
'180 КБ', state: 'here' })`, subtitle `kit.file`, no choice of size, button with 180 КБ.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `caption` | Подпись | Шарҳ | Caption |
| `size_normal` | Обычное, {size} | Муқаррарӣ, {size} | Standard, {size} |
| `size_normal_sub` | Хватит для экрана телефона | Барои экрани телефон басанда аст | Enough for a phone screen |
| `size_full` | Без сжатия, {size} | Бе фишурдан, {size} | Full size, {size} |
| `size_full_sub` | Для печати и документов | Барои чоп ва ҳуҷҷатҳо | For printing and documents |
| `size_foot` | Столько же потратит тот, кто скачает. | Касе, ки боргирӣ мекунад, ҳамин қадар сарф мекунад. | Whoever downloads it spends the same. |
| `send_size` | Отправить, {size} | Фиристодан, {size} | Send, {size} |

**The ordinary version:** crop, filters, stickers, and a small HD switch that means
nothing. **Ours:** two sizes in megabytes, and the price on the button.

### `conversations/late`

Sheet over `conversations/chat?state=evening`. Default `chat=ocha`, `now=21:40`. `needs:`
"The server keeps a message and sends it at a given time. The other person's time zone."

**Job.** It is 21:40 in Moscow, he has just showered, and he writes to his mother. It is
23:40 where she is. The phone by her bed will light up. He would not have thought of it.

`sheet({ title: conversations.late_title with their time })`. One paragraph, `t-body`:
`conversations.late_body` with `V.morning(person)`, so both clocks are on screen. Two
buttons: filled `conversations.late_morning`, plain `conversations.send_now`. The cross, or a
tap outside, sends nothing and leaves the text in the field.

**The tone.** A friend beside him saying "it's late there, you know". No moon, no icon, no
"warning", no "are you sure", nothing about being considerate. Sending now is the same
size, one tap, and never remarked on. Do not add a word.

**It asks only if all of these are true:** one person, not a group; their clock differs
from his; it is 22:00 to 07:00 there (`V.night`); they are not online; and he has not
answered tonight in this chat. One question a night. The answer holds until morning for
the messages that follow, and a tap on a waiting one offers `conversations.send_now`.

- Morning: `V.say(chat, { text, reply, time: now, later: true })`. The bubble waits with a
  clock and the note `conversations.waits_morning`. `tonight = 'morning'`.
- Now: sent as always. `tonight = 'now'`.

At 13:07, the time in our sample world, nobody is asleep, so only the `evening` state shows
it. That is correct.

| `conversations.` | ru | tg | en |
| --- | --- | --- | --- |
| `late_title` | Там сейчас {time} | Он ҷо ҳоло {time} | It is {time} there now |
| `late_body` | Наверное, уже спят. Утром сообщение придёт в {there}, у вас будет {here}. | Шояд аллакай хоб бошанд. Пагоҳӣ паём соати {there} мерасад, бо вақти шумо {here}. | They are probably asleep. In the morning it would arrive at {there}, which is {here} for you. |
| `late_morning` | Отправить утром | Пагоҳӣ фиристодан | Send in the morning |
| `send_now` | Отправить сейчас | Ҳозир фиристодан | Send now |
| `waits_morning` | Уйдёт утром, там будет {there} | Пагоҳӣ меравад, он ҷо {there} мешавад | Goes in the morning, at {there} there |

**The ordinary version:** a yellow triangle and "Recipient may be sleeping. Send anyway?"
**Ours:** says the time, and offers to carry it over in the morning.

## 4. Left out, on purpose

Reactions, stickers, an emoji button (the keyboard has one), double tap, choosing several
messages, a pinned message, round video, video in a bubble, playback speed, turning speech
into text, a floating date, wallpaper, who has seen it, folders, muting for a set time,
silent sending behind a long press, an online dot. Also a "more" menu in the chat header:
what it would hold is on the person's page, one tap on the name away. "Typing" belongs in
the header in place of last seen; the app has it, the prototype has nobody to type.

If a screen looks too plain without these, look at spacing and type first.

## 5. Before you say it is done

- `node tools/design-lab/check.mjs conversations/<screen> --full` has nothing on your screens.
- You opened the pictures: Tajik at 320, day theme, and once with `--ts: 1.5`.
- You did everything in "when touched" with a finger, not only a mouse, and the console
  stayed empty.
- One filled button or none. No firuza on a name, a tick or a link.
- Every sentence on screen is in `0-words.js`.

## 6. Changed after review

Where this disagrees with a section above, this is right.

- **`list`** has an `empty` state: every chat put aside, or none at all. While choosing, the archive line stays in place but cannot be opened. A draft has no tick. No unread number in the bar while the first sync runs.
- **`row-menu`** of an archived chat has no pin. Bringing a chat back from it also says so, with undo.
- **`search`** inside one chat shows who wrote each line, not the chat's name again. States `here` and `none-here`; the second offers a search in all chats. The found word is always in sight, at any text size.
- **`chat`** has a `blocked` state (`umed`): one button, Unblock; no presence, no call, no reply. Offline, or when the history failed, the header gives their clock and not «в сети», and the call button says there is no connection. A tap on someone's picture in a group opens that person. The day above messages is written in full.
- **`message-menu`**: a message that waits for the network says so, not «Отправляется». Someone else's message in a group, a channel or from a stranger has «Пожаловаться» last.
- **`row-menu`** also opens from the header of `people/person` and `people/room`. «Выбрать несколько» then goes to the list.
- **`send-photo?state=file`**: the file sits beside its caption.
- **Snacks** go through `V.snack`: they leave with the page and when a message is sent, because they lie exactly over the newest message.
