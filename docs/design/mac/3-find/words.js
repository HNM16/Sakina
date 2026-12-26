// Finding, a new message and the details pane: the words the phone does not have.
// Where the phone has a word that means the same, its key is used instead.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    /* commands */
    'mac.find.new_message': w('Новое сообщение', 'Паёми нав', 'New Message'),
    'mac.find.here': w('Найти в чате', 'Дар сӯҳбат ҷустан', 'Find in Chat'),
    'mac.find.next': w('Найти далее', 'Мувофиқи навбатӣ', 'Find Next'),
    'mac.find.previous': w('Найти предыдущее', 'Мувофиқи пештара', 'Find Previous'),

    /* search */
    'mac.find.older': w('Раньше', 'Пештар', 'Earlier'),
    'mac.find.newer': w('Позже', 'Баъдтар', 'Later'),
    'mac.find.of': w('{n} из {total}', '{n} аз {total}', '{n} of {total}'),
    'mac.find.results': w('Результаты поиска', 'Натиҷаҳои ҷустуҷӯ', 'Search results'),
    'mac.find.offline': w('Ищем только в том, что есть на этом компьютере.', 'Танҳо он чиро меҷӯем, ки дар ҳамин компютер ҳаст.', 'Searching only what is on this computer.'),
    'mac.find.none_body': w('Мы искали в чатах на этом компьютере. Нового человека можно найти по имени пользователя.', 'Мо дар сӯҳбатҳои ҳамин компютер ҷустем. Одами навро бо номи корбарӣ ёфтан мумкин аст.', 'We looked through the chats on this computer. New people can be found by username.'),

    /* new message */
    'mac.find.invite': w('Скопировать моё приглашение', 'Аз даъватномаи ман нусха бардоштан', 'Copy my invitation link'),

    /* details */
    'mac.find.details': w('Сведения', 'Маълумот', 'Details'),
    'mac.find.unmute': w('Включить звук', 'Садоро даргирондан', 'Unmute'),
    'mac.find.photos': w('Фото и видео', 'Аксҳо ва видеоҳо', 'Photos and videos'),
    'mac.find.files': w('Файлы', 'Файлҳо', 'Files'),
    'mac.find.links': w('Ссылки', 'Пайвандҳо', 'Links'),
    'mac.find.block_title': w('Заблокировать: {name}?', '{name}-ро манъ мекунед?', 'Block {name}?'),
    'mac.find.block_body': w('Этот человек не сможет вам писать и звонить. Ему об этом не сообщат.', 'Ин шахс ба шумо навишта ва занг зада наметавонад. Ба ӯ хабар намеравад.', 'They will not be able to write to you or call you. They are not told.'),

    /* the scenes, in the list under the screen */
    'mac.find.scene.search': w('Поиск', 'Ҷустуҷӯ', 'Search'),
    'mac.find.scene.search_none': w('Поиск: ничего', 'Ҷустуҷӯ: ҳеҷ чиз', 'Search: nothing'),
    'mac.find.scene.in_chat': w('Поиск в чате', 'Ҷустуҷӯ дар сӯҳбат', 'Find in chat'),
    'mac.find.scene.person': w('Человек', 'Одам', 'Person'),
    'mac.find.scene.room': w('Группа', 'Гурӯҳ', 'Group'),
    'mac.find.scene.room_person': w('Участник группы', 'Аъзои гурӯҳ', 'Member of a group'),
    'mac.find.scene.new': w('Новое сообщение', 'Паёми нав', 'New message'),
    'mac.find.scene.new_results': w('Новое сообщение: найдено', 'Паёми нав: ёфт шуд', 'New message: found'),
    'mac.find.scene.new_none': w('Новое сообщение: никого', 'Паёми нав: ҳеҷ кас', 'New message: nobody'),
  });
})();
