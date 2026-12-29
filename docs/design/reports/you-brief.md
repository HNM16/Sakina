# You and settings: the brief

**Shared presence rule: `Sakina.seen(person)` and `Sakina.lastSeen(person)`**, set in
`screens/you/b-privacy.js`, beside the question that drives it. `Sakina.seen` returns
the words (`в сети`, `в сети 5 мин назад`) or `''`; use it wherever `kit.seen` is called
for somebody else. `Sakina.lastSeen` returns the value (`'online'`, `'5m'`) or
`undefined`, for code that decides something by it. Call them when drawing, not when
the file loads. With `privacy_seen` = `nobody` nothing is shown; with `known` (the
default) only for a person there is a chat with: a собеседник is someone you have a
chat with, and sharing a group is not enough.

For employees A and B, from the manager of the department. Read `DIRECTION.md` and
`systems-notes.md` first. On how a thing looks, the kit is right. On what is on a
screen and what it says, this is. Every layout, word and CSS rule here was tried in a
throwaway mock at 360 and 320 wide, in Tajik first, in both themes and with the
largest text, so start from it and do not redesign it. The behaviour under "Does" was
not tried: that part is yours to prove.

## 1. What people come here for

Nekruz: how much internet is left, and why this phone rings at night. His sister: she
sets up grandfather's phone in his kitchen. His mother: someone said "show me your
code". Nobody comes to look around.

- **One flat list.** Every setting is one tap from the profile. Below that there is a sheet that asks one thing, and two pages: `you/username` and `you/blocked`.
- **The value stands in the row**: `34 из 200 МБ`, `Русский`, `3`. Often that is the whole answer.
- **A change works at once.** Only `you/edit` and `you/username` have Save, because other people see the result.
- **A line under a control says what it costs or what is lost.** If it says neither, it goes.

## 2. Rules for both of you

**Files.** A: `a-*.js`, `a.css`. B: `b-*.js`, `b.css`. Classes start with `you-`. Copy
your word block (section 5) whole into your file; do not retype it. Never define a
key twice: B may use A's keys and the other way round.

**Page.** `kit.page({ header: kit.header({ back: true, title }), children })`. The
first block goes straight under the header with no gap: pass its rows directly. Use
`kit.section()` from the second block on. No page here has a FAB or a banner, except
the profile offline.

**States.** `?state=` is a picture of a moment. Once the person has touched something,
what they did wins over the state.

**What is shared.** Read with the default; never invent a second name.

| Where | Value | Default | Who writes |
| --- | --- | --- | --- |
| `S.world.people.me` | `name`, `bio`, `handle` | sample | A |
| `S.arrival?.email` | the address they signed in with; may be `''` | `nekruz@example.com` | Arrival |
| `S.prefs.theme` | `phone` `night` `day` | `c.theme` | A |
| `S.prefs.size`, and `--ts` on `#phone` | 1 to 5 | 1 | A |
| `S.prefs.limit` | `'100'` `'200'` `'500'` `'1024'` `'0'` (none), MB | `'200'` | B |
| `S.prefs.auto` | `none` `voice` `photos` | `voice` | B. Conversations may read it |
| `S.prefs.notify` | true, false | true | B |
| `S.world.usage.onPhone` | number, MB | 212 | B, after clearing |
| `S.world.devices` | list | 3 | B, removes |
| `S.prefs['people-blocked']` | `{ id: true }` | see `you/blocked` | People. B only puts in the two samples |

**Repainting.** `c.rerender()` scrolls to the top. If the page can scroll, keep
`.body`'s `scrollTop` and put it back. Listen to `sakina:pref` once per file at the
top level, never in `mount()`, or the listeners pile up.

**iOS.** The kit does the back arrow, the centred title, chevrons and switches.
Nothing else differs unless a screen below says so.

## 3. Screens for A

### `you/profile` (`tab: 'profile'`; default, unnamed, offline)

**Job.** Nekruz sees 34 of 200 without opening anything. His sister finds every
setting on one page without scrolling.

**On it.**
1. `kit.header({ actions })`, no title (the name is the h1): `qr_code` `you.profile.qr` to `you/qr`; `edit` `you.profile.edit` to `you/edit`.
2. `kit.identity({ entity: me, sub: ['@' + handle, bio] })` inside `<a class="you-me" data-go="you/edit" href="#you/edit">`. WhatsApp people tap themselves to edit; Telegram people look for the pencil. Both work.
3. Rows with `leadIcon`, straight after the picture: `data_usage` `you.data`, value `you.used_of` (no limit: `34 МБ`), to `you/data`; `storage` `you.storage`, value `212 МБ`, to `you/storage`.
4. Section: `notifications` `you.notifications`, value `you.on` or `you.off`; `lock` `you.privacy`; `devices` `you.devices`, value: how many.
5. Section: `text_fields` `you.appearance`; `language` `you.language`, value `Русский`, `Тоҷикӣ` or `English`; `info` `you.about`.
6. Section: `logout` `you.sign_out`, `danger`, to `you/sign-out`. If `world.messages` holds messages from `me` with state `sending` or `failed`, add `?state=unsent`.

**unnamed.** The kit draws a nameless picture as someone who left, so write the block
yourself with the kit's classes: `.identity` > `.av.gone` with `--av:96px` and
`kit.icon('person', { size: 48 })`, then the h1 `you.profile.unnamed` and the sub
`you.profile.unnamed_sub`. Under it one filled button `you.profile.add_name` to
`you/edit`. **offline.** `kit.header(…) + kit.banner()`; every row still works.

**Ordinary:** a centred picture on a coloured banner, three counters under it, and
grey cards of settings with a coloured icon tile each. **Ours:** a person on the left,
and the first line under him is his money. **Leave out:** section titles, search,
invite, premium, statistics, "Saved messages" (it is in the chat list).

### `you/edit` (default, saving)

**Job.** His mother puts her photo in, once.

**On it.** `.you-picrow`: `kit.avatar(me, { size: 96 })` and a plain `fit` button
`you.edit.pick`. Then `.you-form`: `kit.field` name (`you.edit.name`, maxlength 64),
`kit.field` area (`you.edit.about`, hint `you.edit.about_hint`, maxlength 120). Then a
section: row `you.username`, value `@nekruz_r` or `you.none`, to `you/username`; row
`you.edit.email`, value the address, **not a link** (changing it is not designed), foot
`you.edit.email_foot`. `foot`: filled `you.save`.

**Does.** The photo button opens a real `<input type="file" accept="image/*" hidden>`;
the chosen picture shows in the circle, here and on the profile, for this visit. Then
the button reads `you.edit.another`, and a second one, `you.edit.remove`, appears under
it. Save with an empty name: `error: you.edit.name_error`, stay. Save otherwise:
state saving for 900 ms (fields `disabled`, button `busy` with `label:
you.edit.saving`), write to `world.people.me`, `c.back()`. Back with unsaved changes:
let them go back, then `kit.snack({ text: you.edit.unsaved, action: you.save, undo: save })`.

**Ordinary:** a camera badge over the picture and a form in a card. **Ours:** a button
that says "choose a photo". **Leave out:** last name, birthday, colours, cropping.

### `you/username` (default, checking, free, taken, short, offline)

**Job.** Nekruz changes SIM cards twice a year; this is what stays.

**On it.** `.you-form`: `kit.field({ name: 'username', prefix: '@', placeholder: you.username, maxlength: 32, autocomplete: 'off' })`. Under it `<p class="you-note t-sub">` `you.username.foot`. `foot`: filled `you.save`, enabled only in *free* (and when emptied).

| State | Value | Line under the field |
| --- | --- | --- |
| default | `nekruz_r` | hint `you.username.rule` |
| checking | `nekruz_khujand` | hint `you.username.checking` |
| free | `nekruz_khujand` | hint `you.username.free`, in `--ink` (`.you-free`) |
| taken | `nekruz` | error `you.username.taken`, `{try}` = the value + `_khujand` |
| short | `nek` | error `you.username.short` |
| offline | `nekruz_khujand` | hint `you.username.offline` |

**Does.** The server's rule is `^[a-z][a-z0-9_]{4,31}$`. Turn capitals into small
letters as they are typed. Anything not Latin: error `you.username.letters` at once.
First character not a letter: `you.username.start`. Shorter than 5: say nothing while
they type; `you.username.short` after 800 ms of quiet. Right shape: checking for
600 ms, then taken if it is `nekruz` or any other handle in `world`, else free. Empty:
hint `you.username.empty`, Save on. Change only the line and the button in place; a
repaint would close the keyboard. `S.arrival.note(el, { text, error })` does the line. Save: write `me.handle`, `c.back()`, `kit.snack({
text: you.username.saved, undo })`, and undo puts the old one back.

**Ordinary:** a green tick inside the field, a red cross, a strength bar. **Ours:** a
sentence that says which name to try next.

### `you/qr`

**Job.** His mother holds up her phone at a wedding and is added.

**On it.** Centred, the only centred page we have, because it is shown to someone
else. `S.kit.qr(url, { size: 288, label: you.qr })` from People (white plate included),
`url = S.people.url(me)`; until it exists, a 288 square `.you-qr-wait` in `--raised`. Then the
name (`h2.t-title`), `@handle` (`t-sub`), and `you.qr.how` (`t-body`). `foot`: plain
button `you.qr.share`, calling `S.people.share(url)`. If `people/scan` exists, one
header action `qr_code_scanner`, `people.new.scan`, to it.

**Without a username** the code still works: `S.people.url` handles it; do not draw
`@null`. **For engineering:** raise the screen brightness while this page is open.

**Ordinary:** a gradient poster with rounded dots and a logo in the middle, which cheap
cameras cannot read. **Ours:** black on white, as large as the phone allows.

### `you/appearance` (default, largest)

**Job.** Grandfather reads his messages without glasses.

**On it.** The slider comes **above** the example, so the text grows downwards and the
knob does not run from the finger.
1. `.you-size`: a button with a small «А» (`you.size.smaller`), `<input type="range" min="1" max="5" step="1" class="you-range" aria-label=you.size aria-valuetext=you.size.step>`, a button with a large «А» (`you.size.larger`). Old hands miss a knob; they can press the letters. Each is `disabled` at its own end. The letters carry `style="--ts:1"` so they never grow.
2. `.you-preview`: `kit.bubble` of `world.messages.ocha` 09:02 and Nekruz's 20:33 (`read`), both `swipe: false`.
3. `kit.section({ title: you.theme })`: `radioRow`s named `theme`, no `set`: `you.theme.phone`, `you.theme.night`, `you.theme.day`.

**Does.** Step n sets `--ts` on `#phone` to `1 + (n - 1) * 0.125` (16, 18, 20, 22, 24)
while it is dragged, and `S.prefs.size`. Theme: on `sakina:pref` `theme`, call
`S.set({ theme })`; `phone` means `prefers-color-scheme`, and follows it when it
changes. Before drawing, if `S.prefs.theme` is not `phone`, set it to `c.theme`.
**largest:** put `--ts: 1.5` on the page element in `mount()`, never on `#phone`, or
every screen photographed after it grows too.

**Ordinary:** a grid of theme cards with tiny phones in them. **Ours:** his mother's own
message, getting bigger. **Leave out:** wallpapers, colours, bubble corners, "less
motion" (the phone's own setting is obeyed; a second switch would do nothing).

### `you/language`

**Job.** The wrong language was picked, and the person cannot read this page.

**On it.** Three `radioRow`s: `Русский`, `Тоҷикӣ`, `English`, `set: 'lang=ru'` and so
on. Nothing else, and no key in the word table: a language is never translated. The
page repaints in the new language and stays.

**Ordinary:** flags, a search field, a line in the language they cannot read. **Ours:** three rows.

### `you/sign-out` (dialog over `you/profile`; default, unsent)

**Job.** Nekruz gives this phone to his brother and wants to know what he loses.

**default.** Title `you.out.title`; body `you.out.body`, `{size}` = `kit.size(world.usage.onPhone + ' МБ')`;
`children`: `<p class="dialog-body t-body">` `you.out.back` with the email. Buttons:
danger `you.out.do`; plain `kit.cancel`, `close`.
**unsent.** Title `you.out.unsent_title`, body `you.out.unsent_body` (count and chat
from `world.messages`: 2, «Оила»). Buttons: plain `you.out.open` to
`conversations/chat?id=oila`; danger `you.out.anyway`; plain `kit.cancel`, `close`.
Both danger buttons: `S.arrival.land('arrival', 'arrival/language', 'arrival/address')`, which leaves no way back into the profile.

**Ordinary:** "Are you sure you want to log out?" **Ours:** what stays, what is paid for again, and which email to have at hand.

## 4. Screens for B

### `you/data` (default, near, unlimited)

**Job.** Will it last until the first? Nekruz asks that every evening, tired.

**The idea.** Each answer to "what should load by itself" carries its price, worked out
from this person's own month. "Voice messages and photos" is not a preference; it is
61 megabytes. The phone already knows the size of everything it was sent, so this needs
no server and invents nothing. No other messenger says it.

**On it.**
1. `.you-sum`. `t-large`: **34 МБ**, then `you.of` in `--ink-2` at normal weight. Under it one sentence, `t-body`. Under that `you.data.since`, `t-sub`.
2. `<dl class="you-bill">`: `you.photos` 19, `you.voice` 9, `you.files` 6, `you.data.text` `you.data.text_size`. A shop receipt, not a chart. The last line is the good news: writing costs almost nothing.
3. `.you-price`: `<h2 class="you-ask t-row">` `you.auto`, then `kit.section` with three `radioRow`s named `auto`, the price in `sub`: `you.auto.none` 0, `you.auto.voice` 9, `you.auto.photos` 61. The CSS sets the price in a column left of the tick. Foot `you.auto.foot`.
4. Section: row `you.limit`, value `200 МБ` or `you.none`, to `you/data-limit`. Foot `you.limit.foot`: we cannot see the operator's balance and we say so.

**The sentence**, first match wins. Today is the 26th; `rate = used / 26`.

| When | Words |
| --- | --- |
| no limit | `you.data.no_limit` |
| used ≥ limit | `you.data.over` |
| used ≥ 90% of it | `you.data.left`: photos at 240 КБ and voices at 86 КБ, rounded down to tens |
| `rate * 31` > limit | `you.data.runs_out`, date = `limit / rate` |
| otherwise | `you.data.enough` |

**near.** Used 186 of 200: photos 121, voice 38, files 27; prices 0, 38, 214. The
group is named `auto_near`, starts at `none`, and the foot is `you.auto.foot_near`: the
app has changed the answer itself, says so, and lets him change it back. The number
stays ink; nothing turns red. **unlimited.** No `you.of`, value `you.none`. **A limit
never blocks.** It only stops things that load unasked.

**Ordinary:** a ring chart, a coloured progress bar, four tiles, and a "data saver"
switch that never says what it saves. **Ours:** a receipt and a price list.
**Leave out:** any bar or ring (the sentence already answers), use by chat (we cannot
count it honestly yet), history, reset, roaming, a separate Wi-Fi setting.

### `you/data-limit` (sheet over `you/data`; ours, new)

Title `you.limit`. `radioRow`s named `limit`: `you.mb` 100, 200, 500; `you.gb` 1; `you.no_limit`. Under them `.you-note.t-sub` `you.limit.sheet_foot`. Choosing applies and closes: `S.closeOverlay()`.

### `you/storage` (default, clearing, cleared)

**Job.** The phone says it is full, and his mother is afraid of deleting her grandson.

**On it.**
1. `.you-sum`: **212 МБ**, sentence `you.storage.what`.
2. `.you-price`: `h2.you-ask` `you.storage.ask`, then `checkRow`s named `free`, size in `sub`: `you.photos` 148 on, `you.files` 43 on, `you.voice` 21 **off**. Voices are small, and they are the ones people keep.
3. Filled button in `.you-pad`: `you.storage.free` with the sum, changed in place on every tick. Nothing ticked: `disabled`, `you.storage.choose`.
4. `.you-note.t-sub` `you.storage.foot`: nothing is lost, but opening it again costs data. Telegram says the first half only.
5. Section: row `you.keep`, value `500 МБ`, to `you/storage-limit`; foot `you.keep.foot`.

**clearing.** Boxes `disabled`, button `busy`, `you.storage.freeing`, 1400 ms.
**cleared.** The number becomes 21 МБ, with `kit.light()` on it once, as it really became
true. Sentence `you.storage.freed`. Kinds that are now empty are gone; voice stays,
unticked, so the button is `disabled` with `you.storage.choose`. No dialog, no undo:
it can all be downloaded again. Subtract from `world.usage.onPhone`.

**Ordinary:** a ring chart, the word "cache", a bin icon. **Ours:** a question in words, and a button that says how much.

### `you/storage-limit` (sheet over `you/storage`; ours, new)

Title `you.keep`. `radioRow`s named `keep`: 500 МБ (default), 1 ГБ, 2 ГБ, `you.no_limit`. Choosing applies and closes. The row on the page shows it.

### `you/notifications` (default, off)

**Job.** It rings for his mother and not for the building site at four in the morning.

**On it.** `switchRow` `notify` `you.notify.show`. Section `you.notify.sound`: `you.notify.personal` on, `you.notify.groups` on, `you.notify.channels` off. Section: `you.notify.night` with its sub, off; `you.notify.lock` with its sub, on. He sleeps in a room of six, and messages from home wake up two hours before he does.

**off.** `kit.empty({ title: you.notify.off_title, body: you.notify.off_body, action: filled you.notify.turn_on })` and nothing else. Turning the first switch off leads here; the button leads back. `notify` in `S.prefs` drives it.

**Ordinary:** twenty switches and a list of ringtones. **Ours:** six. **Leave out:** tones, vibration, badges, prayer times (planned, and must be asked for).

### `you/privacy`

**Job.** Nekruz does not want the foreman to see when he was online.

**On it.** Two rows whose answer is in `sub`, because the Tajik does not fit beside it: `you.privacy.seen` to `you/privacy-choice?what=seen`; `you.privacy.groups` to `you/privacy-choice?what=groups`. `switchRow` `receipts` with its sub, on. `switchRow` `clock` with its sub, `{time}` = `world.now`, on: we show people's clocks to each other, so we owe them the switch. Section: `you.blocked`, value: how many (none: `you.none`), to `you/blocked`.

**Ordinary:** a shield, a "privacy score", an encryption badge. **Ours:** four questions with the present answer under each. **Leave out:** passcode, disappearing messages, any promise about encryption (that is in About, and it is not flattering).

### `you/privacy-choice` (sheet over `you/privacy`; ours, new; seen, groups)

`c.params.what`, or the state, picks the question. Title: the row's own title. `radioRow`s named `privacy_seen` or `privacy_groups`: `you.privacy.everyone`, `you.privacy.known` (default for both), `you.privacy.nobody`. Under them `.you-note.t-sub` `you.privacy.seen_foot` or `you.privacy.groups_foot`. Choosing applies and closes.

### `you/blocked` (default, empty)

**Job.** To let someone back in.

**On it.** `kit.row({ lead: kit.avatar(p), title: name, sub: '@handle', go: 'people/person?id=…&state=blocked' })`, then `.you-note.t-sub` `you.blocked.foot`. The unblock button is on that person's page, with the words People gave it; a tap on a row opens and never acts. The list is every id that is true in `S.prefs['people-blocked']`, read when the page is drawn. When your file loads: `S.prefs['people-blocked'] ??= { easy_money: true, daler: true }`. Add both people to `world.people` with `Object.defineProperty`, `enumerable: false`, so they turn up in nobody else's lists: `{ id: 'easy_money', kind: 'person', name: 'Лёгкий заработок', handle: 'legko_dengi', stranger: true }` and `{ id: 'daler', kind: 'person', name: 'Далер', handle: null, stranger: true }`.

**empty.** `kit.empty` with `you.blocked.empty_title` and `_body`, **no button**: nobody should be invited to block someone.

### `you/devices` (default, one)

**Job.** He left his account open on a phone in Khujand. Or a stranger is in it.

**On it.** This phone first, `strong`, not a link: `Redmi A3`, sub `you.devices.this, Android 14, Москва`. Then the others, `strong`, sub `Windows, Москва, вчера` (`kit.when`), each to `you/device?id=…`. `.you-note.t-sub` `you.devices.foot`. Section: `danger` row `you.devices.others` to `you/device?id=others`, foot `you.devices.others_foot`. **one.** This phone, `.you-note.t-body` `you.devices.only`, the city note. Also when the others have been ended.

**Ordinary:** device drawings, a map, green dots. **Ours:** the name printed on the box, and what to do if you do not know it.

### `you/device` (sheet over `you/devices`; ours, new; one, others)

Title: the device's name, or `you.device.all`. `.you-note.t-body`: `Android 13, Худжанд, 12.12`, or the names with commas. `.you-note.t-sub`: `you.device.lost`. Action: danger `you.device.end` or `you.device.end_all`. It removes them from `world.devices`, `S.closeOverlay()`, and for a single one `kit.snack({ text: you.device.done })`. No undo: they are signed out.

### `you/about`

**Job.** His sister asks who is behind this before she puts grandfather on it.

**On it.** `.you-about`: `kit.mark({ size: 64 })`, `you.about.name` in `t-large`, `you.about.version` with `0.0.1` (from `pubspec.yaml`). `.you-note.t-body` `you.about.meaning`. Then four `.you-qa`: question `h2.t-row`, answer `p.t-body`: `who`, `where`, `read`, `rules`. All open, none folds: four short answers are quicker to read than to open.

**Ordinary:** "Made with love", social icons, a mission, links to legal pages that do not exist. **Ours:** four questions people really ask, two of them answered "not written yet". **Leave out:** company, address, email, licence text, "safe" and "secure". The answer to `read` comes from `ARCHITECTURE.md` and the owner must confirm it.

## 5. Words

**Block A**, for the file that A loads first.

```js
const w = (ru, tg, en) => ({ ru, tg, en });
S.strings({
  // pages; the rows on the profile use the same words
  'you.data': w('Мобильный интернет', 'Интернети мобилӣ', 'Mobile data'),
  'you.storage': w('Память телефона', 'Хотираи телефон', 'Phone storage'),
  'you.notifications': w('Уведомления', 'Огоҳиномаҳо', 'Notifications'),
  'you.privacy': w('Приватность', 'Махфият', 'Privacy'),
  'you.devices': w('Устройства', 'Дастгоҳҳо', 'Devices'),
  'you.appearance': w('Текст и тема', 'Матн ва намуд', 'Text and theme'),
  'you.language': w('Язык', 'Забон', 'Language'),
  'you.about': w('О Сакине', 'Дар бораи Сакина', 'About Sakina'),
  'you.sign_out': w('Выйти из аккаунта', 'Баромадан аз ҳисоб', 'Sign out'),
  'you.username': w('Имя пользователя', 'Номи корбарӣ', 'Username'),
  // values
  'you.used_of': w('{used} из {limit}\u00a0МБ', '{used} аз {limit}\u00a0МБ', '{used} of {limit}\u00a0MB'),
  'you.on': w('Включены', 'Фаъол', 'On'),
  'you.off': w('Выключены', 'Хомӯш', 'Off'),
  'you.none': w('Нет', 'Нест', 'None'),
  'you.save': w('Сохранить', 'Нигоҳ доштан', 'Save'),
  // profile
  'you.profile.qr': w('Показать мой QR-код', 'QR-коди маро нишон додан', 'Show my QR code'),
  'you.profile.edit': w('Изменить имя и фото', 'Ном ва аксро иваз кардан', 'Edit name and photo'),
  'you.profile.unnamed': w('Без имени', 'Бе ном', 'No name'),
  'you.profile.unnamed_sub': w('Так вас видят в чатах', 'Дар сӯҳбатҳо шуморо ҳамин хел мебинанд', 'This is how people see you in chats'),
  'you.profile.add_name': w('Добавить имя', 'Навиштани ном', 'Add your name'),
  // edit
  'you.edit': w('Имя и фото', 'Ном ва акс', 'Name and photo'),
  'you.edit.pick': w('Выбрать фото', 'Интихоби акс', 'Choose a photo'),
  'you.edit.another': w('Другое фото', 'Акси дигар', 'Another photo'),
  'you.edit.remove': w('Убрать фото', 'Нест кардани акс', 'Remove photo'),
  'you.edit.name': w('Имя', 'Ном', 'Name'),
  'you.edit.name_error': w('Напишите имя. Хватит и одного слова.', 'Номатонро нависед. Як калима ҳам кифоя аст.', 'Write a name. One word is enough.'),
  'you.edit.about': w('О себе', 'Дар бораи худ', 'About you'),
  'you.edit.about_hint': w('Видно тем, кто откроет ваш профиль', 'Касе, ки профили шуморо мекушояд, мебинад', 'Shown to anyone who opens your profile'),
  'you.edit.email': w('Почта для входа', 'Почта барои даромадан', 'Email for signing in'),
  'you.edit.email_foot': w('На эту почту приходит код. Её видите только вы.', 'Рамз ба ҳамин почта меояд. Онро танҳо шумо мебинед.', 'Your code goes to this email. Only you can see it.'),
  'you.edit.saving': w('Сохраняется', 'Нигоҳ дошта мешавад', 'Saving'),
  'you.edit.unsaved': w('Изменения не сохранены', 'Тағйирот нигоҳ дошта нашуд', 'Changes not saved'),
  // username
  'you.username.rule': w('Латинские буквы, цифры и _, не короче 5 знаков', 'Ҳарфҳои лотинӣ, рақамҳо ва _, на камтар аз 5 аломат', 'Latin letters, digits and _, at least 5 characters'),
  'you.username.checking': w('Проверяем', 'Санҷида мешавад', 'Checking'),
  'you.username.free': w('@{name} свободно', '@{name} озод аст', '@{name} is free'),
  'you.username.taken': w('@{name} уже занято. Добавьте город или ремесло, например {try}', '@{name} банд аст. Шаҳр ё касбатонро илова кунед, масалан {try}', '@{name} is taken. Add your town or trade, for example {try}'),
  'you.username.short': w('Коротко. Нужно не меньше 5 знаков.', 'Кӯтоҳ аст. На камтар аз 5 аломат лозим.', 'Too short. It needs at least 5 characters.'),
  'you.username.letters': w('Здесь подходят только латинские буквы, цифры и _', 'Дар ин ҷо танҳо ҳарфҳои лотинӣ, рақамҳо ва _ мешаванд', 'Only Latin letters, digits and _ work here'),
  'you.username.start': w('Начните с буквы', 'Аз ҳарф сар кунед', 'Start with a letter'),
  'you.username.empty': w('Без него вас не найдут в поиске', 'Бе он шуморо дар ҷустуҷӯ намеёбанд', 'Without one, people cannot find you in search'),
  'you.username.offline': w('Нет связи. Проверим, когда она появится.', 'Алоқа нест. Вақте пайдо шавад, месанҷем.', 'No connection. We will check when it is back.'),
  'you.username.foot': w('По нему вас находят, не зная почты. Если сменить, старое перестанет работать.', 'Бо он шуморо бе донистани почта меёбанд. Агар иваз кунед, номи пешина дигар кор намекунад.', 'People find you by it without knowing your email. If you change it, the old one stops working.'),
  'you.username.saved': w('Теперь вас находят по @{name}', 'Акнун шуморо бо @{name} меёбанд', 'People can now find you by @{name}'),
  // qr
  'you.qr': w('Мой QR-код', 'QR-коди ман', 'My QR code'),
  'you.qr.how': w('Наведите на код камеру другого телефона', 'Камераи телефони дигарро ба ин код рост кунед', 'Point another phone’s camera at this code'),
  'you.qr.share': w('Отправить ссылку', 'Фиристодани пайванд', 'Send the link'),
  // appearance
  'you.size': w('Размер текста', 'Андозаи матн', 'Text size'),
  'you.size.smaller': w('Мельче', 'Хурдтар', 'Smaller'),
  'you.size.larger': w('Крупнее', 'Калонтар', 'Larger'),
  'you.size.step': w('{n} из 5', '{n} аз 5', '{n} of 5'),
  'you.theme': w('Тема', 'Намуд', 'Theme'),
  'you.theme.phone': w('Как на телефоне', 'Мисли телефон', 'Same as the phone'),
  'you.theme.night': w('Тёмная', 'Торик', 'Dark'),
  'you.theme.day': w('Светлая', 'Равшан', 'Light'),
  // sign out
  'you.out.title': w('Выйти на этом телефоне?', 'Дар ин телефон аз ҳисоб мебароед?', 'Sign out on this phone?'),
  'you.out.body': w('Чаты останутся в аккаунте, а {size} фото, голосовых и файлов потом придётся скачать снова.', 'Сӯҳбатҳо дар ҳисоб мемонанд, аммо {size} аксу овоз ва файлро баъд аз нав боргирӣ кардан лозим мешавад.', 'Your chats stay in your account, but {size} of photos, voice messages and files will have to be downloaded again.'),
  'you.out.back': w('Чтобы вернуться, понадобится код из почты {email}.', 'Барои баргаштан рамз аз почтаи {email} лозим мешавад.', 'To come back you will need a code from {email}.'),
  'you.out.do': w('Выйти', 'Баромадан', 'Sign out'),
  'you.out.unsent_title': w('Не отправлено сообщений:\u00a0{n}', 'Паёмҳои нафиристода:\u00a0{n}', 'Messages not sent yet:\u00a0{n}'),
  'you.out.unsent_body': w('Они в чате «{chat}». Если выйти сейчас, они пропадут.', 'Онҳо дар сӯҳбати «{chat}» ҳастанд. Агар ҳозир бароед, гум мешаванд.', 'They are in “{chat}”. If you sign out now, they are lost.'),
  'you.out.open': w('Открыть чат', 'Кушодани сӯҳбат', 'Open the chat'),
  'you.out.anyway': w('Всё равно выйти', 'Ба ҳар ҳол баромадан', 'Sign out anyway'),
});
```

**Block B**, for the file that B loads first. Months are written out because the
prototype lives in December; the app will format them.

```js
const w = (ru, tg, en) => ({ ru, tg, en });
S.strings({
  // data
  'you.dec': w('{n}\u00a0декабря', '{n}\u00a0декабр', '{n}\u00a0December'),
  'you.jan1': w('1\u00a0января', '1\u00a0январ', '1\u00a0January'),
  'you.mb': w('{n}\u00a0МБ', '{n}\u00a0МБ', '{n}\u00a0MB'),
  'you.gb': w('{n}\u00a0ГБ', '{n}\u00a0ГБ', '{n}\u00a0GB'),
  'you.of': w('из {limit}', 'аз {limit}', 'of {limit}'),
  'you.no_limit': w('Без лимита', 'Бе ҳад', 'No limit'),
  'you.data.enough': w('Если тратить как сейчас, до {date} хватит.', 'Агар ҳамин тавр сарф кунед, то {date} мерасад.', 'At this rate it will last until {date}.'),
  'you.data.runs_out': w('Если тратить как сейчас, лимит закончится {date}.', 'Агар ҳамин тавр сарф кунед, ҳад {date} тамом мешавад.', 'At this rate you will reach the limit on {date}.'),
  'you.data.left': w('До {date} осталось {left}\u00a0МБ. Это примерно {photos} фото или {voices} голосовых.', 'То {date} {left}\u00a0МБ монд. Ин тақрибан {photos} акс ё {voices} паёми овозӣ аст.', '{left}\u00a0MB left until {date}. That is about {photos} photos or {voices} voice messages.'),
  'you.data.over': w('Лимит на декабрь закончился. Писать и открывать касанием можно как раньше.', 'Ҳадди декабр тамом шуд. Навиштан ва бо ламс кушодан мисли пештара мумкин.', 'You have reached the limit for December. You can still write, and tap to open things.'),
  'you.data.no_limit': w('Лимита нет, приложение просто считает.', 'Ҳад нест, барнома танҳо ҳисоб мекунад.', 'No limit. The app only counts.'),
  'you.data.since': w('С {date}, без Wi-Fi', 'Аз {date}, бе Wi-Fi', 'Since {date}, not counting Wi-Fi'),
  'you.photos': w('Фото', 'Аксҳо', 'Photos'),
  'you.voice': w('Голосовые', 'Паёмҳои овозӣ', 'Voice messages'),
  'you.files': w('Файлы', 'Файлҳо', 'Files'),
  'you.data.text': w('Сам текст', 'Худи матн', 'The text itself'),
  'you.data.text_size': w('меньше 1\u00a0МБ', 'камтар аз 1\u00a0МБ', 'under 1\u00a0MB'),
  'you.auto': w('Что загружать само по мобильной сети?', 'Бо интернети мобилӣ чӣ худ ба худ боргирӣ шавад?', 'What should load by itself on mobile data?'),
  'you.auto.none': w('Ничего', 'Ҳеҷ чиз', 'Nothing'),
  'you.auto.voice': w('Голосовые', 'Паёмҳои овозӣ', 'Voice messages'),
  'you.auto.photos': w('Голосовые и фото', 'Паёмҳои овозӣ ва аксҳо', 'Voice messages and photos'),
  'you.auto.foot': w('Справа: сколько это заняло бы с {date}. Видео и файлы сами не загружаются никогда.', 'Дар тарафи рост: аз {date} чанд МБ мешуд. Видео ва файлҳо ҳеҷ гоҳ худ ба худ боргирӣ намешаванд.', 'On the right: what it would have used since {date}. Videos and files never load by themselves.'),
  'you.auto.foot_near': w('Осталось мало, поэтому приложение само выбрало «Ничего». {date} вернётся прежний ответ, а изменить его можно и сейчас.', 'Кам мондааст, барои ҳамин барнома худаш «Ҳеҷ чиз»-ро интихоб кард. {date} ҷавоби пештара бармегардад, ҳозир ҳам иваз кардан мумкин.', 'There is little left, so the app chose “Nothing”. Your earlier answer comes back on {date}, and you can change it now.'),
  'you.limit': w('Лимит на месяц', 'Ҳадди моҳона', 'Monthly limit'),
  'you.limit.foot': w('Здесь считается только Сакина. Сколько осталось на тарифе, знает ваш оператор.', 'Дар ин ҷо танҳо Сакина ҳисоб мешавад. Дар тариф чӣ қадар мондааст, оператори шумо медонад.', 'This counts Sakina only. Your operator knows what is left on your plan.'),
  'you.limit.sheet_foot': w('Когда останется десятая часть, само перестанет загружаться всё.', 'Вақте даҳяки он монад, ҳеҷ чиз худ ба худ боргирӣ намешавад.', 'When a tenth is left, nothing will load by itself.'),
  // storage
  'you.storage.what': w('Фото, голосовые и файлы из чатов', 'Аксҳо, паёмҳои овозӣ ва файлҳои сӯҳбатҳо', 'Photos, voice messages and files from your chats'),
  'you.storage.ask': w('Что убрать с телефона?', 'Аз телефон чиро тоза кунем?', 'What should go from this phone?'),
  'you.storage.foot': w('Из чатов ничего не пропадёт. Но чтобы открыть снова, придётся скачать ещё раз.', 'Аз сӯҳбатҳо чизе гум намешавад. Аммо барои аз нав кушодан бори дигар боргирӣ лозим аст.', 'Nothing disappears from your chats. But to open it again you will have to download it once more.'),
  'you.storage.free': w('Освободить {size}', 'Холӣ кардани {size}', 'Free up {size}'),
  'you.storage.choose': w('Выберите, что убрать', 'Чизеро интихоб кунед', 'Choose what to remove'),
  'you.storage.freeing': w('Освобождаем {size}', '{size} холӣ мешавад', 'Freeing {size}'),
  'you.storage.freed': w('Освободилось {size}', '{size} холӣ шуд', '{size} freed'),
  'you.keep': w('Хранить не больше', 'Нигоҳ доштан на бештар аз', 'Keep no more than'),
  'you.keep.foot': w('Когда места не хватит, первым уйдёт самое старое.', 'Вақте ҷой намемонад, аввал чизҳои кӯҳнатарин тоза мешаванд.', 'When it fills up, the oldest goes first.'),
  // notifications
  'you.notify.show': w('Показывать уведомления', 'Нишон додани огоҳиномаҳо', 'Show notifications'),
  'you.notify.sound': w('Со звуком', 'Бо садо', 'With sound'),
  'you.notify.personal': w('Личные чаты', 'Сӯҳбатҳои шахсӣ', 'Personal chats'),
  'you.notify.groups': w('Группы', 'Гурӯҳҳо', 'Groups'),
  'you.notify.channels': w('Каналы', 'Каналҳо', 'Channels'),
  'you.notify.night': w('Ночью без звука', 'Шабона бе садо', 'Quiet at night'),
  'you.notify.night_sub': w('С 23:00 до 6:00, звонки слышно', 'Аз 23:00 то 6:00, занг шунида мешавад', 'From 23:00 to 6:00, calls still ring'),
  'you.notify.lock': w('Текст на заблокированном экране', 'Матн дар экрани қулф', 'Message text on the lock screen'),
  'you.notify.lock_sub': w('Если выключить, видно только имя', 'Агар хомӯш кунед, танҳо ном намоён аст', 'When off, only the name shows'),
  'you.notify.off_title': w('Уведомления выключены', 'Огоҳиномаҳо хомӯшанд', 'Notifications are off'),
  'you.notify.off_body': w('О новых сообщениях и звонках вы узнаете, только когда откроете Сакину.', 'Аз паёмҳо ва зангҳои нав танҳо баъди кушодани Сакина хабардор мешавед.', 'You will find out about messages and calls only when you open Sakina.'),
  'you.notify.turn_on': w('Включить', 'Фаъол кардан', 'Turn on'),
  // privacy
  'you.privacy.seen': w('Когда я в сети', 'Вақти дар шабака буданам', 'When I am online'),
  'you.privacy.groups': w('Кто добавляет меня в группы', 'Кӣ маро ба гурӯҳ илова мекунад', 'Who can add me to groups'),
  'you.privacy.everyone': w('Все', 'Ҳама', 'Everyone'),
  'you.privacy.known': w('Мои собеседники', 'Ҳамсӯҳбатҳои ман', 'People I chat with'),
  'you.privacy.nobody': w('Никто', 'Ҳеҷ кас', 'Nobody'),
  'you.privacy.seen_foot': w('Кто не видит вас, того не видите и вы.', 'Кӣ шуморо намебинад, шумо ҳам ӯро намебинед.', 'If someone cannot see you, you cannot see them.'),
  'you.privacy.groups_foot': w('Остальные смогут только прислать приглашение.', 'Дигарон танҳо даъватнома фиристода метавонанд.', 'Others can only send you an invitation.'),
  'you.privacy.receipts': w('Отметки о прочтении', 'Аломати «хонда шуд»', 'Read receipts'),
  'you.privacy.receipts_sub': w('Если выключить, вы тоже их не увидите', 'Агар хомӯш кунед, худатон ҳам намебинед', 'When off, you will not see other people’s'),
  'you.privacy.clock': w('Моё местное время', 'Вақти маҳаллии ман', 'My local time'),
  'you.privacy.clock_sub': w('Под именем видно: там\u00a0{time}', 'Зери ном намоён: он\u00a0ҷо\u00a0{time}', 'Shown under your name: {time}\u00a0there'),
  // blocked; "манъ" is the word on the person's page
  'you.blocked': w('Заблокированные', 'Манъшудаҳо', 'Blocked people'),
  'you.blocked.foot': w('Они не могут писать вам и звонить.', 'Онҳо ба шумо навишта ва занг зада наметавонанд.', 'They cannot write to you or call you.'),
  'you.blocked.empty_title': w('Здесь никого нет', 'Дар ин ҷо касе нест', 'Nobody here'),
  'you.blocked.empty_body': w('Заблокировать человека можно на его странице. После этого он не сможет вам писать и звонить.', 'Одамро дар саҳифаи худаш манъ кардан мумкин. Баъд ӯ ба шумо навишта ва занг зада наметавонад.', 'You can block someone on their own page. After that they cannot write to you or call you.'),
  // devices
  'you.city.moscow': w('Москва', 'Маскав', 'Moscow'),
  'you.city.khujand': w('Худжанд', 'Хуҷанд', 'Khujand'),
  'you.devices.this': w('Этот телефон', 'Ҳамин телефон', 'This phone'),
  'you.devices.foot': w('Город примерный: его определяют по сети.', 'Шаҳр тахминӣ аст: аз рӯи шабака муайян мешавад.', 'The city is a guess, worked out from the network.'),
  'you.devices.others': w('Выйти на всех остальных', 'Баромадан аз ҳамаи дигарон', 'Sign out everywhere else'),
  'you.devices.others_foot': w('Не узнаёте устройство? Выйдите на нём и смените пароль от почты: код для входа приходит туда.', 'Дастгоҳро намешиносед? Аз он бароед ва пароли почтаатонро иваз кунед: рамзи даромад ба он ҷо меояд.', 'Don’t recognise a device? Sign it out and change your email password, because sign-in codes go there.'),
  'you.devices.only': w('Больше вы нигде не вошли.', 'Дар ҷойи дигар ба ҳисоб надаромадаед.', 'You are not signed in anywhere else.'),
  'you.device.all': w('Все остальные', 'Ҳамаи дигарон', 'All the others'),
  'you.device.lost': w('Ваши чаты исчезнут оттуда. В аккаунте всё останется.', 'Сӯҳбатҳоятон аз он ҷо нест мешаванд. Дар ҳисоб ҳамааш мемонад.', 'Your chats will disappear from there. Everything stays in your account.'),
  'you.device.end': w('Выйти на этом устройстве', 'Баромадан аз ин дастгоҳ', 'Sign out this device'),
  'you.device.end_all': w('Выйти на всех', 'Баромадан аз ҳама', 'Sign them all out'),
  'you.device.done': w('{name}: вы вышли', '{name}: баромадед', '{name}: signed out'),
  // about
  'you.about.name': w('Сакина', 'Сакина', 'Sakina'),
  'you.about.version': w('Версия {v}', 'Нашри {v}', 'Version {v}'),
  'you.about.meaning': w('Сакина значит «спокойствие». Знак наверху: чорхона, окно в крыше памирского дома.', 'Сакина яъне оромӣ. Нишони боло чорхона аст, равзанаи боми хонаи помирӣ.', 'Sakina means calm. The mark above is a chorkhona, the skylight of a Pamiri house.'),
  'you.about.who': w('Кто делает Сакину?', 'Сакинаро кӣ месозад?', 'Who makes Sakina?'),
  'you.about.who_a': w('Ещё не написано. Здесь будут имена тех, кто отвечает за приложение, и адрес для писем.', 'Ҳанӯз навишта нашудааст. Дар ин ҷо номи масъулони барнома ва нишонӣ барои мактуб меояд.', 'Not written yet. The names of the people responsible, and an address to write to, will be here.'),
  'you.about.where': w('Где мои сообщения?', 'Паёмҳои ман дар куҷоянд?', 'Where are my messages?'),
  'you.about.where_a': w('На серверах Сакины и на ваших устройствах. В какой стране серверы, напишем здесь до запуска.', 'Дар серверҳои Сакина ва дар дастгоҳҳои шумо. Серверҳо дар кадом кишваранд, то оғози кор дар ин ҷо менависем.', 'On Sakina’s servers and on your devices. Before launch we will say here which country the servers are in.'),
  'you.about.read': w('Кто может их прочитать?', 'Онҳоро кӣ хонда метавонад?', 'Who can read them?'),
  'you.about.read_a': w('Участники чата. По дороге сообщения зашифрованы, но на сервере Сакина технически может их прочитать: сквозного шифрования пока нет.', 'Иштирокчиёни сӯҳбат. Паёмҳо дар роҳ рамзгузорӣ шудаанд, вале дар сервер Сакина аз ҷиҳати техникӣ онҳоро хонда метавонад: рамзгузории сартосарӣ ҳанӯз нест.', 'The people in the chat. Messages are encrypted on the way, but on the server Sakina is technically able to read them: there is no end-to-end encryption yet.'),
  'you.about.rules': w('Правила и политика приватности', 'Қоидаҳо ва сиёсати махфият', 'Terms and privacy policy'),
  'you.about.rules_a': w('Ещё не написаны.', 'Ҳанӯз навишта нашудаанд.', 'Not written yet.'),
});
```

## 6. CSS that was tried

**a.css**. A writes this file in the first ten minutes, because B leans on the top four rules.

```css
/* both of you use these four */
.you-pad { padding: 8px var(--gutter) 0; }
.you-note { padding: 8px var(--gutter) 0; }
.you-note.t-sub { color: var(--ink-2); }
.you-foot { padding: 8px var(--gutter) 16px; }

.you-me { display: block; }
.you-me:active { background: var(--raised); }
.you-picrow { display: flex; align-items: center; gap: 16px; padding: 8px var(--gutter) 16px; }
.you-form { display: flex; flex-direction: column; gap: 16px; padding: 8px var(--gutter); }
.you-free .field-hint { color: var(--ink); }
.you-qr { display: flex; flex-direction: column; align-items: center; padding: 8px var(--gutter); text-align: center; }
.you-qr > h2 { margin-top: 16px; }
.you-qr > .t-sub { color: var(--ink-2); }
.you-qr > p { margin-top: 16px; }
.you-size { display: flex; align-items: center; padding: 0 4px; }
.you-size .t-body, .you-size .t-large { font-weight: 600; }
.you-range { flex: 1; min-width: 0; height: 48px; margin: 0; appearance: none; background: none; }
.you-range::-webkit-slider-runnable-track { height: 4px; border-radius: 2px; background: var(--switch-off); }
.you-range::-webkit-slider-thumb { appearance: none; width: 28px; height: 28px; margin-top: -12px; border-radius: 50%; background: var(--ink); }
.you-range::-moz-range-track { height: 4px; border-radius: 2px; background: var(--switch-off); }
.you-range::-moz-range-thumb { width: 28px; height: 28px; border: 0; border-radius: 50%; background: var(--ink); }
.you-preview { margin-top: 8px; padding: 12px 8px; background: var(--chat); }
```

**b.css**. The bill and the prices are 16 because they are what the page is for. `radioRow`
and `checkRow` have no value column, so `.you-price` makes one out of `sub`; if Systems
adds `meta` to them, use that and delete these rules.

```css
.you-sum { padding: 8px var(--gutter) 0; }
.you-sum > p { margin-top: 4px; }
.you-sum > .t-large { margin-top: 0; font-variant-numeric: tabular-nums; }
.you-sum > .t-sub { color: var(--ink-2); }
.you-of { color: var(--ink-2); font-weight: 400; }
.you-bill { margin: 16px 0 0; padding: 0 var(--gutter); }
.you-bill > div { display: flex; flex-wrap: wrap; justify-content: space-between; column-gap: 12px; padding: 5px 0; }
.you-bill dd { margin: 0; font-variant-numeric: tabular-nums; }
.you-ask { padding: 24px var(--gutter) 0; }
.you-price > .group { margin-top: 4px; }
.you-price .row-text { display: flex; flex-wrap: wrap; align-items: baseline; justify-content: space-between; column-gap: 12px; }
.you-price .row-title { flex: 1 1 auto; }
.you-price .row-sub { flex: none; margin-left: auto; color: var(--ink); font-size: calc(16px * var(--ts)); font-variant-numeric: tabular-nums; }
.you-about { display: flex; align-items: center; gap: 16px; padding: 8px var(--gutter); }
.you-about .t-sub { color: var(--ink-2); }
.you-qa { padding: 24px var(--gutter) 0; }
.you-qa > p { margin-top: 4px; }
```

## 7. `needs:`, word for word

| Screen | Text |
| --- | --- |
| `you/edit` | `PATCH /me for the name and picture, and a place to keep "about"` |
| `you/username` | `A check whether a username is free, and PATCH /me. The column exists` |
| `you/qr` | `The link has to open the app` |
| `you/notifications` | `Push on a real phone. The rest is decided on the phone` |
| `you/privacy`, `you/privacy-choice` | `Server rules for online time, read receipts, groups and local time` |
| `you/blocked` | `A block list on the server` |
| `you/devices`, `you/device` | `Ending one session or all others, and a city from the network address` |
| `you/about` | `Names, an address, the country of the servers and the legal text, from the owner` |

`you/data` and `you/storage` need nothing from the server. Everything is counted on the phone.

## 8. Before you hand it in

1. `node tools/design-lab/check.mjs you` is clean, then the same with `--full`.
2. You opened every picture at 360 in Tajik, and `largest`.
3. In a real page: change each control, leave, come back. It is still changed, and the profile row shows it.
4. One filled button at most. Firuza only on that button, a switch or a tick.
5. No key on screen instead of a word, no word that is not in section 5. If you need one, ask me.

## 9. Changed after review

The code is right where it differs from sections 3 to 5. Do not copy the old words back.

- States added: `you/data` over, `you/notifications` denied (the phone itself says no), `you/edit` failed, `you/devices` and `you/device` offline. Signing a device out takes a moment and shows it.
- `you.privacy.seen` is now a question like its neighbour («Кто видит, когда я в сети»), so the answer under it reads as an answer.
- `you.privacy.clock_sub` says what is lost when it is off. The old line stayed on screen, untrue, once the switch was off.
- `you.auto.foot` no longer says "on the right": in large text the price is under the name.
- Once he overrules the app in `near` or `over`, the line about what the app chose goes.
- Tajik: «Ҳадди нигоҳдорӣ» for `you.keep`, «Манъшудагон» for people, not «-ҳо».
- No username is `null`, never `''`: the link in the QR code is made from it.
- «Освободилось» is shown until it has been seen and the page left.
- In the size preview his evening message comes before her morning one, as in the chat.
