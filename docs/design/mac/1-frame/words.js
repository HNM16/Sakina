// The frame's own words. Everything else is the phone's: conversations.*, people.calls.*, kit.*.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  const same = (x) => w(x, x, x);
  window.Sakina.strings({
    // the sidebar
    'mac.frame.sidebar_show': w('Показать боковую панель', 'Нишон додани панели канорӣ', 'Show sidebar'),
    'mac.frame.sidebar_hide': w('Скрыть боковую панель', 'Пинҳон кардани панели канорӣ', 'Hide sidebar'),
    'mac.frame.sidebar_width': w('Ширина боковой панели', 'Паҳнии панели канорӣ', 'Sidebar width'),
    'mac.frame.sections': w('Чаты и звонки', 'Сӯҳбатҳо ва зангҳо', 'Chats and calls'),
    // the phone's line says «at the top of the list»; on the Mac the archive is its last row
    'mac.frame.archived': w('Чат убран в архив', 'Сӯҳбат ба бойгонӣ гузошта шуд', 'Chat archived'),

    // windows and commands
    'mac.frame.open': w('Открыть Sakina', 'Кушодани Sakina', 'Open Sakina'),
    'mac.frame.details_show': w('Показать сведения', 'Нишон додани маълумот', 'Show details'),
    'mac.frame.details_hide': w('Скрыть сведения', 'Пинҳон кардани маълумот', 'Hide details'),
    'mac.frame.full_leave': w('Выйти из полного экрана', 'Баромадан аз тамоми экран', 'Leave full screen'),
    'mac.frame.next': w('Следующий чат', 'Сӯҳбати навбатӣ', 'Next chat'),
    'mac.frame.previous': w('Предыдущий чат', 'Сӯҳбати пештара', 'Previous chat'),
    'mac.frame.zoom': w('Увеличить', 'Калон кардан', 'Zoom'),
    'mac.frame.show_main': w('Главное окно', 'Равзанаи асосӣ', 'Main window'),
    'mac.frame.hide': w('Скрыть Sakina', 'Пинҳон кардани Sakina', 'Hide Sakina'),
    'mac.frame.quit': w('Завершить Sakina', 'Пӯшидани Sakina', 'Quit Sakina'),

    // the strip under the screen
    'mac.frame.note': w('Это эскиз для Mac, а не приложение. Ничего не отправляется.', 'Ин тарҳ барои Mac аст, на худи барнома. Ҳеҷ чиз фиристода намешавад.', 'This is a sketch for the Mac, not an app. Nothing is sent.'),
    'mac.frame.pick.scene': w('Экран', 'Саҳна', 'Scene'),
    'mac.frame.pick.lang': w('Язык', 'Забон', 'Language'),
    'mac.frame.pick.colors': w('Цвета', 'Рангҳо', 'Colours'),
    'mac.frame.pick.glass': w('Стекло', 'Шиша', 'Glass'),
    'mac.frame.pick.desk': w('Рабочий стол', 'Мизи корӣ', 'Desktop'),
    'mac.frame.pick.view': w('Вид страницы', 'Намуди саҳифа', 'Page look'),
    'mac.frame.theme.night': w('Тёмная тема', 'Намуди торик', 'Dark theme'),
    'mac.frame.theme.day': w('Светлая тема', 'Намуди равшан', 'Light theme'),
    'mac.frame.lang.ru': same('Русский'),
    'mac.frame.lang.tg': same('Тоҷикӣ'),
    'mac.frame.lang.en': same('English'),
    'mac.frame.colors.black': w('Чёрно-белый', 'Сиёҳу сафед', 'Black and white'),
    'mac.frame.colors.firuza': w('Бирюза', 'Фирӯза', 'Turquoise'),
    'mac.frame.colors.anor': w('Гранат', 'Анор', 'Pomegranate'),
    'mac.frame.colors.zardolu': w('Абрикос', 'Зардолу', 'Apricot'),
    'mac.frame.colors.lojvard': w('Лазурит', 'Лоҷувард', 'Lapis'),
    'mac.frame.glass.clear': w('Прозрачное стекло', 'Шишаи шаффоф', 'Clear glass'),
    'mac.frame.glass.regular': w('Обычное стекло', 'Шишаи оддӣ', 'Regular glass'),
    'mac.frame.glass.tinted': w('Плотное стекло', 'Шишаи ғафс', 'Tinted glass'),
    'mac.frame.glass.solid': w('Без стекла', 'Бе шиша', 'No glass'),
    'mac.frame.desk.lake': w('Фон: озеро', 'Замина: кӯл', 'Desktop: lake'),
    'mac.frame.desk.light': w('Светлый фон', 'Заминаи равшан', 'Light desktop'),
    'mac.frame.desk.dark': w('Тёмный фон', 'Заминаи торик', 'Dark desktop'),

    // the list under the screen: what can be looked at
    'mac.frame.scene.main': w('Главное окно', 'Равзанаи асосӣ', 'Main window'),
    'mac.frame.scene.list_focus': w('Список с клавиатуры', 'Рӯйхат бо клавиатура', 'The list by keyboard'),
    'mac.frame.scene.list_empty': w('Пока нет чатов', 'Ҳанӯз сӯҳбате нест', 'No chats yet'),
    'mac.frame.scene.offline': w('Нет интернета', 'Интернет нест', 'No internet'),
    'mac.frame.scene.narrow': w('Узкое окно: список', 'Равзанаи танг: рӯйхат', 'Narrow: the list'),
    'mac.frame.scene.narrow_chat': w('Узкое окно: чат', 'Равзанаи танг: сӯҳбат', 'Narrow: a chat'),
    'mac.frame.scene.row_menu': w('Меню чата', 'Менюи сӯҳбат', 'Chat menu'),
    'mac.frame.scene.calls': w('Звонки', 'Зангҳо', 'Calls'),
    'mac.frame.scene.archive': w('Архив', 'Бойгонӣ', 'Archive'),
    'mac.frame.scene.sidebar_hidden': w('Без боковой панели', 'Бе панели канорӣ', 'Sidebar hidden'),
    'mac.frame.scene.closed': w('Окно закрыто', 'Равзана пӯшида', 'Window closed'),
  });
})();
