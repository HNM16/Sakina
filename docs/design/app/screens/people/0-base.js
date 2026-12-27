// What both builders share: who you know, finding a name, links, and the few
// changes to the sample world that make the prototype answer back.
// Owned by the People manager. No screen here. Everything is on Sakina.people.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const P = (S.people = {});

  /* ---- samples the shared world does not have ---------------------------- */
  // Not enumerable: `world.get(id)` finds them, a loop over everyone does not,
  // so a stranger never turns up in somebody else's list of people.
  const hide = (box, item) => Object.defineProperty(box, item.id, { value: item, enumerable: false, configurable: true });
  // No city and no offset: the server tells nobody a stranger's clock, so no screen can show it.
  hide(W.people, { id: 'farrukh_s', kind: 'person', name: 'Фаррух Содиқов', handle: 'farrukh', stranger: true });
  hide(W.rooms, { id: 'tuy', kind: 'group', name: 'Тӯйи Мадина', members: ['zarina', 'madina', 'ocha', 'jamshed'], owner: 'zarina', admins: [], joined: false });

  const channel = (id, name, handle, about, last) => ({ id, kind: 'channel', name, handle, about, last, joined: false });
  const channels = [
    channel('obhavo', 'Обу ҳаво, Суғд', 'obhavo_sughd', 'Хуҷанд, Гулистон: ҳар саҳар', '07:00'),
    channel('rus5', 'Русский за 5 минут', 'rus_5_minut', 'Одна фраза в день для работы', 'yesterday'),
    channel('osh', 'Оши хонагӣ', 'oshi_khonagi', 'Дастурҳое, ки оча менавишт', 'yesterday'),
    channel('tupbozi', 'Футболи кӯчагӣ, Хуҷанд', 'futbol_khujand', 'Рӯзи шанбе, дар куҷо ва кай', 'sat'),
  ];
  channels.forEach((c) => hide(W.rooms, c));

  P.posts = {
    kitob: [
      { from: 'kitob', text: 'Ҳафтаи нав, китоби нав: «Дохунда»-и Садриддин Айнӣ. Аз саҳифаи 1 то 40 мехонем.', time: '10:28' },
      { from: 'kitob', text: 'Китобхонаи шаҳр ду нусха дорад, пурсед.', time: '10:30' },
    ],
    obhavo: [{ from: 'obhavo', text: 'Хуҷанд: рӯзона 4°, бегоҳ борон. Гулистон: 3°, шамол.', time: '07:00' }],
    rus5: [{ from: 'rus5', text: '«Где расписаться?» Так спрашивают, когда дают бумагу на подпись.', time: '20:00' }],
    osh: [{ from: 'osh', text: 'Угро. Орд, тухм, намак. Хамирро ним соат монед, баъд тунук паҳн кунед.', time: '18:40' }],
    tuy: [
      { from: 'zarina', text: 'Тӯй 16 январ, соати 14. Ҷояшро баъд менависам', time: '09:40' },
      { from: 'ocha', text: 'Ош аз ман', time: '09:52' },
    ],
    tupbozi: [{ from: 'tupbozi', text: 'Рӯзи шанбе соати 10, майдони назди мактаб. Ду нафар намерасад.', time: '21:15' }],
  };
  // Nobody has made a call in the shared world, because calls do not exist yet.
  P.calls = [
    { id: 'ocha', kind: 'missed', n: 2, time: '12:38' },
    { id: 'zarina', kind: 'in', min: 12, time: '10:05' },
    { id: 'farrukh', kind: 'out', min: 1, time: 'yesterday' },
    { id: 'bobo', kind: 'none', time: 'yesterday' },
    { id: 'ocha', kind: 'in', min: 34, time: 'sun' },
    { id: 'umed', kind: 'out', min: 6, time: 'sat' },
    { id: 'alisher', kind: 'missed', n: 1, time: '12.12' },
  ];
  /** A call that just finished goes to the top of the list. No seconds: nobody answered. */
  P.logCall = (id, dir, seconds) => P.calls.unshift(seconds
    ? { id, kind: dir, min: Math.max(1, Math.round(seconds / 60)), time: W.now }
    : { id, kind: dir === 'in' ? 'missed' : 'none', n: 1, time: W.now });

  /* ---- counting ---------------------------------------------------------- */
  // P.count(7, 'members') -> "7 участников" / "7 аъзо" / "7 members"
  const rules = {}; // one for each language, and made before a group is opened: making one takes most of a frame
  const rule = (lang) => (rules[lang] ??= new Intl.PluralRules(lang));
  S.whenStill(() => { rule('ru').select(2); });
  P.count = (n, what) => {
    const form = S.state.lang === 'tg' ? 'many' : rule(S.state.lang).select(n);
    return S.t(`people.n.${what}.${form === 'one' || form === 'few' ? form : 'many'}`, { n });
  };
  /** "Группа, 7 участников" · "Канал, 184 подписчика" · "Канал" when we were not told. */
  P.size = (room) => {
    const kind = S.t(`people.kind.${room.kind}`);
    const n = room.kind === 'channel' ? room.subscribers : room.members?.length;
    return n ? `${kind}, ${P.count(n, room.kind === 'channel' ? 'subscribers' : 'members')}` : kind;
  };

  /* ---- finding a name ---------------------------------------------------- */
  // Cheap phones ship without ғ ӣ қ ӯ ҳ ҷ, so people type the nearest Russian
  // letter, and half the time they type the name in Latin. All of it matches.
  const PLAIN = { ғ: 'г', ӣ: 'и', қ: 'к', ӯ: 'у', ҳ: 'х', ҷ: 'ч', ё: 'е', й: 'и' };
  const LATIN = { а: 'a', б: 'b', в: 'v', г: 'g', ғ: 'gh', д: 'd', е: 'e', ё: 'yo', ж: 'zh', з: 'z', и: 'i', ӣ: 'i', й: 'y', к: 'k', қ: 'q', л: 'l', м: 'm', н: 'n', о: 'o', п: 'p', р: 'r', с: 's', т: 't', у: 'u', ӯ: 'u', ф: 'f', х: 'kh', ҳ: 'h', ц: 'ts', ч: 'ch', ҷ: 'j', ш: 'sh', щ: 'sh', ъ: '', ы: 'y', ь: '', э: 'e', ю: 'yu', я: 'ya' };
  const swap = (s, table) => [...String(s ?? '').normalize('NFC').toLowerCase()].map((c) => table[c] ?? c).join('');
  P.latin = (s) => swap(s, LATIN);
  const loose = (s) => s.replace(/gh/g, 'g').replace(/kh/g, 'h').replace(/q/g, 'k'); // everyone spells ғ, х and қ their own way
  /** Does any word of this name start with what was typed? «чам», "jam" and «джам» all find Ҷамшед. */
  P.matches = (text, query) => {
    const q = String(query ?? '').trim().toLowerCase();
    if (!q) return true;
    const ways = [swap(text, PLAIN), swap(String(text ?? '').toLowerCase().replaceAll('ҷ', 'дж'), PLAIN), loose(P.latin(text))];
    const asked = [swap(q, PLAIN), loose(q)];
    return ways.some((way) => asked.some((a) => ` ${way.replace(/[^\p{L}\p{N}]+/gu, ' ')}`.includes(` ${a}`)));
  };
  /** What was typed, pasted or scanned, as a bare name: "https://sakina.tj/umed_k", "@umed_k" and "umed_k" -> "umed_k". */
  P.bare = (s) => String(s ?? '').trim().replace(/^https?:\/\//i, '').replace(/^sakina\.tj\//i, '').replace(/^@/, '').toLowerCase();
  /** A link name made from a title, for someone with no Latin keyboard: «Китобхонаи маҳалла» -> "kitobkhonai_mahalla". */
  P.slug = (name) => P.latin(name).replace(/[^a-z0-9]+/g, '_').replace(/^[_\d]+|_+$/g, '').slice(0, 32);

  /* ---- who you know ------------------------------------------------------ */
  const everyone = () => Object.values(W.people).filter((p) => p.id !== 'me');
  const byName = (a, b) => a.name.localeCompare(b.name, 'tg');
  /** Groups you are both in. */
  P.shared = (id) => Object.values(W.rooms).filter((r) => r.kind === 'group' && r.members.includes('me') && r.members.includes(id));
  /** People you have written to, newest first. */
  P.recent = () => W.chats.map((c) => W.people[c.id]).filter((p) => p && p.id !== 'me' && !p.stranger);
  /** The rest of the people in your groups, by name. */
  P.fromRooms = () => { const seen = new Set(P.recent().map((p) => p.id)); return everyone().filter((p) => !seen.has(p.id) && P.shared(p.id).length).sort(byName); };
  P.known = () => [...P.recent(), ...P.fromRooms()];
  /** Someone else with the same first name whom you do know, or undefined. Says who a stranger is not. */
  P.namesake = (p) => P.known().find((k) => k.id !== p.id && k.name.split(' ')[0] === p.name.split(' ')[0]);
  /** The server's answer to an exact @name: one entity or undefined. Never a list. */
  P.byHandle = (s) => {
    const h = P.bare(s);
    return h ? [...Object.values(W.people), W.people.farrukh_s, ...Object.values(W.rooms), ...channels].find((e) => e.handle === h) : undefined;
  };
  /** 'owner' | 'admin' | 'member' | undefined */
  P.role = (room, id = 'me') => (room.owner === id ? 'owner' : room.admins?.includes(id) ? 'admin' : room.members?.includes(id) ? 'member' : undefined);

  /** The room a screen is about: `?id=` or `?room=`, or the sample for its state.
   *  In the states listed in YOURS the sample pretends the room is yours. */
  const SAMPLE = { member: 'brigada', channel: 'mahalla', 'own-channel': 'mahalla', delete: 'mahalla' };
  const YOURS = ['owner', 'in-room', 'refused', 'own-channel', 'delete'];
  P.room = (c) => {
    const r = W.get(c.params.id && W.rooms[c.params.id] ? c.params.id : c.params.room ?? SAMPLE[c.state] ?? 'oila');
    return YOURS.includes(c.state) && r.owner !== 'me' ? { ...r, owner: 'me', admins: ['zarina'] } : r;
  };

  /** Channels anyone may read, newest post first. `last` is when they last wrote. */
  P.openChannels = () => [W.rooms.kitob, ...channels].map((c) => ({ ...c, last: c.last ?? '10:30' }));

  /* ---- who may do what in a room ------------------------------------------ */
  // One of 'all' | 'admins', kept where kit.radioRow keeps it. For `history`, what
  // new members see: 'new' | 'all'.
  const RULES = { write: 'all', add: 'all', history: 'new', rename: 'admins' };
  P.ruleName = (room, what) => `people-${what}-${room.id}`;
  P.rule = (room, what) => S.prefs[P.ruleName(room, what)] ?? (room.id === 'brigada' && what === 'add' ? 'admins' : RULES[what]);

  /* ---- links ------------------------------------------------------------- */
  // PROPOSAL: the address is the owner's to confirm. It is written once, here.
  P.host = 'sakina.tj';
  const CODES = { oila: '+oilaR4tz', brigada: '+Kh1mki7Q', sinf: '+s1nf11Bv', tuy: '+tuy9MdnA', app: '+nekruz5K' };
  P.link = (entity) => `${P.host}/${S.prefs[`people-link-${entity?.id}`] ?? entity?.handle ?? (!entity || entity.id === 'me' ? W.invite?.link : undefined) ?? CODES[entity?.id ?? 'app'] ?? `+${entity.id}`}`;
  P.url = (entity) => `https://${P.link(entity)}`;
  P.copy = async (text) => { try { await navigator.clipboard.writeText(text); } catch { /* the snack still says what was meant */ } S.kit.snack({ text: S.t('people.link_copied') }); };
  /** The phone's own share list where there is one, copying where there is not. */
  P.share = async (text) => { if (!navigator.share) return P.copy(text); try { await navigator.share({ url: text }); } catch { /* they changed their mind */ } };

  /** Where a phone button goes: straight to the call, or past the clock when it is night there.
   *  Every phone button asks here, the one in a chat too. */
  P.callRef = (p, now = W.now) => {
    // Nobody is asked about somebody who was here in the last half hour (DIRECTION 13).
    const last = S.lastSeen(p); // nothing, when it is not for me to see: then we ask
    const here = last === 'online' || /^([12]?\d)m$/.test(last ?? '');
    // With a call already on, no second one starts, so there is nobody to wake.
    return S.conversations.night(p, now) && !here && !P.onCall?.() ? `people/call-late?id=${p.id}` : `people/call?state=calling&id=${p.id}`;
  };

  /* ---- three pieces of markup both builders need (styles in 0-people.css) -- */
  /** A bare icon as wide as a 48px picture, so its words line up with the names below. For row({ lead, strong: false }). */
  P.lead = (icon) => `<span class="people-lead">${S.kit.icon(icon)}</span>`;
  /** The search field that stays under the header. Goes after kit.header() and any banner, not into children. */
  P.find = ({ label, hint, value, disabled } = {}) => `<div class="people-find">${S.kit.field({ kind: 'search', name: 'find', label, placeholder: hint, value, disabled })}</div>`;
  /** Pads whatever goes into page({ foot }). */
  P.foot = (...parts) => `<div class="people-foot">${parts.join('')}</div>`;

  /* ---- changes ------------------------------------------------------------ */
  const known = Symbol('row');
  P.enter = (room) => {
    if (!room.joined && room.subscribers && room.owner !== 'me') room.subscribers += 1;
    room.joined = true;
    if (room.members && !room.members.includes('me')) room.members.push('me');
    if (!W.chats.some((c) => c.id === room.id)) {
      const last = (W.messages[room.id] ?? P.posts[room.id] ?? []).at(-1);
      W.chats.unshift(room[known] ?? { id: room.id, last: { from: last?.from ?? null, text: last?.text ?? S.t(`people.made.${room.kind}`) }, time: last?.time ?? W.now, unread: 0 });
    }
    if (P.posts[room.id]) W.messages[room.id] ??= [{ day: 'today' }, ...P.posts[room.id]];
    Object.defineProperty(W.rooms, room.id, { value: room, enumerable: true, configurable: true, writable: true });
  };
  P.exit = (room) => {
    if (room.joined && room.subscribers) room.subscribers -= 1;
    room.joined = false;
    room[known] = W.chats.find((c) => c.id === room.id);
    W.chats.splice(W.chats.indexOf(room[known]), room[known] ? 1 : 0);
    if (room.members) room.members = room.members.filter((m) => m !== 'me');
  };
  /** A channel its owner deleted. Its link is free again. */
  P.remove = (room) => {
    P.exit(room);
    delete W.messages[room.id];
    room.handle = undefined;
    Object.defineProperty(W.rooms, room.id, { value: room, enumerable: false, configurable: true });
  };
  /** Who has said, in Privacy, that nobody may add them to a group. A sample. */
  P.refuses = (id) => id === 'shahlo';
  /** A room the tester just made. Returns its id; every screen can open it. */
  P.make = ({ kind = 'group', name, about, handle, members = [] }) => {
    const id = `new_${Object.keys(W.rooms).length}`;
    const room = kind === 'channel' ? { id, kind, name, about, handle, subscribers: 1, owner: 'me', admins: [] } : { id, kind, name, about, members: ['me', ...members], owner: 'me', admins: [] };
    W.messages[id] = [{ day: 'today' }];
    P.enter(room);
    return id;
  };
})();
