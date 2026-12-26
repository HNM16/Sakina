// The sample people. Shared by every department so the app reads as one world.
// All invented. People write the way people write: Tajik, Russian, both.
// Nekruz is in Moscow (UTC+3); his family is in Khujand (UTC+5).
(() => {
  const p = (id, name, handle, extra = {}) => ({ id, kind: 'person', name, handle, city: 'khujand', offset: 2, ...extra });
  const people = {
    me: p('me', 'Некруз Раҳимов', 'nekruz_r', { city: 'moscow', offset: 0, bio: 'Дар Маскав, то баҳор', phone: '+992 00 000 00 00' }),
    ocha: p('ocha', 'Оча', null, { lastSeen: 'online' }),
    zarina: p('zarina', 'Зарина Раҳимова', 'zarina_rah', { lastSeen: '5m' }),
    bobo: p('bobo', 'Бобоҷон', null, { lastSeen: 'yesterday' }),
    farrukh: p('farrukh', 'Фаррух Назаров', 'farrukh_n', { city: 'moscow', offset: 0, lastSeen: '1h' }),
    madina: p('madina', 'Мадина', 'madina_s', { lastSeen: '20m' }),
    umed: p('umed', 'Умед Каримов', 'umed_k', { city: 'yekaterinburg', offset: 2, lastSeen: '3h' }),
    shahlo: p('shahlo', 'Шаҳло Ғафурова', 'shahlo_gh', { city: 'dushanbe', offset: 2, lastSeen: 'week' }),
    alisher: p('alisher', 'Алишер', 'alisher_usto', { city: 'moscow', offset: 0, lastSeen: 'online' }),
    jamshed: p('jamshed', 'Ҷамшед Қодиров', 'jamshed_q', { city: 'dushanbe', offset: 2, lastSeen: 'yesterday' }),
  };
  const rooms = {
    oila: { id: 'oila', kind: 'group', name: 'Оила', members: ['me', 'ocha', 'zarina', 'bobo', 'farrukh', 'madina', 'jamshed'], owner: 'zarina', admins: ['me'] },
    brigada: { id: 'brigada', kind: 'group', name: 'Бригада, Химки', members: ['me', 'farrukh', 'alisher', 'umed'], owner: 'alisher', admins: [] },
    sinf: { id: 'sinf', kind: 'group', name: 'Синфи 11 «Б»', members: ['me', 'shahlo', 'umed', 'jamshed', 'madina'], owner: 'shahlo', admins: ['jamshed'] },
    mahalla: { id: 'mahalla', kind: 'channel', name: 'Маҳаллаи Гулистон', handle: 'guliston_mahalla', about: 'Эълонҳои маҳалла: об, барқ, ҷамъомад.', subscribers: 184, joined: true },
    kitob: { id: 'kitob', kind: 'channel', name: 'Китобхонаи Зарина', handle: 'zarina_kitob', about: 'Ҳар ҳафта як китоб.', subscribers: 37, joined: false },
    saved: { id: 'saved', kind: 'saved' },
  };
  // state: sending | sent (one tick) | read (two ticks) | failed. Sizes are bytes as shown.
  const m = (from, text, time, extra = {}) => ({ from, text, time, ...extra });
  const messages = {
    ocha: [
      { day: 'yesterday' },
      m('ocha', 'Нонатро хӯрдӣ?', '20:14'),
      m('me', 'Ҳа оча, ош пухтем бо бачаҳо', '20:20', { state: 'read' }),
      m('ocha', null, '20:31', { voice: { seconds: 42, size: '86 КБ', played: true } }),
      m('me', 'Фардо занг мезанам, пас аз кор', '20:33', { state: 'read' }),
      { day: 'today' },
      m('ocha', 'Хайр писарам. Бобот пурсид, кай меоӣ', '09:02'),
      { unread: 2 },
      m('ocha', null, '12:40', { photo: { art: 'non', size: '240 КБ', w: 4, h: 3, alt: 'Нони гарм аз танӯр' }, text: 'Имрӯз нон пухтам' }),
      m('ocha', 'Ба ту ҳам мефиристодам, агар мерасид', '12:41'),
    ],
    oila: [
      { day: 'today' },
      { system: 'added', by: 'zarina', who: 'jamshed', time: '08:10' },
      m('zarina', 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем', '08:12'),
      m('farrukh', 'Мо видео занг мезанем, соати чанд?', '08:30', { reply: 2 }),
      m('zarina', 'Соати 7, бо вақти мо', '08:31'),
      m('me', 'То 5 аз кор мебароям, мерасам', '08:44', { state: 'read' }),
      m('bobo', null, '08:52', { voice: { seconds: 18, size: '37 КБ' } }),
      m('madina', null, '09:15', { file: { name: 'рӯйхат_бозор.pdf', size: '180 КБ' } }),
      m('me', 'Пулро бегоҳ мефиристам', '13:05', { state: 'sending' }),
      m('me', 'Ба бобо гӯед, ки ман хубам', '13:06', { state: 'failed' }),
    ],
    brigada: [
      { day: 'today' },
      m('alisher', 'Завтра начинаем в 7:30, не в 8. Кран приедет раньше', '18:20'),
      m('umed', 'Понял', '18:22'),
      m('farrukh', 'Каски новые привезли?', '18:25'),
    ],
    mahalla: [
      { day: 'today' },
      m('mahalla', 'Фардо аз соати 10 то 14 об намешавад. Лутфан захира кунед.', '11:00'),
      m('mahalla', null, '11:05', { photo: { art: 'map', size: '410 КБ', w: 16, h: 9, alt: 'Нақшаи кӯчаҳое, ки об намешавад' }, text: 'Кӯчаҳое, ки дахл доранд' }),
    ],
  };
  const chats = [
    { id: 'oila', last: { from: 'me', text: 'Ба бобо гӯед, ки ман хубам', state: 'failed' }, time: '13:06', unread: 0, pinned: true },
    { id: 'ocha', last: { from: 'ocha', text: 'Ба ту ҳам мефиристодам, агар мерасид' }, time: '12:41', unread: 2 },
    { id: 'mahalla', last: { from: 'mahalla', photo: true, text: 'Кӯчаҳое, ки дахл доранд' }, time: '11:05', unread: 1, muted: true },
    { id: 'zarina', last: { from: 'zarina', voice: 7 }, time: '10:18', unread: 0 },
    { id: 'brigada', last: { from: 'farrukh', text: 'Каски новые привезли?' }, time: 'yesterday', unread: 14 },
    { id: 'saved', last: { from: 'me', text: 'Рақами паспорт, нусха' , file: true }, time: 'yesterday', unread: 0 },
    { id: 'umed', last: { from: 'me', text: 'Дар Екатеринбург сард аст?', state: 'read' }, time: 'mon', unread: 0 },
    { id: 'sinf', last: { from: 'shahlo', text: 'Кӣ аксҳои солҳои мактабро дорад?' }, time: 'sun', unread: 0, muted: true },
    { id: 'shahlo', last: { from: 'shahlo', text: 'Раҳмат!' }, time: '12.12', unread: 0 },
  ];
  const devices = [
    { id: 'd1', name: 'Redmi A3', platform: 'Android 14', city: 'moscow', current: true, last: 'online' },
    { id: 'd2', name: 'Lenovo IdeaPad', platform: 'Windows', city: 'moscow', last: 'yesterday' },
    { id: 'd3', name: 'Samsung A05', platform: 'Android 13', city: 'khujand', last: '12.12' },
  ];
  const usage = { month: 34, limit: 200, photos: 19, voice: 9, files: 6, onPhone: 212 };
  window.Sakina.world = { now: '13:07', people, rooms, messages, chats, devices, usage, get: (id) => people[id] ?? rooms[id] };
})();
