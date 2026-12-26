// What both halves of Conversations stand on. Owned by the manager: ask, do not edit.
// A and B never call each other. They meet in Sakina.world, and only through these.
//
//   const V = window.Sakina.conversations;
//
//   A MESSAGE'S ID is its place in world.messages[chatId]: 0, 1, 2… Nothing is ever cut out of
//   that list; a deleted message gets `gone: true` and is not drawn. `reply` and `m=` hold an id.
//
//   V.say(chatId, {text|photo|voice|file, reply, fwd, state, later}) -> id
//        adds my message at world.now (with a «today» line if there is none), clears the unread
//        count and the draft, and moves the chat to the front of world.chats. state: 'sending'.
//   V.set(chatId, id, patch)      changes one message (state, text, edited, gone…)
//   V.setChat(chatId, patch)      changes one row (pinned, muted, archived, unread, draft, removed)
//        All three send `conversations:changed` on document, detail {chat, id}.
//   V.chat(chatId)                the row of world.chats, or undefined
//   V.name(c, id)                 «Вы», «Избранное», or the name
//   V.preview(c, m) -> {icon, text}   what a message is in one line; icon is undefined for text
//   V.dayName(c, day)             «Сегодня», «Понедельник», «12 декабря»: a day written in full
//   V.day(c, chatId, id)          the same for the day above that message
//   V.when(c, chatId, id)         the same for a row: '08:12' if today, else «вчера», «пн», '12.12'
//   V.shift('13:07', 2)           '15:07'
//   V.blocked(id)                 true for a person I blocked (People keeps the list in Sakina.prefs)
//   V.clock(c, person)            «там 15:07» when their clock differs from mine; '' otherwise, and for
//                                 a group, which has no clock
//   V.night(person, now)          true in the app's night (world.night) on their clock, if it differs
//                                 from mine
//   V.morning(person)             {there: '7:00', here: '5:00'}: when their night ends, on both clocks
//   V.fold(text)                  for search: lower case, and ғ ӣ қ ӯ ҳ ҷ as г и к у х ч, because
//                                 half of our people type Tajik on a Russian keyboard
//   V.recording(chatId)           seconds of a voice message recorded and not sent (b-chat.js), or undefined
//   V.snack({text, undo})         kit.snack: the kit takes it away on another page and keeps it off
//                                 what is written
//   V.hold(el, selector, fn)      fn(node) after a 400 ms hold, a right click or the menu key.
//                                 Moving 8px gives up. The tap that ends the hold is swallowed.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const m = (from, text, time, extra = {}) => ({ from, text, time, ...extra });
  const wave = (values) => values.split(' ').map(Number); // measured loudness, 0..31

  /* ---- chats the shared world lists but does not contain ---------------- */
  Object.assign(W.messages, {
    zarina: [
      { day: 'yesterday' },
      m('zarina', 'Ака, оча мегӯяд, ки хуб намехӯрӣ. Рост аст?', '21:02'),
      m('me', 'Мехӯрам, мехӯрам. Гӯй, ташвиш накашад', '21:10', { state: 'read' }),
      m('zarina', 'Хуб. Рӯзи шанбе занг мезанӣ?', '21:11'),
      { day: 'today' },
      m('me', 'Мезанам. Телефонро ба бобо деҳ, бо ӯ ҳам гап мезанам', '10:05', { state: 'read' }),
      m('zarina', null, '10:18', { voice: { seconds: 7, size: '15 КБ', played: true, waveform: wave('3 8 19 26 24 15 6 2 9 20 28 25 17 10 4 2 6 14 22 18 11 7 13 21 16 9 5 3') } }),
    ],
    // 14 unread, as the list says; enough to scroll, and runs of one author.
    brigada: [
      { day: 'yesterday' },
      m('alisher', 'Бетон привезут в 17:00, все на третий этаж', '16:10'),
      m('me', 'Я уже там', '16:12', { state: 'read' }),
      { unread: 14 },
      m('farrukh', 'Машина бо бетон омад, дар дарвоза истодааст', '16:48'),
      m('farrukh', 'Пропуск лозим', '16:49'),
      m('alisher', 'Пропуск у охраны, скажите: от Алишера', '16:50'),
      m('farrukh', 'Гирифтам, медарояд', '16:55'),
      m('umed', 'Арматура аз Екатеринбург баромад, пас аз се рӯз мерасад', '17:10'),
      m('alisher', 'Принял. Накладную пришли сюда', '17:12', { reply: 8 }),
      m('umed', null, '17:15', { file: { name: 'накладная_арматура.pdf', size: '320 КБ' } }),
      m('alisher', 'Сегодня работаем до семи', '17:30'),
      m('farrukh', null, '17:34', { voice: { seconds: 12, size: '25 КБ', waveform: wave('5 16 27 30 23 12 4 2 10 24 29 21 13 6 3 8 18 26 31 25 14 7 2 4 15 22 28 19 11 5 9 17 13 6') } }),
      m('farrukh', 'Картошка дорем, пиёз гиред', '17:36'),
      m('alisher', 'Страховку всем проверить до начала', '18:05'),
      m('alisher', 'Завтра начинаем в 7:30, не в 8. Кран приедет раньше', '18:20'),
      m('umed', 'Понял', '18:22'),
      m('farrukh', 'Каски новые привезли?', '18:25'),
    ],
    bobo: [
      { day: 'yesterday' },
      m('me', 'Бобоҷон, саломатиатон чӣ хел?', '19:02', { state: 'read' }),
      m('bobo', null, '19:20', { voice: { seconds: 23, size: '47 КБ', played: true, waveform: wave('2 6 12 18 23 20 13 7 3 2 5 14 21 25 22 15 8 4 2 2 9 17 24 27 19 10 5 3 8 16 20 14 11 18 23 15 7 4 6 12 9 3') } }),
    ],
    saved: [
      { day: 'mon' },
      m('me', 'Андозаи пойафзоли Мадина 37', '20:40'),
      m('me', 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем', '20:41', { fwd: 'zarina' }),
      { day: 'yesterday' },
      m('me', 'Рақами паспорт, нусха', '19:20', { file: { name: 'паспорт_нусха.pdf', size: '640 КБ', state: 'here' } }),
    ],
    umed: [
      { day: 'mon' },
      m('umed', 'Салом. Расидам, ҷои кор хуб', '18:02'),
      m('me', 'Дар Екатеринбург сард аст?', '18:40', { state: 'read' }),
    ],
    shahlo: [
      { day: '12.12' },
      m('me', 'Шаҳло, зодрӯз муборак', '09:10', { state: 'read' }),
      m('shahlo', 'Раҳмат!', '09:32'),
    ],
    sinf: [
      { day: 'sun' },
      m('jamshed', 'Моҳи май ҷамъ мешавем?', '19:30'),
      m('umed', 'Агар ба хона баргардам, ҳатман', '19:41'),
      m('shahlo', 'Кӣ аксҳои солҳои мактабро дорад?', '19:45'),
    ],
    jamshed: [
      { day: '28.11' },
      m('jamshed', 'Рақамам иваз шуд, инро нигоҳ дор', '14:06'),
    ],
  });

  const row = (id) => W.chats.find((x) => x.id === id);
  // Grandfather has a chat of his own; the school group and an old number are put aside.
  if (!row('bobo')) W.chats.splice(W.chats.findIndex((x) => x.id === 'saved'), 0, { id: 'bobo', last: { from: 'bobo', voice: 23 }, time: 'yesterday', unread: 0 });
  if (!row('jamshed')) W.chats.push({ id: 'jamshed', last: { from: 'jamshed', text: 'Рақамам иваз шуд, инро нигоҳ дор' }, time: '28.11', unread: 0, archived: true });
  if (row('sinf')) row('sinf').archived = true;

  /* ---- reading ---------------------------------------------------------- */
  const V = (S.conversations = {});
  /** The prototype has no microphone: what a voice message recorded here looks like. */
  V.recorded = wave('3 7 14 22 27 21 12 5 2 8 17 25 29 23 16 9 4 2 7 15 21 26 19 10 6 12 20 24 18 13 8 4');
  V.chat = row;
  V.name = (c, id) => (id === 'me' ? c.t('conversations.you') : id === 'saved' ? c.t('kit.saved') : W.get(id)?.name ?? '');
  V.blocked = (id) => !!S.prefs['people-blocked']?.[id];
  V.preview = (c, x = {}) => {
    if (x.voice) return { icon: 'mic', text: `${c.t('kit.voice')}, ${Math.floor(x.voice.seconds / 60)}:${String(x.voice.seconds % 60).padStart(2, '0')}` };
    if (x.photo?.video) return { icon: 'movie', text: x.text || c.t('kit.video') };
    if (x.photo) return { icon: 'photo', text: x.text || c.t('kit.photo') };
    if (x.file) return { icon: 'description', text: x.text || x.file.name };
    return { icon: undefined, text: x.text ?? '' };
  };
  const dayAbove = (chat, id) => {
    const list = W.messages[chat] ?? [];
    for (let i = Math.min(Number(id), list.length - 1); i >= 0; i--) if (list[i].day) return list[i].day;
    return 'today';
  };
  V.dayName = (c, day) => {
    if (/^(mon|tue|wed|thu|fri|sat|sun)$/.test(day)) return c.t(`conversations.day_${day}`);
    const date = /^(\d+)\.(\d+)$/.exec(day);
    if (date) return c.t(`conversations.date_${Number(date[2])}`, { d: Number(date[1]) });
    const s = c.kit.when(day);
    return s.charAt(0).toLocaleUpperCase() + s.slice(1);
  };
  V.day = (c, chat, id) => V.dayName(c, dayAbove(chat, id));
  V.when = (c, chat, id) => { const d = dayAbove(chat, id); return d === 'today' ? W.messages[chat][id].time : c.kit.when(d); };
  const two = (n) => String(n).padStart(2, '0');
  V.shift = (time, hours) => { const [h, min] = time.split(':').map(Number); return `${two((((h + hours) % 24) + 24) % 24)}:${two(min)}`; };
  V.clock = (c, e) => (e?.kind === 'person' ? c.kit.clock(e) : '');
  V.night = (person, now) => person?.kind === 'person' && !!person.offset && W.night.is(V.shift(now, person.offset));
  V.morning = (person) => ({ there: W.night.to, here: V.shift(W.night.to, -(person?.offset ?? 0)).replace(/^0/, '') });
  const RU = { 'ғ': 'г', 'ӣ': 'и', 'қ': 'к', 'ӯ': 'у', 'ҳ': 'х', 'ҷ': 'ч', 'ё': 'е' };
  V.fold = (text) => String(text ?? '').toLocaleLowerCase('ru').replace(/[ғӣқӯҳҷё]/g, (ch) => RU[ch]);

  V.recording = () => undefined;
  V.snack = (o) => S.kit.snack(o);

  /* ---- writing ---------------------------------------------------------- */
  const tell = (chat, id) => document.dispatchEvent(new CustomEvent('conversations:changed', { detail: { chat, id } }));
  // The row always repeats the last message that is still there.
  const refresh = (chat) => {
    const list = W.messages[chat] ?? [];
    const r = row(chat);
    if (!r) return;
    let i = list.length - 1;
    while (i >= 0 && (!list[i].from || list[i].gone)) i--;
    const x = list[i];
    if (!x) { r.last = { from: null, text: '' }; return; }
    r.last = { from: x.from, text: x.text ?? undefined, state: x.state, voice: x.voice?.seconds, photo: !!x.photo || undefined, file: !!x.file || undefined, later: x.later };
    const day = dayAbove(chat, i);
    r.time = day === 'today' ? x.time : day;
  };
  V.say = (chat, message) => {
    const list = (W.messages[chat] ??= []);
    const lastDay = [...list].reverse().find((x) => x.day)?.day;
    if (lastDay !== 'today') list.push({ day: 'today' });
    list.push({ from: 'me', text: null, time: W.now, state: 'sending', ...message });
    let r = row(chat);
    if (!r) r = { id: chat, unread: 0 };
    r.unread = 0; r.draft = undefined; r.archived = r.muted ? r.archived : false;
    W.chats.splice(0, W.chats.length, r, ...W.chats.filter((x) => x !== r));
    refresh(chat);
    tell(chat, list.length - 1);
    return list.length - 1;
  };
  V.set = (chat, id, patch) => { Object.assign(W.messages[chat][id], patch); refresh(chat); tell(chat, Number(id)); };
  V.setChat = (chat, patch) => {
    if (patch.removed) W.chats.splice(W.chats.indexOf(row(chat)), 1);
    else Object.assign(row(chat) ?? {}, patch);
    tell(chat);
  };

  /* ---- hold ------------------------------------------------------------- */
  const eat = (e) => { e.preventDefault(); e.stopPropagation(); };
  V.hold = (el, selector, fn) => {
    let timer = 0, at = null, fired = false;
    const find = (e) => { const n = e.target.closest?.(selector); return n && el.contains(n) ? n : null; };
    const give = () => { clearTimeout(timer); timer = 0; };
    el.classList.add('conversations-holds');
    el.addEventListener('pointerdown', (e) => {
      give(); fired = false;
      const node = e.isPrimary && e.button === 0 && !e.target.closest('textarea, input') && find(e);
      if (!node) return;
      at = [e.clientX, e.clientY];
      timer = setTimeout(() => {
        timer = 0; fired = true;
        navigator.vibrate?.(10);
        // Lifting the finger is not a tap, and the finger is no longer dragging anything.
        document.addEventListener('click', eat, { capture: true, once: true });
        const done = () => { removeEventListener('pointerup', done, true); removeEventListener('pointercancel', done, true); setTimeout(() => document.removeEventListener('click', eat, true), 60); };
        document.dispatchEvent(new PointerEvent('pointercancel', { pointerId: e.pointerId, bubbles: true }));
        addEventListener('pointerup', done, true); addEventListener('pointercancel', done, true);
        fn(node);
      }, 400);
    });
    el.addEventListener('pointermove', (e) => { if (timer && Math.hypot(e.clientX - at[0], e.clientY - at[1]) > 8) give(); });
    for (const n of ['pointerup', 'pointercancel']) el.addEventListener(n, give);
    el.addEventListener('scroll', give, true);
    el.addEventListener('contextmenu', (e) => {
      const node = find(e);
      if (!node) return;
      e.preventDefault(); // Android sends this for the same hold a moment later
      give();
      if (!fired) fn(node);
    });
  };
})();
