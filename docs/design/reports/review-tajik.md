# Tajik copy review

By the Tajik copy editor, review board. I am not a native speaker. Every change
carries a confidence: **sure** (grammar or meaning is wrong by rules I can
name), **likely** (I would change it before showing it), **ask** (a speaker
decides). The 25 most visible doubts are in [`tajik-questions.md`](tajik-questions.md).

## What was read and how

- All 653 table entries that have Tajik, beside the Russian: kit, Arrival,
  Conversations, People, You, and the specimen page. Also the sample messages,
  names, posts and channel texts in `data/world.js`,
  `conversations/0-shared.js`, `people/0-base.js`, `people/a-make.js`,
  `conversations/b-chat.js`.
- Every screen and state drawn in Tajik at 360 and 320, day, Android, and
  looked at. Walked by hand at 320: hold to record, row menu of a channel into
  the leave dialog and its snack, calls, a person's page, the family group.
- Every replacement below that sits on a screen was put into a copy of the
  prototype and drawn again at 360 and 320. What wraps is listed under Fit.
- Not tested: iOS widths, larger text sizes with the new words, night theme,
  a speaker's ear.

## Verdict

Readable, polite, and mostly real Tajik: six special letters right throughout,
no noun left in the plural after a number, «шумо» with its verb everywhere,
no live button in the imperative. Not ready for a Tajik reader because the
departments wrote four dialects of one interface (two words for Save, two for
Copy, three phrases for Find someone, two orders for the words on a button), and in a
dozen places the sentence is Russian underneath.

## One rule for buttons

**Infinitive, never imperative, verb last, the thing first.** «Сӯҳбатро нест
кардан», «Пайвандро фиристодан», «Аз гурӯҳ баромадан».

- «-ро» only on a thing already named or on screen. Someone not yet chosen has
  none: «Одам ёфтан», «Одам илова кардан», «Акс илова кардан».
- A bare noun is not a button: not «Такрор», «Бекор», «Тамом», «Идома».
- Titles of pages stay nouns: «Таҳрири паём», «Гурӯҳи нав».
- A disabled button that tells you what is missing may be an instruction:
  «Чизеро интихоб кунед». It is not a verb you can press.
- Questions in dialogs use the person: «Аз «Оила» мебароед?», «Паёмро нест
  мекунед?», not the passive «нест карда шавад?».

From memory only, not looked up: Tajik Firefox and Tajik Windows write
infinitives on buttons and never the imperative. When there is an object they
often use the other order, «Кушодани …». I still choose object first. About
forty labels in Conversations and People already have it and about twenty in
Arrival and You do not, it is the order of a spoken sentence, and it starts
with the word that differs. Question 10 asks a speaker to confirm. If the
answer is the other order, all of them move, not half.

## Two words for one thing

| Thing | Now | Keep |
| --- | --- | --- |
| Save | нигоҳ доштан (Arrival, You), захира кардан (People, Conversations, «Захирашуда») | захира кардан |
| Copy | нусха бардоштан (Conversations), нусха гирифтан, нусха шуд (People) | нусха бардоштан, with «аз» |
| Find someone | Ҷустуҷӯи одам, Одамеро ёфтан, Одамро ёфтан, Ёфтани одамон, Бо @ном ёфтан | Одам ёфтан; «Бо @ном ёфтан» stays |
| Leave a channel | Аз канал баромадан (row menu), Обунаро бекор кардан (the dialog it opens) | Аз канал баромадан |
| When the network is back | вақте пайдо шавад, баъди пайвастшавӣ, баробари пайдо шудани алоқа | вақте (алоқа) пайдо шавад |
| Try again | боз, аз нав, бори дигар | аз нав кӯшиш кунед |
| Later | баъдтар, дертар | баъдтар |
| Email letter | нома (Arrival), мактуб (You, specimen) | нома, until question 19 is answered |
| Address | суроға (Arrival), нишонӣ (You) | суроға |
| Now, from now on | акнун (People, You), ҳоло (Conversations) | акнун for «теперь», ҳоло for «сейчас» |
| Cannot be brought back | баргардондан, баргардонидан | баргардондан |
| Spelling after a vowel | ҷойи, тӯйи, and рӯи | -йи |

«Рамз» for six digits and «код» for a QR picture are two things. Leave them.

## What the managers doubted

- **«намегузаронад»**: agree. It is «conducts» or «carries across». Use «иҷозат намедиҳад», which the text under it already does.
- **«Манъшудагон»**: agree, and so is «Манъ кардан» on a person. Forming the plural with -гон is correct; the word is the doubt: «the forbidden». Ask (17, 18). Leave until answered: it is understandable.
- **«Такрор»**: agree, a noun. «Аз нав кӯшиш кардан».
- **«1 соат пеш»**: correct. The number takes the singular and «пеш» follows. Only the missing verb is a problem, next line.
- **«дирӯз, он ҷо 15:07»**: agree, it can be read as «yesterday at 15:07, there». «буд» closes the first half: «дирӯз буд, он ҷо 15:07».
- **«Аз шумо / Ба шумо» in Calls**: agree. «Занг задед / Занг заданд» is the same length and the verb ending says who.
- **The seen line without «дар шабака»**: fine without it once «буд» is there. «{n} дақиқа пеш дар шабака буд» would take two lines in every header.

## Fit

With all changes in place, at 360 only three things take two lines that did
not: the viewer's «Ба дигарон фиристодан» (half-width button; use «Фиристодан»
there), the leave-channel title (three lines before, two now) and the
notifications title (two before, two now). At 320 also the header line «1 соат
пеш буд, он ҷо 23:40», which breaks cleanly before «он ҷо», the retry line
under a failed message, and the record hint. No text is cut.
«Акс интихоб кардан» did break at 320 beside the picture, so
the table has «Акс гузоштан».

## Sample people

Good, and worth protecting: «Ба ту ҳам мефиристодам, агар мерасид», «Нонатро
хӯрдӣ?», «Картошка дорем, пиёз гиред», «Гирифтам, медарояд». People mix Tajik
and Russian the way people do. Do not correct «оча», «дорем», «пагоҳӣ» or the
Russian words on the building site. Four texts need work:

| Where | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- |
| `data/world.js:62` and `:68` | Кӯчаҳое, ки дахл доранд | Дар ин кӯчаҳо об намешавад | likely | «streets that have a relation»: Russian «которых касается» with the «this» missing. Third row of the chat list |
| `screens/people/0-base.js:21` | Дастурҳо, ки оча менавишт | Дастурҳое, ки оча менавишт | sure | a noun before «ки» that defines it takes «-е»; «Кӯчаҳое, ки» and «Коде, ки» are right elsewhere |
| `screens/people/0-base.js:19` | Об-ҳаво, Суғд | Обу ҳаво, Суғд | likely | the usual spelling of «weather» |
| `data/world.js:73`, `screens/conversations/0-shared.js:97` | аксҳои солҳои мактабро | аксҳои солҳои мактабиро | ask | «school years»; a message, so either may pass |

## The table

### `kit/kit.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 127 | `kit.cancel` | Отмена | Бекор | Бекор кардан | likely | «бекор» alone is an adjective: idle, for nothing |
| 129 | `kit.retry` | Повторить | Такрор | Аз нав кӯшиш кардан | likely | a noun, «repetition»; the errors next to it say «кӯшиш кунед» |
| 136 | `kit.record` | Записать голосовое | Сабти овоз | Паёми овозӣ сабт кардан | likely | same action as people.call.record; screen reader only |
| 139 | `kit.download` | Скачать, {size} | Боргирӣ, {size} | Боргирӣ кардан, {size} | likely | screen reader only; noun where the others are verbs |
| 150 | `kit.seen.min` | в сети {n} мин назад | {n} дақиқа пеш | {n} дақиқа пеш буд | likely | the verb closes the clause before the clock |
| 151 | `kit.seen.hour` | в сети {n} ч назад | {n} соат пеш | {n} соат пеш буд | likely | same |
| 152 | `kit.seen.yesterday` | в сети вчера | дирӯз | дирӯз буд | likely | same |
| 153 | `kit.seen.week` | в сети на этой неделе | ҳамин ҳафта | ҳамин ҳафта буд | likely | same |

### `screens/arrival/a-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 14 | `arrival.address.submit` | Получить код | Гирифтани рамз | Рамз гирифтан | likely | button order |
| 23 | `arrival.address.error.failed` | Письмо не ушло. Попробуйте ещё раз через минуту. | Нома нарафт. Баъди як дақиқа боз кӯшиш кунед. | Нома нарафт. Баъди як дақиқа аз нав кӯшиш кунед. | likely | one phrase for try again |
| 27 | `arrival.code.change` | Изменить адрес | Иваз кардани суроға | Суроғаро иваз кардан | likely | button order; screen reader only |
| 32 | `arrival.code.again` | Прислать новый код | Фиристодани рамзи нав | Рамзи нав гирифтан | likely | button order, and the same verb as the first button |
| 50 | `arrival.invite.error.used` | Этот код уже использовали. Попросите новый. | Ин рамзро аллакай истифода бурдаанд. Рамзи нав пурсед. | Аз ин рамз аллакай истифода бурдаанд. Рамзи нав пурсед. | sure | «истифода бурдан» takes «аз», not «-ро» |

### `screens/arrival/b-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 4 | `arrival.name.photo` | Добавить фото | Илова кардани акс | Акс илова кардан | likely | button order |
| 6 | `arrival.name.photo.other` | Выбрать другое фото | Интихоби акси дигар | Акси дигар интихоб кардан | likely | button order |
| 7 | `arrival.name.photo.remove` | Убрать фото | Нест кардани акс | Аксро нест кардан | likely | button order |
| 13 | `arrival.name.submit` | Сохранить | Нигоҳ доштан | Захира кардан | likely | one word for Save |
| 14 | `arrival.name.saving` | Сохраняем | Нигоҳ медорем | Захира мекунем | likely | one word for Save |
| 20 | `arrival.restoring.open` | Открыть эти чаты | Кушодани ин сӯҳбатҳо | Ин сӯҳбатҳоро кушодан | likely | button order |
| 25 | `arrival.first.find` | Найти человека | Ҷустуҷӯи одам | Одам ёфтан | likely | one phrase for Find someone |
| 32 | `arrival.notifications.allow` | Включить уведомления | Фаъол кардани огоҳиномаҳо | Огоҳиномаҳоро фаъол кардан | likely | button order |
| 35 | `arrival.ended.title` | Вход на этом телефоне закрыт | Вуруд дар ин телефон баста шуд | Дар ин телефон аз ҳисоб бароварда шудед | ask | «вуруд баста шуд» can read as: you may not come in |

### `screens/conversations/0-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 16 | `conversations.archived` | Теперь в архиве, в начале списка | Ҳоло дар бойгонӣ, дар аввали рӯйхат | Акнун дар бойгонӣ, дар аввали рӯйхат | likely | «ҳоло» is «at the moment»; the other departments say «акнун» |
| 47 | `conversations.pin` | Закрепить вверху | Дар боло часпондан | Дар болои рӯйхат мондан | ask | «часпондан» is to glue |
| 51 | `conversations.mark_read` | Отметить прочитанным | Чун хондашуда қайд кардан | Ҳамчун хондашуда қайд кардан | likely | «чун» alone reads as because or when |
| 56 | `conversations.delete_chat_q` | Удалить чат? | Сӯҳбат нест карда шавад? | Сӯҳбатро нест мекунед? | likely | people and you ask «…мекунед?» |
| 69 | `conversations.find_person` | Найти человека | Одамеро ёфтан | Одам ёфтан | likely | one phrase for Find someone |
| 80 | `conversations.forward` | Переслать | Бозфиристодан | Ба дигарон фиристодан | ask | «боз» is «again» |
| 81 | `conversations.forwarded` | Переслано | Бозфиристода | Фиристандаи аслӣ | ask | same |
| 83 | `conversations.choose_whom` | Выберите, кому | Интихоб кунед, ба кӣ | Сӯҳбатро интихоб кунед | likely | Russian word order with its comma |
| 110 | `conversations.waits_network` | Уйдёт, когда появится связь | Баробари пайдо шудани алоқа меравад | Вақте алоқа пайдо шавад, меравад | likely | the sentence the other screens use |
| 111 | `conversations.no_download` | Нет связи. Скачать можно позже. | Алоқа нест. Дертар боргирӣ кунед. | Алоқа нест. Баъдтар боргирӣ кунед. | likely | arrival says «баъдтар» |
| 112 | `conversations.no_call` | Нет связи. Позвонить можно позже. | Алоқа нест. Дертар занг занед. | Алоқа нест. Баъдтар занг занед. | likely | same |
| 117 | `conversations.slide_cancel` | Влево, чтобы отменить | Барои бекор ба чап кашед | Ба чап кашед, бекор мешавад | likely | «барои бекор» is not a phrase (that part is sure) |
| 127 | `conversations.delete_q` | Удалить сообщение? | Паём нест карда шавад? | Паёмро нест мекунед? | likely | same |
| 140 | `conversations.size_full` | Без сжатия, {size} | Бе фишурдан, {size} | Бо сифати аслӣ, {size} | likely | «without squeezing» does not say what you get |

### `screens/people/0-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 21 | `people.copy_link` | Скопировать ссылку | Пайвандро нусха гирифтан | Аз пайванд нусха бардоштан | likely | «нусха» takes «аз»; conversations says «бардоштан» |
| 22 | `people.link_copied` | Ссылка скопирована | Пайванд нусха шуд | Нусха бардошта шуд | likely | same words as conversations.copied |
| 28 | `people.new.find` | Найти человека | Ҷустуҷӯи одам | Одам ёфтан | likely | one phrase; screen reader only |
| 33 | `people.new.invite` | Пригласить нового человека | Даъват кардани каси нав | Одами нав даъват кардан | likely | button order; conversations says «одам», not «кас» |
| 38 | `people.new.stranger` | Вы ещё не переписывались | Ҳанӯз бо ҳам нанавиштаед | Ҳанӯз ба ҳамдигар нанавиштаед | sure | «write with»; conversations.new_title has it right |
| 41 | `people.new.first` | Здесь появятся люди, с которыми вы переписываетесь или состоите в одной группе. | Ин ҷо онҳое пайдо мешаванд, ки бо онҳо менависед ё дар як гурӯҳед. | Ин ҷо касоне пайдо мешаванд, ки ба онҳо менависед ё бо онҳо дар як гурӯҳед. | sure | you write to people: «ба», not «бо» |
| 45 | `people.new.none_handle_body` | Проверьте буквы: @имя пишут латиницей, от 5 знаков. | Ҳарфҳоро санҷед: @ном бо ҳарфҳои лотинӣ, аз 5 аломат зиёд. | Ҳарфҳоро санҷед: @ном бо ҳарфҳои лотинӣ, на камтар аз 5 аломат. | sure | the text says more than 5, the rule is at least 5 |
| 46 | `people.new.offline` | Нет связи. Пишите тем, кто в списке: дойдёт, когда связь появится. | Алоқа нест. Ба онҳое, ки дар рӯйхатанд, нависед: баъди пайвастшавӣ мерасад. | Алоқа нест. Ба онҳое, ки дар рӯйхатанд, нависед: вақте алоқа пайдо шавад, мерасад. | likely | «пайвастшавӣ» is office language; everywhere else «вақте пайдо шавад» |
| 47 | `people.new.offline_handle` | @{handle} найдём, когда появится связь. | @{handle}-ро баъди пайвастшавӣ меҷӯем. | Вақте алоқа пайдо шавад, @{handle}-ро меҷӯем. | likely | same |
| 51 | `people.scan.other` | Это посторонний код. Нужен тот, что показан в профиле, группе или канале. | Ин коди дигар аст. Коде лозим, ки дар профил, гурӯҳ ё канал нишон дода мешавад. | Ин QR-коди Сакина нест. Коде лозим, ки дар профил, гурӯҳ ё канал нишон дода мешавад. | likely | now says only «this is another code» |
| 62 | `people.person.shared` | Общие группы | Гурӯҳҳои умумӣ | Гурӯҳҳои муштарак | likely | «умумӣ» is general or public |
| 63 | `people.person.no_shared` | Общих групп нет. | Гурӯҳи умумӣ нест. | Гурӯҳи муштарак нест. | likely | same |
| 79 | `people.room.add` | Добавить людей | Одамонро илова кардан | Одам илова кардан | likely | «-ро» on people not yet named |
| 93 | `people.room.unsubscribe` | Отписаться | Обунаро бекор кардан | Аз канал баромадан | sure | two buttons with «бекор» in one dialog |
| 100 | `people.add.later` | Можно никого не выбирать и потом отправить ссылку. | Метавонед касеро интихоб накунед ва баъд пайванд фиристед. | Касеро интихоб накунед ҳам мешавад: баъд пайванд мефиристед. | ask | «you can not choose anyone» |
| 101 | `people.add.next` | Дальше | Идома | Идома додан | likely | noun «continuation» |
| 118 | `people.make.offline` | Нет связи. Создать получится, когда она появится. | Алоқа нест. Баъди пайвастшавӣ сохтан мумкин мешавад. | Алоқа нест. Вақте пайдо шавад, сохтан мумкин мешавад. | likely | as above |
| 124 | `people.channel.about_hint` | Одна фраза. По ней решают, подписаться ли. | Як ҷумла. Аз рӯи он обуна мешаванд. | Як ҷумла. Аз рӯйи он обуна мешаванд. | likely | spelling: the app writes «ҷойи», «тӯйи» |
| 129 | `people.channel.link_offline` | Проверим ссылку, когда появится связь. | Пайвандро баъди пайвастшавӣ месанҷем. | Вақте алоқа пайдо шавад, пайвандро месанҷем. | likely | as above |
| 132 | `people.channel.link_short` | Нужно от 5 знаков: латинские буквы, цифры и _, сначала буква. | Аз 5 аломат: ҳарфҳои лотинӣ, рақамҳо ва _, аввал ҳарф. | На камтар аз 5 аломат лозим: ҳарфҳои лотинӣ, рақамҳо ва _. Аввалаш ҳарф. | likely | «from 5 characters» in Russian order is not a sentence |
| 153 | `people.leave.channel_title` | Отписаться от «{name}»? | Обунаи «{name}»-ро бекор мекунед? | Аз канали «{name}» мебароед? | likely | same |
| 157 | `people.leave.delete_body` | Он исчезнет у всех, кто подписан, вместе с записями. Вернуть его нельзя. | Канал бо ҳамаи навиштаҳояш аз ҳамаи обуначиён нест мешавад. Баргардонидан намешавад. | Канал бо ҳамаи навиштаҳояш барои ҳамаи обуначиён нест мешавад. Онро баргардондан мумкин намешавад. | likely | «аз ҳамаи обуначиён» is Russian «у всех» |
| 164 | `people.leave.unsubscribed` | Вы отписались от «{name}» | Обунаи «{name}» бекор шуд | Шумо аз «{name}» баромадед | likely | same as people.leave.left |
| 167 | `people.calls.out` | Вы звонили, {min} мин | Аз шумо, {min} дақ | Занг задед, {min}\u00a0дақ | likely | «From you, 12 min» |
| 168 | `people.calls.in` | Вам звонили, {min} мин | Ба шумо, {min} дақ | Занг заданд, {min}\u00a0дақ | likely | «To you, 12 min» |
| 175 | `people.calls.empty_do` | Выбрать человека | Одамро интихоб кардан | Одам интихоб кардан | likely | «-ро» on someone not yet chosen |
| 183 | `people.call.end` | Завершить | Тамом | Тамом кардан | likely | noun or adjective «finished» on the red button |
| 189 | `people.call.weak_do` | Завершить и записать голосовое | Тамом карда, паёми овозӣ сабт кардан | Тамом карда, овоз сабт кардан | likely | two lines with «кардан» alone on the second |
| 206 | `people.explore.none_body` | Попробуйте слово короче. Здесь только каналы, людей ищут отдельно. | Калимаи кӯтоҳтарро санҷед. Ин ҷо танҳо каналҳоянд, одамонро ҷудо меҷӯянд. | Калимаи кӯтоҳтар нависед. Ин ҷо танҳо каналҳоянд, одамонро ҷудо меҷӯянд. | likely | «санҷед» means check everywhere else |
| 207 | `people.explore.none_do` | Найти человека | Одамро ёфтан | Одам ёфтан | likely | one phrase for Find someone |
| 213 | `people.channel.offline` | Нет связи. Записи загрузятся, когда она появится. | Алоқа нест. Навиштаҳо баъди пайвастшавӣ пайдо мешаванд. | Алоқа нест. Вақте пайдо шавад, навиштаҳо меоянд. | likely | as above |

### `screens/you/a-0-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 16 | `you.sign_out` | Выйти из аккаунта | Баромадан аз ҳисоб | Аз ҳисоб баромадан | likely | Russian word order; «Аз гурӯҳ баромадан» is right |
| 17 | `you.username` | Имя пользователя | Номи корбарӣ | Номи корбар | ask | both exist |
| 23 | `you.save` | Сохранить | Нигоҳ доштан | Захира кардан | likely | one word for Save |
| 29 | `you.profile.add_name` | Добавить имя | Навиштани ном | Ном навиштан | likely | button order |
| 32 | `you.edit.pick` | Выбрать фото | Интихоби акс | Акс гузоштан | likely | button order; «Акс интихоб кардан» breaks into two lines at 320 |
| 34 | `you.edit.remove` | Убрать фото | Нест кардани акс | Аксро нест кардан | likely | button order |
| 41 | `you.edit.saving` | Сохраняется | Нигоҳ дошта мешавад | Захира мешавад | likely | one word for Save |
| 42 | `you.edit.failed` | Не сохранилось: нет связи. Нажмите ещё раз, когда она появится. | Нигоҳ дошта нашуд: алоқа нест. Вақте пайдо шавад, бори дигар пахш кунед. | Захира нашуд: алоқа нест. Вақте пайдо шавад, аз нав пахш кунед. | likely | one word for Save |
| 43 | `you.edit.unsaved` | Изменения не сохранены | Тағйирот нигоҳ дошта нашуд | Тағйирот захира нашуд | likely | one word for Save |
| 59 | `you.qr.share` | Отправить ссылку | Фиристодани пайванд | Пайвандро фиристодан | sure | the same button on people/invite |
| 77 | `you.out.open` | Открыть чат | Кушодани сӯҳбат | Сӯҳбатро кушодан | likely | button order |

### `screens/you/b-0-words.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 13 | `you.no_limit` | Без лимита | Бе ҳад | Номаҳдуд | ask | written together, «беҳад» means extremely |
| 17 | `you.data.over` | Лимит на декабрь закончился. Писать и открывать касанием можно как раньше. | Ҳадди декабр тамом шуд. Навиштан ва бо ламс кушодан мисли пештара мумкин. | Ҳадди декабр тамом шуд. Навиштан ва бо пахш кушодан мисли пештара мумкин. | likely | «ламс» is feeling by touch; the app says «пахш кунед» |
| 39 | `you.storage.free` | Освободить {size} | Холӣ кардани {size} | {size} холӣ кардан | likely | button order; then «{size} холӣ мешавад», «{size} холӣ шуд» |
| 44 | `you.keep.foot` | Когда места не хватит, первым уйдёт самое старое. | Вақте ҷой намемонад, аввал чизҳои кӯҳнатарин тоза мешаванд. | Вақте ҷой намонад, аввал чизҳои кӯҳнатарин тоза мешаванд. | likely | future condition |
| 46 | `you.notify.show` | Показывать уведомления | Нишон додани огоҳиномаҳо | Огоҳиномаҳоро нишон додан | likely | button order |
| 59 | `you.notify.denied_title` | Телефон не пропускает уведомления | Телефон огоҳиномаҳоро намегузаронад | Телефон ба огоҳиномаҳо иҷозат намедиҳад | likely | «does not conduct», as of wire; the body already says «иҷозат» |
| 68 | `you.privacy.seen_foot` | Кто не видит вас, того не видите и вы. | Кӣ шуморо намебинад, шумо ҳам ӯро намебинед. | Ҳар кӣ шуморо намебинад, шумо ҳам ӯро намебинед. | likely | «кӣ» alone asks a question; the rest of the app has «ҳар кӣ» |
| 73 | `you.privacy.clock_sub` | Если выключить, не будет видно, что у вас ночь | Агар хомӯш кунед, намебинанд, ки назди шумо шаб аст | Агар хомӯш кунед, намебинанд, ки дар ҷойи шумо шаб аст | likely | «назди шумо» is beside you, from «у вас» |
| 75 | `you.blocked` | Заблокированные | Манъшудагон | Рӯйхати сиёҳ | ask | «the forbidden ones» |
| 83 | `you.devices.foot` | Город примерный: его определяют по сети. | Шаҳр тахминӣ аст: аз рӯи шабака муайян мешавад. | Шаҳр тахминӣ аст: аз рӯйи шабака муайян мешавад. | likely | spelling |
| 84 | `you.devices.others` | Выйти на всех остальных | Баромадан аз ҳамаи дигарон | Аз дастгоҳҳои дигар баромадан | sure | «дигарон» is other people |
| 87 | `you.device.all` | Все остальные | Ҳамаи дигарон | Дастгоҳҳои дигар | sure | same |
| 91 | `you.device.end` | Выйти на этом устройстве | Баромадан аз ин дастгоҳ | Аз ин дастгоҳ баромадан | likely | Russian word order |
| 92 | `you.device.end_all` | Выйти на всех | Баромадан аз ҳама | Аз ҳамааш баромадан | likely | «аз ҳама» is from everybody |
| 97 | `you.about.meaning` | Сакина значит «спокойствие». Знак наверху: чорхона, окно в крыше памирского дома. | Сакина яъне оромӣ. Нишони боло чорхона аст, равзанаи боми хонаи помирӣ. | Сакина маънои оромӣ дорад. Нишони боло чорхона аст, равзанаи боми хонаи помирӣ. | likely | Russian «значит» without a verb |
| 99 | `you.about.who_a` | Ещё не написано. Здесь будут имена тех, кто отвечает за приложение, и адрес для писем. | Ҳанӯз навишта нашудааст. Дар ин ҷо номи масъулони барнома ва нишонӣ барои мактуб меояд. | Ҳанӯз навишта нашудааст. Дар ин ҷо номи масъулони барнома ва суроға барои нома меояд. | likely | «суроға» and «нома» are the words of signing in |

### `screens/systems/specimen.js`

| Line | Key | Russian | Now | Change to | Confidence | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 24 | `sys.code` | Код из письма | Рамз аз мактуб | Рамз аз нома | likely | same words as arrival.code.title |
| 42 | `sys.delete_body` | Переписка исчезнет с этого телефона. Вернуть её будет нельзя. | Паёмҳо аз ин телефон нест мешаванд. Онҳоро баргардонда намешавад. | Паёмҳо аз ин телефон нест мешаванд. Онҳоро баргардондан мумкин намешавад. | sure | wrong verb form |
| 53 | `sys.empty_title` | Здесь будут ваши чаты | Сӯҳбатҳои шумо дар ин ҷо мешаванд | Сӯҳбатҳоятон дар ин ҷо пайдо мешаванд | sure | unfinished sentence; the real screens have it right |

## For the build in Flutter

`apps/mobile/lib/src/l10n.dart` uses other words for the same things: «шабака»
for a channel, «мудир» for an admin, «сурат» for a photo, «Баромад» for sign
out, and also «Бекор», «Такрор», «Идома». In the prototype «шабака» is the
network, as in «дар шабака». Nothing to change now; when the screens are built
the prototype's words replace those, not the reverse, or «дар шабака» will read
as «in the channel».
