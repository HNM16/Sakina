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
//   V.clock(c, entity)            «там 15:07» for a person, or for a group when more than half of the
//                                 others live by one other clock; '' otherwise
//   V.night(person, now)          true from 22:00 to 07:00 on their clock, if it differs from mine
//   V.morning(person)             {there: '7:00', here: '5:00'}: when their night ends, on both clocks
//   V.fold(text)                  for search: lower case, and ғ ӣ қ ӯ ҳ ҷ as г и к у х ч, because
//                                 half of our people type Tajik on a Russian keyboard
//   V.snack({text, undo})         kit.snack that knows its place: it goes when the page changes or when
//                                 a message is sent, so it never lies over what was just written
//   V.hush()                      takes it away now
//   V.hold(el, selector, fn)      fn(node) after a 400 ms hold, a right click or the menu key.
//                                 Moving 8px gives up. The tap that ends the hold is swallowed.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const m = (from, text, time, extra = {}) => ({ from, text, time, ...extra });

  /* ---- chats the shared world lists but does not contain ---------------- */
  Object.assign(W.messages, {
    zarina: [
      { day: 'yesterday' },
      m('zarina', 'Ака, оча мегӯяд, ки хуб намехӯрӣ. Рост аст?', '21:02'),
      m('me', 'Мехӯрам, мехӯрам. Гӯй, ташвиш накашад', '21:10', { state: 'read' }),
      m('zarina', 'Хуб. Рӯзи шанбе занг мезанӣ?', '21:11'),
      { day: 'today' },
      m('me', 'Мезанам. Телефонро ба бобо деҳ, бо ӯ ҳам гап мезанам', '10:05', { state: 'read' }),
      m('zarina', null, '10:18', { voice: { seconds: 7, size: '15 КБ', played: true } }),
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
      m('farrukh', null, '17:34', { voice: { seconds: 12, size: '25 КБ' } }),
      m('farrukh', 'Картошка дорем, пиёз гиред', '17:36'),
      m('alisher', 'Страховку всем проверить до начала', '18:05'),
      m('alisher', 'Завтра начинаем в 7:30, не в 8. Кран приедет раньше', '18:20'),
      m('umed', 'Понял', '18:22'),
      m('farrukh', 'Каски новые привезли?', '18:25'),
    ],
    bobo: [
      { day: 'yesterday' },
      m('me', 'Бобоҷон, саломатиатон чӣ хел?', '19:02', { state: 'read' }),
      m('bobo', null, '19:20', { voice: { seconds: 23, size: '47 КБ', played: true } }),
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
  V.chat = row;
  V.name = (c, id) => (id === 'me' ? c.t('conversations.you') : id === 'saved' ? c.t('kit.saved') : W.get(id)?.name ?? '');
  V.blocked = (id) => !!S.prefs['people-blocked']?.[id];
  V.preview = (c, x = {}) => {
    if (x.voice) return { icon: 'mic', text: `${c.t('kit.voice')}, ${Math.floor(x.voice.seconds / 60)}:${String(x.voice.seconds % 60).padStart(2, '0')}` };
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
  V.clock = (c, e) => {
    if (e?.kind === 'person') return c.kit.clock(e);
    if (e?.kind !== 'group') return '';
    const others = e.members.filter((id) => id !== 'me').map((id) => W.people[id]?.offset ?? 0);
    const most = others.find((o) => o && others.filter((x) => x === o).length > others.length / 2);
    return most ? c.kit.clock({ offset: most }) : '';
  };
  V.night = (person, now) => {
    if (person?.kind !== 'person' || !person.offset) return false;
    const h = Number(V.shift(now, person.offset).slice(0, 2));
    return h >= 22 || h < 7;
  };
  V.morning = (person) => ({ there: '7:00', here: V.shift('07:00', -(person?.offset ?? 0)).replace(/^0/, '') });
  const RU = { 'ғ': 'г', 'ӣ': 'и', 'қ': 'к', 'ӯ': 'у', 'ҳ': 'х', 'ҷ': 'ч', 'ё': 'е' };
  V.fold = (text) => String(text ?? '').toLocaleLowerCase('ru').replace(/[ғӣқӯҳҷё]/g, (ch) => RU[ch]);

  /* ---- a word at the bottom ---------------------------------------------- */
  let told = null; // {host, at}
  let front = '';
  V.hush = () => { told?.host?.remove(); told = null; };
  V.snack = (o) => { S.kit.snack(o); told = { host: document.querySelector('#phone > .snack-host'), at: front }; };
  document.addEventListener('painted', (e) => {
    const { id, params = {} } = e.detail ?? {};
    if (['sheet', 'dialog'].includes(S.screens.get(id)?.kind)) return;
    const at = `${id}|${params.id ?? params.chat ?? ''}`;
    // Arriving in a chat, a word from another page goes too: the newest message is under it.
    if (at !== front && id === 'conversations/chat') document.querySelector('#phone > .snack-host')?.remove();
    front = at;
    if (told && told.at !== front) V.hush();
  });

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
    V.hush();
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
