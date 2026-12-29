# Review: the Russian and English words

Reviewer: Russian copy editor. Finding prefix R.

## Verdict

The Russian is close to good and would not embarrass anyone. It is short, it uses «вы» everywhere,
it never declines a name and never guesses a gender in a verb. I would show it to the owner after the
fixes marked "fix" below. Most are one line each. The worst one is a menu row that says «Выйти из
канала» and then asks to delete the person's own channel.

## What I did

- Read every string in kit, arrival, conversations, people and you, in Russian and English
  (599 keys).
- Rendered all 178 screen states in Russian and in English at 360 by 780, night, Android. Looked at
  all Russian pictures. Read the English as text in place, and looked at two sheets of English pictures.
- Used the app: channel menu and its dialog, own channel created and then left, archive, block, forward
  to two chats, delete my message in a one to one chat, sign out with unsent messages in one and in two
  chats, unknown username, four typed email errors.
- Checked counted words for 1, 2, 5, 11, 21, 22, 101 and 111: `S.people.count` is right for all.
- Loaded the main replacements below into a private copy and looked at them at 320 by 640. All fit.

## What I did not do

- No native Tajik check. Tajik text is given only where the meaning of a key changes, and the Tajik
  reviewer decides.
- No day theme, no iOS, no large text for the replacements.
- Did not test with a real reader.

## Departments

- **Arrival: good.** The errors are the best writing in the app: «Код не подошёл. Сверьте его с
  письмом.» Only the "signed out" page is wrong in tone.
- **Conversations: good, with one wrong menu row.**
- **People: the most work.** A second name for the username, call lines that read as missed calls,
  leave questions without a noun.
- **You: good and honest,** but "by itself" and "on all the rest" were built word by word.
- **Systems: good.** One word differs («администраторы»).

## Changes that need code, not only words

1. `docs/design/app/screens/conversations/a-menu.js:35`. For a channel I own the row must say
   what happens. Replace the line with:
   `else if (e.kind === 'channel') rows.push(K.row({ leadIcon: e.owner === 'me' ? 'delete' : 'logout', title: c.t(e.owner === 'me' ? 'people.room.delete' : 'conversations.leave_channel'), go: \`people/leave?id=${id}&state=channel\`, danger: true }));`
2. `docs/design/app/screens/you/a-sign-out.js:19`. Replace `.join('», «')` with `.join(', ')`,
   together with the new `you.out.unsent_body`. In English two chats now read “Оча», «Оила”.
3. `docs/design/app/screens/conversations/b-chat.js:109` and `:112`, `a-send.js:70`, `b-photo.js:39`.
   Use `S.people.count(n, 'members')` and `S.people.count(n, 'subscribers')` in place of
   `conversations.members` and `conversations.subscribers`, then delete those two keys.
4. `docs/design/app/screens/arrival/b-first-list.js:52`. When someone is already in the list, leave out
   the body: `body: ids.length ? undefined : c.t('arrival.first.body')`. Under «Кому ещё напишете?» the
   line «Начните с того…» starts over. `K.empty` at `docs/design/app/kit/kit.js:655` must then skip the empty paragraph:
   `${body ? `<p class="t-body">${esc(body)}</p>` : ''}`.
5. `docs/design/app/data/world.js:20`. «Бригада, Химки» to «Бригада Химки». In a list of groups,
   «Оила, Бригада, Химки» reads as three groups. Search the screens for the old name after changing it.

## Replacements, line by line

"level" is what I think it is worth. Line numbers are from the files as I read them today.

### docs/design/app/screens/conversations/0-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 16 | `conversations.archived` | ru | Теперь в архиве, в начале списка | Убрано в архив вверху списка | fix |
| 55 | `conversations.leave_channel` | ru | Выйти из канала | Отписаться от канала | fix |
| 55 | `conversations.leave_channel` | en | Leave the channel | Unsubscribe | fix |
| 55 | `conversations.leave_channel` | tg | Аз канал баромадан | Обунаро бекор кардан | fix |
| 65 | `conversations.none_title` | ru | «{q}» не нашлось | По запросу «{q}» ничего не нашлось | fix |
| 83 | `conversations.choose_whom` | ru | Выберите, кому | Выберите чат | polish |
| 107 | `conversations.new_common` | ru | Вы оба в группе «{room}». | Общая группа: «{room}» | fix |
| 107 | `conversations.new_common` | en | You are both in “{room}”. | You are both in the group “{room}”. | polish |
| 130 | `conversations.delete_both` | ru | Удалить у обоих | Удалить у всех | fix |

### docs/design/app/kit/kit.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 150 | `kit.seen.min` | en | online {n} min ago | last seen {n} min ago | polish |
| 151 | `kit.seen.hour` | en | online {n} h ago | last seen {n} h ago | polish |
| 152 | `kit.seen.yesterday` | en | online yesterday | last seen yesterday | polish |
| 153 | `kit.seen.week` | en | online this week | last seen this week | polish |
| 165 | `kit.readonly` | ru | Писать могут только администраторы | Писать могут только админы | polish |

### docs/design/app/screens/people/0-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 37 | `people.new.exact` | ru | С именем @{handle} | Имя пользователя @{handle} | fix |
| 37 | `people.new.exact` | en | With the name @{handle} | Username @{handle} | polish |
| 43 | `people.new.none_body` | ru | Других людей находят только по точному @имени или QR-коду. Поэтому и вас не найдёт кто попало. | Остальных находят по имени пользователя, например @umed_k, или по QR-коду. По обычному имени вас чужие не найдут. | fix |
| 43 | `people.new.none_body` | en | Other people are found only by their exact @name or QR code. That is why not just anyone can find you. | Everyone else is found by username, for example @umed_k, or by QR code. Strangers cannot find you by your name. | polish |
| 44 | `people.new.none_handle_title` | ru | Имени @{handle} нет | Имени @{handle} нет в Сакине | fix |
| 45 | `people.new.none_handle_body` | ru | Проверьте буквы: @имя пишут латиницей, от 5 знаков. | Проверьте буквы: имя пользователя пишут латиницей, от 5 знаков. | fix |
| 51 | `people.scan.other` | ru | Это посторонний код. Нужен тот, что показан в профиле, группе или канале. | Этот код не из Сакины. Нужен код человека, группы или канала. | fix |
| 51 | `people.scan.other` | en | This is some other code. It has to be one shown in a profile, group or channel. | This code is not from Sakina. You need the QR code of a person, group or channel. | polish |
| 54 | `people.scan.denied_body` | ru | Разрешите камеру в настройках телефона или найдите человека по @имени. | Разрешите доступ к камере в настройках телефона или найдите человека по имени. | fix |
| 56 | `people.scan.by_name` | ru | Найти по @имени | Найти человека | fix |
| 59 | `people.person.write` | en | Write | Message | polish |
| 68 | `people.person.blocked_snack` | ru | Больше не сможет вам писать | Человек заблокирован | polish |
| 90 | `people.room.add_all` | ru | Каждый может привести своих | Каждый может добавить знакомых | polish |
| 95 | `people.room.privacy` | ru | Кто подписан, видят только админы канала. | Список подписчиков видят только админы. | polish |
| 124 | `people.channel.about_hint` | en | One sentence. People decide by it. | One sentence. People read it before subscribing. | polish |
| 142 | `people.invite.code` | ru | Код, если спросят: {code} | Код приглашения: {code} | fix |
| 146 | `people.invite.replaced` | ru | Ссылка новая, старая не работает | Ссылка новая. Старая больше не работает. | polish |
| 146 | `people.invite.replaced` | en | New link made, the old one is dead | The link is new. The old one no longer works. | polish |
| 150 | `people.leave.group_title` | ru | Выйти из «{name}»? | Выйти из группы «{name}»? | fix |
| 153 | `people.leave.channel_title` | ru | Отписаться от «{name}»? | Отписаться от канала «{name}»? | fix |
| 157 | `people.leave.delete_body` | ru | Он исчезнет у всех, кто подписан, вместе с записями. Вернуть его нельзя. | Он исчезнет у всех подписчиков вместе с записями. Вернуть его будет нельзя. | polish |
| 159 | `people.leave.owner_title` | ru | Кому передать «{name}»? | Кому передать группу «{name}»? | fix |
| 160 | `people.leave.owner_body` | ru | Группе нужен владелец. Выберите его и выходите. | Группе нужен владелец. Выберите, кто им станет. | polish |
| 162 | `people.leave.alone_body` | ru | Кроме вас здесь никого. Группа и вся переписка исчезнут. | Кроме вас, здесь никого нет. Группа и вся переписка исчезнут. | polish |
| 163 | `people.leave.left` | ru | Вы вышли из «{name}» | Вы вышли из группы «{name}» | fix |
| 164 | `people.leave.unsubscribed` | ru | Вы отписались от «{name}» | Вы отписались от канала «{name}» | fix |
| 167 | `people.calls.out` | ru | Вы звонили, {min} мин | Исходящий, {min} мин | fix |
| 167 | `people.calls.out` | en | You called, {min} min | Outgoing, {min} min | polish |
| 168 | `people.calls.in` | ru | Вам звонили, {min} мин | Входящий, {min} мин | fix |
| 168 | `people.calls.in` | en | Called you, {min} min | Incoming, {min} min | polish |
| 174 | `people.calls.empty_body` | ru | Здесь будет видно, кому вы звонили и кого пропустили. | Здесь будет видно, кому вы звонили и чьи звонки пропустили. | fix |
| 174 | `people.calls.empty_body` | en | You will see here who you called and who you missed. | You will see here who you called and whose calls you missed. | polish |
| 202 | `people.explore.open` | en | Open channels | Public channels | polish |
| 205 | `people.explore.none_title` | ru | По слову «{q}» каналов нет | По запросу «{q}» каналов нет | fix |
| 206 | `people.explore.none_body` | en | Try a shorter word. Only channels are here; people are looked for separately. | Try a shorter word. Only channels are listed here. | polish |
| 208 | `people.explore.offline` | ru | Нет связи. Список за {time}, поиск пока не работает. | Нет связи. Список обновлён в {time}, поиск пока не работает. | fix |
| 224 | `people.join.offline_body` | ru | Без интернета приглашение не открыть. Ссылка никуда не денется. | Без интернета приглашение не открыть. Ссылка будет работать и позже. | polish |

### docs/design/app/screens/arrival/b-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 27 | `arrival.first.inviter` | ru | Вы здесь по приглашению | Вас пригласил этот человек | fix |
| 27 | `arrival.first.inviter` | en | You came with their invite | This person invited you | polish |
| 28 | `arrival.first.offline` | ru | Нет связи. Людей найдём, когда она появится. | Нет связи. Искать людей можно, когда она появится. | polish |
| 35 | `arrival.ended.title` | ru | Вход на этом телефоне закрыт | Этот телефон отключён от аккаунта | fix |
| 37 | `arrival.ended.idle` | ru | Сакину здесь не открывали 90 дней, поэтому вход закрылся. | Сакину здесь не открывали 90 дней, поэтому он отключился сам. | fix |

### docs/design/app/screens/arrival/a-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 22 | `arrival.address.error.refused` | en | We do not accept this mailbox. Use a different address. | We cannot send codes to this address. Use a different one. | polish |
| 38 | `arrival.code.error.device` | ru | На этом телефоне сегодня создали слишком много аккаунтов. Новый можно завтра. | На этом телефоне сегодня создали слишком много аккаунтов. Новый можно будет создать завтра. | polish |

### docs/design/app/screens/you/b-0-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 17 | `you.data.over` | ru | Лимит на декабрь закончился. Писать и открывать касанием можно как раньше. | Лимит на декабрь закончился. Писать можно как раньше. Фото и голосовые откроются, если на них нажать. | fix |
| 18 | `you.data.no_limit` | ru | Лимита нет, приложение просто считает. | Лимита нет. Мы только считаем расход. | polish |
| 25 | `you.auto` | ru | Что загружать само по мобильной сети? | Что загружается само по мобильной сети? | fix |
| 29 | `you.auto.foot` | ru | Столько это заняло бы с {date}. Видео и файлы сами не загружаются никогда. | Справа указано, сколько бы ушло с {date}. Видео и файлы сами не загружаются. | fix |
| 30 | `you.auto.foot_near` | ru | Осталось мало, поэтому приложение само выбрало «Ничего». {date} вернётся прежний ответ, а изменить его можно и сейчас. | Осталось мало, поэтому сейчас выбрано «Ничего». {date} вернётся ваш прежний выбор. Изменить можно и сейчас. | polish |
| 31 | `you.auto.foot_over` | ru | До {date} само ничего не загружается. Потом вернётся прежний ответ, а изменить его можно и сейчас. | До {date} само ничего не загружается. Потом вернётся ваш прежний выбор. Изменить можно и сейчас. | polish |
| 37 | `you.storage.ask` | en | What should go from this phone? | What should we remove from this phone? | polish |
| 43 | `you.keep` | ru | Хранить не больше | Сколько хранить | polish |
| 43 | `you.keep` | en | Keep no more than | How much to keep | polish |
| 84 | `you.devices.others` | ru | Выйти на всех остальных | Выйти на остальных устройствах | fix |
| 86 | `you.devices.only` | ru | Больше вы нигде не вошли. | Других устройств нет. | polish |
| 87 | `you.device.all` | ru | Все остальные | Остальные устройства | fix |
| 89 | `you.device.offline` | ru | Нет связи. Выйти здесь можно, когда она появится. | Нет связи. Выйти можно, когда она появится. | fix |
| 90 | `you.device.offline_all` | ru | Нет связи. Выйти на всех можно, когда она появится. | Нет связи. Выйти можно, когда она появится. | fix |
| 92 | `you.device.end_all` | ru | Выйти на всех | Выйти на этих устройствах | fix |
| 103 | `you.about.read_a` | ru | Участники чата. По дороге сообщения зашифрованы, но на сервере Сакина технически может их прочитать: сквозного шифрования пока нет. | Участники чата. По дороге сообщения зашифрованы, но Сакина технически может прочитать их на сервере: сквозного шифрования пока нет. | polish |
| 104 | `you.about.rules` | ru | Правила и политика приватности | Правила и политика конфиденциальности | polish |

### docs/design/app/screens/you/a-0-words.js

| line | key | lang | old | new | level |
| --- | --- | --- | --- | --- | --- |
| 41 | `you.edit.saving` | ru | Сохраняется | Сохраняем | polish |
| 48 | `you.username.taken` | ru | @{name} уже занято. Добавьте город или ремесло, например {try} | @{name} уже занято. Добавьте город или профессию, например {try} | polish |
| 76 | `you.out.unsent_body` | ru | Они в чате «{chat}». Если выйти сейчас, они пропадут. | Кому: {chat}. Если выйти сейчас, неотправленное пропадёт. | fix |
| 76 | `you.out.unsent_body` | en | They are in “{chat}”. If you sign out now, they are lost. | To: {chat}. If you sign out now, unsent messages are lost. | fix |
| 76 | `you.out.unsent_body` | tg | Онҳо дар сӯҳбати «{chat}» ҳастанд. Агар ҳозир бароед, гум мешаванд. | Ба кӣ: {chat}. Агар ҳозир бароед, паёмҳои нафиристода гум мешаванд. | fix |

## Looked at and left alone

- «Звонки слышно» (notifications): correct Russian.
- «Выйти на этом телефоне?» (sign out): differs from the row on purpose, and says that other devices stay.
- «Влево, чтобы отменить» (recording): short, clear beside the moving finger. A longer line wraps at 320.
- «Среди знакомых нет «Раҷаб»»: the quotes make it a search word, not a name in the wrong case.
- «Наверное, уже спят» (late): no gender, no name, right.
- «Выйти из группы «Синфи 11 «Б»»?»: two closing quotes in a row. It is the group's own name. Leave it.
- «Приватность» is a loan word but shorter than «Конфиденциальность». Fine for a settings row.

## Seen on the way, not a matter of words

- In a group where only admins may write, a member still gets the message field. The line
  `kit.readonly` exists but no product screen shows it. Try: set `people-write-brigada` to `admins`
  and open `conversations/chat?id=brigada`.
- Night starts at 22:00 and ends at 7:00 for the "it is late there" sheet, and is 23:00 to 6:00 in
  notifications.

## What must not be lost

- Errors that name the next step in the second sentence.
- No name is declined and no verb guesses a gender: «Умед Каримов теперь админ», «Сообщить, когда ответит Умед?».
- About says plainly that there is no end to end encryption yet.
- The megabyte lines: «До 1 января осталось 14 МБ. Это примерно 50 фото или 160 голосовых.»
