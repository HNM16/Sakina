// The trial S20, «a small answer without a message». Plain script, opens from the disk. No server, nothing kept.
// MOTION: only the sheet and the menu move, and only by transform and opacity, as in the prototype.
// The mark itself never moves: it is there in the frame of the tap.
(() => {
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const calm = matchMedia('(prefers-reduced-motion: reduce)');

  const S = {
    lang: 'ru', theme: matchMedia('(prefers-color-scheme: dark)').matches ? 'night' : 'day',
    platform: /iPhone|iPad|Macintosh/.test(navigator.userAgent) ? 'ios' : 'android',
    size: '360x800', ts: 1, kb: 0, kbh: 260, menu: 'new', reduce: calm.matches, edges: 0, chip: 'a', view: 'chat',
  };
  const t = (k, v) => String(window.WORDS[S.lang][k] ?? k).replace(/\{(\w+)\}/g, (_, n) => v?.[n] ?? '');
  const icon = (name, size = 24) => { const [vb, inner] = window.ICONS[name]; return `<svg width="${size}" height="${size}" viewBox="${vb}" fill="currentColor" aria-hidden="true">${inner}</svg>`; };

  /* ---- the sample people and what they wrote (docs/design/app/data/world.js) -- */
  const PEOPLE = {
    zarina: { name: 'Зарина Раҳимова', art: 'lola' }, ocha: { name: 'Оча', art: 'loaf' }, farrukh: { name: 'Фаррух Назаров', glaze: 'pomegranate' },
    bobo: { name: 'Бобоҷон', glaze: 'pistachio' }, madina: { name: 'Мадина', glaze: 'cobalt' }, jamshed: { name: 'Ҷамшед Қодиров', glaze: 'ochre' },
  };
  const person = (id) => PEOPLE[id]?.name ?? t('you');
  const avatar = (id, size) => {
    const p = PEOPLE[id] ?? { name: 'Некруз', glaze: 'firuza' };
    const art = p.art ? window.ART[p.art]().replace(' class="art"', '') : '';
    return `<span class="av ${p.glaze ?? ''}" style="--av:${size}px" aria-hidden="true">${esc(p.name[0])}${art}</span>`;
  };
  const teapot = (size) => `<span class="av room" style="--av:${size}px" aria-hidden="true">${window.ART.choynak().replace(' class="art"', '')}</span>`;

  const BASE = [
    { id: 'm1', from: 'zarina', text: 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем', time: '08:12' },
    { id: 'm2', from: 'farrukh', text: 'Мо видео занг мезанем, соати чанд?', time: '08:30', reply: 'm1' },
    { id: 'm3', from: 'zarina', text: 'Соати 7, бо вақти мо', time: '08:31' },
    { id: 'm4', from: 'madina', text: 'Хуб', time: '08:33' },
    { id: 'm5', from: 'me', text: 'То 5 аз кор мебароям, мерасам', time: '08:44', state: 'read' },
    { id: 'm6', from: 'bobo', voice: true, time: '08:52' },
    { id: 'm7', from: 'madina', file: 'рӯйхат_бозор.pdf', time: '09:15' },
    { id: 'm8', from: 'ocha', photo: true, text: 'Имрӯз нон пухтам', time: '12:40' },
    { id: 'm9', from: 'me', text: 'Пулро бегоҳ мефиристам', time: '13:05', state: 'sending' },
    { id: 'm10', from: 'me', text: 'Ба бобо гӯед, ки ман хубам', time: '13:06', state: 'failed' },
  ];
  const ASKED = [
    { id: 'q', from: 'me', text: 'Шанбе ҳама меоед?', time: '13:08', state: 'read' },
    { id: 'n1', from: 'zarina', text: 'Оча нон мепазад', time: '13:20' },
    { id: 'n2', from: 'farrukh', text: 'Ман аз кор занг мезанам', time: '13:31' },
    { id: 'n3', from: 'jamshed', text: 'Рӯйхати бозорро дидед?', time: '13:40' },
    { id: 'n4', from: 'madina', text: 'Ҳа, дидем', time: '13:42' },
  ];
  let messages; let marks; let asked; let moved; let opens = 0; let cancelled = 0;
  const reset = () => { messages = BASE.map((m) => ({ ...m })); marks = {}; asked = false; moved = null; S.view = 'chat'; };
  reset();
  const byId = (id) => messages.find((m) => m.id === id);
  const counts = (id) => window.MARK_ORDER.map((k) => ({ k, who: Object.keys(marks[id] ?? {}).filter((u) => marks[id][u] === k) })).filter((x) => x.who.length);
  const canMark = (m) => !!m && m.state !== 'sending' && m.state !== 'failed'; // the server does not have it yet

  /* ---- drawing a phone ----------------------------------------------------- */
  const phones = [{ kind: 'a' }, { kind: 'b' }];
  const tick = (m) => (m.from !== 'me' ? '' : icon(m.state === 'read' ? 'done_all' : m.state === 'sending' ? 'schedule' : 'error-fill', 16));
  const wave = () => {
    const v = '2 7 15 23 28 26 20 12 5 3 9 18 16 22 27 31 24 17 10 4 2 8 14 21 19 25 18 13 9 6 12 16 11 8 5 3 7 12 9 4'.split(' ').map(Number);
    return `<svg class="wave" viewBox="0 0 158 20" aria-hidden="true">${v.map((n, i) => { const h = 3 + Math.round((n / 31) * 17); return `<rect x="${i * 4}" y="${(20 - h) / 2}" width="2" height="${h}" rx="1"/>`; }).join('')}</svg>`;
  };
  const chipsHtml = (m) => {
    const list = counts(m.id);
    if (!list.length) return '';
    const said = list.map((x) => `${t(x.k)} ${x.who.length}`).join(', ');
    return `<button type="button" class="chips" data-who="${m.id}" aria-label="${esc(t('who_btn', { list: said }))}">${list.map((x) => `<span class="chip-m">${window.mark(x.k, 18)}${x.who.length > 1 ? `<span class="t-num">${x.who.length}</span>` : ''}</span>`).join('')}</button>`;
  };
  const msgHtml = (m, prev) => {
    const own = m.from === 'me';
    const joined = prev && prev.from === m.from;
    const stamp = `<span class="stamp t-num">${esc(m.time)}${tick(m)}</span>`;
    const author = own || joined ? '' : `<span class="author t-label">${esc(person(m.from))}</span>`;
    const o = m.reply && byId(m.reply);
    const quote = o ? `<span class="quote"><span class="t-label one">${esc(person(o.from))}</span><span class="t-sub one">${esc(o.text)}</span></span>` : '';
    const caption = m.text ? `<div class="text t-body">${esc(m.text)}<span class="stamp ghost t-num" aria-hidden="true">${esc(m.time)}${tick(m)}</span></div>${stamp}` : '';
    let inside = caption;
    let kind = '';
    if (m.voice) {
      kind = 'audio';
      inside = `<div class="voice"><span class="ctl">${icon('play_arrow-fill')}</span><span class="voice-body">${wave()}<span class="meta t-num"><span>0:18, 37&nbsp;КБ</span><span class="dot"></span>${stamp}</span></span></div>`;
    } else if (m.file) {
      kind = 'audio';
      inside = `<div class="file"><span class="ctl">${icon('arrow_downward')}</span><span class="file-body"><span class="file-name t-body">${esc(m.file)}</span><span class="meta t-num"><span>180&nbsp;КБ</span>${stamp}</span></span></div>`;
    } else if (m.photo) {
      kind = 'media';
      inside = `<div class="photo">${window.ART.non().replace(' class="art"', '')}<span class="chip t-num">${esc(t('sample'))}</span></div>${caption}`;
    }
    const label = [person(m.from), m.time, m.photo ? t('photo') : m.voice ? t('voice') : m.file ? `${t('file')} ${m.file}` : '', m.text ?? ''].filter(Boolean).join(', ');
    const retry = m.state === 'failed' ? `<span class="retry t-sub"><span class="loss-ink">${esc(t('not_sent'))}</span><b>${esc(t('retry'))}</b></span>` : '';
    const pic = own ? '' : `<span class="msg-pic">${messages[messages.indexOf(m) + 1]?.from === m.from ? '' : avatar(m.from, 32)}</span>`;
    return `<div class="msg ${own ? 'mine' : 'theirs'}${joined ? ' last' : ''}" data-id="${m.id}">${pic}<div class="msg-col"><div class="box"><div class="bubble ${kind}" tabindex="0" role="button" aria-haspopup="dialog" aria-label="${esc(label)}">${author}${quote}${inside}</div>${chipsHtml(m)}</div>${retry}</div></div>`;
  };
  const threadHtml = () => `<p class="day t-num">${esc(t('today'))}</p><p class="system t-sub">${esc(t('added'))}</p>${messages.map((m, i) => msgHtml(m, messages[i - 1])).join('')}`;

  const geometry = () => {
    const solo = document.body.classList.contains('solo');
    let [w, h] = S.size.split('x').map(Number);
    if (solo) { w = innerWidth; h = innerHeight; }
    const ios = S.platform === 'ios';
    const top = solo ? 0 : ios ? (w <= 320 ? 20 : w >= 390 ? 59 : 47) : 24;
    const bottom = solo ? 0 : w <= 320 ? 0 : ios ? 34 : 24;
    return { w, h, top, bottom, kb: S.kb ? Math.min(S.kbh, Math.round(h * 0.55)) : 0 };
  };

  const keyboard = () => `<div class="kb" aria-hidden="true">${[11, 11, 9].map((n) => `<div>${'<i></i>'.repeat(n)}</div>`).join('')}<div><i></i><i></i><i></i></div></div>`;
  const listHtml = () => {
    const last = messages[messages.length - 1];
    const rows = [
      { id: 'oila', pic: teapot(52), name: 'Оила', time: last.time, sub: `${last.from === 'me' ? t('you') : person(last.from)}: ${last.text ?? t('photo')}`, badge: asked ? 4 : 0 },
      { pic: avatar('ocha', 52), name: 'Оча', time: '12:41', sub: 'Ба ту ҳам мефиристодам, агар мерасид', badge: 2 },
      { pic: '<span class="av room cobalt" style="--av:52px" aria-hidden="true">М</span>', name: 'Маҳаллаи Гулистон', time: '11:05', sub: 'Дар ин кӯчаҳо об намешавад', badge: 1, quiet: true },
    ];
    return `<h3 class="list-title">${esc(t('chats'))}</h3>${rows.map((r) => `<button type="button" class="row" ${r.id ? 'data-open' : 'data-dead'}>${r.pic}<span><span class="list-top"><span class="t-row one">${esc(r.name)}</span><span class="t-num ink-2">${esc(r.time)}</span></span><span class="list-bottom"><span class="t-body ink-2 one">${esc(r.sub)}</span>${r.badge ? `<span class="badge t-num${r.quiet ? ' quiet' : ''}">${r.badge}</span>` : ''}</span></span></button>`).join('')}`;
  };

  const drawPhone = (p) => {
    const g = geometry();
    const ios = S.platform === 'ios';
    const el = p.el;
    el.className = `phone chip-${p.kind}${g.w <= 343 ? ' tight' : ''}${g.w <= 374 ? ' narrow' : ''}${g.kb ? ' kb-up' : ''}${S.edges ? ' edges' : ''}`;
    el.dataset.theme = S.theme;
    el.dataset.platform = S.platform;
    el.style.cssText = `width:${g.w}px;height:${g.h}px;--ts:${S.ts};--kb:${g.kb}px;--inset-top:${g.top}px;--inset-bottom:${g.kb ? 0 : g.bottom}px`;
    el.lang = S.lang;
    const solo = document.body.classList.contains('solo');
    const exit = solo ? `<button type="button" class="ib" data-leave aria-label="${esc(t('leave'))}">${icon('close')}</button>` : `<span class="ib" aria-hidden="true">${icon('search')}</span>`;
    const chat = S.view === 'chat';
    el.innerHTML = `<div class="status t-num">13:07</div>${chat
      ? `<div class="hd"><button type="button" class="ib" data-back aria-label="${esc(t('back'))}">${icon(ios ? 'arrow_back_ios_new' : 'arrow_back')}</button><span class="who-hd">${teapot(ios ? 36 : 40)}<span><span class="t-row one">Оила</span><span class="t-sub ink-2 one">${esc(t('members'))}</span></span></span>${exit}</div>
         <div class="body"><div class="thread">${threadHtml()}</div></div>
         <div class="composer">${ios ? `<span class="ib" aria-hidden="true">${icon('attach_file')}</span>` : ''}<span class="field t-body"><span>${esc(t('message'))}</span>${ios ? '' : `<span class="ib" aria-hidden="true">${icon('attach_file')}</span>`}</span><span class="ib" aria-hidden="true">${icon('mic')}</span></div>`
      : `<div class="list">${listHtml()}</div>`}${g.kb ? keyboard() : ''}`;
  };

  // The scale of a phone drawn smaller than it is, so that every number stays in its own pixels.
  const scaleOf = (el) => el.getBoundingClientRect().width / el.offsetWidth || 1;
  const fit = () => {
    const room = $('#benches').clientWidth || innerWidth;
    for (const p of phones) {
      const g = geometry();
      const k = Math.min(1, room / g.w);
      p.el.style.transform = k < 1 ? `scale(${k})` : '';
      p.frame.style.width = `${g.w * k}px`;
      p.frame.style.height = `${g.h * k}px`;
    }
  };
  const showPhones = () => {
    const both = !document.body.classList.contains('solo') && innerWidth >= 760;
    for (const p of phones) p.bench.hidden = !both && p.kind !== S.chip;
    $('#which').hidden = both || document.body.classList.contains('solo');
    for (const p of phones) p.bench.style.width = both ? `${geometry().w}px` : '';
  };

  // Where a chat stands after it is drawn: the Saturday message near the top, as if it were being read.
  const toStart = (p) => {
    const body = $('.body', p.el);
    if (!body) return;
    if (asked) { body.scrollTop = body.scrollHeight; return; }
    const m = $('[data-id=m1]', body);
    body.scrollTop += (m.getBoundingClientRect().top - body.getBoundingClientRect().top) / scaleOf(p.el) - 8;
  };

  /* ---- a mark goes on or comes off ------------------------------------------ */
  // Five marks are wider than a short message. A row that would leave the screen is pushed back in.
  const tuck = (p) => {
    const thread = $('.thread', p.el);
    if (!thread) return;
    for (const chips of $$('.chips', thread)) {
      chips.style.marginLeft = '';
      const over = (chips.getBoundingClientRect().right - thread.getBoundingClientRect().right) / scaleOf(p.el) + 8;
      if (over > 0) chips.style.marginLeft = `${-over}px`;
    }
  };
  const places = (p) => {
    const body = $('.body', p.el);
    const k = scaleOf(p.el);
    const top = body.getBoundingClientRect().top;
    const at = new Map();
    for (const n of $$('.msg', body)) {
      const r = $('.bubble', n).getBoundingClientRect();
      at.set(n.dataset.id, { y: (r.top - top) / k, seen: (r.bottom - top) / k > 0 && (r.top - top) / k < body.clientHeight });
    }
    return at;
  };
  const change = (fn, pressed) => {
    const before = phones.map((p) => {
      const body = $('.body', p.el);
      if (!body || p.bench.hidden) return null;
      return { at: places(p), top: body.scrollTop, end: body.scrollHeight > body.clientHeight + 1 && body.scrollHeight - body.scrollTop - body.clientHeight < 2 };
    });
    fn();
    moved = [null, null];
    phones.forEach((p, i) => {
      const body = $('.body', p.el);
      if (!body) return;
      $('.thread', body).innerHTML = threadHtml();
      tuck(p);
      const was = before[i];
      if (!was) { toStart(p); return; }
      // Newest stays newest (as in the prototype). Otherwise the message that was pressed, or the first
      // one in sight, stays where it is.
      const hold = pressed ?? [...was.at].find(([, v]) => v.y >= 0)?.[0];
      body.scrollTop = was.top;
      if (was.end) body.scrollTop = body.scrollHeight;
      else if (hold && was.at.has(hold)) body.scrollTop += places(p).get(hold).y - was.at.get(hold).y;
      const now = places(p);
      let mine = 0; let other = 0;
      for (const [id, v] of now) {
        if (!was.at.has(id)) continue;
        const d = Math.round(Math.abs(v.y - was.at.get(id).y));
        if (id === pressed) mine = d;
        else if (v.seen || was.at.get(id).seen) other = Math.max(other, d);
      }
      moved[i] = { p: mine, o: other };
    });
    facts();
  };

  /* ---- what the page measures ----------------------------------------------- */
  const overlap = (a, b) => (Math.min(a.right, b.right) - Math.max(a.left, b.left) > 0.5 ? Math.max(0, Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top)) : 0);
  const measureChips = (p) => {
    const k = scaleOf(p.el);
    const out = { any: false, stamp: 0, text: 0, next: 0, hit: 0, own: 0, tail: 0, deep: 0 };
    // How far қ ҷ ҳ reach under the line they stand on, in the size the chat is read in.
    const pen = document.createElement('canvas').getContext('2d');
    pen.font = `400 ${16 * S.ts}px 'IBM Plex Sans'`;
    const deep = pen.measureText('қҷҳ').actualBoundingBoxDescent;
    out.deep = deep;
    const all = $$('.msg', p.el);
    all.forEach((n, i) => {
      const chips = $('.chips', n);
      if (!chips) return;
      out.any = true;
      const parts = $$('.chip-m', chips).map((x) => x.getBoundingClientRect());
      const stamp = $('.bubble .stamp:not(.ghost)', n)?.getBoundingClientRect();
      const node = $('.bubble .text', n)?.firstChild;
      let lines = [];
      if (node) { const range = document.createRange(); range.selectNodeContents(node); lines = [...range.getClientRects()]; }
      const after = all[i + 1];
      const next = after && $('.bubble', after).getBoundingClientRect();
      for (const c of parts) {
        if (stamp) out.stamp = Math.max(out.stamp, overlap(c, stamp) / k);
        for (const l of lines) out.text = Math.max(out.text, overlap(c, l) / k);
        if (next) out.next = Math.max(out.next, overlap(c, next) / k);
      }
      const b = chips.getBoundingClientRect();
      const mid = (b.top + b.bottom) / 2;
      const own = $('.bubble', n).getBoundingClientRect();
      out.own = Math.max(out.own, overlap({ left: b.left, right: b.right, top: mid - 22 * k, bottom: mid + 22 * k }, own) / k);
      if (node) {
        const at = document.createElement('i');
        at.style.cssText = 'display:inline-block;width:0;height:0';
        node.after(at);
        const base = at.getBoundingClientRect().top;
        at.remove();
        const last = lines[lines.length - 1];
        if (overlap(b, last) > 0) out.tail = Math.max(out.tail, Math.min(deep, (base + deep * k - b.top) / k));
      }
      if (next) out.hit = Math.max(out.hit, overlap({ left: b.left, right: b.right, top: mid - 22 * k, bottom: mid + 22 * k }, next) / k);
    });
    for (const key of ['stamp', 'text', 'next', 'hit', 'own', 'tail', 'deep']) out[key] = Math.round(out[key]);
    return out;
  };
  // The menu of the Saturday message, drawn unseen, with the row and without it.
  const measureMenu = (p) => {
    const g = geometry();
    const out = {};
    for (const withRow of [true, false]) {
      const node = menuNode(p, byId('m1'), withRow);
      node.style.visibility = 'hidden';
      node.style.maxHeight = 'none';
      p.el.append(node);
      if (S.platform === 'ios') widen(node, g);
      out[withRow ? 'w' : 'wo'] = node.offsetHeight;
      if (withRow) { out.m = node.offsetWidth; out.e = Math.round($('.mkb', node).offsetLeft); }
      node.remove();
    }
    out.room = S.platform === 'ios' ? g.h - g.kb - Math.max(12, g.top + 4) - (g.kb ? 8 : 20) : g.h - g.kb - g.top;
    if (S.platform !== 'ios' && !g.kb) out.room = Math.min(out.room, Math.floor(g.h * 0.88));
    return out;
  };
  const facts = () => {
    phones.forEach((p, i) => {
      if (p.bench.hidden || S.view !== 'chat') { p.facts.innerHTML = ''; return; }
      const f = measureMenu(p);
      const c = measureChips(p);
      const fitKey = f.w <= f.room ? 'f_fit_yes' : f.wo <= f.room ? 'f_fit_no_new' : 'f_fit_no_both';
      const m = moved?.[i];
      const lines = [
        [f.w > f.room, `${t('f_fit', f)} ${t(fitKey)}`],
        [false, t('f_width', f)],
        [!!m && (m.p > 0 || m.o > 0), m ? t('f_move', m) : t('f_move_none')],
        c.any ? (p.kind === 'a' ? [c.hit > 0, t('f_hit', { n: c.hit, o: c.own })] : [c.stamp > 0 || c.text > 0 || c.next > 0, t('f_cover', { s: c.stamp, t: c.text, n: c.next, q: c.tail, d: c.deep })]) : [false, t('f_nothing')],
        [false, t('f_hold', { n: opens, c: cancelled })],
      ];
      p.facts.innerHTML = lines.map(([bad, text]) => `<li${bad ? ' class="bad"' : ''}>${esc(text)}</li>`).join('');
      p.measured = { ...f, ...c, moved: m };
    });
  };

  /* ---- what opens over the chat --------------------------------------------- */
  const still = () => S.reduce || calm.matches;
  const SETTLE = 'cubic-bezier(.215,.61,.355,1)';
  const menuRows = (m) => {
    const own = m.from === 'me';
    const r = [];
    if (m.state === 'failed') r.push(['refresh', t('retry')]);
    else if (m.state !== 'sending') r.push(['reply', t('reply')]);
    if (m.text) r.push(['content_copy', t('copy')]);
    if (canMark(m)) r.push(['forward', t('forward')]);
    if (own && m.text && canMark(m)) r.push(['edit', t('edit')]);
    if (!own) r.push(['flag', t('report')]);
    r.push(['delete', t('del'), 'danger']);
    return r.map(([i, label, cls]) => `<button type="button" class="row ${cls ?? ''}" data-dead>${icon(i)}<span class="t-body">${esc(label)}</span></button>`).join('');
  };
  const marksRow = (m) => {
    const mine = marks[m.id]?.me;
    return `<div class="marks" role="group">${window.MARK_ORDER.map((k) => `<button type="button" class="mkb" data-mark="${k}" data-on="${m.id}" aria-pressed="${mine === k}" aria-label="${esc(t(mine === k ? 'take' : 'put', { m: t(k) }))}">${window.mark(k, 28, mine === k)}</button>`).join('')}</div>`;
  };
  const facts1 = (m) => `${t('today')}, ${m.time}${m.from === 'me' ? `. ${t(m.state === 'sending' ? 'sending' : m.state === 'failed' ? 'failed' : 'read')}` : `, ${t('there', { t: `${String((Number(m.time.slice(0, 2)) + 2) % 24).padStart(2, '0')}${m.time.slice(2)}` })}`}`;
  const menuNode = (p, m, withRow) => {
    const own = m.from === 'me';
    const said = m.text ?? (m.voice ? t('voice') : m.file);
    const row = withRow && canMark(m) ? marksRow(m) : '';
    const node = document.createElement('div');
    node.setAttribute('role', 'dialog');
    node.setAttribute('aria-label', t('menu_of'));
    node.tabIndex = -1;
    if (S.platform === 'ios') {
      node.className = 'menu';
      node.innerHTML = `${row}<div class="said-in"><p class="t-sub ink-2">${esc(facts1(m))}</p></div>${menuRows(m)}`;
    } else {
      node.className = 'sheet';
      node.innerHTML = `<div class="sheet-head"><h2>${esc(own ? t('yours') : person(m.from))}</h2><button type="button" class="ib" data-close aria-label="${esc(t('close'))}">${icon('close')}</button></div><div class="sheet-body">${row}<div class="said-in"><p class="t-body two">${esc(said)}</p><p class="t-sub ink-2">${esc(facts1(m))}</p></div>${menuRows(m)}</div>`;
    }
    return node;
  };
  // Wider than 250 when a row would run to three lines or a word would not fit (large letters), as in the app.
  const crowded = (title) => {
    if (title.offsetHeight > parseFloat(getComputedStyle(title).lineHeight) * 2.5) return true;
    const range = document.createRange();
    return [...title.textContent.matchAll(/\S+/g)].some((word) => {
      range.setStart(title.firstChild, word.index);
      range.setEnd(title.firstChild, word.index + word[0].length);
      return range.getClientRects().length > 1;
    });
  };
  const widen = (node, g) => {
    for (const width of [250, 280, 320]) {
      node.style.width = `${Math.min(width, g.w - 16)}px`;
      if (!$$('.row > span', node).some(crowded)) break;
    }
  };

  const layers = (p) => $$(':scope > .scrim, :scope > .sheet, :scope > .menu, :scope > .lifted', p.el);
  const close = (p, at = false) => {
    const all = layers(p);
    if (!all.length || p.leaving) return;
    const back = p.opened;
    p.opened = null;
    const done = () => { all.forEach((n) => n.remove()); p.leaving = false; };
    const focus = () => back && $(`[data-id=${back}] .bubble`, p.el)?.focus({ preventScroll: true });
    if (at || still()) { done(); focus(); return; }
    p.leaving = true;
    const runs = all.map((n) => {
      const frames = n.classList.contains('scrim') || n.classList.contains('lifted') ? [{ opacity: 1 }, { opacity: 0 }]
        : n.classList.contains('menu') ? [{ transform: 'none', opacity: 1 }, { transform: 'scale(.3)', opacity: 0 }]
          : [{ transform: 'none' }, { transform: 'translateY(calc(100% + 32px))' }];
      return n.animate(frames, { duration: n.classList.contains('menu') ? 180 : 200, easing: SETTLE, fill: 'forwards' });
    });
    Promise.all(runs.map((r) => r.finished)).then(done, done);
    focus();
  };
  const scrimNode = () => { const s = document.createElement('div'); s.className = 'scrim'; s.dataset.close = ''; return s; };
  const enter = (node, frames, ms) => { if (!still()) node.animate(frames, { duration: ms, easing: SETTLE }); };
  const DARK = [{ opacity: 0 }, { opacity: 1 }];

  const openMenu = (p, id) => {
    close(p, true);
    layers(p).forEach((n) => n.remove());
    p.leaving = false;
    const m = byId(id);
    const g = geometry();
    const node = menuNode(p, m, S.menu === 'new');
    const scrim = scrimNode();
    p.opened = id;
    p.pressedInside = false;
    p.el.append(scrim, node);
    enter(scrim, DARK, 260);
    if (S.platform !== 'ios') enter(node, [{ transform: 'translateY(100%)' }, { transform: 'none' }], 260);
    else {
      widen(node, g);
      const k = scaleOf(p.el);
      const host = p.el.getBoundingClientRect();
      const bubble = $(`[data-id=${id}] .bubble`, p.el);
      const r = bubble.getBoundingClientRect();
      const from = { x: (r.left - host.left) / k, y: (r.top - host.top) / k, w: r.width / k, h: r.height / k };
      const top = Math.max(12, g.top + 4);
      const bottom = g.h - g.kb - (g.kb ? 8 : 20);
      const h = node.offsetHeight;
      const tall = Math.max(Math.min(from.h, 96), Math.min(from.h, g.h * 0.4, bottom - top - 8 - h));
      let y = Math.max(top, from.y);
      if (y + tall + 8 + h > bottom) y = Math.max(top, bottom - h - 8 - tall);
      const own = m.from === 'me';
      const x = Math.max(8, Math.min(own ? from.x + from.w - node.offsetWidth : from.x, g.w - node.offsetWidth - 8));
      node.style.left = `${x}px`;
      node.style.top = `${y + tall + 8}px`;
      node.style.maxHeight = `${bottom - y - tall - 8}px`;
      node.style.transformOrigin = own ? '100% 0' : '0 0';
      const lifted = document.createElement('div');
      lifted.className = `lifted msg ${own ? 'mine' : 'theirs'}`;
      lifted.inert = true;
      lifted.setAttribute('aria-hidden', 'true');
      const copy = bubble.cloneNode(true);
      copy.removeAttribute('tabindex');
      Object.assign(copy.style, { width: `${from.w}px`, height: `${from.h}px`, maxWidth: 'none' });
      lifted.append(copy);
      // Cut at the foot when there is no room for all of it, as in the prototype.
      Object.assign(lifted.style, { left: `${from.x}px`, top: `${y}px`, height: `${tall}px`, overflow: 'hidden', borderRadius: getComputedStyle(bubble).borderRadius });
      p.el.append(lifted);
      enter(lifted, [{ transform: `translateY(${from.y - y}px)` }, { transform: 'none' }], 260);
      enter(node, [{ transform: 'scale(.3)', opacity: 0 }, { opacity: 1, offset: 0.4 }, { transform: 'none', opacity: 1 }], 260);
    }
    node.focus({ preventScroll: true });
  };

  const openWho = (p, id) => {
    close(p, true);
    const rows = counts(id).flatMap((x) => x.who.map((u) => `<div class="row who-row">${avatar(u, 40)}<span class="t-body">${esc(person(u))}</span>${window.mark(x.k, 24)}<span class="sr">${esc(t(x.k))}</span></div>`)).join('');
    const node = document.createElement('div');
    node.className = 'sheet';
    node.setAttribute('role', 'dialog');
    node.setAttribute('aria-label', t('who'));
    node.tabIndex = -1;
    node.innerHTML = `<div class="sheet-head"><h2>${esc(t('who'))}</h2><button type="button" class="ib" data-close aria-label="${esc(t('close'))}">${icon('close')}</button></div><div class="sheet-body">${rows}</div>`;
    const scrim = scrimNode();
    p.opened = id;
    p.pressedInside = false;
    p.el.append(scrim, node);
    enter(scrim, DARK, 260);
    enter(node, [{ transform: 'translateY(100%)' }, { transform: 'none' }], 260);
    node.focus({ preventScroll: true });
  };

  let toastTimer = 0;
  const toast = (p, words) => {
    clearTimeout(toastTimer);
    $$('.toast').forEach((n) => n.remove());
    const n = document.createElement('p');
    n.className = 'toast t-sub';
    n.setAttribute('role', 'status');
    n.textContent = words;
    p.el.append(n);
    toastTimer = setTimeout(() => n.remove(), 3000);
  };

  /* ---- a finger on a phone --------------------------------------------------- */
  // A hold of 400 ms. Moving 8 px, or the chat scrolling, gives up: nothing can be put there on the way past.
  const listen = (p) => {
    let timer = 0; let at = null; let held = false;
    const give = (scrolled) => { if (!timer) return; clearTimeout(timer); timer = 0; if (scrolled) { cancelled += 1; facts(); } };
    p.el.addEventListener('pointerdown', (e) => {
      give(); held = false;
      if (e.target.closest('.sheet, .menu, .scrim')) { p.pressedInside = true; return; }
      const b = e.isPrimary && e.button === 0 && e.target.closest('.bubble, .chips');
      if (!b) return;
      at = [e.clientX, e.clientY];
      const id = b.closest('.msg').dataset.id;
      timer = setTimeout(() => { timer = 0; held = true; opens += 1; navigator.vibrate?.(10); openMenu(p, id); facts(); }, 400);
    });
    p.el.addEventListener('pointermove', (e) => { if (timer && Math.hypot(e.clientX - at[0], e.clientY - at[1]) > 8) give(true); });
    p.el.addEventListener('pointerup', () => give());
    p.el.addEventListener('pointercancel', () => give(true));
    p.el.addEventListener('scroll', () => give(true), true);
    p.el.addEventListener('contextmenu', (e) => {
      const b = e.target.closest('.bubble, .chips');
      e.preventDefault();
      if (!b) return;
      give();
      if (!held) { opens += 1; openMenu(p, b.closest('.msg').dataset.id); p.pressedInside = false; facts(); }
    });
    p.el.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { close(p); return; }
      const b = e.target.classList?.contains('bubble') ? e.target : null;
      if (b && ['Enter', ' ', 'ContextMenu'].includes(e.key)) { e.preventDefault(); openMenu(p, b.closest('.msg').dataset.id); }
    });
    p.el.addEventListener('click', (e) => {
      if (p.leaving || (held && e.detail !== 0)) return;
      // The tap that ends the hold is not a tap on what has just appeared under the finger.
      const inside = p.pressedInside || e.detail === 0;
      const el = e.target;
      const mk = el.closest('[data-mark]');
      if (mk) {
        if (!inside) return;
        const id = mk.dataset.on;
        const k = mk.dataset.mark;
        change(() => {
          const all = (marks[id] ??= {});
          if (all.me === k) delete all.me;
          else all.me = k;
        }, id);
        close(p);
        return;
      }
      if (el.closest('[data-close]')) { if (inside) close(p); return; }
      const dead = el.closest('[data-dead]');
      if (dead) { if (dead.closest('.sheet, .menu')) { if (!inside) return; close(p); } toast(p, t('only_marks')); return; }
      const who = el.closest('[data-who]');
      if (who) { openWho(p, who.dataset.who); return; }
      if (el.closest('[data-back]')) { S.view = 'list'; draw(); return; }
      if (el.closest('[data-open]')) { S.view = 'chat'; draw(); return; }
      if (el.closest('[data-leave]')) solo(false);
    });
  };

  /* ---- the page --------------------------------------------------------------- */
  const shuffled = (list) => { const a = [...list]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
  const FIVE = window.MARK_ORDER;
  const THREE = ['heart', 'thumb', 'laugh'];
  let orders; let revealed = false;
  const deal = () => { orders = [['five', FIVE, 24], ['three', THREE, 24], ['in_chip', FIVE, 18]].map(([title, list, size]) => ({ title, size, light: shuffled(list), dark: shuffled(list) })); };
  deal();
  const naming = () => {
    const pane = (list, size, tone, cap) => `<div class="pane ${tone}"><span class="cap">${esc(t(cap))}</span><ul>${list.map((k, i) => `<li><span role="img" aria-label="${esc(t('sign_n', { n: i + 1 }))}">${window.mark(k, size)}</span><span aria-hidden="true">${i + 1}</span>${revealed ? `<span>${esc(t(k))}</span>` : ''}</li>`).join('')}</ul></div>`;
    $('#naming').innerHTML = orders.map((o) => `<div class="test"><h3>${esc(t(o.title))}</h3><div class="panes">${pane(o.light, o.size, 'light', 'black_on_white')}${pane(o.dark, o.size, 'dark', 'white_on_black')}</div></div>`).join('');
    $('#reveal').textContent = t(revealed ? 'hide' : 'reveal');
  };

  const SETTINGS = [
    ['s_platform', 'platform', [['android', () => 'Android'], ['ios', () => 'iPhone']]],
    ['s_size', 'size', ['320x568', '320x640', '360x800', '393x852'].map((s) => [s, () => s.replace('x', ' × ')])],
    ['s_ts', 'ts', [['1', () => (S.lang === 'ru' || S.lang === 'tg' ? '1,0' : '1.0')], ['1.5', () => '1,5']]],
    ['s_kb', 'kb', [['0', 'kb_no'], ['1', 'kb_yes']]],
    ['s_kbh', 'kbh', ['216', '260', '300'].map((s) => [s, () => `${s} px`])],
    ['s_menu', 'menu', [['new', 'menu_new'], ['old', 'menu_old']]],
    ['s_motion', 'reduce', [['0', 'motion_on'], ['1', 'motion_off']]],
    ['s_edges', 'edges', [['0', 'edges_off'], ['1', 'edges_on']]],
    ['s_full', 'full', [['1', 'full_on']]],
  ];
  const NUMBERS = new Set(['ts', 'kb', 'kbh', 'edges']);
  const settings = () => {
    $('#settings').innerHTML = SETTINGS.map(([label, key, options]) => `<div role="group" aria-label="${esc(t(label))}"><span>${esc(t(label))}</span><div class="seg">${options.map(([value, name]) => `<button type="button" data-set="${key}=${value}"${key === 'full' ? '' : ` aria-pressed="${String(key === 'reduce' ? Number(S.reduce) : S[key]) === value}"`}>${esc(typeof name === 'string' ? t(name) : name())}</button>`).join('')}</div></div>`).join('');
    $('#which').innerHTML = `<div class="seg" role="group" aria-label="${esc(t('s_chip'))}">${['a', 'b'].map((k) => `<button type="button" data-set="chip=${k}" aria-pressed="${S.chip === k}">${esc(t(`bench_${k}`))}</button>`).join('')}</div>`;
  };
  const words = () => {
    document.documentElement.lang = S.lang;
    document.documentElement.dataset.theme = S.theme;
    $$('[data-t]').forEach((n) => { n.textContent = t(n.dataset.t); });
    $$('[data-t-label]').forEach((n) => n.setAttribute('aria-label', t(n.dataset.tLabel)));
    $$('.top [data-set]').forEach((b) => { const [k, v] = b.dataset.set.split('='); b.setAttribute('aria-pressed', S[k] === v); });
    $('#wrong').innerHTML = [1, 2, 3, 4, 5, 6].map((i) => `<tr><td>${esc(t(`w${i}`))}</td><td>${esc(t(`w${i}h`))}</td></tr>`).join('');
    $('#chose').innerHTML = [1, 2, 3, 4, 5, 6, 7].map((i) => `<li>${esc(t(`c${i}`))}</li>`).join('');
    for (const p of phones) { p.bench.querySelector('b').textContent = t(`bench_${p.kind}`); p.bench.querySelector('figcaption span').textContent = t(`bench_${p.kind}_sub`); }
  };
  const draw = () => {
    words();
    naming();
    settings();
    showPhones();
    for (const p of phones) { p.leaving = false; p.opened = null; drawPhone(p); }
    fit();
    for (const p of phones) if (!p.bench.hidden) tuck(p);
    moved = null;
    for (const p of phones) if (!p.bench.hidden) toStart(p);
    facts();
  };

  const solo = (on) => {
    document.body.classList.toggle('solo', on);
    draw();
    if (on) scrollTo(0, 0);
  };

  $('#benches').insertAdjacentHTML('beforebegin', '<div id="which" class="acts"></div>');
  for (const p of phones) {
    const bench = document.createElement('figure');
    bench.className = 'bench';
    bench.innerHTML = '<figcaption><b></b><span></span></figcaption><div class="frame"><div class="phone"></div></div><ul class="facts"></ul>';
    $('#benches').append(bench);
    Object.assign(p, { bench, frame: $('.frame', bench), el: $('.phone', bench), facts: $('.facts', bench) });
    listen(p);
  }

  document.addEventListener('click', (e) => {
    const set = e.target.closest('[data-set]');
    if (set) {
      const [k, v] = set.dataset.set.split('=');
      if (k === 'full') { solo(true); return; }
      S[k] = k === 'reduce' ? v === '1' : NUMBERS.has(k) ? Number(v) : v;
      draw();
      document.querySelector(`[data-set="${k}=${v}"]`)?.focus({ preventScroll: true });
      return;
    }
    const act = e.target.closest('[data-do]')?.dataset.do;
    if (!act) return;
    if (act === 'again') { reset(); opens = 0; cancelled = 0; draw(); return; }
    if (act === 'list') { S.view = S.view === 'list' ? 'chat' : 'list'; draw(); return; }
    if (act === 'asked') {
      reset();
      asked = true;
      messages.push(...ASKED.map((m) => ({ ...m })));
      marks.q = { farrukh: 'thumb', madina: 'thumb', bobo: 'hands' };
      S.view = 'list';
      draw();
    } else {
      if (S.view !== 'chat') { S.view = 'chat'; draw(); }
      phones.forEach((p) => close(p, true));
      change(() => {
        if (act === 'three') Object.assign((marks.m1 ??= {}), { farrukh: 'heart', madina: 'heart', bobo: 'thumb' });
        // All five on a long message and on the shortest ones: the hardest case for a chip laid over a bubble.
        else for (const id of ['m1', 'm3', 'm4', 'm5']) Object.assign((marks[id] ??= {}), { farrukh: 'heart', madina: 'thumb', bobo: 'hands', jamshed: 'laugh', ocha: 'tear' });
      });
    }
    if (document.querySelector('.phone')) $('#said').textContent = '';
    $('#benches').scrollIntoView({ block: 'nearest' });
  });
  $('#reveal').addEventListener('click', () => { revealed = !revealed; naming(); });
  $('#shuffle').addEventListener('click', () => { revealed = false; deal(); naming(); });
  let wide = innerWidth;
  addEventListener('resize', () => { if (innerWidth !== wide || document.body.classList.contains('solo')) { wide = innerWidth; draw(); } });
  calm.addEventListener('change', () => { S.reduce = calm.matches; draw(); });

  // For looking at the trial from a script: window.trial.set({size:'320x568'}), .menu('a','m1'), .measured()
  window.trial = {
    set: (patch) => { Object.assign(S, patch); draw(); },
    menu: (kind, id) => openMenu(phones[kind === 'a' ? 0 : 1], id),
    who: (kind, id) => openWho(phones[kind === 'a' ? 0 : 1], id),
    measured: () => phones.map((p) => p.measured),
  };
  draw();
  document.fonts?.ready.then(draw);
})();
