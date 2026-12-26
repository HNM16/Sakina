# What only the owner can decide

The prototype the owner is looking at: https://claude.ai/artifact/VTZTZyZoRDRyFnUrU2aajC
(private; republish `docs/design/sakina-prototype.html` to the same page, slug
`e6753937-5eeb-4f5c-b5ae-6ec71636760b`, after `node tools/design-lab/build.mjs --bundle`).

Asked now:

1. Is the design approved, and what should change. `apps/mobile` is not touched before this.
2. Does the first version people install have chats and profile only, or wait for calls and channels too.

Needed before anyone outside gets a build:

3. Is `sakina.tj` theirs. Every link and QR code uses it.
4. Who makes Sakina, an address for questions, and the country the servers are in. The About page and the
   closed-account page say these are still to come.
5. Who writes the rules and the privacy policy. We do not.
6. Google and Apple developer accounts: notifications and the shops need them.
7. Who reads reports about people and messages.

Chosen for them, to be confirmed when it is built:

8. Deleting an account: sent messages stay with the people who got them, owned groups pass to another member,
   owned channels go with their posts.
9. New members of a group can read what was written before they came.
10. Voice messages under 512 KB download by themselves on mobile internet; photos and videos do not.

Waiting for a Tajik speaker: `tajik-questions.md`, plus the doubtful phrases of the three senior checks below.

| Russian | Tajik now | Or |
| --- | --- | --- |
| Имя или @имя | Ном ё @ном | Ном ё @номи корбарӣ |
| Этот телефон отключён от аккаунта | Вуруд дар ин телефон баста шуд | Ин телефон аз ҳисоб бароварда шуд |
| Нужна новая Сакина | Сакинаи нав лозим | Версияи нави Сакина лозим аст |
| Обновить | Навсозӣ кардан | Нав кардан |
| Вас пригласил этот человек | Бо даъвати ӯ омадед | Шуморо ин кас даъват кард |
| Придумайте @имя, чтобы вас нашли | @ном интихоб кунед, то шуморо ёфта тавонанд | @ном гузоред, то шуморо ёбанд |
| Других устройств нет. | Дар ҷойи дигар ба ҳисоб надаромадаед. | Дастгоҳи дигар нест. |
| Пропущенных звонков: {n} | Зангҳои беҷавоб: {n} | Занги беҷавоб: {n} |
| Нет доступа к микрофону | Дастрасӣ ба микрофон нест | Ба микрофон иҷозат нест |
| Открыть настройки | Танзимотро кушодан | Кушодани танзимот |
| Влево, чтобы отменить | Ба чап кашед, бекор мешавад | Барои бекор кардан ба чап кашед |
| Переслать | Бозфиристодан | Фиристодан ба дигарон |
| Закрепить вверху | Дар боло часпондан | Дар боло мондан |
| Пожаловаться | Шикоят кардан | Хабар додан |
| Обманывают или просят деньги | Фиреб медиҳанд ё пул мепурсанд | Фиреб ё пул талаб мекунанд |
| Сначала завершите этот звонок | Аввал ин зангро тамом кунед | Аввал ин сӯҳбатро тамом кунед |
| Группе нужен владелец. Выберите, кто им станет. | Гурӯҳ бе соҳиб намешавад. Ӯро интихоб кунеду бароед. | Гурӯҳ бе соҳиб намешавад. Интихоб кунед, ки соҳиб кӣ мешавад. |
| Ссылка будет работать и позже. | Пайванд гум намешавад. | Пайванд баъд ҳам кор мекунад. |
