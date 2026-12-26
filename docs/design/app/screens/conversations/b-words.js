// The words the chat, its sheets and the video player gained after the review. Employee B.
// {by} and {who} are names in their plain form: a sentence is built so that none is declined,
// and no verb says whether a woman or a man did it.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    // a call, as a quiet line in the thread
    'conversations.call_missed': w('Пропущенный звонок', 'Занги беҷавоб', 'Missed call'),
    'conversations.call_missed_n': w('Пропущенных звонков: {n}', 'Зангҳои беҷавоб: {n}', 'Missed calls: {n}'),
    'conversations.call_in': w('Входящий звонок, {min}\u00a0мин', 'Занг заданд, {min}\u00a0дақ', 'Incoming call, {min}\u00a0min'),
    'conversations.call_out': w('Исходящий звонок, {min}\u00a0мин', 'Занг задед, {min}\u00a0дақ', 'Outgoing call, {min}\u00a0min'),
    'conversations.call_none': w('Звонок без ответа', 'Занг бе ҷавоб монд', 'Unanswered call'),
    'conversations.call_back': w('Перезвонить', 'Аз нав занг задан', 'Call back'),
    'conversations.call_started': w('Разговор начался', 'Гуфтугӯ оғоз шуд', 'The call has started'),

    // what happened in a group
    'conversations.sys_added': w('{by} добавляет в группу: {who}', '{by} {who}-ро ба гурӯҳ илова кард', '{by} added {who}'),
    'conversations.sys_i_added': w('Вы добавили в группу: {who}', 'Шумо {who}-ро ба гурӯҳ илова кардед', 'You added {who}'),
    'conversations.sys_added_many': w('Новых участников: {n}', 'Аъзои нав: {n}', '{n} new members'),
    'conversations.sys_added_me': w('{by} добавляет вас в группу', '{by} шуморо ба гурӯҳ илова кард', '{by} added you'),
    'conversations.sys_joined_me': w('Вы теперь в группе', 'Шумо акнун дар гурӯҳ ҳастед', 'You are now in the group'),
    'conversations.sys_left': w('{who} выходит из группы', '{who} аз гурӯҳ баромад', '{who} left the group'),
    'conversations.sys_left_me': w('Вы вышли из группы', 'Шумо аз гурӯҳ баромадед', 'You left the group'),
    'conversations.sys_removed': w('{who} больше не в группе', '{who} аз гурӯҳ бароварда шуд', '{who} was removed from the group'),
    'conversations.sys_removed_me': w('{by} убирает вас из группы', '{by} шуморо аз гурӯҳ баровард', '{by} removed you from the group'),
    'conversations.sys_renamed': w('Теперь группа называется «{title}»', 'Номи нави гурӯҳ: «{title}»', 'The group is now called “{title}”'),
    'conversations.removed_foot': w('Вы больше не в этой группе', 'Шумо дигар дар ин гурӯҳ нестед', 'You are no longer in this group'),

    // for a screen reader: whose message this one answers
    'conversations.said_reply': w('ответ на сообщение, {who}', 'ҷавоб ба паёми {who}', 'reply to {who}'),

    // a chat that was deleted and opened again
    'conversations.new_wiped': w('Здесь пока пусто', 'Дар ин ҷо ҳоло паёме нест', 'Nothing here yet'),

    // the microphone
    'conversations.no_mic_title': w('Нет доступа к микрофону', 'Дастрасӣ ба микрофон нест', 'No access to the microphone'),
    'conversations.no_mic_body': w('Разрешите микрофон в настройках телефона, чтобы записывать голосовые.', 'Барои сабти паёми овозӣ дар танзимоти телефон ба микрофон иҷозат диҳед.', 'Allow the microphone in your phone settings to record voice messages.'),
    'conversations.open_settings': w('Открыть настройки', 'Танзимотро кушодан', 'Open settings'),

    // too big, too long
    'conversations.too_big': w('Файл {size}. Отправить можно до {limit}.', 'Ҳаҷми файл {size} аст. То {limit} фиристодан мумкин аст.', 'The file is {size}. The most that can be sent is {limit}.'),
    'conversations.letters_left': w('Осталось знаков: {n}', 'Аломатҳои боқимонда: {n}', 'Characters left: {n}'),
    'conversations.too_long': w('Слишком длинно для одного сообщения. Лишних знаков: {n}', 'Барои як паём хеле дароз аст. Аломатҳои зиёдатӣ: {n}', 'Too long for one message. Characters over: {n}'),

    // video
    'conversations.watch': w('Смотреть', 'Тамошо кардан', 'Play'),
    'conversations.video_saved': w('Видео в галерее телефона', 'Видео дар галереяи телефон', 'Saved to the phone’s gallery'),
    'conversations.video_failed': w('Связь прервалась. Нажмите на видео, чтобы скачать ещё раз.', 'Алоқа канда шуд. Барои аз нав боргирӣ кардан видеоро пахш кунед.', 'The connection dropped. Tap the video to download it again.'),
  });
})();
