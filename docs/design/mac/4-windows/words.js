// The other windows' own words: only the lines the phone does not have, or says «телефон» in.
// Everything else is arrival.*, people.call.*, people.*, you.*, kit.* and conversations.call.
(() => {
  const w = (ru, tg, en) => ({ ru, tg, en });
  window.Sakina.strings({
    // signing in
    'mac.win.sign_in': w('Вход', 'Даромадан', 'Sign in'),
    'mac.win.address_hint': w('На Mac это обычно адрес аккаунта Apple.', 'Дар Mac ин одатан суроғаи ҳисоби Apple аст.', 'On a Mac it is usually your Apple account address.'),

    // calls
    'mac.win.call': w('Звонок', 'Занг', 'Call'),

    // on a Mac there is no loudspeaker to switch to: the key is the sound itself
    'mac.win.sound': w('Звук', 'Садо', 'Sound'),

    // settings
    'mac.win.settings': w('Настройки', 'Танзимот', 'Settings'),
    'mac.win.settings_open': w('Настройки…', 'Танзимот…', 'Settings…'),
    'mac.win.look': w('Вид', 'Намуд', 'Look'),
    'mac.win.data': w('Данные', 'Маълумот', 'Data'),
    'mac.win.theme_mac': w('Как на этом Mac', 'Мисли ин Mac', 'Same as this Mac'),
    'mac.win.step': w('{n} из 7', '{n} аз 7', '{n} of 7'),
    'mac.win.text_normal': w('Обычный размер текста', 'Андозаи муқаррарии матн', 'Normal text size'),
    'mac.win.auto': w('Загружать само', 'Худ ба худ боргирӣ шавад', 'Load by itself'),
    'mac.win.since': w('С {date}', 'Аз {date}', 'Since {date}'),
    'mac.win.total': w('Всего', 'Ҳамагӣ', 'Total'),
    'mac.win.storage': w('Хранится на этом Mac', 'Дар ин Mac нигоҳ дошта мешавад', 'Stored on this Mac'),
    'mac.win.free': w('Освободить место…', 'Ҷой холӣ кардан…', 'Free up space…'),
    'mac.win.free_title': w('Убрать {size} с этого Mac?', '{size}-ро аз ин Mac тоза кунем?', 'Remove {size} from this Mac?'),
    'mac.win.this_mac': w('Этот Mac', 'Ҳамин Mac', 'This Mac'),
    'mac.win.end': w('Выйти…', 'Баромадан…', 'Sign out…'),
    'mac.win.end_of': w('Выйти на устройстве {name}', 'Аз дастгоҳи {name} баромадан', 'Sign out {name}'),
    'mac.win.others_foot': w('Не узнаёте устройство? Нажмите «Выйти…» рядом с ним и смените пароль от почты: код для входа приходит туда.', 'Дастгоҳро намешиносед? «Баромадан…»-ро дар паҳлӯяш пахш кунед ва пароли почтаатонро иваз кунед: рамзи даромад ба он ҷо меояд.', 'Don’t recognise a device? Choose “Sign out…” beside it, then change your email password, because sign-in codes go there.'),
    'mac.win.denied': w('Разрешите уведомления в настройках Mac.', 'Дар танзимоти Mac ба огоҳиномаҳо иҷозат диҳед.', 'Allow notifications in the Mac’s settings.'),
    'mac.win.out_title': w('Выйти на этом Mac?', 'Дар ин Mac аз ҳисоб мебароед?', 'Sign out on this Mac?'),

    // the list under the screen
    'mac.win.s.sign_in': w('Вход: адрес', 'Даромадан: суроға', 'Sign in: address'),
    'mac.win.s.sign_in_code': w('Вход: код', 'Даромадан: рамз', 'Sign in: code'),
    'mac.win.s.sign_in_wrong': w('Вход: неверный код', 'Даромадан: рамзи нодуруст', 'Sign in: wrong code'),
    'mac.win.s.sign_in_offline': w('Вход без интернета', 'Даромадан бе интернет', 'Sign in offline'),
    'mac.win.s.incoming': w('Входящий звонок', 'Занги воридотӣ', 'Incoming call'),
    'mac.win.s.calling': w('Звоним', 'Занг мезанем', 'Calling'),
    'mac.win.s.call': w('Разговор', 'Ҳангоми сӯҳбат', 'In a call'),
    'mac.win.s.weak': w('Слабая связь в звонке', 'Алоқаи суст ҳангоми занг', 'Weak connection in a call'),
    'mac.win.s.night': w('Звонок ночью', 'Занг дар шаб', 'A call at night'),
    'mac.win.s.look': w('Настройки: вид', 'Танзимот: намуд', 'Settings: look'),
    'mac.win.s.profile': w('Настройки: профиль', 'Танзимот: профил', 'Settings: profile'),
    'mac.win.s.notifications': w('Настройки: уведомления', 'Танзимот: огоҳиномаҳо', 'Settings: notifications'),
    'mac.win.s.privacy': w('Настройки: приватность', 'Танзимот: махфият', 'Settings: privacy'),
    'mac.win.s.data': w('Настройки: данные', 'Танзимот: маълумот', 'Settings: data'),
    'mac.win.s.devices': w('Настройки: устройства', 'Танзимот: дастгоҳҳо', 'Settings: devices'),
    'mac.win.s.sign_out': w('Выход из аккаунта', 'Аз ҳисоб баромадан', 'Signing out'),
    'mac.win.s.about': w('О Сакине', 'Дар бораи Сакина', 'About Sakina'),
  });
})();
