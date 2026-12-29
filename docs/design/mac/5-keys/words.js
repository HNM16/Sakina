// The words of the menu bar, the keyboard, the shortcuts and the notice. What the phone already says
// (copy, undo, message, close, reply, send) is taken from its tables.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    'mac.menu.app': w('Sakina', 'Sakina', 'Sakina'),
    'mac.menu.file': w('Файл', 'Файл', 'File'),
    'mac.menu.edit': w('Правка', 'Таҳрир', 'Edit'),
    'mac.menu.view': w('Вид', 'Намуд', 'View'),
    'mac.menu.chat': w('Чат', 'Сӯҳбат', 'Chat'),
    'mac.menu.window': w('Окно', 'Равзана', 'Window'),
    'mac.menu.help': w('Справка', 'Кӯмак', 'Help'),
    'mac.menu.bar': w('Строка меню', 'Панели меню', 'Menu bar'),

    'mac.keys.cut': w('Вырезать', 'Буридан', 'Cut'),
    'mac.keys.paste': w('Вставить', 'Гузоштан', 'Paste'),
    'mac.keys.select_all': w('Выбрать всё', 'Ҳамаро интихоб кардан', 'Select all'),
    'mac.keys.next_window': w('Следующее окно', 'Равзанаи навбатӣ', 'Next window'),
    'mac.keys.title': w('Сочетания клавиш', 'Тугмаҳои тезкор', 'Keyboard shortcuts'),
    'mac.keys.next_pane': w('Следующая область', 'Қисми навбатӣ', 'Next pane'),
    'mac.keys.paste_hint': w('Нажмите ⌘V, чтобы вставить', 'Барои гузоштан ⌘V-ро пахш кунед', 'Press ⌘V to paste'),
    'mac.keys.browser': w(
      'В браузере ⌘N, ⌘W, ⌘Q, ⌘H, ⌘M и ⌘` заняты самим браузером или Mac. То же самое делает строка меню.',
      'Дар браузер ⌘N, ⌘W, ⌘Q, ⌘H, ⌘M ва ⌘`-ро худи браузер ё Mac истифода мебарад. Ҳамин корро панели меню мекунад.',
      'In a browser ⌘N, ⌘W, ⌘Q, ⌘H, ⌘M and ⌘` belong to the browser or to the Mac. The menu bar does the same.'),
    'mac.keys.not_mac': w(
      'На другом компьютере вместо ⌘ нажимайте Ctrl, а вместо ⌃⌘ нажимайте Ctrl, Alt и Shift.',
      'Дар компютери дигар ба ҷойи ⌘ тугмаи Ctrl-ро пахш кунед, ба ҷойи ⌃⌘ бошад Ctrl, Alt ва Shift-ро.',
      'On another computer press Ctrl for ⌘, and Ctrl, Alt and Shift for ⌃⌘.'),

    'mac.notice.new': w('Новое сообщение', 'Паёми нав', 'New message'),

    // the list of scenes under the screen
    'mac.keys.s.menu': w('Строка меню', 'Панели меню', 'Menu bar'),
    'mac.keys.s.menu_off': w('Меню без чата', 'Меню бе сӯҳбат', 'Menu with no chat'),
    'mac.keys.s.tooltip': w('Подсказка', 'Маслиҳати тугма', 'Tooltip'),
    'mac.keys.s.notice': w('Уведомление', 'Огоҳинома', 'Notice'),
    'mac.keys.s.notice_reply': w('Ответ из уведомления', 'Ҷавоб аз огоҳинома', 'Reply from a notice'),
    'mac.keys.s.shortcuts': w('Сочетания клавиш', 'Тугмаҳои тезкор', 'Keyboard shortcuts'),
    'mac.keys.s.keyboard': w('Управление с клавиатуры', 'Идора бо клавиатура', 'By keyboard'),
  });
})();
