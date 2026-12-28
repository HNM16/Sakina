/// The words of the demo's own page, read with `L10n.pick`. Chat names stand in
/// quotes and as they are written in the list.
const demoWords = <String, Map<String, String>>{
  'title': {
    'ru': 'Пробная версия',
    'tg': 'Версияи санҷишӣ',
    'en': 'Trial version',
  },
  'about': {
    'ru': 'Это не настоящая Сакина. Люди и сообщения здесь выдуманы, '
        'ничего никуда не отправляется и никто этого не увидит.',
    'tg': 'Ин Сакинаи ҳақиқӣ нест. Одамону паёмҳои ин ҷо хаёлианд, '
        'ҳеҷ чиз ба ҷое фиристода намешавад ва касе инро намебинад.',
    'en': 'This is not the real Sakina. The people and messages here are '
        'made up, nothing is sent anywhere, and no one will see it.',
  },
  'sign_in': {
    'ru': 'Чтобы войти, подойдёт любой адрес почты. Код: 111111.',
    'tg': 'Барои даромадан ҳар гуна суроғаи почта мешавад. Рамз: 111111.',
    'en': 'Any email address will sign you in. The code is 111111.',
  },
  'sign_in_new': {
    'ru': 'Чтобы войти как новый человек, введите new@example.com. '
        'Код приглашения: TEST2345.',
    'tg': 'Барои даромадан ҳамчун одами нав new@example.com-ро нависед. '
        'Рамзи даъват: TEST2345.',
    'en': 'To sign in as somebody new, type new@example.com. '
        'The invite code is TEST2345.',
  },
  'try_answer': {
    'ru': 'Напишите в чат «Оча»: вам ответят.',
    'tg': 'Ба сӯҳбати «Оча» нависед: ӯ ҷавоб медиҳад.',
    'en': 'Write to “Оча” and she will answer.',
  },
  'try_again': {
    'ru': 'Напишите в чат «Умед Каримов»: первое сообщение не уйдёт, '
        'отправьте его ещё раз.',
    'tg': 'Ба сӯҳбати «Умед Каримов» нависед: паёми аввал намеравад, '
        'онро аз нав фиристед.',
    'en': 'Write to “Умед Каримов”: the first message will not go through, '
        'so send it again.',
  },
  'try_slow': {
    'ru': 'Откройте чат «Бригада Химки»: там медленная связь.',
    'tg': 'Сӯҳбати «Бригада Химки»-ро кушоед: он ҷо алоқа суст аст.',
    'en': 'Open “Бригада Химки”, where the connection is slow.',
  },
  'try_frames': {
    'ru': 'Три полоски внизу, рядом с «Профиль», показывают, как плавно '
        'двигаются экраны на этом телефоне.',
    'tg': 'Се хатча дар поён, назди «Профил», нишон медиҳанд, ки экранҳо дар '
        'ин телефон то чӣ андоза равон ҳаракат мекунанд.',
    'en': 'Three small bars at the bottom, next to “Profile”, show how smoothly '
        'screens move on this phone.',
  },
  'frames': {
    'ru': 'Плавность',
    'tg': 'Равонии ҳаракат',
    'en': 'Smoothness',
  },
  'frames_screen': {
    'ru': 'Экран обновляется {n} раз в секунду',
    'tg': 'Экран дар як сония {n} бор нав мешавад',
    'en': 'The screen refreshes {n} times a second',
  },
  'frames_open': {
    'ru': 'Открыть чат',
    'tg': 'Кушодани сӯҳбат',
    'en': 'Open a chat',
  },
  'frames_back': {
    'ru': 'Вернуться пальцем от левого края',
    'tg': 'Бо ангушт аз канори чап баргаштан',
    'en': 'Swipe back from the left edge',
  },
  'frames_sections': {
    'ru': 'Перейти из чатов в профиль и обратно',
    'tg': 'Аз сӯҳбатҳо ба профил ва бозгашт',
    'en': 'Go from chats to profile and back',
  },
  'frames_sheet': {
    'ru': 'Нажать на скрепку в чате',
    'tg': 'Дар сӯҳбат гираро пахш кардан',
    'en': 'Tap the paperclip in a chat',
  },
  'frames_scroll': {
    'ru': 'Пролистать чат «Проверка прокрутки»',
    'tg': 'Сӯҳбати «Проверка прокрутки»-ро варақ задан',
    'en': 'Scroll the chat “Проверка прокрутки”',
  },
  'frames_none': {
    'ru': 'Ещё не пробовали',
    'tg': 'Ҳанӯз санҷида нашудааст',
    'en': 'Not tried yet',
  },
  'frames_rate': {
    'ru': 'Кадров в секунду: {n}',
    'tg': 'Кадр дар як сония: {n}',
    'en': 'Frames a second: {n}',
  },
  'frames_missed': {
    'ru': 'Пропущено кадров: {missed} из {all}. Самая долгая пауза: {ms} мс',
    'tg': 'Кадрҳои гузаронидашуда: {missed} аз {all}. Таваққуфи дарозтарин: {ms} мс',
    'en': 'Frames missed: {missed} of {all}. Longest pause: {ms} ms',
  },
  'frames_then': {
    'ru': 'Сделайте каждое по три раза, вернитесь сюда и снимите экран.',
    'tg': 'Ҳар якеро се бор иҷро кунед, ба ин ҷо баргардед ва аз экран акс гиред.',
    'en': 'Do each of them three times, come back here and take a screenshot.',
  },
  'frames_again': {
    'ru': 'Считать заново',
    'tg': 'Аз нав ҳисоб кардан',
    'en': 'Count again',
  },
  'understood': {
    'ru': 'Понятно',
    'tg': 'Фаҳмидам',
    'en': 'Got it',
  },
};
