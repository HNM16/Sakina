// The kit, shown. One state is one 360 x 780 panel of the contact sheet.
(() => {
  const S = window.Sakina;
  const w = (ru, tg, en) => ({ ru, tg, en });
  S.strings({
    'sys.added': w('Зарина добавила Ҷамшед Қодиров', 'Зарина Ҷамшед Қодировро илова кард', 'Зарина added Ҷамшед Қодиров'),
    'sys.continue': w('Продолжить', 'Давом додан', 'Continue'),
    'sys.sending_code': w('Отправляем код', 'Рамз меравад', 'Sending code'),
    'sys.change': w('Изменить номер', 'Рақамро иваз кардан', 'Change number'),
    'sys.delete': w('Удалить чат', 'Сӯҳбатро нест кардан', 'Delete chat'),
    'sys.deleting': w('Удаляем', 'Нест шуда истодааст', 'Deleting'),
    'sys.long_button': w('Сохранить и вернуться к списку чатов', 'Захира кардан ва ба рӯйхати сӯҳбатҳо баргаштан', 'Save and go back to the chat list'),
    'sys.rest': w('обычная', 'оддӣ', 'rest'),
    'sys.pressed': w('нажата', 'пахшшуда', 'pressed'),
    'sys.focused': w('в фокусе', 'дар фокус', 'focused'),
    'sys.busy': w('занята', 'банд', 'busy'),
    'sys.disabled': w('недоступна', 'дастнорас', 'disabled'),
    'sys.name': w('Имя', 'Ном', 'Name'),
    'sys.name_ph': w('Как вас зовут', 'Номи шумо', 'Your name'),
    'sys.handle': w('Имя пользователя', 'Номи корбарӣ', 'Username'),
    'sys.handle_hint': w('По нему вас найдут', 'Шуморо бо он меёбанд', 'People find you by it'),
    'sys.phone': w('Телефон', 'Телефон', 'Phone'),
    'sys.phone_error': w('Номер короткий. Проверьте цифры.', 'Рақам кӯтоҳ аст. Рақамҳоро санҷед.', 'The number is too short. Check the digits.'),
    'sys.code': w('Код из письма', 'Рамз аз нома', 'Code from the email'),
    'sys.about': w('О себе', 'Дар бораи худ', 'About you'),
    'sys.notifications': w('Уведомления', 'Огоҳиномаҳо', 'Notifications'),
    'sys.sound': w('Звук сообщений', 'Садои паёмҳо', 'Message sound'),
    'sys.preview': w('Текст на экране блокировки', 'Матн дар экрани қулф', 'Text on the lock screen'),
    'sys.night': w('Тёмная тема', 'Намуди торик', 'Dark theme'),
    'sys.day': w('Светлая тема', 'Намуди равшан', 'Light theme'),
    'sys.data': w('Данные и память', 'Маълумот ва хотира', 'Data and storage'),
    'sys.in_group': w('Добавить в группу', 'Ба гурӯҳ илова кардан', 'Add to the group'),
    'sys.language': w('Язык', 'Забон', 'Language'),
    'sys.language_value': w('Русский', 'Тоҷикӣ', 'English'),
    'sys.logout': w('Выйти из аккаунта', 'Баромадан аз ҳисоб', 'Log out'),
    'sys.passcode': w('Код-пароль', 'Рамзи даромад', 'Passcode'),
    'sys.passcode_why': w('Появится после обновления приложения', 'Пас аз навсозии барнома пайдо мешавад', 'Arrives with an app update'),
    'sys.long_title': w('Скачивать фото и голосовые по мобильной сети', 'Боргирии худкори аксу паёмҳои овозӣ тавассути шабакаи мобилӣ', 'Download photos and voice messages on mobile data'),
    'sys.settings_foot': w('Размер файла виден до скачивания.', 'Ҳаҷми файл пеш аз боргирӣ намоён аст.', 'A file’s size shows before you download it.'),
    'sys.chat_deleted': w('Чат удалён', 'Сӯҳбат нест шуд', 'Chat deleted'),
    'sys.delete_q': w('Удалить чат с Мадиной?', 'Сӯҳбат бо Мадинаро нест мекунед?', 'Delete the chat with Madina?'),
    'sys.delete_body': w('Переписка исчезнет с этого телефона. Вернуть её будет нельзя.', 'Паёмҳо аз ин телефон нест мешаванд. Онҳоро баргардондан мумкин намешавад.', 'The messages will be removed from this phone. They cannot be brought back.'),
    'sys.theme': w('Тема', 'Намуди зоҳирӣ', 'Theme'),
    'sys.members': w('Участников: {n}', 'Аъзоён: {n}', 'Members: {n}'),
    'sys.write': w('Написать', 'Навиштан', 'Message'),
    'sys.done': w('Готово', 'Тайёр', 'Done'),
    'sys.find': w('Поиск в чате', 'Ҷустуҷӯ дар сӯҳбат', 'Search in chat'),
    'sys.mute': w('Выключить звук', 'Садоро хомӯш кардан', 'Mute'),
    'sys.call': w('Позвонить', 'Занг задан', 'Call'),
    'sys.more': w('Ещё', 'Бештар', 'More'),
    'sys.no_call': w('Это образец, звонка не будет', 'Ин намуна аст, занг намеравад', 'This is a sample, no call is made'),
    'sys.sample_only': w('Это образец, действия нет', 'Ин намуна аст, амале нест', 'This is a sample, nothing happens'),
    'sys.empty_title': w('Здесь будут ваши чаты', 'Сӯҳбатҳоятон дар ин ҷо пайдо мешаванд', 'Your chats will be here'),
    'sys.empty_body': w('Начните с тех, кому пишете чаще всего: найдите их по имени пользователя.', 'Аз наздикон оғоз кунед: онҳоро бо номи корбарӣ ёбед.', 'Start with the people you write to most: find them by username.'),
    'sys.find_people': w('Найти людей', 'Одам ёфтан', 'Find people'),
    'sys.updating': w('Обновляем список чатов', 'Рӯйхати сӯҳбатҳо нав мешавад', 'Updating the chat list'),
    'sys.archive': w('В архив', 'Бойгонӣ', 'Archive'),
    'sys.archived': w('Чат в архиве', 'Сӯҳбат дар бойгонӣ аст', 'Chat archived'),
    'sys.privacy': w('Конфиденциальность', 'Махфият', 'Privacy'),
    'sys.devices': w('Устройства', 'Дастгоҳҳо', 'Devices'),
    'sys.missed': w('Пропущенный звонок, 12:38', 'Занги беҷавоб, 12:38', 'Missed call, 12:38'),
    'sys.called': w('Звонок, 12 мин', 'Занг, 12 дақ', 'Call, 12 min'),
  });

  const panel = (name, children, opts = {}) => S.kit.page({
    ...opts,
    children: [`<p class="spec-cap t-num ink-2">${name}</p>`, ...[].concat(children)],
  });
  const chatPanel = (name, children) => panel(name, children, { ground: 'chat' }).replace('class="thread"', 'class="thread spec-thread"');

  /* ---- colour ----------------------------------------------------------- */
  const TOKENS = ['ground', 'bar', 'raised', 'pressed', 'chat', 'paper', 'menu', 'menu-pressed', 'ink', 'ink-2', 'ink-off', 'mountain', 'accent', 'on-accent', 'accent-pressed', 'accent-ink', 'saffron', 'loss', 'loss-ink', 'mine', 'mine-ink-2', 'mine-in', 'mine-track', 'theirs', 'theirs-ink-2', 'theirs-in', 'theirs-track', 'field', 'field-bar', 'badge-quiet', 'on-badge-quiet', 'switch-off', 'btn', 'btn-pressed', 'snack', 'on-snack', 'snack-action', 'scrim', 'viewer', 'on-viewer', 'chip', 'on-chip', 'pic-1', 'pic-2', 'pic-3', 'pic-4', 'pic-5', 'pic-6', 'pic-7', 'pic-land', 'pic-water', 'pic-road', 'pic-mark', 'pic-red', 'pic-red-deep', 'pic-leaf', 'pic-leaf-deep', 'pic-sky', 'pic-snow', 'pic-rock-far', 'pic-rock', 'pic-rock-deep', 'pic-lake', 'pic-lake-deep', 'pic-cobalt', 'pic-cobalt-deep', 'pic-porcelain'];
  const colour = (c) => {
    const k = c.kit;
    const swatches = TOKENS.map((n) => `<span class="spec-sw"><i style="background:var(--${n})"></i><span class="t-num">${n}</span></span>`).join('');
    const tones = [
      k.bubble({ text: 'theirs, theirs-ink-2', time: '09:02', reply: { author: 'theirs-in', text: 'quote' } }),
      k.bubble({ mine: true, text: 'mine, mine-ink-2', time: '13:05', state: 'read', reply: { author: 'mine-in', text: 'quote' } }),
    ];
    return panel('colour', [`<div class="spec-swatches">${swatches}</div>`, `<div class="spec-tones">${tones.join('')}</div>`]);
  };

  /* ---- type ------------------------------------------------------------- */
  const type = () => {
    const long = 'Ҷамшед Қодиров: ҳоҷатҳои рӯзғор, ғӯзапоя, Ӣ';
    const broken = 'Ҷамшед Қодиров: ҳоҷатҳои<br>рӯзғор, ғӯзапоя, Ӣ';
    const rows = [['t-large', long], ['t-code', long], ['t-title', long], ['t-row', long], ['t-body', long], ['t-label', long], ['t-sub', long], ['t-num', broken], ['t-tab', broken]];
    return panel('type', rows.map(([cls, text]) => `<div class="spec-type"><span class="t-num accent-ink">.${cls}</span><p class="${cls}">${text}</p></div>`));
  };

  /* ---- pictures --------------------------------------------------------- */
  const pictures = (c) => {
    const k = c.kit, p = c.world.people, r = c.world.rooms;
    // One sample id for each glaze, so all six show round and square.
    const six = [['madina', 'Мадина'], ['jamshed', 'Ҷамшед'], ['zarina', 'Зарина'], ['farrukh', 'Фаррух'], ['bobo', 'Бобо'], ['ocha', 'Оча']];
    const line = (items) => `<div class="spec-line">${items.join('')}</div>`;
    const cell = (pic, label) => `<span class="spec-cell">${pic}<span class="t-num ink-2">${label}</span></span>`;
    return panel('pictures', [
      `<p class="spec-pad t-num ink-2">${six.map(([id]) => k.glaze(id)).join(', ')}</p>`,
      line(six.map(([id, name]) => cell(k.avatar({ id, name, kind: 'person' }), ''))),
      line(six.map(([id, name]) => cell(k.avatar({ id, name, kind: 'group' }), ''))),
      line([32, 40, 48, 96].map((size) => cell(k.avatar(p.zarina, { size }), String(size)))),
      line([32, 40, 48, 96].map((size) => cell(k.avatar(r.oila, { size }), String(size)))),
      line([cell(k.avatar(r.saved), 'saved'), cell(k.avatar({ deleted: true }), 'deleted'), cell(k.avatar(r.mahalla), 'channel'), cell(k.avatar(r.sinf), 'Синфи 11')]),
      line(Object.values(p).slice(0, 6).map((person) => cell(k.avatar(person), person.id))),
    ]);
  };

  /* ---- the drawn pictures ------------------------------------------------ */
  const drawings = (c) => {
    const k = c.kit, p = c.world.people, r = c.world.rooms;
    const four = [p.ocha, p.zarina, p.umed, r.oila];
    return panel('drawings: 128, 52, 40, 32', [128, 52, 40, 32].map((size) => `<div class="spec-line">${(size === 128 ? four.slice(0, 2) : four).map((e) => k.avatar(e, { size })).join('')}</div>${size === 128 ? `<div class="spec-line">${four.slice(2).map((e) => k.avatar(e, { size })).join('')}</div>` : ''}`));
  };

  /* ---- identity --------------------------------------------------------- */
  const identity = (c) => {
    const k = c.kit, p = c.world.people, r = c.world.rooms;
    return panel('identity: a person, a group, a channel', [
      k.identity({ entity: p.jamshed, sub: [`@${p.jamshed.handle}`, [k.seen(p.jamshed), k.clock(p.jamshed)].join(', ')] }),
      `<div class="spec-pad" style="padding-bottom:16px">${k.button({ label: c.t('sys.write'), kind: 'filled', go: 'systems/chat' })}</div>`,
      k.identity({ entity: r.oila, sub: c.t('sys.members', { n: r.oila.members.length }) }),
      k.identity({ entity: r.mahalla, sub: `@${r.mahalla.handle}` }),
      `<p class="spec-pad t-body">${c.esc(r.mahalla.about)}</p>`,
      k.section({ children: k.row({ title: c.t('sys.language'), meta: c.t('sys.language_value'), go: 'systems/sheet' }) }),
    ]);
  };

  /* ---- rows ------------------------------------------------------------- */
  const chatRow = (c, chat, { go = 'systems/chat', open } = {}) => {
    const k = c.kit;
    const e = c.world.get(chat.id);
    const last = chat.last;
    const mine = last.from === 'me';
    let pre, sub = last.text ?? '';
    if (last.voice !== undefined) { pre = { icon: 'mic' }; sub = `${c.t('kit.voice')}, 0:${String(last.voice).padStart(2, '0')}`; }
    if (last.photo) pre = { icon: 'photo' };
    if (last.file) pre = { icon: 'description' };
    if (mine && last.state === 'read') pre = { icon: 'done_all' };
    if (last.state === 'failed') pre = { icon: 'error', tone: 'loss' };
    const who = e.kind === 'group' && !mine ? c.world.people[last.from]?.name.split(' ')[0] : undefined;
    return k.row({
      lead: k.avatar(e), title: e.kind === 'saved' ? c.t('kit.saved') : e.name, sub, who, pre,
      meta: k.when(chat.time), trail: k.badge(chat.unread, { muted: chat.muted }),
      unread: chat.unread > 0, muted: chat.muted, pinned: chat.pinned, go,
      swipe: { icon: 'archive', label: c.t('sys.archive'), act: 'archive', id: chat.id, open },
    });
  };
  // Archiving is done and reversible: the row goes, the snack can bring it back.
  const archive = (c) => (e, b) => {
    const box = b.closest('.swipe');
    const next = box.nextSibling;
    const list = box.parentElement;
    box.classList.remove('open', 'moving');
    box.remove();
    c.kit.snack({ text: c.t('sys.archived'), undo: () => list.insertBefore(box, next) });
  };
  const byId = (c, id) => c.world.chats.find((x) => x.id === id);
  const rows = (c) => {
    const k = c.kit, madina = c.world.people.madina;
    const mark = (html, cls) => html.replace('class="row ', `class="row ${cls} `);
    return panel('rows: pinned failed, unread, muted, voice, swiped, read, pressed, focused, person', [
      chatRow(c, byId(c, 'oila')), chatRow(c, byId(c, 'ocha')), chatRow(c, byId(c, 'mahalla')), chatRow(c, byId(c, 'zarina'), { open: true }),
      chatRow(c, byId(c, 'umed')), mark(chatRow(c, byId(c, 'brigada')), 'is-pressed'), mark(chatRow(c, byId(c, 'sinf')), 'is-focus'),
      k.row({ lead: k.avatar(madina), title: madina.name, sub: [k.seen(madina), k.clock(madina)].filter(Boolean).join(', '), go: 'systems/chat' }),
    ]);
  };

  /* ---- settings --------------------------------------------------------- */
  const settings = (c) => {
    const k = c.kit, t = c.t, me = c.world.people.ocha;
    return panel('settings', [
      k.section({ title: t('sys.notifications'), children: [
        k.switchRow({ name: 'spec-sound', title: t('sys.sound'), on: true }),
        k.switchRow({ name: 'spec-preview', title: t('sys.preview'), on: false }),
        k.radioRow({ name: 'spec-theme', value: 'night', title: t('sys.night'), on: true }),
        k.radioRow({ name: 'spec-theme', value: 'day', title: t('sys.day') }),
        k.checkRow({ name: 'spec-add', value: 'ocha', lead: k.avatar(me, { size: 40 }), title: me.name, sub: t('sys.in_group'), on: true }),
      ] }),
      k.section({ title: t('sys.data'), foot: c.esc(t('sys.settings_foot')), children: [
        k.row({ title: t('sys.language'), meta: t('sys.language_value'), go: 'systems/sheet' }),
        k.switchRow({ name: 'spec-mobile', title: t('sys.long_title') }),
        k.row({ title: t('sys.passcode'), sub: t('sys.passcode_why'), disabled: true }),
        k.row({ title: t('sys.logout'), danger: true, go: 'systems/dialog' }),
      ] }),
    ]);
  };

  const firstLevel = (c) => {
    const k = c.kit, t = c.t;
    return panel('first level of settings: leadIcon', [
      k.section({ children: [
        k.row({ leadIcon: 'notifications', title: t('sys.notifications'), go: 'systems/sheet' }),
        k.row({ leadIcon: 'shield', title: t('sys.privacy'), go: 'systems/sheet' }),
        k.row({ leadIcon: 'data_usage', title: t('sys.data'), go: 'systems/sheet' }),
        k.row({ leadIcon: 'devices', title: t('sys.devices'), meta: '3', go: 'systems/sheet' }),
        k.row({ leadIcon: 'language', title: t('sys.language'), meta: t('sys.language_value'), go: 'systems/sheet' }),
        k.row({ leadIcon: 'lock', title: t('sys.passcode'), sub: t('sys.passcode_why'), disabled: true }),
        k.row({ leadIcon: 'logout', title: t('sys.logout'), danger: true, go: 'systems/dialog' }),
      ] }),
    ]);
  };

  /* ---- controls --------------------------------------------------------- */
  const controls = (c) => {
    const k = c.kit, t = c.t;
    const add = (html, cls) => html.replace('class="btn ', `class="btn ${cls} `);
    const states = [['sys.rest', ''], ['sys.pressed', 'is-pressed'], ['sys.focused', 'is-focus'], ['sys.busy', 'busy'], ['sys.disabled', 'disabled']];
    const make = (kind, label, state) => {
      if (state === 'busy') return k.button({ kind, label: t(kind === 'danger' ? 'sys.deleting' : 'sys.sending_code'), busy: true });
      if (state === 'disabled') return k.button({ kind, label, disabled: true });
      return add(k.button({ kind, label, act: 'noop' }), state);
    };
    const grid = states.map(([name, state]) => `<p class="spec-state t-num ink-2">${c.esc(t(name))}</p><div class="spec-trio">${make('filled', t('sys.continue'), state)}${make('plain', t('sys.change'), state)}${make('danger', t('sys.delete'), state)}</div>`).join('');
    return panel('controls: filled, plain, danger', [
      `<div class="spec-pad">${grid}${k.button({ label: t('sys.long_button'), act: 'noop' })}</div>`,
      `<div class="spec-line">${k.badge(2)}${k.badge(14)}${k.badge(1000)}${k.badge(1, { muted: true })}${k.badge(14, { muted: true })}</div>`,
    ]);
  };

  /* ---- fields ----------------------------------------------------------- */
  const fields = (c) => {
    const k = c.kit, t = c.t;
    return panel('fields', `<div class="spec-pad spec-stack">${[
      k.field({ label: t('sys.name'), placeholder: t('sys.name_ph') }),
      k.field({ label: t('sys.handle'), prefix: '@', value: 'nekruz_r', hint: t('sys.handle_hint') }),
      k.field({ label: t('sys.name'), value: 'Некруз' }).replace('class="field-box"', 'class="field-box is-focus"'),
      k.field({ label: t('sys.phone'), prefix: '+992', value: '92 000', inputmode: 'tel', error: t('sys.phone_error') }),
      k.field({ kind: 'code', label: t('sys.code'), value: '482' }),
      k.field({ kind: 'search', value: 'Зарина' }),
      k.field({ kind: 'area', label: t('sys.about'), value: c.world.people.me.bio }),
    ].join('')}</div>
<div class="spec-line">${k.iconButton({ icon: 'search', label: t('kit.search'), act: 'noop' })}${k.iconButton({ icon: 'more_vert', label: t('sys.more'), act: 'noop' }).replace('class="ib ', 'class="ib is-pressed ')}${k.iconButton({ icon: 'call', label: t('sys.call'), act: 'noop' }).replace('class="ib ', 'class="ib is-focus ')}<span class="spec-fab">${k.fab({ label: t('kit.message'), act: 'noop' })}</span></div>`);
  };

  /* ---- messages --------------------------------------------------------- */
  const bubbles = (c) => {
    const k = c.kit, p = c.world.people;
    const z = { from: 'zarina', author: p.zarina.name, picture: p.zarina };
    const me = { from: 'me', mine: true };
    // chains() decides the groups: five minutes, one sender.
    const thread = [
      { ...z, text: 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем', time: '08:12' },
      { ...z, text: 'Соати 7, бо вақти мо', time: '08:12' },
      { ...z, text: 'Дер накунед', time: '08:13' },
      { from: 'farrukh', author: p.farrukh.name, picture: p.farrukh, reply: { author: 'Зарина', text: 'Соати 7, бо вақти мо' }, text: 'Мо видео занг мезанем', time: '08:30', edited: true },
      { ...me, text: 'Пулро бегоҳ мефиристам', time: '13:05', state: 'sending' },
      { ...me, text: 'Фардо занг мезанам', time: '13:05', state: 'sent' },
      { ...me, text: 'То 5 аз кор мебароям, мерасам', time: '13:05', state: 'read' },
      { ...me, id: 'spec-failed', text: 'Ба бобо гӯед, ки ман хубам', time: '13:12', state: 'failed' },
      { from: 'ocha', text: 'Ҳа', time: '13:13' },
      { from: 'ocha', text: 'Хайр писарам. Бобот пурсид, кай меоӣ. Ман гуфтам, ки то баҳор кор дорӣ, баъд меоӣ.', time: '13:14' },
    ];
    const chain = k.chains(thread);
    return chatPanel('bubbles', thread.map((m, i) => k.bubble({ ...m, chain: chain[i] })));
  };

  const media = (c) => {
    const k = c.kit;
    return chatPanel('photos: away, loading, failed with a preview; no preview; here; map with caption', [
      k.bubble({ photo: { size: '240 КБ', w: 16, h: 9, art: 'non', alt: 'Нони гарм аз танӯр', id: 'spec-away' }, time: '12:40' }),
      k.bubble({ photo: { size: '410 КБ', w: 16, h: 9, art: 'map', alt: 'Нақшаи кӯчаҳое, ки об намешавад', state: 'loading', id: 'spec-loading' } }),
      k.bubble({ photo: { size: '240 КБ', w: 16, h: 9, art: 'non', alt: 'Нони гарм аз танӯр', state: 'failed', id: 'spec-lost' } }),
      k.bubble({ photo: { size: '240 КБ', w: 16, h: 9, alt: 'Нони гарм аз танӯр', id: 'spec-plain' } }),
      k.bubble({ mine: true, photo: { w: 4, h: 3, alt: 'Нони гарм аз танӯр', state: 'here', art: 'non', id: 'spec-non' }, time: '12:40', state: 'read' }),
      k.bubble({ photo: { w: 16, h: 9, alt: 'Нақшаи кӯчаҳое, ки об намешавад', state: 'here', art: 'map', id: 'spec-map' }, text: 'Дар ин кӯчаҳо об намешавад', time: '11:05' }),
    ]);
  };

  const sound = (c) => {
    const k = c.kit;
    return chatPanel('sound and files', [
      k.bubble({ voice: { ...c.world.messages.ocha[3].voice, played: false, id: 'v1' }, time: '12:38' }),
      k.bubble({ voice: { ...c.world.messages.ocha[3].voice, state: 'playing', progress: 0.45, id: 'v2' }, time: '12:39' }),
      k.bubble({ mine: true, voice: { ...c.world.messages.ocha[3].voice, state: 'playing', progress: 0.3, id: 'v3' }, time: '12:39', state: 'read' }),
      k.bubble({ mine: true, voice: { seconds: 7, size: '15 КБ', id: 'v5' }, time: '12:39', state: 'read' }),
      k.bubble({ voice: { seconds: 95, size: '190 КБ', state: 'loading', id: 'v4' }, time: '12:40' }),
      k.unreadLine(),
      k.bubble({ file: { name: 'рӯйхат_бозор.pdf', size: '180 КБ', id: 'f1' }, time: '09:15' }),
      k.bubble({ file: { name: 'рӯйхат_бозор.pdf', size: '180 КБ', state: 'here', id: 'f2' }, time: '09:15' }),
      k.bubble({ file: { name: 'Шартномаи иҷораи хонаи истиқоматӣ барои соли 2027.docx', size: '1,2 МБ', state: 'loading', id: 'f3' }, time: '09:20' }),
      k.bubble({ mine: true, file: { name: 'суруди_модар.mp3', size: '3,4 МБ', state: 'here', id: 'f4' }, time: '09:21', state: 'sent' }),
    ]);
  };

  const videos = (c) => {
    const k = c.kit;
    const video = { video: true, seconds: 34, size: '8,2 МБ', w: 16, h: 9, art: 'non' };
    return chatPanel('video: away, here; going out: photo, waiting for a line, file', [
      k.bubble({ photo: { ...video, id: 'vid-away' }, time: '12:40' }),
      k.bubble({ photo: { ...video, state: 'here', id: 'vid-here', act: 'noop' }, time: '12:41' }),
      k.bubble({ mine: true, photo: { size: '3,1 МБ', w: 16, h: 9, art: 'non', state: 'uploading', id: 'up-photo' }, time: '12:42', state: 'sending' }),
      k.bubble({ mine: true, photo: { ...video, state: 'uploading', offline: true, id: 'up-video' }, time: '12:43', state: 'sending', offline: true }),
      k.bubble({ mine: true, file: { video: true, seconds: 34, name: 'тӯй_2026.mp4', size: '8,2 МБ', state: 'uploading', id: 'up-file' }, time: '12:44', state: 'sending' }),
    ]);
  };

  const lines = (c) => {
    const k = c.kit;
    return chatPanel('lines and composer: idle, text, reply, recording, closed', [
      k.dayLine('today'), k.unreadLine(), k.systemLine(c.t('sys.added')),
      k.systemLine(c.t('sys.missed'), { icon: 'call_missed', tone: 'loss', action: { label: c.t('sys.call'), act: 'noop' } }),
      k.systemLine(c.t('sys.called'), { icon: 'call', action: { label: c.t('sys.call'), act: 'noop' } }),
      '<div class="spec-composers">',
      k.composer(), k.composer({ value: 'Ҳа, меоям' }),
      k.composer({ reply: { author: 'Зарина', text: 'Соати 7, бо вақти мо' } }),
      k.composer({ state: 'recording', seconds: 7 }), k.composer({ state: 'closed' }),
      '</div>',
    ]);
  };

  const waiting = (c) => {
    const k = c.kit, t = c.t;
    return panel('waiting and offline', [
      k.banner(),
      k.skeleton({ rows: 3 }),
      k.skeleton({ rows: 1, kind: 'person' }),
      `<div class="spec-chatbox">${k.skeleton({ rows: 3, kind: 'bubbles' })}</div>`,
      k.working({ label: t('sys.updating') }),
      `<div class="spec-pad">${k.snackbar({ text: t('sys.chat_deleted'), action: t('kit.undo') })}</div>`,
    ]);
  };

  const empty = (c) => c.kit.page({
    header: c.kit.header({ title: c.t('kit.tab.chats'), large: true }),
    children: c.kit.empty({ title: c.t('sys.empty_title'), body: c.t('sys.empty_body'), action: { label: c.t('sys.find_people'), kind: 'filled', go: 'systems/list' } }),
  });

  /* ---- largest text: --ts 1.5, set on the panel in mount() --------------- */
  const largest = (c) => {
    const k = c.kit, t = c.t;
    return panel('largest text: rows, a settings value, switch', [
      chatRow(c, byId(c, 'oila')), chatRow(c, byId(c, 'mahalla')), chatRow(c, byId(c, 'brigada')),
      k.row({ leadIcon: 'language', title: t('sys.language'), meta: t('sys.language_value'), go: 'systems/sheet' }),
      k.row({ lead: k.avatar(c.world.people.madina), title: c.world.people.madina.name, sub: [k.seen(c.world.people.madina), k.clock(c.world.people.madina)].join(', '), wrap: true, go: 'systems/chat' }),
      k.switchRow({ name: 'spec-large', title: t('sys.long_title') }),
      `<div class="spec-pad spec-stack">${k.field({ label: t('sys.handle'), prefix: '@', value: 'nekruz_r' })}${k.button({ label: t('sys.continue'), kind: 'filled', act: 'noop' })}</div>`,
    ]);
  };
  const largestChat = (c) => {
    const k = c.kit, p = c.world.people;
    return c.kit.page({
      ground: 'chat',
      header: k.header({ back: true, lead: k.avatar(p.ocha, { size: 40 }), title: p.ocha.name, subtitle: [k.seen(p.ocha), k.clock(p.ocha)].join(', '), actions: [{ icon: 'call', label: c.t('sys.call'), act: 'noop' }, { icon: 'more_vert', label: c.t('sys.more'), act: 'noop' }] }),
      children: [
        k.dayLine('today'),
        k.bubble({ author: p.zarina.name, picture: p.zarina, reply: { author: 'Зарина', text: 'Соати 7, бо вақти мо' }, text: 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем', time: '08:12', edited: true }),
        k.bubble({ voice: { seconds: 95, size: '190 КБ', id: 'big-v' }, time: '12:40' }),
        k.bubble({ photo: { size: '240 КБ', w: 16, h: 9, art: 'non', id: 'big-p' }, time: '12:40' }),
        k.bubble({ mine: true, text: 'Ҳа', time: '13:05', state: 'read' }),
        k.bubble({ mine: true, text: 'То 5 аз кор мебароям, мерасам', time: '13:05', state: 'read' }),
      ],
      foot: k.composer({ value: 'Ҳа, меоям' }),
    });
  };

  const PANELS = { colour, type, pictures, drawings, identity, rows, settings, first: firstLevel, controls, fields, bubbles, media, sound, videos, lines, waiting, empty, largest, 'largest-chat': largestChat };

  S.screen('systems/specimen', {
    dept: 'systems', title: 'Specimen', states: Object.keys(PANELS),
    why: 'Every component in every state, to judge the kit from two pictures.',
    render: (c) => (PANELS[c.state] ?? colour)(c),
    mount(el, c) {
      if (c.state.startsWith('largest')) el.style.setProperty('--ts', '1.5');
      // A panel is read from its top, not from the newest message.
      const body = el.querySelector('.body');
      if (body && c.state !== 'largest-chat') body.scrollTop = 0;
      if (body && c.state === 'largest-chat') body.scrollTop = body.scrollHeight;
      c.kit.on(el, {
        noop() {},
        archive: archive(c),
        reply() { c.kit.snack({ text: c.t('sys.sample_only') }); },
        retry(e, b) {
          const msg = b.closest('.msg');
          const again = (state) => {
            const holder = document.createElement('div');
            holder.innerHTML = c.kit.bubble({ id: 'spec-failed', mine: true, text: 'Ба бобо гӯед, ки ман хубам', time: '13:06', state });
            return holder.firstElementChild;
          };
          const pending = again('sending');
          msg.replaceWith(pending);
          setTimeout(() => { const done = again('sent'); pending.replaceWith(done); c.kit.light(done.querySelector('.bubble')); }, 1200);
        },
        attach() { c.kit.snack({ text: c.t('sys.sample_only') }); },
        record() { c.kit.snack({ text: c.t('sys.sample_only') }); },
        send() { c.kit.snack({ text: c.t('sys.sample_only') }); },
        'cancel-record'() { c.kit.snack({ text: c.t('sys.sample_only') }); },
        'cancel-reply'(e, b) { b.closest('.composer-reply').remove(); },
        'cancel-upload'(e, b) { b.closest('.msg').remove(); },
      });
    },
  });

  /* ---- real frames, so the runtime is tested too ------------------------ */
  const list = (c) => c.kit.page({
    header: c.kit.header({ title: c.t('kit.tab.chats'), large: true, actions: [
      { icon: 'search', label: c.t('kit.search'), act: 'search' },
      { icon: 'edit_square', label: c.t('kit.message'), go: 'systems/sheet', only: 'ios' },
    ] }),
    children: c.world.chats.map((x) => chatRow(c, x)),
    fab: c.kit.fab({ label: c.t('kit.message'), go: 'systems/sheet' }),
  });
  S.screen('systems/list', {
    dept: 'systems', title: 'Frame: chat list', tab: 'chats', render: list,
    why: 'The tab root frame: large header, rows, FAB, tab bar.',
    mount(el, c) { c.kit.on(el, { search() { c.kit.snack({ text: c.t('sys.sample_only') }); }, archive: archive(c) }); },
  });

  const message = (c, m, i, chain) => {
    if (m.day) return c.kit.dayLine(m.day);
    if (m.unread) return c.kit.unreadLine();
    return c.kit.bubble({ ...m, chain, id: `ocha-${i}`, mine: m.from === 'me', photo: m.photo && { art: 'non', ...m.photo } });
  };
  const chat = (c) => {
    const p = c.world.people.ocha, k = c.kit;
    return k.page({
      ground: 'chat',
      header: k.header({
        back: true, lead: k.avatar(p, { size: 40 }), title: p.name,
        subtitle: [k.seen(p), k.clock(p)].filter(Boolean).join(', '),
        actions: [{ icon: 'call', label: c.t('sys.call'), act: 'call' }, { icon: 'more_vert', label: c.t('sys.more'), act: 'more' }],
      }),
      children: ((chain) => c.world.messages.ocha.map((m, i) => message(c, m, i, chain[i])))(k.chains(c.world.messages.ocha)),
      foot: k.composer(),
    });
  };
  const chatMenu = (c) => [
    { icon: 'search', label: c.t('sys.find'), act: 'find' },
    { icon: 'notifications_off', label: c.t('sys.mute'), act: 'mute' },
    { icon: 'delete', label: c.t('sys.delete'), go: 'systems/dialog', danger: true },
  ];
  const chatActions = (el, c) => {
    const k = c.kit;
    const thread = el.querySelector('.thread');
    const body = el.querySelector('.body');
    const setComposer = (o) => { el.querySelector('.foot').innerHTML = k.composer(o); };
    const say = (o) => {
      const holder = document.createElement('div');
      const id = `sent-${thread.children.length}`;
      holder.innerHTML = k.bubble({ id, mine: true, time: c.world.now, state: 'sending', ...o });
      const pending = holder.firstElementChild;
      thread.append(pending);
      body.scrollTop = body.scrollHeight;
      setTimeout(() => {
        holder.innerHTML = k.bubble({ id, mine: true, time: c.world.now, state: 'sent', ...o });
        const done = holder.firstElementChild;
        pending.replaceWith(done);
        k.light(done.querySelector('.bubble'));
      }, 1200);
    };
    let recording = 0;
    let seconds = 0;
    const stopRecording = () => { clearInterval(recording); recording = 0; setComposer(); };
    k.on(el, {
      call() { k.snack({ text: c.t('sys.no_call') }); },
      more(e, b) { k.openMenu(b, chatMenu(c), (act) => { if (act !== 'menu') k.snack({ text: c.t('sys.sample_only') }); }); },
      attach() { k.snack({ text: c.t('sys.sample_only') }); },
      reply(e, b) {
        const msg = [...thread.querySelectorAll('.msg')].find((n) => n.dataset.msg === b.dataset.msg);
        const author = msg.classList.contains('mine') ? c.world.people.me.name : c.world.people.ocha.name;
        const words = msg.querySelector('.text')?.firstChild.textContent;
        setComposer({ reply: { author, text: words ?? c.t('kit.message') } });
        el.querySelector('.composer textarea').focus();
      },
      'cancel-reply'() { setComposer(); },
      record() {
        seconds = 0;
        setComposer({ state: 'recording' });
        recording = setInterval(() => {
          if (!el.isConnected) { clearInterval(recording); return; }
          setComposer({ state: 'recording', seconds: ++seconds });
        }, 1000);
      },
      'cancel-record': stopRecording,
      send() {
        if (recording) { const length = Math.max(1, seconds); stopRecording(); say({ voice: { seconds: length, size: `${length * 2} КБ` } }); return; }
        const area = el.querySelector('.composer textarea');
        const text = area.value.trim();
        if (!text) return;
        setComposer();
        el.querySelector('.composer textarea').focus();
        say({ text });
      },
    });
  };
  S.screen('systems/chat', {
    dept: 'systems', title: 'Frame: chat', render: chat, mount: chatActions,
    why: 'The chat frame: header with a person, bubbles, composer.',
  });

  S.screen('systems/menu', {
    dept: 'systems', title: 'Frame: menu', render: chat,
    why: 'The overflow menu, open.',
    mount(el, c) {
      chatActions(el, c);
      const anchor = el.querySelector('[data-act=more]');
      c.kit.openMenu(anchor, chatMenu(c), () => {});
      document.activeElement?.blur();
    },
  });

  S.screen('systems/sheet', {
    dept: 'systems', title: 'Frame: sheet', kind: 'sheet', over: 'systems/list',
    why: 'The sheet, with rows that change something.',
    render: (c) => c.kit.sheet({
      title: c.t('sys.theme'),
      children: [
        c.kit.radioRow({ name: 'theme', value: 'night', title: c.t('sys.night'), on: c.theme === 'night', set: 'theme=night' }),
        c.kit.radioRow({ name: 'theme', value: 'day', title: c.t('sys.day'), on: c.theme === 'day', set: 'theme=day' }),
        c.kit.switchRow({ name: 'spec-sound', title: c.t('sys.sound'), on: true }),
      ],
      actions: c.kit.button({ label: c.t('sys.done'), kind: 'filled', close: true }),
    }),
  });

  S.screen('systems/dialog', {
    dept: 'systems', title: 'Frame: dialog', kind: 'dialog', over: 'systems/list',
    why: 'The dialog, for the one loss that cannot be undone.',
    render: (c) => c.kit.dialog({
      title: c.t('sys.delete_q'), body: c.t('sys.delete_body'),
      actions: [c.kit.button({ label: c.t('sys.delete'), kind: 'danger', act: 'delete' }), c.kit.button({ label: c.t('kit.cancel'), close: true })],
    }),
    mount(el, c) {
      c.kit.on(el, { delete() { c.closeOverlay(); c.kit.snack({ text: c.t('sys.chat_deleted') }); } });
    },
  });
})();
