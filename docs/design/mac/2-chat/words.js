// The words only the Mac's chat needs. Everything else comes from the phone's tables.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    'mac.chat.details': w('Информация', 'Маълумот', 'Details'),
    'mac.chat.find': w('Поиск в чате', 'Ҷустуҷӯ дар сӯҳбат', 'Search in chat'),
    'mac.chat.more': w('Ещё', 'Боз', 'More'),
    'mac.chat.none': w('Выберите, кому написать', 'Интихоб кунед, ба кӣ менависед', 'Choose who to write to'),
    'mac.chat.drop': w('Отпустите, чтобы прикрепить', 'Раҳо кунед, то замима шавад', 'Drop to attach'),
    'mac.chat.files': w('Вложения', 'Замимаҳо', 'Attachments'),
    'mac.chat.remove': w('Убрать: {name}', 'Хориҷ кардан: {name}', 'Remove {name}'),
    'mac.chat.delete_all_body': w('Оно исчезнет у всех.', 'Он барои ҳама нест мешавад.', 'It disappears for everyone.'),
    'mac.chat.photo_size': w('Размер фото', 'Андозаи акс', 'Photo size'),

    // the list of scenes under the screen
    'mac.chat.s.chat': w('Чат', 'Сӯҳбат', 'Chat'),
    'mac.chat.s.group': w('Группа', 'Гурӯҳ', 'Group'),
    'mac.chat.s.writing': w('Пишу сообщение', 'Навиштани паём', 'Writing'),
    'mac.chat.s.menu': w('Меню сообщения', 'Менюи паём', 'Message menu'),
    'mac.chat.s.reply': w('Ответ', 'Ҷавоб', 'Reply'),
    'mac.chat.s.edit': w('Изменение', 'Таҳрир', 'Edit'),
    'mac.chat.s.attach': w('Вложения', 'Замимаҳо', 'Attachments'),
    'mac.chat.s.drop': w('Перетаскивание файлов', 'Кашидани файлҳо', 'Dragging files'),
    'mac.chat.s.recording': w('Запись голосового', 'Сабти паёми овозӣ', 'Recording'),
    'mac.chat.s.late': w('Там ночь', 'Он ҷо шаб аст', 'Night there'),
    'mac.chat.s.delete': w('Удаление', 'Нест кардан', 'Delete'),
    'mac.chat.s.forward': w('Пересылка', 'Бозфиристодан', 'Forward'),
    'mac.chat.s.new': w('Новый чат', 'Сӯҳбати нав', 'New chat'),
    'mac.chat.s.none': w('Чат не выбран', 'Сӯҳбат интихоб нашудааст', 'No chat chosen'),
  });
})();
