# People and discovery: the brief

For employees A and B. Written by the manager of the department, 26 December 2026.
Read `DIRECTION.md` and `systems-notes.md` first. On how a thing looks, the kit is
right. On what is on a screen, what it says and where it goes, this is.

Every layout here was tried at 360 and 320 wide in Tajik before it was written down.

## 1. What this department is for

Four people, four questions. Nekruz, on a building site: "how do I write to the man
I just met?" His mother: "who is this Farrukh?" His sister: "how do I get the whole
street into one channel?" His grandfather, whose phone someone else set up: "who rang?"

Today the only answer to the first is a 36-character id. So `people/new-chat` gets
the most care, and these five decisions come from it:

1. **You find people you know by name, and people you do not know only by an exact
   @name or a QR code.** Searching strangers by name would hand every
   woman's name to anyone who types it. The screen says why in one sentence.
2. **We never ask for the phone book.** The list is everyone you have written to,
   then everyone in your groups. The phone already has it, so it opens at once and
   works offline.
3. **A stranger opens as a page, not as a chat.** If the name resembles someone you
   know, the page says it is not them. "Mum, this is my new number" is a real fraud.
4. **Type it any way you can.** «чам», «джам» and "jam" all find Ҷамшед.
   Most phones here have no key for ҷ. `Sakina.people.matches` does this.
5. **Nothing rings by accident.** A row opens the chat. Only a phone button rings,
   and at night there it asks first.

## 2. Files and shared code

| File | Who | What |
| --- | --- | --- |
| `0-base.js`, `0-people.css`, `0-words.js`, `0-qr.js` | manager | Shared. Ask for a change, do not edit |
| `a-*.js`, `a.css` | A | new-chat, person, room, room-who, add, create-group, create-channel, invite, leave |
| `b-*.js`, `b.css` | B | scan, calls, call, call-late, explore, channel, join |

All in `docs/design/app/screens/people/`. Your class names start `people-`. Every
word is already in `0-words.js`; the tables below repeat it so you can see the
screen. Add no strings. If one is missing, ask.

`const P = Sakina.people`, read inside `render` and `mount`, never at the top of a
file (your file loads fine either way, but a missing helper then breaks one screen
instead of all of them). `W` below is `c.world`, `k` is `c.kit`.

| Use | For |
| --- | --- |
| `P.recent()`, `P.fromRooms()`, `P.known()` | People you have written to; the rest of your groups; both |
| `P.shared(id)` | Groups you are both in |
| `P.matches(text, query)` | Search in a name |
| `P.bare(text)`, `P.byHandle(text)` | A typed, pasted or scanned @name or link; what the server would answer |
| `P.namesake(person)` | Someone you know with the same first name |
| `P.room(c)`, `P.role(room, id)` | The room this screen is about; `owner`, `admin`, `member` or undefined |
| `P.rule(room, 'write' or 'add' or 'rename')`, `P.ruleName(…)` | `'all'` or `'admins'`; the `name` for its radio rows |
| `P.size(room)`, `P.count(n, 'members' or 'subscribers')` | "Группа, 7 участников", with correct Russian plurals |
| `P.link(entity)`, `P.url(entity)`, `P.copy(text)`, `P.share(text)` | `sakina.tj/umed_k`; the same with https; copy with a snack; the phone's own share list |
| `P.callRef(person)` | What `go:` of every phone button is |
| `P.make({kind, name, about, handle, members})`, `P.enter(room)`, `P.exit(room)` | Create, join and leave in the sample world, chat list included. Give `exit` the object from `W.get(id)` |
| `P.lead(icon)`, `P.find({…})`, `P.foot(…)` | The bare icon before an action row; the search field under a header; the padding of a foot |
| `P.calls`, `P.posts[id]`, `P.openChannels()` | Samples for B |
| `k.qr(url, { size, label })` | A real QR code |

**Rules that cost us time in the mock**

- `sub` takes `''`, not `false`: `handle ? '@' + handle : ''`.
- To change state in place: `c.params.state = 'joined'; c.rerender()`. Not on a page
  with a field someone is typing in: there, replace only the list or the note.
- A disabled `k.button` has no `data-act`. When it becomes usable, redraw the foot.
- `S.state.solo` is set in the gallery and in the checker. Anything that happens by
  itself (a call connecting, a code being read) runs only when it is null, and checks
  `el.isConnected` first.
- iOS differences are the kit's (back icon, centred title, switch, inset) unless a
  screen below says otherwise.
- Presence line, everywhere: `[k.seen(p), k.clock(p)].filter(Boolean).join(', ')`.
  Below it is called **presence**.

Shared words:

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.kind.group | Группа | Гурӯҳ | Group |
| people.kind.channel | Канал | Канал | Channel |
| people.n.members.one | {n} участник | {n} аъзо | {n} member |
| people.n.members.few | {n} участника | {n} аъзо | {n} members |
| people.n.members.many | {n} участников | {n} аъзо | {n} members |
| people.n.subscribers.one | {n} подписчик | {n} обуначӣ | {n} subscriber |
| people.n.subscribers.few | {n} подписчика | {n} обуначӣ | {n} subscribers |
| people.n.subscribers.many | {n} подписчиков | {n} обуначӣ | {n} subscribers |
| people.you | это вы | ин шумоед | this is you |
| people.role.owner | владелец | соҳиб | owner |
| people.role.admin | админ | админ | admin |
| people.mute | Без звука | Бе садо | Mute |
| people.save | Сохранить | Захира кардан | Save |
| people.copy_link | Скопировать ссылку | Пайвандро нусха гирифтан | Copy the link |
| people.link_copied | Ссылка скопирована | Пайванд нусха шуд | Link copied |
| people.created | Здесь пока пусто | Ҳоло ин ҷо холист | Nothing here yet |

## 3. A builds these

### people/new-chat

**Job.** Nekruz writes to someone in under five seconds, whether that person is in his
chats, standing next to him, or known only by an @name.
**Comes from** the pencil in `conversations/list`. No tab bar.

**Top to bottom, `default`**

1. `k.header({ back: true, title: new.title })`
2. `P.find({ label: new.find, hint: new.hint })`. It stays put while the list scrolls. No autofocus: half the time the person is already in the list, and a keyboard would hide them.
3. Three `k.row({ lead: P.lead(icon), strong: false, title, go })`:
   `qr_code_scanner` new.scan to `people/scan`; `group_add` new.group to `people/add`; `person_add` new.invite to `people/invite?state=app`.
4. `k.section({ title: new.recent })`: `P.recent()`, each `k.row({ lead: k.avatar(p), title: p.name, sub: presence, go: 'conversations/chat?id=' + p.id })`.
5. `k.section({ title: new.rooms })`: `P.fromRooms()`, the same row, but `sub` is the names of the groups you share, joined with a comma. It answers "which Alisher".

**`results`** (value `farrukh`). Items 3 to 5 are replaced as you type:

- `k.section({ title: new.yours })`: everyone in `P.known()` whose name or handle matches. `sub`: @handle, then shared groups. Goes to the chat.
- If `P.bare(query)` is a full handle (Latin, 5 or more) and `P.byHandle` finds someone who is not already above: `k.section({ title: new.exact })` with one row. A stranger: sub new.stranger, to `people/person?id=…&state=stranger`. A channel: sub `P.size(room)`, to `people/channel?id=…`, or to its chat if joined. You yourself: sub people.you, to `you/profile`.
- For the 400 ms the server takes, the section holds `k.row({ title: new.looking })` with no action. In the solo gallery show the answer at once.
- A pasted invite (`P.bare` starts with `+`): one row, new.open_invite, `P.lead('link')`, to `people/join?state=group`.

The two Farrukhs are the point of this state. One you know, one you do not, and they are not in one list.

**`none`** (value `Раҷаб`): `k.empty({ title: new.none_title, body: new.none_body, action })`, where action is two `k.button` in a column: filled new.invite to `people/invite?state=app`, plain new.scan to `people/scan`. If the query starts with @ or is Latin with a digit or underscore: new.none_handle_title and new.none_handle_body instead.

**`offline`**: `k.header + k.banner({ text: new.offline }) + P.find`. Rows 3: scan and new group are `disabled: true`; invite works, its link is on the phone. The lists are as usual. A handle typed now: `k.section({ foot: new.offline_handle })` under the local results.

**`first`** (nobody known yet): items 1 to 3, then `k.section({ foot: new.first })`. Nothing else.

**Mount.** On `input` in the field, replace the contents of one wrapper, `.people-list`, and leave the field alone. Read `c.params.q` as the starting value, so `people/new-chat?q=…` works.

**Leave out:** the phone book, letters A to Я down the side, suggested people, "new channel" (it is in Explore, where channels are), a large picture in `none`.
**The ordinary version:** a row of round "frequent" faces, tabs for People and Groups, and a drawing of a magnifying glass when nothing is found. **Ours:** one list you already know, and a straight sentence about why strangers are not in it.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.new.title | Кому написать | Ба кӣ менависед | New message |
| people.new.find | Найти человека | Ҷустуҷӯи одам | Find a person |
| people.new.hint | Умед или @umed_k | Умед ё @umed_k | Umed or @umed_k |
| people.new.scan | Сканировать QR-код | QR-кодро скан кардан | Scan a QR code |
| people.new.group | Новая группа | Гурӯҳи нав | New group |
| people.new.channel | Новый канал | Канали нав | New channel |
| people.new.invite | Пригласить нового человека | Даъват кардани каси нав | Invite someone new |
| people.new.recent | Недавние | Охирин сӯҳбатҳо | Recent |
| people.new.rooms | Из ваших групп | Аз гурӯҳҳои шумо | From your groups |
| people.new.yours | Из ваших чатов и групп | Аз сӯҳбатҳо ва гурӯҳҳои шумо | From your chats and groups |
| people.new.exact | С именем @{handle} | Бо номи @{handle} | With the name @{handle} |
| people.new.stranger | Вы ещё не переписывались | Ҳанӯз бо ҳам нанавиштаед | You have not written to each other yet |
| people.new.looking | Ищем @{handle} | @{handle}-ро меҷӯем | Looking for @{handle} |
| people.new.open_invite | Открыть приглашение | Даъватро кушодан | Open the invitation |
| people.new.first | Здесь появятся люди, с которыми вы переписываетесь или состоите в одной группе. | Ин ҷо онҳое пайдо мешаванд, ки бо онҳо менависед ё дар як гурӯҳед. | People you write to, and people in your groups, will be listed here. |
| people.new.none_title | Среди знакомых нет «{q}» | «{q}» дар байни шиносҳо нест | No “{q}” among people you know |
| people.new.none_body | Других людей находят только по точному @имени или QR-коду. Поэтому и вас не найдёт кто попало. | Дигаронро танҳо бо @номи дақиқ ё QR-код меёбанд. Барои ҳамин шуморо ҳам ҳар кас ёфта наметавонад. | Other people are found only by their exact @name or QR code. That is why not just anyone can find you. |
| people.new.none_handle_title | Имени @{handle} нет | Номи @{handle} нест | There is no @{handle} |
| people.new.none_handle_body | Проверьте буквы: @имя пишут латиницей, от 5 знаков. | Ҳарфҳоро санҷед: @ном бо ҳарфҳои лотинӣ, аз 5 аломат зиёд. | Check the letters. An @name is in Latin letters, five or more. |
| people.new.offline | Нет связи. Пишите тем, кто в списке: дойдёт, когда связь появится. | Алоқа нест. Ба онҳое, ки дар рӯйхатанд, нависед: баъди пайвастшавӣ мерасад. | No connection. Write to anyone in the list; it will go when you are back online. |
| people.new.offline_handle | @{handle} найдём, когда появится связь. | @{handle}-ро баъди пайвастшавӣ меҷӯем. | We will look for @{handle} when you are back online. |

### people/person

**Job.** Mother taps a name and learns who this is before she answers.
**Comes from** a chat's header, a member row, a found stranger, `you/blocked`.

**`default`** (id `zarina`)

1. `k.header({ back: true })`, no title.
2. `k.identity({ entity: p, sub: [handle ? '@' + handle : '', presence] })`. If `p.bio`, a `<p class="people-pad air t-body">` under it.
3. `.people-pair`: filled person.write to `conversations/chat?id=…`; plain person.call, `go: P.callRef(p)`.
4. If `W.messages[id]` has photos or files: `k.section({ title: person.media })` with up to three `k.photo` side by side (class `people-media`, three columns, gap 4, each goes to `conversations/viewer`), then `k.file` rows. Оча has one photo. No section when there is nothing.
5. `k.section({ title: person.shared })`: `P.shared(id)`, each `k.row({ lead: k.avatar(room), title, sub: P.count(room.members.length, 'members'), go: chat })`.
6. A section without title: `k.switchRow({ name: 'people-mute-' + id, title: people.mute, on: chat row's muted })`; and, only with a handle, `k.row({ title: copy_link, sub: P.link(p), act: 'copy' })`, which calls `P.copy(P.url(p))`. On `change`, write `muted` to the row in `W.chats` too, so the list agrees.
7. A section with one row: `k.row({ title: person.block, act: 'block', danger: true })`. It happens at once, because it can be undone: re-render as blocked, `k.snack({ text: person.blocked_snack, undo })`. Keep it in `Sakina.prefs['people-blocked']` as `{ id: true }`.

**`stranger`** (id `farrukh_s`)

- Identity shows @handle only. No presence and no clock: where someone is, and when they are awake, is not for strangers.
- If `P.namesake(p)`: `<p class="people-pad air t-body">` person.not_same. It stands above the button.
- One filled person.write, full width. No call button: you can ring people you have written to.
- Shared groups, or one line without a heading: `k.row({ title: person.no_shared })`.
- copy_link row, block section. No mute.

**`blocked`** (id `farrukh_s`): identity, `<p>` person.blocked_note, then filled person.unblock. Nothing else. Unblocking re-renders as before and shows person.unblocked_snack.

**`in-room`** (id `farrukh`, room `oila`, sample: you own it). As `default`, with one more section straight after the buttons: `k.section({ title: person.in_room })`:
 - only the owner sees: `k.row({ title: person.make_admin or person.drop_admin, act })`, then snack person.now_admin or person.not_admin, with undo;
 - the owner and admins see: `k.row({ title: person.remove, danger: true, act })`. Never for the owner of the group. It removes, calls `c.back()`, then snack person.removed with undo.
Show the section whenever `room=` is in the address and your role allows it, whatever the state is called.

**Leave out:** a video button, "report" until a person exists who reads reports, a nickname you give them, gifts, stories. No green dot.
**The ordinary version:** a centred face in a coloured ring over four round icon buttons. **Ours:** the picture and name on the left where the eye already is, two buttons with words, and the groups you share, which is the real answer to "who is this".

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.person.write | Написать | Навиштан | Write |
| people.person.call | Позвонить | Занг задан | Call |
| people.person.media | Фото и файлы | Аксҳо ва файлҳо | Photos and files |
| people.person.shared | Общие группы | Гурӯҳҳои умумӣ | Groups in common |
| people.person.no_shared | Общих групп нет | Гурӯҳҳои умумӣ нестанд | No groups in common |
| people.person.not_same | Имя похоже, но это не {name}. | Номаш монанд аст, аммо ин {name} нест. | The name is similar, but this is not {name}. |
| people.person.block | Заблокировать | Манъ кардан | Block |
| people.person.unblock | Разблокировать | Манъро бардоштан | Unblock |
| people.person.blocked_note | Этот человек не может вам писать и звонить. Ему об этом не сообщили. | Ин шахс ба шумо навишта ва занг зада наметавонад. Ба ӯ хабар нарафтааст. | This person cannot write to you or call you. They were not told. |
| people.person.blocked_snack | Больше не сможет вам писать | Дигар ба шумо навишта наметавонад | They can no longer write to you |
| people.person.unblocked_snack | Снова может вам писать | Боз ба шумо навишта метавонад | They can write to you again |
| people.person.in_room | В группе «{room}» | Дар гурӯҳи «{room}» | In “{room}” |
| people.person.make_admin | Сделать админом | Админ кардан | Make an admin |
| people.person.drop_admin | Убрать из админов | Аз админҳо баровардан | Remove as admin |
| people.person.remove | Убрать из группы | Аз гурӯҳ баровардан | Remove from the group |
| people.person.now_admin | {name} теперь админ | {name} акнун админ аст | {name} is an admin now |
| people.person.not_admin | {name} больше не админ | {name} дигар админ нест | {name} is no longer an admin |
| people.person.removed | {name} больше не в группе | {name} дигар дар гурӯҳ нест | {name} is no longer in the group |

### people/room

**Job.** Sister sees who is in the family group, and decides three things about it.
**Comes from** a group's or channel's header.

`const room = P.room(c), role = P.role(room)`. What is shown follows from role and kind, not from the state's name. `mayAdd = role is owner or admin, or P.rule(room, 'add') === 'all'`; `mayRename` the same way; `runs = role is owner or admin`.

**A group** (`owner`: Оила, sample says you own it. `member`: Бригада, Химки)

1. `k.header({ back: true, actions: mayRename ? [{ icon: 'edit', label: room.edit, go: 'people/create-group?state=edit&id=…' }] : [] })`
2. `k.identity({ entity: room, sub: P.size(room) })`, `about` as in person if there is one.
3. If `mayAdd`: filled room.add, full width in `.people-pad`, to `people/add?room=…`.
4. A section without title: if `mayAdd`, `k.row({ title: room.link, go: 'people/invite?id=…' })`; `k.switchRow` people.mute as in person.
5. **Three rows, one section, no title.** `k.row({ title: room.rule.write, meta: room.all or room.admins, go })`, then `rule.add`, `rule.rename`. If `runs`, each goes to `people/room-who?what=…&id=…&state=…` (state the same word). If not, the same three rows without `go`: everyone may know the rules, not everyone may change them.
6. `k.section({ title: P.count(members.length, 'members') })`: owner first, then admins, then the rest by name. `k.row({ lead, title, sub: presence, trail })`, trail for owner and admins is `<span class="t-sub ink-2">` people.role.*. You: sub people.you, no `go`. Others go to `people/person?id=…&room=…` (add `&state=in-room` when this page's state is `owner`). More than 8: show 8, then `k.row({ title: room.everyone, act: 'all' })`, which opens the list in place. No sample needs it.
7. Last section: `k.row({ title: room.leave, danger: true, go: 'people/leave?id=…&state=group' })`, `state=owner` if you own it.

**A channel** (`channel`: Маҳаллаи Гулистон): header; identity with `['@' + handle, P.size(room)]` and about; section: room.link to `people/invite?state=channel&id=…`, mute; section: `k.row` room.unsubscribe danger to `people/leave?state=channel&id=…`, `foot`: room.privacy. For an owner or admin: header edit to `people/create-channel?state=edit&id=…`, filled room.add, and no privacy line. No list of people, ever.

**Leave out:** 15 permission switches, slow mode, topics, member count history, tabs, a second way to do any of the above.
**The ordinary version:** a wall of switches under a cover photo. **Ours:** three questions that read as Russian and Tajik sentences, with the answer beside each.

### people/room-who (sheet, over `people/room?state=owner`)

**Job.** Answer one question. States `write`, `add`, `rename`; `what` is `c.params.what ?? c.state`.
`k.sheet({ title: room.rule.<what>, children })` with two `k.radioRow({ name: P.ruleName(room, what), value: 'all' or 'admins', title: room.all_long or room.admins_long, sub, on: P.rule(room, what) === value })`. `sub` only here: write + admins has room.write_admins, add + all has room.add_all. No button. On `change`, wait 180 ms so the tick is seen, then `c.closeOverlay()`; the row on the page shows the new answer. That is the whole confirmation.
**Ordinary:** a full page with Save at the top. **Ours:** tap, seen, saved.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.room.add | Добавить людей | Одамонро илова кардан | Add people |
| people.room.link | Ссылка и QR-код | Пайванд ва QR-код | Link and QR code |
| people.room.edit | Изменить | Таҳрир кардан | Edit |
| people.room.rule.write | Кто пишет | Кӣ менависад | Who can write |
| people.room.rule.add | Кто добавляет людей | Кӣ одам илова мекунад | Who can add people |
| people.room.rule.rename | Кто меняет название | Кӣ номро иваз мекунад | Who can rename it |
| people.room.all | Все | Ҳама | Everyone |
| people.room.admins | Админы | Админҳо | Admins |
| people.room.all_long | Все участники | Ҳамаи аъзоён | All members |
| people.room.admins_long | Только админы | Танҳо админҳо | Admins only |
| people.room.write_admins | Остальные только читают | Дигарон танҳо мехонанд | Everyone else can only read |
| people.room.add_all | Каждый может привести своих | Ҳар кас шиноси худро оварда метавонад | Anyone can bring someone in |
| people.room.everyone | Показать всех | Ҳамаро нишон додан | Show everyone |
| people.room.leave | Выйти из группы | Аз гурӯҳ баромадан | Leave the group |
| people.room.unsubscribe | Отписаться | Обунаро бекор кардан | Unsubscribe |
| people.room.privacy | Кто подписан, видят только админы канала. | Обуначиёнро танҳо админҳои канал мебинанд. | Only the channel’s admins see who subscribes. |

### people/add

**Job.** Sister picks who is in the group. Same list as new-chat, so it is already familiar.
Two uses: a new group (`people/add`) and an existing one (`people/add?room=oila`).

1. `k.header({ back: true, title: add.title, subtitle: room ? room.name : '' })`, then `P.find({ label: new.find, hint: new.hint })`.
2. Everyone in `P.known()` not already in the room, one list, no headings: `k.checkRow({ name: 'people-add-' + (room ? room.id : 'new'), value: p.id, lead: k.avatar(p), title: p.name, sub: shared groups or presence })`.
3. With a room: `k.section({ title: add.already })`, plain rows without a control. So nobody wonders where Zarina is.
4. `foot: P.foot(names, button)`. `names` is `<p class="t-sub">`: the chosen names joined with commas, wrapping to at most two lines (`two`). It is there because a tick scrolls out of sight. Nobody chosen: add.later for a new group, nothing for an existing room.
   Button, filled: add.next to `people/create-group?who=ocha,zarina,…`, usable with nobody chosen; or add.do, disabled until someone is. add.do pushes the ids into `W.get(id).members`, goes back, and snacks add.done with undo.

**States:** `default` nobody chosen; `chosen` Оча, Зарина, Мадина, as a new group. Search filters rows with `hidden`, so ticks survive. Forget the ticks (`delete Sakina.prefs[name]`) after creating or adding, not on back.
**Leave out:** a strip of chosen faces above the list, "select all".
**Ordinary:** faces piling up in the search field as removable tags. **Ours:** ticks, and one line at the bottom that says who.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.add.title | Кого добавить | Киро илова мекунед | Who to add |
| people.add.already | Уже в группе | Аллакай дар гурӯҳ | Already in the group |
| people.add.later | Можно никого не выбирать и потом отправить ссылку. | Метавонед касеро интихоб накунед ва баъд пайванд фиристед. | You can choose no one and send a link later. |
| people.add.next | Дальше | Идома | Next |
| people.add.do | Добавить | Илова кардан | Add |
| people.add.done | Теперь в группе: {names} | Акнун дар гурӯҳ: {names} | Now in the group: {names} |

### people/create-group

**Job.** One word and the group exists.

1. `k.header({ back: true, title: new.group })`.
2. `.people-name`: a grid of 52px and the rest, gap 12, aligned to the bottom: `k.avatar({ id: 'new-group', kind: 'group', name }, { size: 52 })` beside `k.field({ name: 'name', label: group.name, placeholder: group.name_hint, maxlength: 64 })`. The letter in the picture follows the first letter typed. With no name yet, the same square in `--raised` with `k.icon('group')`. Do not pass an empty name to `avatar`: it draws a deleted account.
3. `k.section({ title: group.who })`: you first (sub people.you), then the chosen, each with `trail: k.iconButton({ icon: 'close', tone: 'mountain', label: group.drop, act: 'drop' })` (put the id on the row's wrapper), then `k.row({ lead: P.lead('add'), strong: false, title: group.more, act: 'more' })`, which goes back to `people/add`.
4. `foot`: filled group.create, disabled until there is a name. It calls `P.make`, then opens `conversations/chat?id=` the new id.

**States:** `default` empty name, nobody; `filled` «Рӯзи зоди бобо» with Оча, Зарина, Мадина (grandfather is not in it, naturally); `edit` (id from the address, else `oila`): title group.edit_title, no list of people, a second field `k.field({ kind: 'area', label: group.about, hint: group.about_hint })`, button people.save, disabled until something changed. Save writes to `W.get(id)` and goes back.
**Leave out:** choosing a colour or an emoji for the picture, privacy options (they are on the room's page, with sane answers already), a photo picker until rooms can have photos.
**Ordinary:** a big round camera button in the middle and a form in a card. **Ours:** the picture draws itself from the name.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.group.edit_title | Изменить группу | Таҳрири гурӯҳ | Edit group |
| people.group.name | Название | Ном | Name |
| people.group.name_hint | Наша семья | Оилаи мо | Our family |
| people.group.about | О чём группа | Гурӯҳ дар бораи чист | What it is about |
| people.group.about_hint | Можно оставить пустым | Холӣ мондан мумкин | Can be left empty |
| people.group.who | Кто будет в группе | Дар гурӯҳ киҳоянд | Who will be in it |
| people.group.drop | Убрать: {name} | Баровардан: {name} | Remove {name} |
| people.group.more | Добавить ещё | Боз илова кардан | Add more |
| people.group.create | Создать группу | Гурӯҳ сохтан | Create group |

### people/create-channel

**Job.** Sister starts a channel for her street and gets a link she can say aloud.
**Comes from** the last row of `people/explore`.

1. Header new.channel. 2. `.people-name` as above, kind `channel`, icon `campaign`, placeholder channel.name_hint.
3. `k.field({ kind: 'area', name: 'about', label: channel.about, hint: channel.about_hint, maxlength: 200 })`.
4. `k.field({ name: 'link', label: channel.link, prefix: P.host + '/', hint: channel.link_hint, inputmode: 'url', autocomplete: 'off', maxlength: 32 })`. Until she touches it, it fills itself from the name with `P.slug(name)`: she may have no Latin keyboard.
   While typing, lower-case it and change only the note under it: channel.link_short, channel.link_taken (`P.byHandle(link)` finds something), channel.link_free; empty again gives channel.link_hint. Error notes put `error` on `.field`. The note is `aria-live="polite"`.
5. `foot`: filled channel.create, usable when there is a name and the link is empty or free. `P.make({ kind: 'channel', … })`, then its chat.

Fields sit in one column, `.people-form`: gap 20, side padding the gutter.
**States:** `default`; `filled` «Китобхонаи маҳалла», «Китобҳо барои кӯдакон, ҳар ҷумъа», `kitobkhonai_mahalla`, free; `taken` the same with `guliston_mahalla`; `edit` (id `mahalla`): title channel.edit_title, values filled in, people.save. A channel's own link counts as free.
**Leave out:** a public/private switch. An empty link is the switch, and the note says so.
**Ordinary:** a two-card choice, Public or Private, each with an icon. **Ours:** one field with a consequence written under it.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.channel.edit_title | Изменить канал | Таҳрири канал | Edit channel |
| people.channel.name_hint | Новости нашей улицы | Хабарҳои маҳаллаи мо | News from our street |
| people.channel.about | О чём канал | Канал дар бораи чист | What it is about |
| people.channel.about_hint | Одна фраза. По ней решают, подписаться ли. | Як ҷумла. Аз рӯи он обуна мешаванд. | One sentence. People decide by it. |
| people.channel.link | Ссылка | Пайванд | Link |
| people.channel.link_hint | Латинские буквы, цифры и _. Без ссылки канал закрытый: туда попадают только по приглашению. | Ҳарфҳои лотинӣ, рақамҳо ва _. Бе пайванд канал пӯшида аст: танҳо бо даъват медароянд. | Latin letters, digits and _. Without a link the channel is private: people get in by invitation only. |
| people.channel.link_free | Эта ссылка свободна. | Ин пайванд озод аст. | This link is free. |
| people.channel.link_taken | Эта ссылка занята. Добавьте город или год. | Ин пайванд банд аст. Номи шаҳр ё солро илова кунед. | This link is taken. Add a town or a year. |
| people.channel.link_short | Нужно от 5 знаков: латинские буквы, цифры и _, сначала буква. | Аз 5 аломат: ҳарфҳои лотинӣ, рақамҳо ва _, аввал ҳарф. | At least 5 characters: Latin letters, digits and _, a letter first. |
| people.channel.create | Создать канал | Канал сохтан | Create channel |

### people/invite

**Job.** Get someone in: they point a camera, or get a link in WhatsApp.

`const room = c.state === 'app' ? undefined : P.room(c)`.

1. `k.header({ back: true, title })`: room.link for a room, invite.title for the app.
2. For a room, whose link it is: `k.row({ lead: k.avatar(room), title: room.name, sub: P.size(room) })`, no `go`.
3. `.people-invite`: a centred column, gap 16. `k.qr(P.url(room), { size: 248, label: invite.qr })`, or `P.url()` for the app. On a screen under 640 tall, 200 (set the size in CSS). Then `<button data-act="copy" class="people-linkline t-row">`: the link and `k.icon('content_copy', { size: 20 })`, at least 48 tall, `aria-label` copy_link. Then a `t-body` note in `--ink-2`, at most 300 wide:
   group invite.group_note; public channel invite.channel_note; channel without a link of its own invite.closed_note; app invite.app_note.
4. App only: two `t-sub` lines, invite.code (`{code}` NEKRUZ5K, the code `arrival/invite` asks for) and invite.left (4).
5. A group or a closed channel you run: `k.row({ title: invite.replace, sub: invite.replace_sub, act: 'replace' })`. Set `Sakina.prefs['people-link-' + id]` to a new `+` and eight letters, redraw, `k.snack({ text: invite.replaced, undo })`.
6. `foot`: filled invite.send, `P.share(P.url(room))`.

**States:** `default` Оила; `channel` Маҳаллаи Гулистон; `app`.
**Ordinary:** a code with a logo in its middle, rounded dots and a gradient, which old cameras cannot read. **Ours:** black on white in both themes, large, with the link under it in words.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.invite.title | Пригласить | Даъват кардан | Invite |
| people.invite.group_note | Кто откроет ссылку, сразу окажется в группе. | Ҳар кӣ пайвандро кушояд, дарҳол ба гурӯҳ медарояд. | Whoever opens the link is in the group at once. |
| people.invite.channel_note | По ссылке канал можно почитать и подписаться. | Бо пайванд каналро хондан ва обуна шудан мумкин. | The link lets people read the channel and subscribe. |
| people.invite.closed_note | Кто откроет ссылку, сразу окажется в канале. | Ҳар кӣ пайвандро кушояд, дарҳол ба канал медарояд. | Whoever opens the link is in the channel at once. |
| people.invite.app_note | Человек установит приложение, и у него уже будет чат с вами. | Ӯ барномаро насб мекунад ва сӯҳбат бо шумо аллакай омода аст. | They install the app and a chat with you is already there. |
| people.invite.left | Осталось приглашений: {n} | Даъватҳои боқимонда: {n} | Invitations left: {n} |
| people.invite.code | Код, если спросят: {code} | Рамз, агар пурсанд: {code} | Code, if asked: {code} |
| people.invite.send | Отправить ссылку | Пайвандро фиристодан | Send the link |
| people.invite.replace | Заменить ссылку | Пайвандро иваз кардан | Replace the link |
| people.invite.replace_sub | Старая перестанет открываться | Кӯҳнааш дигар кушода намешавад | The old one will stop opening |
| people.invite.replaced | Ссылка новая, старая не работает | Пайванд нав шуд, кӯҳнааш кор намекунад | New link made, the old one is dead |
| people.invite.qr | QR-код: {link} | QR-код: {link} | QR code: {link} |

### people/leave (dialog, over `people/room`)

**Job.** Say what leaving means, once. `const room = P.room(c)`; samples Оила for `group` and `owner`, Маҳаллаи Гулистон for `channel`.

- `group`: leave.group_title, leave.group_body. `k.button({ kind: 'danger', label: leave.do, act: 'leave' })`, then the kit's cancel.
- `channel`: leave.channel_title; leave.channel_body with `P.link(room)`, or leave.closed_body when it has no handle. Danger button room.unsubscribe.
- `owner`: leave.owner_title, leave.owner_body, then `children`: `.people-pick`, admins first and then the others, `k.radioRow({ name: 'people-heir', value, title, sub: people.role.admin for admins })`. The first is already chosen. It scrolls inside 244px, so the fifth name is cut in half and shows there is more; pull it to the dialog's edges with `margin: 12px -20px 0`. Danger button leave.owner_do. If nobody else is in the group: leave.group_title with leave.alone_body and leave.do.

After it: `P.exit(W.get(room.id))`, `c.tab('chats')`, then `k.snack` leave.left or leave.unsubscribed. No undo: the dialog was the question.
**Ordinary:** "Are you sure?" **Ours:** who will notice, and how to come back.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.leave.group_title | Выйти из «{name}»? | Аз «{name}» мебароед? | Leave “{name}”? |
| people.leave.group_body | Остальные увидят, что вы вышли. Вернуться можно, только если позовут. | Дигарон мебинанд, ки шумо баромадед. Баргаштан танҳо бо даъват мумкин. | The others will see that you left. You can come back only if invited. |
| people.leave.do | Выйти | Баромадан | Leave |
| people.leave.channel_title | Отписаться от «{name}»? | Обунаи «{name}»-ро бекор мекунед? | Unsubscribe from “{name}”? |
| people.leave.channel_body | Канал исчезнет из ваших чатов. Вернуться можно по ссылке {link} | Канал аз сӯҳбатҳоятон меравад. Баргаштан бо пайванди {link} мумкин. | It will leave your chats. You can come back at {link} |
| people.leave.closed_body | Канал исчезнет из ваших чатов. Вернуться можно, только если позовут. | Канал аз сӯҳбатҳоятон меравад. Баргаштан танҳо бо даъват мумкин. | It will leave your chats. You can come back only if invited. |
| people.leave.owner_title | Кому передать «{name}»? | «{name}»-ро ба кӣ месупоред? | Who takes over “{name}”? |
| people.leave.owner_body | Группе нужен владелец. Выберите его и выходите. | Гурӯҳ бе соҳиб намешавад. Ӯро интихоб кунеду бароед. | A group needs an owner. Choose one, then leave. |
| people.leave.owner_do | Передать и выйти | Супоридан ва баромадан | Hand over and leave |
| people.leave.alone_body | Кроме вас здесь никого. Группа и вся переписка исчезнут. | Ғайр аз шумо касе нест. Гурӯҳ бо ҳамаи паёмҳояш нест мешавад. | There is nobody else here. The group and its messages will be gone. |
| people.leave.left | Вы вышли из «{name}» | Шумо аз «{name}» баромадед | You left “{name}” |
| people.leave.unsubscribed | Вы отписались от «{name}» | Обунаи «{name}» бекор шуд | You unsubscribed from “{name}” |

## 4. B builds these

### people/scan (`kind: 'full'`)

**Job.** Two people in one room, connected in five seconds.

1. `.people-scan`, full height, `--viewer` ground, words in `--on-viewer`.
2. Top left, `k.iconButton({ icon: 'close', back: true })`, coloured `--on-viewer`, on both platforms.
3. The window: 264 square, `--r-control`, filled `--chip`. In the app the camera fills the whole screen and is dimmed outside the window. Here there is no camera, so it stays an empty dark square. Do not draw a pretend picture in it, corner brackets or a moving line.
4. Under it, `t-body`, centred, at most 280 wide: scan.text.
5. At the bottom, plain `k.button` scan.mine to `you/qr`: one shows, the other scans.

**`other`**: the same, with scan.other in place of scan.text. The camera keeps looking.
**`denied`**: an ordinary page: `k.header({ back: true, title: new.scan })`, `k.empty({ title: scan.denied_title, body: scan.denied_body })` with two buttons in a column: filled scan.settings (`act`; in the prototype it returns to `default`), plain scan.by_name to `people/new-chat`.
**By itself**, when not solo: after 1.6 s, `k.light` on the window, and 400 ms later `c.back()` then `c.go('people/person?id=farrukh_s&state=stranger')`, so Back does not land in the camera. A person you know opens their chat; a channel `people/channel`; an invite `people/join`.
**Leave out:** a torch (phone screens are lit), picking a picture from the gallery.
**Ordinary:** glowing green corners and a laser line. **Ours:** a window and a sentence.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.scan.text | Наведите камеру на QR-код человека, группы или канала | Камераро ба QR-коди одам, гурӯҳ ё канал рост кунед | Point the camera at the QR code of a person, group or channel |
| people.scan.other | Это посторонний код. Нужен тот, что показан в профиле, группе или канале. | Ин коди дигар аст. Коде лозим, ки дар профил, гурӯҳ ё канал нишон дода мешавад. | This is some other code. It has to be one shown in a profile, group or channel. |
| people.scan.mine | Показать мой QR-код | QR-коди маро нишон додан | Show my QR code |
| people.scan.denied_title | Нет доступа к камере | Дастрасӣ ба камера нест | No access to the camera |
| people.scan.denied_body | Разрешите камеру в настройках телефона или найдите человека по @имени. | Дар танзимоти телефон ба камера иҷозат диҳед ё одамро бо @ном ёбед. | Allow the camera in your phone settings, or find the person by @name. |
| people.scan.settings | Открыть настройки | Танзимотро кушодан | Open settings |
| people.scan.by_name | Найти по @имени | Бо @ном ёфтан | Find by @name |

### people/calls (`tab: 'calls'`)

**Job.** Grandfather sees who rang, and nothing rings because he brushed the list.

1. `k.header({ large: true, title: kit.tab.calls })`.
2. `P.calls`, newest first, each: `k.row({ lead: k.avatar(p), title: p.name, pre: { icon, tone }, sub, meta: k.when(time), unread: kind === 'missed', go: 'conversations/chat?id=…', trail: k.iconButton({ icon: 'call', tone: 'mountain', label: calls.ring, go: P.callRef(p) }) })`.

| kind | icon, tone | words |
| --- | --- | --- |
| `out` | `call_made`, ink-2 | calls.out |
| `none` | `call_made`, ink-2 | calls.none |
| `in` | `call_received`, ink-2 | calls.in |
| `missed` | `call_missed`, loss | calls.missed, or calls.missed_n when `n` is more than 1 |

Several missed calls in a row from one person are one row. `pre.label` is `''`: the words already say it.

**`empty`**: `k.empty({ title: calls.empty_title, body: calls.empty_body, action: { label: calls.empty_do, kind: 'filled', go: 'people/new-chat' } })`.
**`offline`**: banner calls.offline; the same rows **without** phone buttons. A button that cannot ring is not shown.
**Leave out:** All/Missed tabs, a floating call button, a details page per call, group calls, the data each call used (it is in the call and in `you/data`).
**Ordinary:** tapping a row calls. **Ours:** tapping a row opens the chat; the phone is a separate target.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.calls.out | Вы звонили, {min} мин | Аз шумо, {min} дақ | You called, {min} min |
| people.calls.in | Вам звонили, {min} мин | Ба шумо, {min} дақ | Called you, {min} min |
| people.calls.none | Без ответа | Ҷавоб надод | No answer |
| people.calls.missed | Пропущенный | Занги беҷавоб | Missed |
| people.calls.missed_n | Пропущенных: {n} | Занги беҷавоб: {n} | Missed, {n} times |
| people.calls.ring | Позвонить: {name} | Занг задан: {name} | Call {name} |
| people.calls.empty_title | Звонков пока нет | Ҳанӯз занге нест | No calls yet |
| people.calls.empty_body | Здесь будет видно, кому вы звонили и кого пропустили. | Дар ин ҷо мебинед, ки ба кӣ занг задед ва кадомаш беҷавоб монд. | You will see here who you called and who you missed. |
| people.calls.empty_do | Выбрать человека | Одамро интихоб кардан | Choose someone |
| people.calls.offline | Нет связи. Позвонить не получится, а написать можно. | Алоқа нест. Занг задан намешавад, аммо навиштан мумкин. | No connection. You cannot call, but you can write. |

### people/call (`kind: 'full'`, default person `ocha`)

**Job.** Hear her. Know whether she hears you. Know what it costs.

One column, `.people-call`, centred, on the plain ground. The colour never changes with the state; the words do that.

1. `k.avatar(p, { size: 128 })`, about 56 from the top. 2. Name, `h1.t-large`. 3. **The line**, `t-title`, tabular figures. 4. **The small line**, `t-body` in `--ink-2`. 5. Keys, at the bottom.

| State | The line | The small line | Keys |
| --- | --- | --- | --- |
| `calling` | call.calling, breathing (`nafas-words`, 0.9 s; still under reduced motion) | clock | speaker, microphone, End |
| `incoming` | call.incoming | clock | plain button call.write_back across both columns; then Decline, Answer |
| `talking` | `4:12`, counting | `2,6 МБ`, clock | speaker, microphone, End |
| `weak` | `4:12` | `2,6 МБ`, clock | the same, and above them a plain button call.weak_do |
| `ended` | call.ended | call.spent (4, `2,6 МБ`) | plain Close |
| `no-answer` | call.no_answer | clock | filled call.record, plain call.again, plain Close |

- **Keys** are a grid of two equal columns, gap 8. A key is `.people-key`: at least 76 tall, `--r-control`, `--raised`, icon 28 over a `t-label`. **End** spans both columns, at least 64 tall, `--loss` with `--on-accent`, icon beside the word (`display: flex`, centred). Decline is `--loss`, Answer `--accent`, each one column, Answer on the right. They are button-shaped because they are buttons; round is for people.
- Speaker and microphone are `aria-pressed`. Pressed is `--ink` ground with `--ground` words, not firuza. Icons: `volume_up`; `mic`, and `mic_off` when off. While the microphone is off, call.mic_off stands under the small line in `t-body`, ink.
- `weak`: `k.banner({ icon: 'network_check', text: call.weak })` at the very top.
- End goes to `ended`; Decline goes back. Close goes back. call.write_back and call.weak_do and call.record end the call and open `conversations/chat?id=…`, the last two with `&state=recording`. call.again is `calling`.
- **By itself**, when not solo: `calling` becomes `talking` after 2.5 s from `0:00`, with `k.light` on the picture, once. `ended` goes back after 2.5 s. The size grows by 0,2 МБ every 20 s (36 MB an hour, 0,6 МБ a minute: a phone both sends and receives the 40 kbps of `docs/CALLS.md`). The build shows measured bytes, sent plus received. Pass every size through `k.size()`.
- iOS: the system draws `incoming` on a locked phone. Ours is for when the app is open.

**Leave out:** video, a star rating, four emoji, signal bars, adding people, shrinking the call to a corner (it needs a bar over every other screen; ask me in the next round).
**Ordinary:** a blurred, enlarged photo with pulsing rings and round glass buttons. **Ours:** plain ground, big keys for cold hands, and the megabytes.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.call.calling | Звоним | Занг мезанем | Calling |
| people.call.incoming | Звонит вам | Ба шумо занг мезанад | Is calling you |
| people.call.speaker | Громкая связь | Баландгӯяк | Speaker |
| people.call.mic | Микрофон | Микрофон | Microphone |
| people.call.end | Завершить | Тамом | End |
| people.call.mic_off | Микрофон выключен, вас не слышат | Микрофон хомӯш аст, шуморо намешунаванд | Microphone is off, they cannot hear you |
| people.call.decline | Отклонить | Рад кардан | Decline |
| people.call.answer | Ответить | Ҷавоб додан | Answer |
| people.call.write_back | Не могу говорить, напишу | Гап зада наметавонам, менависам | Can’t talk, I’ll write |
| people.call.weak | Слабая связь, голос может пропадать | Алоқа суст аст, овоз канда мешавад | Weak connection, the voice may drop out |
| people.call.weak_do | Завершить и записать голосовое | Тамом карда, паёми овозӣ сабт кардан | End and record a voice message |
| people.call.ended | Разговор окончен | Сӯҳбат тамом шуд | Call ended |
| people.call.spent | {min} мин, {size} | {min} дақ, {size} | {min} min, {size} |
| people.call.no_answer | Нет ответа | Ҷавоб нест | No answer |
| people.call.record | Записать голосовое | Паёми овозӣ сабт кардан | Record a voice message |
| people.call.again | Позвонить ещё раз | Боз занг задан | Call again |

### people/call-late (sheet, over `people/calls`)

**Job.** Do not wake grandfather. `P.callRef` sends you here from 22:00 to 07:00 on their clock.
`k.sheet({ title: call.late_title, children: [row, text], actions })`. Row: `k.row({ lead: k.avatar(p), title: p.name, sub: k.clock(p) })`. Text: `<p class="people-pad t-body">` call.late_body. Actions: filled call.record to `conversations/chat?id=…&state=recording`; plain call.late_do to `people/call?state=calling&id=…`. The sample is Бобоҷон, and since it is day in our sample world, write the clock here as `c.t('kit.there', { time: '01:10' })` when solo.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.call.late_title | Там сейчас ночь | Он ҷо ҳоло шаб аст | It is night there |
| people.call.late_body | Звонок может разбудить. Голосовое подождёт до утра. | Занг бедор карданаш мумкин. Паёми овозӣ то саҳар мунтазир мешавад. | A call may wake them. A voice message will wait until morning. |
| people.call.late_do | Всё равно позвонить | Ба ҳар ҳол занг задан | Call anyway |

### people/explore (`tab: 'explore'`)

**Job.** Find a channel worth reading, or start one. It is a list. `DIFFERENTIATION.md` says what happens to apps that open with a launcher.

1. `k.header({ large: true, title: kit.tab.explore })` + `P.find({ label: explore.find, hint: explore.find })`.
2. `k.section({ title: explore.open })`: `P.openChannels()` without the ones you have joined, newest post first: `k.row({ lead: k.avatar(room), title: room.name, sub: room.about, meta: k.when(room.last), go: 'people/channel?id=…' })`. It looks like the chat list on purpose. The time says the channel is alive, which is all anyone needs to know. No subscriber counts here.
3. A section with one row: `k.row({ lead: P.lead('campaign'), strong: false, title: explore.create, go: 'people/create-channel' })`.

**`results`** (value `гулистон`): every open channel, joined ones too, where `P.matches(name)` or `P.matches(about)` or the handle fits. No headings. Joined: sub explore.joined, to its chat. Filter while typing, replacing only the list.
**`none`** (value `крипто`): `k.empty({ title: explore.none_title, body: explore.none_body, action: { label: explore.none_do, go: 'people/new-chat?q=…' } })`.
**`offline`**: banner explore.offline (`{time}` 12:58), the field disabled, the list as it was.
**`loading`**: header and field, `k.skeleton({ rows: 5 })`.
**Leave out:** categories, "for you", featured, trending, banners, services, mini-apps, stories.
**Ordinary:** a grid of icon tiles and a carousel. **Ours:** five rows and a search field.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.explore.find | Название или тема | Ном ё мавзӯъ | Name or topic |
| people.explore.open | Открытые каналы | Каналҳои кушода | Open channels |
| people.explore.joined | Вы подписаны | Шумо обунаед | You are subscribed |
| people.explore.create | Создать свой канал | Канали худро сохтан | Start your own channel |
| people.explore.none_title | По слову «{q}» каналов нет | Бо калимаи «{q}» канал нест | No channels for “{q}” |
| people.explore.none_body | Попробуйте слово короче. Здесь только каналы, людей ищут отдельно. | Калимаи кӯтоҳтарро санҷед. Ин ҷо танҳо каналҳоянд, одамонро ҷудо меҷӯянд. | Try a shorter word. Only channels are here; people are looked for separately. |
| people.explore.none_do | Найти человека | Одамро ёфтан | Find a person |
| people.explore.offline | Нет связи. Список за {time}, поиск пока не работает. | Алоқа нест. Рӯйхати соати {time}, ҷустуҷӯ ҳоло кор намекунад. | No connection. The list is from {time}, and search is off for now. |

### people/channel

**Job.** Read before joining. Default `kitob`.

1. `k.page({ ground: 'chat' })`. Header: `k.header({ back: true, lead: k.avatar(room, { size: 40 }), title: room.name, subtitle: P.size(room) })`; when joined it also has `go: 'people/room?state=channel&id=…'`.
2. First in the thread, on the ground itself: `room.about` in `t-body`, `@handle` in `t-sub`, padding 8. Not a card, and the name is not repeated.
3. `k.dayLine(…)` and `P.posts[id]` as `k.bubble({ text, time, chain, swipe: false })`. No author: a channel has one voice.
   With few posts the thread starts at the top, not the bottom: `[data-screen="people/channel"] .thread { margin-top: 0; }`.
4. `foot`: filled channel.join. It calls `P.enter(W.get(id))`, re-renders as `joined`, `k.snack({ text: channel.joined_snack, undo })` where undo is `P.exit`, and `k.light` on the foot's button, once.

**`joined`**: the foot is one plain button, channel.open, to `conversations/chat?id=…`.
**Ordinary:** a cover image, a big number of followers, and posts you see only after joining. **Ours:** the posts.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.channel.join | Подписаться | Обуна шудан | Subscribe |
| people.channel.open | Открыть в чатах | Дар сӯҳбатҳо кушодан | Open in chats |

### people/join (sheet, over `conversations/list`)

**Job.** She tapped a link in WhatsApp. What is it, who is there, who sent it.

- **`group`** (room `tuy`): `k.sheet({ title: join.group_title, children, actions })`. Children: `k.identity({ entity, sub: [P.size(room), join.by] })` (the owner's name); then in `.people-pad`: join.know in `t-body`, with the members who are in `P.known()`, at most three names; join.see in `t-sub ink-2`. Action: filled join.do: `P.enter`, then `conversations/chat?id=tuy`.
- **`channel`** (`kitob`): join.channel_title; identity with P.size and @handle; about. Actions: filled channel.join (enter, then its chat), plain join.read to `people/channel?id=…`.
- **`expired`**: join.expired_title, join.expired_body, plain Close. Give the text 8px above: the Tajik title takes two lines.

The close button is the only "no". There is nothing to decline and nobody is told.
**Ordinary:** "You've been invited!" **Ours:** the names of people you know inside.

| Key | Русский | Тоҷикӣ | English |
| --- | --- | --- | --- |
| people.join.group_title | Приглашение в группу | Даъват ба гурӯҳ | Invitation to a group |
| people.join.channel_title | Приглашение в канал | Даъват ба канал | Invitation to a channel |
| people.join.by | Приглашает {name} | {name} даъват мекунад | {name} invites you |
| people.join.know | Там уже есть: {names} | Аллакай он ҷоянд: {names} | Already there: {names} |
| people.join.see | Участники увидят ваше имя и фото. Почту не увидят. | Аъзоён ном ва акси шуморо мебинанд. Почтаро намебинанд. | Members will see your name and picture, but not your email. |
| people.join.do | Вступить | Дохил шудан | Join |
| people.join.read | Сначала почитать | Аввал хондан | Read it first |
| people.join.expired_title | Ссылка больше не работает | Пайванд дигар кор намекунад | This link no longer works |
| people.join.expired_body | Её заменили. Попросите новую у того, кто прислал. | Онро иваз кардаанд. Аз фиристанда навашро пурсед. | It was replaced. Ask whoever sent it for a new one. |

## 5. Links and QR codes

Three forms, one address: a person or an open channel `sakina.tj/umed_k`; an invitation to a group, a closed channel or the app `sakina.tj/+oilaR4tz`. People and channels share one set of names, so the same word can never mean both. **The address is a proposal**: it appears in the repo only as a sample email domain, and the owner has to confirm it is ours. It is written once, in `P.host`.

`Sakina.kit.qr(text, { size, level, label })` returns an SVG and has no dependencies. The You department uses it for `you/qr`, with `Sakina.people.url(me)`. It is always near-black on white with four empty modules around it, in both themes. Put nothing on top of it.

Checked: 264 codes, versions 1 to 10, all four correction levels, including our own links and Tajik text. ZXing read 264 of 264. Every module matches the `python-qrcode` library's output for the same mask, 264 of 264. OpenCV read 254; it failed to locate the other ten, all long random strings at version 5 and up, while our links are version 2 and 3. Photographs of the mock invite page, at 1.5 pixels to one and in both themes, were read by both. No real phone has been tried.

## 6. What `needs:` says

Put this on the screens. The director's list for engineering comes from it.

| Screen | `needs` |
| --- | --- |
| `people/new-chat`, `people/scan` | Look up one person by exact @name. Names shared between people and channels. No search over strangers. |
| `people/person` | Block and unblock. Last-seen time. |
| `people/room`, `people/room-who` | Three settings on a room: who writes, adds and renames. |
| `people/create-group` | A group may start with only its owner (today at least one other person is required). |
| `people/invite`, `people/join` | An invite link per room that can be replaced, a page behind the link, and one personal invitation with five uses instead of five with one. |
| `people/leave` | Handing a group to someone else. |
| `people/calls`, `people/call`, `people/call-late` | Calls: `docs/CALLS.md`, relay first. Until then the Calls tab and every phone button are not shown. |
| `people/explore`, `people/channel` | Search over open channels, the time of the last post, and reading an open channel before joining. |

`people/add` needs the server to say who may only be invited (`you/privacy`, groups). `people/create-channel` needs an answer to "is this link free", and `people/leave` needs deleting a channel.

## 7. Before you say it is done

1. `node tools/design-lab/check.mjs people/<screen>` is clean, then `--full` for your screens.
2. You opened the pictures, Tajik at 360 and 320 first.
3. Largest text: `--ts` 1.5 on new-chat, room, call. Nothing overlaps.
4. You walked it by hand in `dev.html`: pencil, type «чам», chat; scan, stranger, write; new group, three people, name, chat; Explore, channel, subscribe, open, its page, unsubscribe.
5. Firuza on each screen is one button, or a switch, or a tick. Count it.

## 8. Changed in review

Where this section and the ones above disagree, this one and the code are right.

- **Microphone key.** Lit means you changed something, as on every phone: speaker lit is on, microphone lit is off. A lit microphone on an ordinary call read as "muted".
- **`call`** has a state `lost`: the connection dropped and we are reconnecting. Ending a call nobody answered goes straight back; "call ended" is only for a call that happened, and shows its real length (`4:12, 2,6 МБ`). Finished calls appear in `people/calls`.
- **`person`, stranger.** What we know (whose name it resembles, no shared groups) is two lines above the button, the warning in the heavier weight. It was a row that looked pressable. A stranger's record carries no city or offset at all.
- **Your own channel** cannot be unsubscribed from. Its page (`own-channel`) offers "delete", and `leave?state=delete` says it is gone for everyone.
- **`create-channel`** no longer calls the channel's own link "free": it says that changing it breaks the old one. It shows `checking` while the server is asked.
- **`add`** has a state `refused`: someone's privacy setting allows invitations only, so the button becomes "send the link". Ticks are kept in `people-ticks-…`, never `people-add-…`, which is the rule.
- **`room-who`** closes when you press the answer that is already chosen.
- **`join`** has `loading` and `offline`, and says so when you are already inside.
- **Offline** states for person, room, channel and both create forms. Offline nobody is shown as "online", and nothing that needs the server can be pressed.
- **Large text** wraps channel names in Explore and breaks a link after the slash.
- **`person` and `room`** have one more button in the header, «Другие действия»: it opens `conversations/row-menu`, the same menu as holding the chat in the list (pin, archive, delete). Those three are not rows on the page. No chat, no button.
- **Every phone button** goes through `P.callRef(p)`. It asks about the night only when it is night there and not here, the person was not seen in the last 30 minutes, and no call is on.
- **`create-group`** leaves out whoever joins by invitation only, and then opens `add?refused=` with the link to send.
