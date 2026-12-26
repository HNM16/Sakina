// Every word of Conversations that the kit does not already have.
// Written by the Conversations manager; the brief prints the same table.
// Builders read these with c.t('conversations.…') and never add a word of their own:
// if one is missing, ask. {name}, {time} and the rest are filled in by the caller.
// No name is ever declined: «У Оча» is wrong, so every sentence is built around that.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    // list
    'conversations.new_chat': w('Новый чат', 'Сӯҳбати нав', 'New chat'),
    'conversations.you': w('Вы', 'Шумо', 'You'),
    'conversations.draft': w('Черновик', 'Сиёҳнавис', 'Draft'),
    'conversations.archive': w('Архив', 'Бойгонӣ', 'Archive'),
    'conversations.to_archive': w('В архив', 'Ба бойгонӣ', 'Archive'),
    // one chat or several: the words must be true for both
    'conversations.archived': w('Теперь в архиве, в начале списка', 'Ҳоло дар бойгонӣ, дар аввали рӯйхат', 'Archived, at the top of the list'),
    'conversations.picked': w('Выбрано: {n}', 'Интихобшуда: {n}', '{n} selected'),

    // the list with nothing in it: everything put aside, or nothing at all
    'conversations.all_archived_title': w('Все чаты в архиве', 'Ҳамаи сӯҳбатҳо дар бойгонӣ', 'All chats are archived'),
    'conversations.all_archived_body': w('Напишите кому-нибудь или откройте архив.', 'Ба касе нависед ё бойгониро кушоед.', 'Write to someone, or open the archive.'),
    'conversations.list_empty_title': w('Здесь будут ваши чаты', 'Сӯҳбатҳоятон дар ин ҷо пайдо мешаванд', 'Your chats will be here'),
    'conversations.list_empty_body': w('Начните с того, кому пишете каждый день.', 'Аз касе оғоз кунед, ки ҳар рӯз ба ӯ менависед.', 'Start with the person you write to every day.'),

    // the day above messages is written in full; the kit's «пн» is for the edge of a row
    'conversations.day_mon': w('Понедельник', 'Душанбе', 'Monday'),
    'conversations.day_tue': w('Вторник', 'Сешанбе', 'Tuesday'),
    'conversations.day_wed': w('Среда', 'Чоршанбе', 'Wednesday'),
    'conversations.day_thu': w('Четверг', 'Панҷшанбе', 'Thursday'),
    'conversations.day_fri': w('Пятница', 'Ҷумъа', 'Friday'),
    'conversations.day_sat': w('Суббота', 'Шанбе', 'Saturday'),
    'conversations.day_sun': w('Воскресенье', 'Якшанбе', 'Sunday'),
    'conversations.date_1': w('{d} января', '{d} январ', '{d} January'),
    'conversations.date_2': w('{d} февраля', '{d} феврал', '{d} February'),
    'conversations.date_3': w('{d} марта', '{d} март', '{d} March'),
    'conversations.date_4': w('{d} апреля', '{d} апрел', '{d} April'),
    'conversations.date_5': w('{d} мая', '{d} май', '{d} May'),
    'conversations.date_6': w('{d} июня', '{d} июн', '{d} June'),
    'conversations.date_7': w('{d} июля', '{d} июл', '{d} July'),
    'conversations.date_8': w('{d} августа', '{d} август', '{d} August'),
    'conversations.date_9': w('{d} сентября', '{d} сентябр', '{d} September'),
    'conversations.date_10': w('{d} октября', '{d} октябр', '{d} October'),
    'conversations.date_11': w('{d} ноября', '{d} ноябр', '{d} November'),
    'conversations.date_12': w('{d} декабря', '{d} декабр', '{d} December'),

    // row menu, delete a chat
    'conversations.pin': w('Закрепить вверху', 'Дар боло часпондан', 'Pin to the top'),
    'conversations.unpin': w('Открепить', 'Аз боло гирифтан', 'Unpin'),
    'conversations.mute': w('Выключить звук', 'Садоро хомӯш кардан', 'Mute'),
    'conversations.unmute': w('Включить звук', 'Садоро фаъол кардан', 'Unmute'),
    'conversations.mark_read': w('Отметить прочитанным', 'Чун хондашуда қайд кардан', 'Mark as read'),
    'conversations.pick_more': w('Выбрать несколько', 'Якчандто интихоб кардан', 'Select several'),
    'conversations.delete_chat': w('Удалить чат', 'Сӯҳбатро нест кардан', 'Delete chat'),
    'conversations.leave_group': w('Выйти из группы', 'Аз гурӯҳ баромадан', 'Leave the group'),
    'conversations.leave_channel': w('Выйти из канала', 'Аз канал баромадан', 'Leave the channel'),
    'conversations.delete_chat_q': w('Удалить чат?', 'Сӯҳбат нест карда шавад?', 'Delete this chat?'),
    'conversations.delete_chat_body': w('{name}. Все сообщения исчезнут с ваших устройств, вернуть их будет нельзя. У собеседника они останутся.', '{name}. Ҳамаи паёмҳо аз дастгоҳҳои шумо нест мешаванд, онҳоро баргардондан мумкин намешавад. Дар телефони ҳамсӯҳбататон мемонанд.', '{name}. All messages disappear from your devices and cannot be brought back. The other person keeps theirs.'),
    'conversations.chat_deleted': w('Чат удалён', 'Сӯҳбат нест шуд', 'Chat deleted'),

    // search
    'conversations.recent': w('Недавние', 'Сӯҳбатҳои охирин', 'Recent'),
    'conversations.people_chats': w('Люди и чаты', 'Одамон ва сӯҳбатҳо', 'People and chats'),
    'conversations.messages': w('Сообщения', 'Паёмҳо', 'Messages'),
    'conversations.search_here': w('Поиск в чате', 'Ҷустуҷӯ дар сӯҳбат', 'Search this chat'),
    'conversations.none_title': w('«{q}» не нашлось', '«{q}» ёфт нашуд', 'Nothing for “{q}”'),
    'conversations.none_body': w('Мы искали в чатах на этом телефоне. Нового человека можно найти по имени пользователя.', 'Мо дар сӯҳбатҳои ҳамин телефон ҷустем. Одами навро бо номи корбарӣ ёфтан мумкин аст.', 'We looked through the chats on this phone. New people can be found by username.'),
    'conversations.none_here_body': w('Мы искали только в этом чате.', 'Мо танҳо дар ҳамин сӯҳбат ҷустем.', 'We looked only in this chat.'),
    'conversations.search_all': w('Искать во всех чатах', 'Дар ҳамаи сӯҳбатҳо ҷустан', 'Search all chats'),
    'conversations.find_person': w('Найти человека', 'Одамеро ёфтан', 'Find a person'),

    // archive
    'conversations.from_archive': w('Вернуть', 'Аз бойгонӣ', 'Unarchive'),
    'conversations.unarchived': w('Чат снова в списке', 'Сӯҳбат боз дар рӯйхат аст', 'The chat is back in the list'),
    'conversations.archive_foot': w('Когда в чате напишут, он сам вернётся в список. Чаты без звука остаются здесь.', 'Вақте дар сӯҳбат нависанд, он худаш ба рӯйхат бармегардад. Сӯҳбатҳои бе садо ҳамин ҷо мемонанд.', 'When someone writes, the chat returns to the list by itself. Muted chats stay here.'),
    'conversations.archive_empty_title': w('В архиве ничего нет', 'Бойгонӣ холӣ аст', 'The archive is empty'),
    'conversations.archive_empty_body': w('Сюда можно убрать чат, который пока не нужен: в списке потяните его влево.', 'Сӯҳбатеро, ки ҳоло лозим нест, ба ин ҷо гузоштан мумкин аст: дар рӯйхат онро ба чап кашед.', 'Put a chat here when you do not need it for now: drag it left in the list.'),
    'conversations.to_chats': w('К чатам', 'Ба сӯҳбатҳо', 'Back to chats'),

    // forward
    'conversations.forward': w('Переслать', 'Бозфиристодан', 'Forward'),
    'conversations.forwarded': w('Переслано', 'Бозфиристода', 'Forwarded'),
    'conversations.to_whom': w('Кому', 'Ба кӣ', 'To'),
    'conversations.choose_whom': w('Выберите, кому', 'Интихоб кунед, ба кӣ', 'Choose who gets it'),
    'conversations.to_names': w('Кому: {names}', 'Ба кӣ: {names}', 'To: {names}'),
    'conversations.sent_one': w('Отправлено: {name}', 'Фиристода шуд: {name}', 'Sent: {name}'),
    'conversations.sent_many': w('Отправлено в чаты: {n}', 'Ба {n} сӯҳбат фиристода шуд', 'Sent to {n} chats'),
    'conversations.no_such_chat': w('Такого чата нет', 'Чунин сӯҳбат нест', 'No such chat'),

    // viewer
    'conversations.save': w('Сохранить', 'Захира кардан', 'Save'),
    'conversations.photo_saved': w('Фото в галерее телефона', 'Акс дар галереяи телефон', 'Saved to the phone’s gallery'),
    'conversations.zoom_in': w('Увеличить', 'Калон кардан', 'Zoom in'),
    'conversations.zoom_out': w('Уменьшить', 'Хурд кардан', 'Zoom out'),
    'conversations.photo_failed': w('Связь прервалась. Нажмите на фото, чтобы скачать ещё раз.', 'Алоқа канда шуд. Барои аз нав боргирӣ кардан аксро пахш кунед.', 'The connection dropped. Tap the photo to download it again.'),

    // chat
    'conversations.call': w('Позвонить', 'Занг задан', 'Call'),
    'conversations.members': w('Участников: {n}', '{n} аъзо', '{n} members'),
    'conversations.subscribers': w('Подписчиков: {n}', '{n} обуначӣ', '{n} subscribers'),
    'conversations.only_you': w('Видите только вы', 'Танҳо шумо мебинед', 'Only you can see this'),
    'conversations.joined': w('{who} теперь в группе', '{who} акнун дар гурӯҳ аст', '{who} is now in the group'),
    'conversations.group_made': w('Группа создана', 'Гурӯҳ сохта шуд', 'Group created'),
    'conversations.channel_made': w('Канал создан', 'Канал сохта шуд', 'Channel created'),
    'conversations.to_newest': w('К новым сообщениям', 'Ба паёмҳои нав', 'To the newest messages'),
    'conversations.to_newest_n': w('К новым сообщениям: {n}', 'Ба паёмҳои нав: {n}', 'To the newest messages: {n}'),
    'conversations.new_title': w('Вы ещё не писали друг другу', 'Шумо ҳанӯз ба ҳамдигар нанавиштаед', 'You have not written to each other yet'),
    'conversations.new_common': w('Вы оба в группе «{room}».', 'Ҳардуятон дар гурӯҳи «{room}» ҳастед.', 'You are both in “{room}”.'),
    'conversations.load_failed_title': w('Сообщения не загрузились', 'Паёмҳо бор нашуданд', 'Messages did not load'),
    'conversations.load_failed_body': w('Проверьте связь и попробуйте ещё раз. Писать можно уже сейчас.', 'Алоқаро санҷед ва аз нав кӯшиш кунед. Навиштан ҳозир ҳам мумкин аст.', 'Check your connection and try again. You can still write.'),
    'conversations.waits_network': w('Уйдёт, когда появится связь', 'Баробари пайдо шудани алоқа меравад', 'Will go when you are back online'),
    'conversations.no_download': w('Нет связи. Скачать можно позже.', 'Алоқа нест. Дертар боргирӣ кунед.', 'No connection. You can download it later.'),
    'conversations.no_call': w('Нет связи. Позвонить можно позже.', 'Алоқа нест. Дертар занг занед.', 'No connection. You can call later.'),
    // the same words as on the person's page
    'conversations.unblock': w('Разблокировать', 'Манъро бардоштан', 'Unblock'),
    'conversations.editing': w('Изменить сообщение', 'Таҳрири паём', 'Edit message'),
    'conversations.original_gone': w('Сообщение удалено', 'Паём нест шудааст', 'Message deleted'),
    'conversations.slide_cancel': w('Влево, чтобы отменить', 'Барои бекор ба чап кашед', 'Slide left to cancel'),
    'conversations.file_opens': w('Это образец. В приложении файл откроет ваш телефон.', 'Ин намуна аст. Дар барнома файлро телефонатон мекушояд.', 'This is a sample. In the app, your phone opens the file.'),

    // message menu, delete a message
    'conversations.your_message': w('Ваше сообщение', 'Паёми шумо', 'Your message'),
    'conversations.copy': w('Копировать', 'Нусха бардоштан', 'Copy'),
    'conversations.copied': w('Скопировано', 'Нусха бардошта шуд', 'Copied'),
    'conversations.edit': w('Изменить', 'Таҳрир кардан', 'Edit'),
    'conversations.delete': w('Удалить', 'Нест кардан', 'Delete'),
    'conversations.message_deleted': w('Сообщение удалено', 'Паём нест шуд', 'Message deleted'),
    'conversations.delete_q': w('Удалить сообщение?', 'Паём нест карда шавад?', 'Delete this message?'),
    'conversations.delete_mine_body': w('Вернуть его будет нельзя.', 'Онро баргардондан мумкин намешавад.', 'It cannot be brought back.'),
    'conversations.delete_theirs_body': w('Оно исчезнет только с ваших устройств.', 'Он танҳо аз дастгоҳҳои шумо нест мешавад.', 'It disappears only from your devices.'),
    'conversations.delete_both': w('Удалить у обоих', 'Барои ҳарду нест кардан', 'Delete for both of you'),
    'conversations.delete_all': w('Удалить у всех', 'Барои ҳама нест кардан', 'Delete for everyone'),
    'conversations.delete_only_me': w('Удалить только у меня', 'Танҳо барои ман нест кардан', 'Delete only for me'),

    // attach, send a photo
    'conversations.photo_or_video': w('Фото или видео', 'Акс ё видео', 'Photo or video'),
    'conversations.camera': w('Снять на камеру', 'Бо камера гирифтан', 'Use the camera'),
    'conversations.caption': w('Подпись', 'Шарҳ', 'Caption'),
    'conversations.size_normal': w('Обычное, {size}', 'Муқаррарӣ, {size}', 'Standard, {size}'),
    'conversations.size_normal_sub': w('Хватит для экрана телефона', 'Барои экрани телефон басанда аст', 'Enough for a phone screen'),
    'conversations.size_full': w('Без сжатия, {size}', 'Бе фишурдан, {size}', 'Full size, {size}'),
    'conversations.size_full_sub': w('Для печати и документов', 'Барои чоп ва ҳуҷҷатҳо', 'For printing and documents'),
    'conversations.size_foot': w('Столько же потратит тот, кто скачает.', 'Касе, ки боргирӣ мекунад, ҳамин қадар сарф мекунад.', 'Whoever downloads it spends the same.'),
    'conversations.send_size': w('Отправить, {size}', 'Фиристодан, {size}', 'Send, {size}'),

    // late
    'conversations.late_title': w('Там сейчас {time}', 'Он ҷо ҳоло {time}', 'It is {time} there now'),
    'conversations.late_body': w('Наверное, уже спят. Утром сообщение придёт в {there}, у вас будет {here}.', 'Шояд аллакай хоб бошанд. Пагоҳӣ паём соати {there} мерасад, бо вақти шумо {here}.', 'They are probably asleep. In the morning it would arrive at {there}, which is {here} for you.'),
    'conversations.late_morning': w('Отправить утром', 'Пагоҳӣ фиристодан', 'Send in the morning'),
    'conversations.send_now': w('Отправить сейчас', 'Ҳозир фиристодан', 'Send now'),
    'conversations.waits_morning': w('Уйдёт утром, там будет {there}', 'Пагоҳӣ меравад, он ҷо {there} мешавад', 'Goes in the morning, at {there} there'),
  });
})();
