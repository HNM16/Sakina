// conversations/chat. Employee B of Conversations; see docs/design/reports/conversations-brief.md.
// Everything a person has half done is kept in `views`, because the page may be drawn again.
// b-over.js and b-photo.js reach it through Sakina.conversationsB.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const K = S.kit;
  const V = S.conversations;
  const esc = S.esc;
  const t = S.t;
  const C = { t, kit: K }; // what the shared functions ask of a context
  const B = (S.conversationsB = {});

  const ID = 'conversations/chat';
  const DEFAULT_CHAT = { default: 'ocha', group: 'oila', channel: 'mahalla', saved: 'saved', new: 'madina', loading: 'ocha', offline: 'ocha', failed: 'ocha', recording: 'ocha', replying: 'oila', evening: 'ocha', blocked: 'umed', readonly: 'brigada', removed: 'brigada', uploading: 'ocha', video: 'zarina', recorded: 'ocha', 'no-mic': 'ocha', 'too-long': 'ocha' };
  // Sample content, not interface words.
  const EVENING = { now: '21:40', draft: 'Оча, пул фиристодам. Фардо занг мезанам' };
  const WAITING = { text: 'Расидам, ҳамааш хуб', time: '13:02' };
  // Drawn in one state each, before anybody has touched anything.
  const SAMPLES = {
    offline: [{ ...WAITING, offline: true }],
    uploading: [
      { photo: { art: 'non', size: '3,1 МБ', w: 4, h: 3, state: 'here', alt: 'Нони гарм аз танӯр' }, done: '1,2', time: '13:07' },
      { file: { name: 'паспорт_нусха.pdf', size: '640 КБ', state: 'here' }, done: '320', time: '13:07' },
    ],
  };
  const LONG = 'Оча, салом. Ҳамааш хуб, кор бисёр, ҳаво хунук. Ба ҳама салом расонед. '.repeat(58); // over the limit
  // The server refuses a text longer than this; the count of what is left shows a little before.
  const LIMIT = 4096;
  const WARN = 3900;
  const letters = (text) => [...String(text ?? '')].length;

  const views = {};
  const view = (id) => (views[id] ??= {});
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const mmss = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  const current = () => document.querySelector(`#phone > .page:not(.leaving)[data-screen="${ID}"]`);
  const numberIn = (key) => Number(String(key).slice(String(key).lastIndexOf('-') + 1));

  /* ---- which chat, which state ------------------------------------------ */
  const resolve = (params = {}, asked) => {
    const state = params.state ?? (asked && asked !== 'default' ? asked : undefined);
    let id = params.id ?? DEFAULT_CHAT[state ?? 'default'] ?? 'ocha';
    let e = W.get(id);
    if (!e) e = W.get((id = 'ocha'));
    return { id, e, state: state ?? 'default', params };
  };
  const nowFor = (state) => (state === 'evening' ? EVENING.now : W.now);
  const personFor = (e, state) => (state === 'evening' ? { ...e, lastSeen: '1h' } : e);
  // Someone taken out of a group, or who left it, reads what was there and writes nothing.
  const gone = ({ e, state }) => e.kind === 'group' && (state === 'removed' || !e.members.includes('me'));
  const mine = (e) => {
    if (e.kind === 'channel') return e.owner === 'me' || !!e.admins?.includes('me');
    if (e.kind !== 'group') return true;
    // Where only admins write, the server refuses everyone else, so nothing is offered.
    return !S.people || S.people.rule(e, 'write') === 'all' || ['owner', 'admin'].includes(S.people.role(e));
  };
  const barred = ({ id, e, state }) => e.kind === 'person' && ((state === 'blocked' && !view(id).unblocked) || V.blocked(id));
  const writable = (ctx) => mine(ctx.e) && !barred(ctx) && !gone(ctx) && ctx.state !== 'readonly';
  const listOf = (id) => W.messages[id] ?? [];
  const alive = (id, n) => { const m = listOf(id)[n]; return m?.from && !m.gone ? m : undefined; };
  /** Mine, and on its clock until there is a network or until morning. A line under the last of these says so. */
  const waits = (m, state) => m?.from === 'me' && m.state === 'sending' && !!(state === 'offline' || m.later || m.offline);

  const draftOf = ({ id, state }) => view(id).draft ?? (state === 'evening' ? EVENING.draft : state === 'too-long' ? LONG : V.chat(id)?.draft ?? '');
  // A recording that was walked away from, waiting to be sent or thrown away.
  const recorded = ({ id, state }) => view(id).recDraft ?? (state === 'recorded' && !view(id).recDone ? { seconds: 7 } : undefined);
  const replyOf = ({ id, state }) => {
    const v = view(id);
    const n = v.reply !== undefined ? v.reply : state === 'replying' ? 4 : null;
    return n !== null && alive(id, n) ? n : undefined;
  };
  const editingOf = (id) => (view(id).editing !== undefined && alive(id, view(id).editing) ? view(id).editing : undefined);
  const modeOf = ({ id, state }) => {
    if (state === 'loading') return 'loading';
    if (state !== 'failed') return '';
    const r = view(id).retry;
    return r === 'done' ? '' : r === 'loading' ? 'loading' : 'failed';
  };

  /* ---- the rise ---------------------------------------------------------- */
  // What I send comes up out of the field, and what was there goes up with it as one block: once, and
  // nothing else in a chat moves. What arrives appears. docs/MOTION.md has the whole of it.
  const RISE = 200;
  const AT_END = 24; // px short of the newest that still count as being there
  const rising = (node) => node?.getAnimations().find((a) => a.id === 'rise');
  // While it lasts the thread is clipped at the field's edge (b.css).
  const move = (thread, node, frames, timing) => {
    thread.classList.add('conversations-rising');
    const run = node.animate(frames, { ...timing, id: 'rise' });
    run.finished.then(() => { if (![...thread.children].some(rising)) thread.classList.remove('conversations-rising'); }, () => {});
    return run;
  };
  // The «waits for the network» line is not one of the rows: it always stands under the last that waits.
  const newest = (nodes) => nodes.findLast((x) => x._key !== 'note');
  /** Asked before the message is added: was I at the newest, and where does the newest row stand. */
  const standing = (id) => {
    const page = current();
    const top = view(id).top;
    if (page?.dataset.chat !== id) return { end: top === null || top === undefined };
    const body = page.querySelector(':scope > .body');
    // A field that has just grown has not scrolled the chat yet, so the chat is asked before it is measured.
    const end = page.conversations?.stick() || body.scrollHeight - body.scrollTop - body.clientHeight < AT_END;
    const thread = body.firstElementChild;
    const row = newest([...thread.children]);
    return { key: row?._key, top: row?.getBoundingClientRect().top, note: thread.querySelector('.conversations-note')?.getBoundingClientRect().top, end };
  };
  // Run a frame later, when the field is empty and, after a sheet or another page, the chat is drawn again.
  const rise = (id, n, was) => {
    const page = current();
    if (page?.dataset.chat !== id) return;
    const body = page.querySelector(':scope > .body');
    const thread = body.firstElementChild;
    for (const node of thread.children) rising(node)?.finish(); // `was` has where they had got to
    body.scrollTop = body.scrollHeight;
    // From further up the chat goes to the end in one step, and nothing moves.
    if (!was.end || reduced() || document.querySelector('#phone > .overlay')) return;
    const nodes = [...thread.children];
    const own = nodes.find((x) => x._key === `m${n}`);
    if (!own) return;
    let at = nodes.indexOf(own);
    if (nodes[at - 1]?._key === `d${n - 1}`) at -= 1; // «Сегодня» came with it
    const box = (x) => x.getBoundingClientRect();
    const last = newest(nodes.slice(0, at)); // of what was there
    // One waited already, so its line stands at the field and goes on standing there: mine comes up from behind it.
    const lowest = nodes.at(-1);
    const stood = lowest._key === 'note' && waits(listOf(id).slice(0, n).findLast((m) => m.from && !m.gone), view(id).state);
    // The height of what is new; after a sheet, from where the last one really stood, so nothing jumps.
    const by = last && last._key === was.key ? was.top - box(last).top
      : box(stood ? own : lowest).bottom - (last ? box(last).bottom : box(nodes[at]).top);
    if (Math.abs(by) < 1) return;
    // The line itself only has a way to go if it was still coming up with the message before.
    const line = stood ? Math.max(0, (was.note ?? 0) - box(lowest).top) : by;
    // The page may still be coming in, after the page that sends a photo, or the question about the night
    // may still be going down over it (runtime.js, .away). The rise waits, or nobody would see it.
    const covers = [page, ...document.querySelectorAll('#phone > .away > *')].flatMap((x) => x.getAnimations());
    const delay = Math.max(0, ...covers.map((a) => a.effect.getComputedTiming().endTime - (a.currentTime ?? 0)));
    const easing = getComputedStyle(page).getPropertyValue('--settle').trim() || 'ease-out';
    for (const node of nodes) {
      const from = node === lowest ? line : by;
      if (from) move(thread, node, [{ transform: `translateY(${from}px)` }, { transform: 'none' }], { duration: RISE, delay, easing, fill: 'backwards' });
    }
  };

  /* ---- sending ----------------------------------------------------------- */
  const inflight = new Set();
  // How much of '3,1 МБ' has gone, as the bare number the kit writes before the slash.
  const share = (size, part) => {
    const [num] = String(size).split(/\s+/);
    const value = (Number(num.replace(',', '.')) || 0) * part;
    return /[.,]/.test(num) ? value.toFixed(1).replace('.', ',') : String(Math.round(value));
  };
  // A photo or a file goes piece by piece, and can be stopped between two of them.
  const upload = (chat, n, key) => {
    let step = 0;
    const timer = setInterval(() => {
      const m = listOf(chat)[n];
      const stop = () => { clearInterval(timer); inflight.delete(key); };
      if (!m || m.gone || m.state !== 'sending' || m.later) { stop(); return; }
      step += 1;
      if (step < 4) { S.whenCalm(() => { if (m.state === 'sending' && !m.gone) V.set(chat, n, { done: share((m.photo ?? m.file).size, step / 4) }); }); return; }
      clearInterval(timer); // and until it is said the upload counts as under way, or it would be begun again
      S.whenCalm(() => { stop(); if (m.state === 'sending' && !m.gone) V.set(chat, n, { state: 'sent', done: undefined, offline: undefined }); });
    }, 700);
  };
  // Stand-in for the server: one tick after 900 ms.
  const deliver = (chat, n) => {
    const key = `${chat}-${n}`;
    if (inflight.has(key)) return;
    inflight.add(key);
    const first = listOf(chat)[n];
    if (first && (first.photo || first.file) && !first.later) { upload(chat, n, key); return; }
    setTimeout(() => S.whenCalm(() => { // not into a movement: it is drawn when the finger and the list are still
      inflight.delete(key);
      const m = listOf(chat)[n];
      if (m && !m.gone && m.state === 'sending' && !m.later) V.set(chat, n, { state: 'sent', offline: undefined });
    }), 900);
  };
  // A sample is only drawn until a person touches something; then it is a real message.
  const materialise = ({ id, state }) => {
    const v = view(id);
    if (!SAMPLES[state] || v.sampled === state) return;
    v.sampled = state;
    for (const sample of SAMPLES[state]) {
      const n = V.say(id, { ...sample, typed: true });
      if (!sample.offline) deliver(id, n);
    }
  };
  let rises = false; // the message that is being put in is one of those that rise
  const send = (ctx, message) => {
    const { id, e, state } = ctx;
    const was = standing(id);
    materialise(ctx);
    const v = view(id);
    const now = nowFor(state);
    const later = v.tonight === 'morning' && V.night(e, now);
    const reply = replyOf(ctx);
    v.reply = null;
    v.line ??= V.chat(id)?.unread ?? 0;
    v.top = null;
    rises = true; // it is put in its place in the next frame, with everything else that changed by then
    const n = V.say(id, { ...message, reply, time: now, later: later || undefined, offline: state === 'offline' || undefined, typed: true });
    rises = false;
    if (!later && state !== 'offline') deliver(id, n);
    requestAnimationFrame(() => rise(id, n, was));
    return n;
  };

  /* ---- night ------------------------------------------------------------- */
  // Asked before anything that would wake them: a text, a voice message, a photo. Not about somebody
  // who was here in the last half hour, and only until the question has been answered once.
  const nightly = ({ id, e, state }) => {
    if (e.kind !== 'person' || view(id).tonight) return false;
    const p = personFor(e, state);
    const seen = S.lastSeen ? S.lastSeen(p) : p.lastSeen;
    const minutes = /^(\d+)m$/.exec(seen ?? '');
    if (seen === 'online' || (minutes && Number(minutes[1]) < 30)) return false;
    return V.night(p, nowFor(state));
  };
  /** `waiting` is what goes once they answer; without it, what is in the field goes. */
  const ask = ({ id, state }, waiting) => {
    view(id).waiting = waiting;
    S.go(`conversations/late?chat=${id}&now=${nowFor(state)}`);
  };

  /* ---- said aloud -------------------------------------------------------- */
  // One hidden line outside every page, so a repaint cannot take it away before it is read.
  let spoken = 0;
  const announce = (text) => {
    const phone = document.getElementById('phone');
    let line = phone.querySelector(':scope > .conversations-live');
    if (!line) {
      line = document.createElement('p');
      line.className = 'sr conversations-live';
      line.setAttribute('role', 'status');
      phone.append(line);
    }
    line.textContent = '';
    clearTimeout(spoken);
    spoken = setTimeout(() => { line.textContent = text; }, 100);
  };

  /* ---- the header -------------------------------------------------------- */
  const header = ({ id, e, state }) => {
    const keep = W.now;
    W.now = nowFor(state); // clocks are built from it; put back below
    let sub = [];
    let go;
    let action = { icon: 'search', label: t('kit.search'), go: `conversations/search?chat=${id}` };
    if (e.kind === 'person') {
      const p = personFor(e, state);
      // Without a connection nobody knows who is there now. Their clock is still right.
      const cut = state === 'offline' || modeOf({ id, state }) === 'failed';
      // Where someone is and when they are awake is not said of a stranger, or of someone I blocked.
      const closed = barred({ id, e, state });
      // S.seen says nothing when privacy says nothing; see you/b-privacy.js.
      const seen = cut ? '' : S.seen ? S.seen(p) : K.seen(p);
      const clock = V.clock(C, p);
      // At night the hour there is the thing to read, so it comes first.
      const about = V.night(p, W.now) ? [clock, seen] : [seen, clock];
      sub = p.stranger || closed ? [p.handle && `@${p.handle}`] : about.some(Boolean) ? about : [p.handle && `@${p.handle}`];
      go = `people/person?id=${id}`;
      if (!closed && S.open('calls')) action = { icon: 'call', label: t('conversations.call'), ...(state === 'offline' ? { act: 'no-call' } : { go: S.people.callRef(p) }) };
    } else if (e.kind === 'group') {
      // Out of the group I am not one of those counted, and its page has nothing for me to do.
      const out = gone({ e, state });
      sub = [S.people.count(e.members.filter((x) => !out || x !== 'me').length, 'members')]; // a group has no clock
      if (!out) go = `people/room?id=${id}`;
    } else if (e.kind === 'channel') {
      sub = [S.people.count(e.subscribers ?? 1, 'subscribers')];
      go = `people/room?id=${id}&state=channel`;
    } else sub = [t('conversations.only_you')];
    W.now = keep;
    // Where the line is too long it breaks between the clock and «seen», not before the last word. «в сети на этой
    // неделе» is a line of its own in the largest text and breaks as it needs.
    const parts = sub.filter(Boolean);
    const line = parts.map((x) => (x.length > 20 || parts.length < 2 ? x : x.replaceAll(' ', '\u00a0'))).join(', ');
    return K.header({ back: true, lead: K.avatar(e, { size: 40 }), title: V.name(C, id), subtitle: line, go, actions: [action] });
  };

  /* ---- the thread -------------------------------------------------------- */
  // An item says at once what it is. What it says is worked out when it is asked for, and what it looks like only
  // when it is drawn: of a long chat no more is made than is shown, and what has not changed is not made again.
  const once = (work) => { let made; let done = false; return () => { if (!done) { made = work(); done = true; } return made; }; };
  const piece = (key, html) => ({ key, sig: html, html });

  /** px a message is high at the least, by what it holds and without drawing it. */
  const atLeast = (m, chain, named) => {
    const size = parseFloat(document.getElementById('phone').style.getPropertyValue('--ts')) || 1;
    const lines = m.text ? Math.ceil((m.text.length * 8.4 * size) / Math.min(innerWidth * 0.78, 480)) : 0;
    return 2 + (m.photo ? 150 : m.voice ? 54 : m.file ? 56 : 14) + 22 * size * lines + (named && (chain === 'first' || chain === 'only') ? 20 * size : 0) + (m.reply != null || m.fwd ? 44 * size : 0);
  };
  const message = (ctx, m, n, chain) => {
    const { id, e, state } = ctx;
    const own = m.from === 'me';
    const about = once(() => {
      const a = { id: `${id}-${n}`, mine: own, chain, time: m.time, text: m.text ?? undefined, edited: m.edited };
      if (e.kind === 'saved') a.state = undefined;
      else if (own) a.state = m.state;
      if (waits(m, state)) a.offline = true;
      if (e.kind === 'group' && !own) { a.author = V.name(C, m.from); a.picture = W.get(m.from); }
      // My own photo or file on its way: how much has gone, and a cross that stops it.
      const going = own && m.state === 'sending' && !m.later && (m.photo || m.file)
        ? { state: 'uploading', done: m.done ?? '0', offline: !!a.offline }
        : {};
      let to;
      if (m.fwd) a.reply = { author: t('conversations.forwarded'), text: V.name(C, m.fwd) };
      else if (m.reply !== undefined && m.reply !== null) {
        const o = listOf(id)[m.reply];
        if (alive(id, m.reply)) { a.reply = { author: V.name(C, o.from), ...V.preview(C, o) }; to = m.reply; }
        else a.reply = { author: o?.from ? V.name(C, o.from) : '', text: t('conversations.original_gone') };
      }
      if (m.photo) a.photo = { ...m.photo, ...going, go: `conversations/viewer?chat=${id}&m=${n}` };
      if (m.voice) a.voice = { ...m.voice };
      if (m.file) a.file = { ...m.file, ...going, act: 'open-file' };
      if (e.kind === 'channel' || !writable(ctx)) a.swipe = false;
      return { a, to };
    });
    const label = once(() => spokenMessage(ctx, m, about().a));
    const html = once(() => reachable(K.bubble(about().a), label(), about().to));
    return {
      key: `m${n}`,
      state: m.state,
      get least() { return atLeast(m, chain, e.kind === 'group' && !own); },
      get sig() { const { a } = about(); return JSON.stringify({ ...a, picture: a.picture?.id }); },
      get label() { return label(); },
      get html() { return html(); },
    };
  };
  /** The kit's message, with its bubble as something to press, and to hear. */
  const reachable = (html, label, to) => {
    // The quote goes to the original; its preview may be cut short.
    if (to !== undefined) html = html.replace('<div class="quote', `<div role="link" tabindex="0" data-act="original" data-to="${to}" class="quote`);
    const from = html.indexOf('<div class="bubble');
    const end = html.indexOf('<button type="button" class="retry');
    // With something of its own to press inside, it is a group, so that stays within reach.
    const holds = /<(button|a)\b|role="link"/.test(html.slice(from, end < 0 ? undefined : end));
    // data-inline: a line of text is as tall as its words, as in every messenger
    const what = `tabindex="0" role="${holds ? 'group' : 'button'}" aria-label="${esc(label)}" aria-haspopup="dialog"${holds ? '' : ' data-act="menu" data-inline=""'}`;
    return `${html.slice(0, from)}<div ${what} ${html.slice(from + 5)}`;
  };
  const lower = (s) => s.charAt(0).toLocaleLowerCase() + s.slice(1);
  /** A message in one breath, for someone who cannot see whose side it is on. */
  const spokenMessage = ({ id, e, state }, m, a) => {
    const who = m.from === 'me' ? t('conversations.you') : e.kind === 'channel' ? V.name(C, id) : V.name(C, m.from);
    const video = m.photo?.video && `${t('kit.video')} ${mmss(m.photo.seconds ?? 0)}`;
    const what = m.voice ? [V.preview(C, m).text]
      : m.photo ? [video || t('kit.photo'), m.text]
        : m.file ? [t('kit.file'), m.file.name, m.text]
          : [m.text];
    if (m.fwd) what.unshift(`${t('conversations.forwarded')}: ${V.name(C, m.fwd)}`);
    else if (a.reply) what.unshift(t('conversations.said_reply', { who: a.reply.author }));
    if (m.edited) what.push(t('kit.edited'));
    if (a.state) {
      const waits = a.state === 'sending' && m.later && state !== 'offline' ? t('conversations.waits_morning', { there: V.morning(e).there })
        : a.state === 'sending' && a.offline ? t('conversations.waits_network') : t(a.state === 'failed' ? 'kit.not_sent' : `kit.tick.${a.state}`);
      what.push(lower(waits));
    }
    return `${who}, ${m.time}: ${what.filter(Boolean).join(', ')}`;
  };

  const quietNew = (e) => {
    const rooms = Object.values(W.rooms).filter((r) => r.kind === 'group' && r.members.includes('me') && r.members.includes(e.id)).map((r) => r.name);
    const common = rooms.length > 1 ? `${t('people.person.shared')}: ${rooms.join(', ').replaceAll(' «', '\u00a0«')}` : rooms.length ? t('conversations.new_common', { room: rooms[0] }) : '';
    // After a chat was deleted they have written to each other, and the reader knows it.
    const title = view(e.id).wiped ? 'conversations.new_wiped' : 'conversations.new_title';
    return `<div class="conversations-new">${K.avatar(e, { size: 96 })}<h2 class="t-title">${esc(t(title))}</h2>${e.handle ? `<p class="t-body ink-2">@${esc(e.handle)}</p>` : ''}${common ? `<p class="t-body ink-2">${esc(common)}</p>` : ''}</div>`;
  };

  /* ---- calls in the thread ----------------------------------------------- */
  // Older than which day line: a date, then a day of the last week (today is a Saturday), then these two.
  const WEEK = ['sat', 'sun', 'mon', 'tue', 'wed', 'thu', 'fri'];
  const rank = (day) => {
    if (day === 'today') return 9000;
    if (day === 'yesterday') return 8000;
    if (WEEK.includes(day)) return 7000 + WEEK.indexOf(day);
    const [d, m] = String(day).split('.').map(Number);
    return m * 100 + d;
  };
  const clockTime = (v) => /^\d\d:\d\d$/.test(v ?? '');
  /** Puts each call with this person under its day, at its hour. The list of calls has the newest first. */
  const withCalls = (list, id) => {
    const all = S.open('calls') ? S.people?.calls ?? [] : [];
    const out = [...list];
    for (let i = all.length - 1; i >= 0; i--) {
      const call = all[i];
      // Calls from before a chat was deleted went with it here; the Calls tab keeps its own list.
      if (call.id !== id || view(id).wiped?.has(call)) continue;
      const day = clockTime(call.time) ? 'today' : call.time;
      const item = { m: { call, time: clockTime(call.time) ? call.time : '' }, n: `c${all.length - i}` };
      let at = out.findIndex((x) => x.m.day === day);
      if (at < 0) {
        at = out.findIndex((x) => x.m.day && rank(x.m.day) > rank(day));
        out.splice(at < 0 ? out.length : at, 0, { m: { day }, n: `${item.n}d` }, item);
        continue;
      }
      at += 1;
      while (at < out.length && !out[at].m.day && !(item.m.time && out[at].m.time > item.m.time)) at += 1;
      out.splice(at, 0, item);
    }
    return out;
  };
  // A quiet line, not a bubble. Only a missed one asks for something, with a button of its own.
  const callLine = (ctx, call) => {
    const { id, e, state } = ctx;
    const missed = call.kind === 'missed';
    let words = missed ? (call.n > 1 ? t('conversations.call_missed_n', { n: call.n }) : t('conversations.call_missed'))
      : t(`conversations.call_${call.kind}`, { min: call.min });
    if ((missed || call.kind === 'none') && clockTime(call.time)) words += `, ${call.time}`;
    const action = missed && !barred(ctx) && !e.stranger
      ? { label: t('conversations.call_back'), ...(state === 'offline' ? { act: 'no-call' } : { go: S.people.callRef(personFor(e, state), nowFor(state)) }) }
      : undefined;
    const icon = missed ? 'call_missed' : call.kind === 'in' ? 'call_received' : 'call_made';
    return K.systemLine(words, { icon, tone: missed ? 'loss' : 'ink-2', action });
  };

  /* ---- what the server writes about a group ------------------------------ */
  const systemWords = (m) => {
    const who = Array.isArray(m.who) ? m.who[0] : m.who;
    const vars = { by: m.by ? V.name(C, m.by) : '', who: who ? V.name(C, who) : '', n: Array.isArray(m.who) ? m.who.length : 1, title: m.title };
    if (m.system === 'created') return t('conversations.group_made');
    if (m.system === 'renamed') return t('conversations.sys_renamed', vars);
    if (m.system === 'left') return t(who === 'me' ? 'conversations.sys_left_me' : 'conversations.sys_left', vars);
    if (m.system === 'removed') return t(who === 'me' ? 'conversations.sys_removed_me' : 'conversations.sys_removed', vars);
    if (m.system === 'added' && vars.n > 1) return t('conversations.sys_added_many', vars);
    if (m.system === 'joined' && who === 'me') return t('conversations.sys_joined_me');
    if (m.system === 'added' && who === 'me') return t('conversations.sys_added_me', vars);
    if (m.system === 'added' && m.by) return t(m.by === 'me' ? 'conversations.sys_i_added' : 'conversations.sys_added', vars);
    return t('conversations.joined', vars);
  };

  const items = (ctx) => {
    const { id, e, state } = ctx;
    const v = view(id);
    const mode = modeOf(ctx);
    const out = [];
    if (mode === 'loading') out.push(piece('quiet', K.skeleton({ kind: 'bubbles', rows: 6 })));
    if (mode === 'failed') out.push(piece('quiet', K.empty({ title: t('conversations.load_failed_title'), body: t('conversations.load_failed_body'), action: { label: t('kit.retry'), act: 'reload' } })));

    let list = listOf(id).map((m, n) => ({ m, n })).filter((x) => !x.m.gone);
    if (mode) list = list.filter((x) => x.m.typed);
    if (SAMPLES[state] && v.sampled !== state) SAMPLES[state].forEach((sample, i) => list.push({ m: { from: 'me', state: 'sending', ...sample }, n: listOf(id).length + i }));
    if (state === 'removed' && e.members?.includes('me')) {
      if ([...listOf(id)].reverse().find((m) => m.day)?.day !== 'today') list.push({ m: { day: 'today' }, n: 'rd' });
      list.push({ m: { system: 'removed', who: 'me', by: e.owner, time: W.now }, n: 'r' });
    }

    // Somebody who is sending has read what came before.
    const unread = state === 'evening' || SAMPLES[state] || mode ? 0 : v.line ?? V.chat(id)?.unread ?? 0;
    const marked = list.some((x) => x.m.unread !== undefined);
    list = list.filter((x) => x.m.unread === undefined || unread > 0);
    if (unread > 0 && !marked) {
      const incoming = list.filter((x) => x.m.from && x.m.from !== 'me');
      // Counted once: the message it was first put above keeps it, whatever comes after.
      v.above ??= incoming[Math.max(0, incoming.length - unread)]?.n;
      const first = incoming.find((x) => x.n >= v.above);
      if (first) list.splice(list.indexOf(first), 0, { m: { unread }, n: 'u' });
    }

    // The new-chat sample is the one place where nothing has passed between them, not even a call.
    if (e.kind === 'person' && !mode && state !== 'new') list = withCalls(list, id);

    const real = list.some((x) => x.m.from || x.m.system || x.m.call);
    if (!real && !mode && e.kind === 'person') return [piece('quiet', quietNew(e))];
    // A day line with nothing under it says nothing.
    list = list.filter((x, i) => !x.m.day || (list[i + 1] ? !list[i + 1].m.day : !real && e.owner === 'me'));

    const chains = K.chains(list.map((x) => x.m));
    const waiting = list.findLast((x) => waits(x.m, state));
    list.forEach((x, i) => {
      const { m, n } = x;
      if (m.day) out.push(piece(`d${n}`, K.dayLine(V.dayName(C, m.day))));
      else if (m.unread !== undefined) out.push(piece('line', K.unreadLine()));
      else if (m.system) out.push({ ...piece(`s${n}`, K.systemLine(systemWords(m))), said: systemWords(m) });
      else if (m.call) out.push(piece(n, callLine(ctx, m.call)));
      else out.push(message(ctx, m, n, chains[i]));
      if (x === waiting) {
        const words = state !== 'offline' && m.later ? t('conversations.waits_morning', { there: V.morning(e).there }) : t('conversations.waits_network');
        out.push(piece('note', `<p class="conversations-note t-sub ink-2">${esc(words)}</p>`));
      }
    });
    if (!real && !mode && (e.kind === 'group' || e.kind === 'channel') && e.owner === 'me') {
      out.push(piece('made', K.systemLine(t(e.kind === 'group' ? 'conversations.group_made' : 'conversations.channel_made'))));
    }
    return out;
  };

  /* A long chat: what a person sees first is drawn first, its end. The rest is put above it a piece at a time,
   * while nothing moves (S.whenStill), or at once for a finger that is nearly there. Not all of it: a few screens
   * above the place that is read are enough, and every message on the page has its price in every movement of the
   * page. Always the last of the list, never with a gap: from wherever it starts it goes to the newest. */
  const MORE = 2; // messages in a piece while nothing moves: a finger that comes down in the middle waits for that much,
  const FEW = 4; // and under a finger, where a piece has to fit a frame
  const NEAR = 2; // screens above that a finger must not run out of,
  const FAR = 8; // and that are put there while nothing moves: further than one throw goes
  const lists = new WeakMap(); // the context a page was drawn with -> { all, from, ends }: worked out once for render and mount
  const draw = (ctx) => {
    const all = items(ctx);
    const v = view(ctx.id);
    let from = all.length;
    for (let high = innerHeight; high > 0 && from > 0;) high -= all[--from].least ?? 16; // as much as fills the phone, or more
    let ends = true; // it opens at its end
    const reach = (key, room) => { const i = all.findIndex((x) => x.key === key); if (i >= 0) { from = Math.min(from, Math.max(0, i - room)); ends = false; } return i >= 0; };
    reach('line', 4); // from the first unread, and what is seen of the rest behind the header
    const { at } = ctx.params;
    if (at !== undefined && (S.state.solo || v.atDone !== at)) reach(`m${at}`, 3 * FEW); // the message that was looked for
    // Left further up: its place is so many px under the message it was drawn from.
    if (!S.state.solo && v.top !== null && v.top !== undefined && !reach(v.first, 0)) { from = 0; ends = false; }
    return { all, from, ends };
  };

  const tag = (node, item) => {
    node._key = item.key;
    node._item = item; // what it says was worked out when it was drawn: `sig` tells it only when somebody compares
    node._state = item.state;
  };
  // Only what changed is drawn again, so a voice message that is playing plays on.
  const patch = (thread, list) => {
    const old = new Map([...thread.children].map((n) => [n._key, n]));
    let previous = null;
    for (const item of list) {
      let node = old.get(item.key);
      old.delete(item.key);
      if (!node || node._item.sig !== item.sig) {
        const made = document.createElement('template');
        made.innerHTML = item.html.trim();
        const next = made.content.firstElementChild;
        tag(next, item);
        // A bubble that is drawn again while it is in use keeps the place of the keyboard.
        const held = node?.contains(document.activeElement) ? document.activeElement : null;
        const again = held && (held.dataset.act ? `[data-act="${held.dataset.act}"]` : '.bubble');
        // One that is drawn again while it rises (an earlier message got its tick) goes on rising.
        const run = rising(node);
        node?.replaceWith(next);
        if (run) {
          const onward = move(thread, next, run.effect.getKeyframes(), run.effect.getTiming());
          // By its start where it has one: by the time gone so far it would fall a frame behind the others.
          if (run.startTime === null) onward.currentTime = run.currentTime;
          else onward.startTime = run.startTime;
        }
        if (again) next.querySelector(again)?.focus({ preventScroll: true });
        node = next;
      } else node._state = item.state;
      const place = previous ? previous.nextSibling : thread.firstChild;
      if (node !== place) thread.insertBefore(node, place);
      previous = node;
    }
    for (const node of old.values()) node.remove();
  };

  /* ---- the foot ---------------------------------------------------------- */
  let rec = null; // {key, from, mode: 'held'|'hands', ...}
  const keyOf = ({ id, state }) => `${id}|${state}`;
  const seconds = () => Math.floor((Date.now() - rec.from) / 1000);

  const composer = (ctx) => {
    const { id, state, params } = ctx;
    const v = view(id);
    if (rec?.key === keyOf(ctx) && rec.mode === 'hands') return K.composer({ state: 'recording', seconds: seconds() });
    const kept = recorded(ctx);
    if (state === 'recording' && !v.recDone && !rec && !kept) return K.composer({ state: 'recording', seconds: params.id ? 0 : 7 });
    if (kept) return stopped(ctx, kept);
    const editing = editingOf(id);
    let reply;
    if (editing !== undefined) reply = { author: t('conversations.editing'), text: V.preview(C, listOf(id)[editing]).text };
    else {
      const n = replyOf(ctx);
      if (n !== undefined) reply = { author: V.name(C, listOf(id)[n].from), ...V.preview(C, listOf(id)[n]) };
    }
    const value = editing !== undefined ? v.edit : draftOf(ctx);
    const html = K.composer({ value, reply });
    const n = letters(value);
    if (n < WARN) return html;
    const over = n > LIMIT;
    // So long a text goes into the field after it is drawn (fill() in mount): a field scrolls, it is not cut.
    return html.replace(/(<textarea[^>]*>)[\s\S]*?(<\/textarea>)/, '$1$2').replace('<div class="composer">', `<div class="composer">${leftLine(n)}`).replace('data-act="send"', `data-act="send"${over ? ' disabled' : ''}`);
  };
  const leftWords = (n) => (n > LIMIT ? t('conversations.too_long', { n: n - LIMIT }) : t('conversations.letters_left', { n: LIMIT - n }));
  const leftLine = (n) => `<p class="conversations-left t-sub ${n > LIMIT ? 'loss-ink' : 'ink-2'}">${esc(leftWords(n))}</p>`;
  // The recording that waited: how long it is, a way to hear it, to throw it away, to send it.
  const stopped = (ctx, { seconds: s }) => {
    const n = replyOf(ctx);
    const reply = n === undefined ? ''
      : `<div class="composer-reply">${K.quote({ author: V.name(C, listOf(ctx.id)[n].from), ...V.preview(C, listOf(ctx.id)[n]) })}${K.iconButton({ icon: 'close', label: t('kit.close'), act: 'cancel-reply', tone: 'mountain' })}</div>`;
    return `<div class="composer">${reply}<div class="composer-row conversations-stopped">${K.voice({ seconds: s, state: 'here', played: true, key: `recorded|${ctx.id}|${s}` })}<button type="button" class="textbtn t-row" data-act="drop-recording">${esc(t('conversations.delete'))}</button><button type="button" class="send" data-act="send" aria-label="${esc(t('kit.send'))}">${K.icon('send', { fill: true })}</button></div></div>`;
  };
  const muteButton = (id) => K.button({ label: t(V.chat(id)?.muted ? 'conversations.unmute' : 'conversations.mute'), act: 'mute' });
  const foot = (ctx) => {
    const down = `<button type="button" class="conversations-down" data-act="down" data-n="0" aria-label="${esc(t('conversations.to_newest'))}" hidden>${K.icon('keyboard_arrow_down')}</button>`;
    if (barred(ctx)) return `${down}<div class="conversations-mute">${K.button({ label: t('conversations.unblock'), act: 'unblock' })}</div>`;
    if (gone(ctx)) return down + K.composer({ state: 'closed', note: t('conversations.removed_foot') });
    if (writable(ctx)) return down + composer(ctx);
    return down + (ctx.e.kind === 'channel' ? `<div class="conversations-mute">${muteButton(ctx.id)}</div>` : K.composer({ state: 'closed' }));
  };

  /* ---- recording --------------------------------------------------------- */
  let ticking = 0;
  const tick = () => {
    clearInterval(ticking);
    ticking = setInterval(() => {
      if (!rec) { clearInterval(ticking); return; }
      const time = current()?.querySelector('.composer .rec .t-row');
      const now = mmss(seconds());
      if (time && time.textContent !== now) time.textContent = now;
    }, 200);
  };
  // The new send button appears under the finger, so the click that ends a press is not a tap.
  let swallow = 0;
  let pressed = null; // the pointer that is on the mic
  document.addEventListener('click', (e) => {
    if (e.detail === 0 || Date.now() > swallow) return;
    swallow = 0;
    e.preventDefault();
    e.stopImmediatePropagation();
  }, true);

  /* ---- mount ------------------------------------------------------------- */
  const mount = (el, c) => {
    const ctx = resolve(c.params, c.state);
    const { id, e, state } = ctx;
    const v = view(id);
    const solo = !!S.state.solo;
    const body = el.querySelector(':scope > .body');
    const thread = body.firstElementChild;
    const bottomBar = el.querySelector(':scope > .foot');
    const head = header(ctx);
    const writes = writable(ctx);
    el.dataset.chat = id;
    v.state = state;

    // All of the chat, and what of it stands in the thread: always its end.
    let { all, from } = lists.get(c);
    [...thread.children].forEach((node, i) => all[from + i] && tag(node, all[from + i]));

    // A person opening a chat has read it. A photograph has not.
    const read = () => {
      const row = V.chat(id);
      v.line ??= row?.unread ?? 0;
      if (row?.unread) V.setChat(id, { unread: 0 });
    };
    if (!solo) read();

    const inFront = () => el.isConnected && !el.classList.contains('leaving');
    const distance = () => body.scrollHeight - body.scrollTop - body.clientHeight;
    const offset = (node) => node.getBoundingClientRect().top - body.getBoundingClientRect().top + body.scrollTop;
    // On its own way to a message. What is put in above moves the thread, and that would stop it half-way, so it waits
    // until the thread has arrived or a finger has taken it.
    let way = 0;
    const onWay = () => { clearTimeout(way); way = setTimeout(() => { way = 0; scrolled(); }, 150); };
    body.addEventListener('pointerdown', () => { clearTimeout(way); way = 0; }, { passive: true });
    const scrollTo = (top, smooth) => {
      const soft = smooth && !reduced();
      if (soft) onWay();
      body.scrollTo({ top, behavior: soft ? 'smooth' : 'auto' });
    };
    const toNewest = (smooth) => scrollTo(body.scrollHeight, smooth);
    let stick = true;
    let below = solo ? undefined : v.below;
    const place = () => { if (!S.state.solo && inFront()) Object.assign(v, { top: stick ? null : body.scrollTop, first: thread.firstElementChild?._key }); };

    // What other people wrote after the unread line, in order. Asked of the thread once for every change in it.
    let line = null;
    let after = [];
    const count = () => {
      line = thread.querySelector('.unread-line');
      after = line ? [...thread.querySelectorAll('.unread-line ~ .msg.theirs')] : [];
    };
    /** The button to the newest, and how many are still below. All is read before anything is written. `apart`: while the
     *  list runs it comes and goes in a task of its own, after the frame, which has enough to do. */
    let coming = 0;
    const update = (apart) => {
      if (!inFront()) return;
      const button = bottomBar.querySelector('.conversations-down');
      const hidden = distance() <= 160;
      let n = 0;
      if (line) {
        n = Math.min(below ?? after.length, after.length); // only ever goes down, so what is above is not asked again
        if (n) {
          // On an iPhone the page runs on behind the place you write, so what is below begins at its top.
          const edge = Math.min(body.getBoundingClientRect().bottom, bottomBar.getBoundingClientRect().top);
          while (n && after[after.length - n].getBoundingClientRect().top < edge - 4) n -= 1;
        }
        below = n;
        if (!S.state.solo) v.below = below;
      }
      if (button.hidden !== hidden && apart) coming ||= setTimeout(() => { coming = 0; update(); button.offsetHeight; });
      else if (button.hidden !== hidden) button.hidden = hidden;
      if (button.dataset.n !== String(n)) {
        button.dataset.n = n;
        button.innerHTML = `${K.icon('keyboard_arrow_down')}${K.badge(n)}`;
        button.setAttribute('aria-label', n ? t('conversations.to_newest_n', { n }) : t('conversations.to_newest'));
      }
    };

    /** Puts so many more above what is there, and what is seen stays where it is. Gives back whether there are more. */
    const older = (n = MORE) => {
      if (from <= 0) return false;
      const add = all.slice(Math.max(0, from - n), from);
      const made = document.createElement('template');
      made.innerHTML = add.map((x) => x.html).join('');
      [...made.content.children].forEach((node, i) => tag(node, add[i]));
      const high = body.scrollHeight;
      const top = body.scrollTop;
      thread.prepend(made.content);
      from -= add.length;
      body.scrollTop = top + body.scrollHeight - high;
      if (add.some((x) => x.key === 'line')) count();
      place();
      return from > 0;
    };
    const above = (screens) => from > 0 && body.scrollTop < screens * body.clientHeight; // is there less than that above, and more to come
    const lengthen = () => inFront() && above(FAR) && older() && above(FAR); // one job, however often it is asked for
    const fillUp = () => { if (above(FAR)) S.whenStill(lengthen); };

    const goTo = (n, smooth) => {
      const i = all.findIndex((x) => x.key === `m${n}`);
      if (i >= 0 && i < from) older(from - i + 3 * FEW);
      const node = [...thread.children].find((x) => x._key === `m${n}`);
      if (!node) return;
      const a = node.getBoundingClientRect();
      const b = body.getBoundingClientRect();
      scrollTo(body.scrollTop + (a.top + a.height / 2) - (b.top + b.height / 2), smooth);
      const bubble = node.querySelector('.bubble');
      bubble.classList.add('conversations-found');
      setTimeout(() => bubble.classList.remove('conversations-found'), 900);
    };

    const first = solo || !v.placed;
    const was = solo ? null : v.top;
    const settle = () => {
      if (was !== null && was !== undefined) body.scrollTop = was;
      else if (line && first) body.scrollTop = offset(line) - 8;
      else body.scrollTop = body.scrollHeight;
      stick = distance() < 2;
      update();
    };
    count();
    while (from > 0 && thread.offsetHeight < body.clientHeight) older(FEW); // the heights were a guess (atLeast), and here it was too high
    settle();
    if (document.fonts.status !== 'loaded') { const drawn = from; document.fonts.ready.then(() => { if (from === drawn) settle(); }); }
    if (!solo) v.placed = true;
    const at = c.params.at;
    if (at !== undefined && (solo || v.atDone !== at)) {
      goTo(Number(at));
      if (!solo) v.atDone = at;
    }
    fillUp();

    // Once a frame, however many events come in it.
    let seen = 0;
    let stood = body.scrollTop; // where it was the last time: being put in its place at the start is not going up
    const scrolled = () => {
      seen = 0;
      if (!inFront()) return;
      stick = distance() < 2;
      if (way) onWay();
      else if (body.scrollTop < stood && above(NEAR)) older(FEW); // on the way up, and nearly at what is not there yet
      stood = body.scrollTop;
      fillUp();
      place();
      update(true);
    };
    body.addEventListener('scroll', () => { seen ||= requestAnimationFrame(scrolled); }, { passive: true });
    // The composer grows, the keyboard opens: at the newest, stay at the newest.
    new ResizeObserver(() => { if (stick) body.scrollTop = body.scrollHeight; update(); }).observe(body);

    const textarea = () => bottomBar.querySelector('.composer textarea');
    const focusField = () => {
      const field = textarea();
      if (!field) return;
      if (field === document.activeElement && !field.value) return; // it is there already, and asking once more would have everything styled
      field.focus({ preventScroll: true });
      field.setSelectionRange(field.value.length, field.value.length);
    };
    const fill = () => {
      const field = textarea();
      if (!field) return;
      const editing = editingOf(id) !== undefined;
      const value = editing ? v.edit : draftOf(ctx);
      if (!field.value && letters(value) >= WARN && !barred(ctx)) field.value = value;
      if (field.value) { field.style.height = ''; field.style.height = `${field.scrollHeight}px`; }
    };
    let footNow = foot(ctx); // the foot as it is on the page, with what has been typed
    const redrawComposer = () => {
      const old = bottomBar.querySelector('.composer');
      if (!old) return;
      old.outerHTML = composer(ctx);
      footNow = foot(ctx);
      fill();
    };
    if (textarea() && !textarea().value) fill(); // a draft is fitted by the kit (K.dress)

    /** The thread as the messages are now. It goes on from the message it was drawn from. */
    const bring = () => {
      const keys = new Set([...thread.children].map((x) => x._key));
      all = items(ctx);
      from = Math.max(0, all.findIndex((x) => keys.has(x.key)));
      patch(thread, all.slice(from));
      count();
    };

    el.conversations = {
      stick: () => stick,
      /** The page is asked for again, after a sheet or another page: is it, or can it be made, what would be drawn now? */
      refresh(params, asked) {
        if (params !== c.params || resolve(params, asked).state !== state || head !== header(ctx)) return false;
        const now = foot(ctx);
        if (now !== footNow && !(writes && writable(ctx))) return false; // another foot altogether
        const atEnd = stick;
        bring();
        if (now !== footNow) redrawComposer();
        if (atEnd) body.scrollTop = body.scrollHeight;
        return true;
      },
      /** It is in front again without having been drawn anew. */
      back() {
        if (solo) return;
        read();
        update();
        fillUp();
        arrive();
      },
      changed(n) {
        if (n === undefined) {
          const button = bottomBar.querySelector('.conversations-mute');
          if (button && !barred(ctx)) button.innerHTML = muteButton(id);
          return;
        }
        const find = () => [...thread.children].find((x) => x._key === `m${n}` || x._key === `s${n}`);
        const old = find();
        const before = old?._state;
        // What arrives during a rise appears under it: what was there stands in its place first.
        if (!old && listOf(id)[n]?.from !== 'me') for (const node of thread.children) rising(node)?.finish();
        const atEnd = distance() < 2;
        bring();
        const now = find();
        // Once, when it became true.
        if (before && before !== 'sent' && now?._state === 'sent') K.light(now.querySelector('.bubble'));
        // What a person would have seen happen is said.
        const item = all.find((x) => x.key === now?._key);
        const m = listOf(id)[n];
        if (item?.said && !old) announce(item.said);
        else if (m?.from && item) {
          if (before !== m.state && (m.state === 'sent' || m.state === 'failed') && m.from === 'me') announce(t(m.state === 'sent' ? 'kit.tick.sent' : 'kit.not_sent'));
          else if (!old && m.from !== 'me') announce(item.label);
          else if (!old && m.later) announce(t('conversations.waits_morning', { there: V.morning(e).there }));
          else if (!old && m.offline) announce(t('conversations.waits_network'));
        }
        if (rises) return; // rise() comes, and measuring twice would lay the chat out twice in one frame
        if (atEnd) body.scrollTop = body.scrollHeight;
        update();
      },
    };

    /* someone who opened this on its own (gallery, a link) now stands in the app */
    const touched = () => { B.adopt(S.state.solo); if (rec) rec.still = false; };
    el.addEventListener('pointerdown', touched, true);
    el.addEventListener('keydown', touched, true);

    /* ---- recording ---- */
    const stopRec = () => {
      rec = null;
      v.recDone = true;
    };
    const dropEdit = () => {
      if (v.editing === undefined) return;
      v.editing = undefined;
      v.draft = v.before;
    };
    // At night it is kept, stopped, while the question is asked; closing the sheet leaves it there.
    const sendVoice = (s) => {
      const payload = { voice: { seconds: s, size: `${s * 2} КБ`, waveform: V.recorded } };
      if (nightly(ctx)) { v.recDraft = { seconds: s }; v.recDone = true; ask(ctx, payload); return; }
      v.recDraft = undefined;
      v.recDone = true;
      send(ctx, payload);
    };
    const voice = () => {
      if (Date.now() - rec.from < 700) return false; // too short to be anything
      const s = Math.max(1, seconds());
      stopRec();
      sendVoice(s);
      return true;
    };
    const handsFree = () => {
      if (rec) rec.mode = 'hands';
      else { dropEdit(); rec = { key: keyOf(ctx), chat: id, from: Date.now(), mode: 'hands' }; }
      tick();
      redrawComposer();
      bottomBar.querySelector('.composer .send')?.focus({ preventScroll: true });
    };
    // Held: the mic stays where the finger is, only what is beside it changes.
    const unhold = () => {
      const row = bottomBar.querySelector('.composer-row');
      if (!row) return;
      row.querySelectorAll('.conversations-rec, .conversations-slide').forEach((n) => n.remove());
      row.querySelectorAll('[data-away]').forEach((n) => { n.hidden = false; n.removeAttribute('data-away'); });
      const mic = row.querySelector('[data-act=record]');
      mic.classList.remove('conversations-held');
      mic.innerHTML = K.icon('mic');
    };
    const hold = (mic, event) => {
      rec = { key: keyOf(ctx), chat: id, from: Date.now(), mode: 'held', x: event.clientX, y: event.clientY };
      const row = mic.parentElement;
      for (const n of row.children) if (n !== mic && !n.hidden) { n.hidden = true; n.dataset.away = ''; }
      mic.insertAdjacentHTML('beforebegin', `<div class="rec conversations-rec" role="timer" aria-live="off" aria-label="${esc(t('kit.record'))}"><span class="rec-mic">${K.icon('mic', { fill: true })}</span><span class="t-row t-num">${mmss(0)}</span></div><span class="conversations-slide t-sub ink-2"><span>${esc(t('conversations.slide_cancel'))}</span></span>`);
      mic.classList.add('conversations-held');
      mic.innerHTML = K.icon('mic', { fill: true });
      tick();
    };
    // The phone has said no to the microphone: a press explains instead of recording.
    const noMic = () => state === 'no-mic' && !v.micAllowed;
    el.addEventListener('pointerdown', (event) => {
      const mic = event.target.closest('[data-act=record]');
      if (!mic || !event.isPrimary || event.button !== 0 || rec?.key === keyOf(ctx) || noMic()) return;
      event.preventDefault();
      mic.setPointerCapture(event.pointerId);
      dropEdit();
      pressed = event.pointerId;
      hold(mic, event);
    });
    el.addEventListener('pointermove', (event) => {
      if (event.pointerId !== pressed || rec?.mode !== 'held' || rec.lock) return;
      const dx = event.clientX - rec.x;
      if (-dx >= Math.min(el.clientWidth * 0.35, 140)) {
        if (navigator.userActivation?.hasBeenActive) navigator.vibrate?.(10);
        stopRec();
        unhold();
        return;
      }
      const hint = bottomBar.querySelector('.conversations-slide > span');
      if (rec.y - event.clientY >= 64) { rec.lock = true; hint?.parentElement.style.setProperty('visibility', 'hidden'); }
      else if (hint) hint.style.transform = `translateX(${Math.min(0, dx) / 2}px)`;
    });
    const lift = (event) => {
      if (event.pointerId !== pressed) return;
      pressed = null;
      if (event.type === 'pointerup') swallow = Date.now() + 350; // no click follows an interruption
      if (rec?.mode !== 'held') return;
      if (event.type === 'pointercancel' || rec.lock || Date.now() - rec.from < 700) { handsFree(); return; }
      voice();
      redrawComposer();
    };
    el.addEventListener('pointerup', lift);
    el.addEventListener('pointercancel', lift);
    el.addEventListener('contextmenu', (event) => { if (event.target.closest('[data-act=record]')) event.preventDefault(); });
    if (state === 'recording' && !v.recDone && !rec && !v.recDraft && writable(ctx)) {
      // `still`: the gallery started this one by itself, and nobody has touched it.
      rec = { key: keyOf(ctx), chat: id, from: Date.now() - (c.params.id ? 0 : 7000), mode: 'hands', still: !!S.state.solo };
      tick();
    } else if (rec?.key === keyOf(ctx)) tick();

    /* ---- writing ---- */
    const submit = () => {
      if (rec?.key === keyOf(ctx)) { if (voice()) redrawComposer(); return; }
      const kept = recorded(ctx);
      if (kept) { sendVoice(kept.seconds); redrawComposer(); toNewest(); return; }
      const field = textarea();
      const text = field?.value.trim();
      if (!text || letters(field.value) > LIMIT) return;
      const editing = editingOf(id);
      if (editing !== undefined) {
        const m = listOf(id)[editing];
        const again = m.state === 'failed' || m.state === 'sending';
        dropEdit();
        if (again || text !== m.text) V.set(id, editing, { text, edited: true, ...(m.state === 'failed' ? { state: 'sending' } : {}) });
        if (again && !m.later && state !== 'offline') deliver(id, editing);
        redrawComposer();
        focusField();
        return;
      }
      if (nightly(ctx)) {
        v.draft = field.value;
        ask(ctx);
        return;
      }
      v.draft = '';
      V.setChat(id, { draft: undefined });
      send(ctx, { text });
      // The answer's quote goes and the field itself stays, so the keyboard never notices.
      bottomBar.querySelector('.composer-reply')?.remove();
      field.value = '';
      field.dispatchEvent(new Event('input', { bubbles: true }));
      focusField();
    };
    // Pressing send must not take the keyboard away.
    el.addEventListener('pointerdown', (event) => { if (event.target.closest('.composer .send')) event.preventDefault(); });
    el.addEventListener('input', (event) => {
      if (!event.target.matches('.composer textarea')) return;
      const value = event.target.value;
      limit(event.target);
      if (v.editing !== undefined) { v.edit = value; return; }
      v.draft = value;
      V.setChat(id, { draft: value.trim() ? value : undefined });
      footNow = foot(ctx);
    });

    // The letters left show near the end, and past it sending is off.
    const limit = (field) => {
      const box = field.closest('.composer');
      const n = letters(field.value);
      const line = box.querySelector('.conversations-left');
      const send = box.querySelector('.send');
      const was = send.disabled;
      send.disabled = n > LIMIT;
      if (send.disabled && !was) announce(leftWords(n));
      if (n < WARN) { line?.remove(); return; }
      if (!line) { box.insertAdjacentHTML('afterbegin', leftLine(n)); return; }
      line.textContent = leftWords(n);
      line.className = `conversations-left t-sub ${n > LIMIT ? 'loss-ink' : 'ink-2'}`;
    };

    /* ---- the menu of a message ---- */
    const menu = (node) => {
      if (!node.dataset.msg) return;
      materialise(ctx);
      c.go(`conversations/message-menu?chat=${id}&m=${numberIn(node.dataset.msg)}`);
    };
    V.hold(el, '.msg', (node) => { B.adopt(S.state.solo); menu(node); });
    el.addEventListener('click', (event) => {
      // In a group a tap on someone's picture says who they are.
      const pic = event.target.closest('.msg-pic .av');
      const from = pic && listOf(id)[numberIn(pic.closest('.msg').dataset.msg)]?.from;
      if (from) { c.go(`people/person?id=${from}&room=${id}`); return; }
      const bubble = event.target.closest('.msg .bubble');
      if (bubble && !event.target.closest('button, a, [data-act], .quote')) menu(bubble.closest('.msg'));
    });
    el.addEventListener('keydown', (event) => {
      const target = event.target;
      if (target.matches('.composer textarea')) {
        // With a mouse Enter sends; on a phone it breaks the line.
        if (event.key === 'Enter' && !event.shiftKey && !event.isComposing && matchMedia('(pointer: fine)').matches) { event.preventDefault(); submit(); }
      } else if ((event.key === 'Enter' || event.key === ' ') && target.matches('.bubble')) { event.preventDefault(); menu(target.closest('.msg')); }
      else if ((event.key === 'Enter' || event.key === ' ') && target.matches('.quote[role=link]')) { event.preventDefault(); goTo(Number(target.dataset.to), true); }
    });

    // A download that works without a network would be a lie.
    if (state === 'offline') {
      el.addEventListener('click', (event) => {
        const hit = event.target.closest('[data-act=download], [data-act=play]');
        const box = hit?.closest('[data-o]');
        if (!box || (hit.dataset.act === 'play' && JSON.parse(box.dataset.o).state !== 'away')) return;
        event.preventDefault();
        event.stopPropagation();
        V.snack({ text: t('conversations.no_download') });
      }, true);
    }

    K.on(el, {
      original(event, target) { goTo(Number(target.dataset.to), true); },
      attach() { materialise(ctx); c.go(`conversations/attach?chat=${id}`); },
      send: submit,
      menu(event, target) { menu(target.closest('.msg')); },
      // Pointers are handled above; this is the keyboard and the screen reader.
      record(event) {
        if (noMic()) { c.go(`conversations/no-mic?chat=${id}`); return; }
        if (event.detail === 0) handsFree();
      },
      'drop-recording'() {
        v.recDraft = undefined;
        v.recDone = true;
        redrawComposer();
        bottomBar.querySelector('.composer textarea')?.focus({ preventScroll: true });
      },
      'cancel-upload'(event, target) {
        materialise(ctx);
        V.set(id, numberIn(target.closest('.msg').dataset.msg), { gone: true });
      },
      'cancel-record'() { stopRec(); redrawComposer(); },
      'cancel-reply'() {
        if (v.editing !== undefined) dropEdit();
        else v.reply = null;
        redrawComposer();
        focusField(); // the cross is gone
      },
      reply(event, target) {
        materialise(ctx);
        dropEdit();
        v.reply = numberIn(target.dataset.msg);
        redrawComposer();
        focusField();
      },
      retry(event, target) { B.retry(id, numberIn(target.dataset.msg)); },
      down() { toNewest(true); },
      unblock() {
        v.unblocked = true;
        S.prefs['people-blocked'] = { ...S.prefs['people-blocked'], [id]: false };
        c.rerender();
      },
      mute() { V.setChat(id, { muted: !V.chat(id)?.muted }); },
      reload() {
        v.retry = 'loading';
        c.rerender();
        setTimeout(() => {
          v.retry = 'done';
          if (current()?.dataset.chat === id) c.rerender();
        }, 900);
      },
      'no-call'() { V.snack({ text: t('conversations.no_call') }); },
      'open-file'() { V.snack({ text: t('conversations.file_opens') }); },
    });

    const arrive = () => {
      // With a connection, nothing of mine keeps its clock: it goes now.
      if (state !== 'offline') listOf(id).forEach((m, n) => { if (m.from === 'me' && m.state === 'sending' && !m.later && !m.gone) deliver(id, n); });
      if (v.focus || (thread.querySelector('.conversations-new') && writable(ctx))) focusField();
      v.focus = false;
    };
    if (!solo) arrive();
  };

  document.addEventListener('conversations:changed', (event) => {
    // A chat that was deleted is remembered, so it does not later claim they never wrote.
    // What was half written or half recorded there went with it.
    if (event.detail.id === undefined && !V.chat(event.detail.chat)) Object.assign(view(event.detail.chat), { wiped: new Set(S.people?.calls), draft: undefined, recDraft: undefined, reply: null, editing: undefined });
    const page = current();
    if (page && page.dataset.chat === event.detail.chat) page.conversations?.changed(event.detail.id);
  });
  // Walked away from in the middle: the recording stops and waits there. Under a second is nothing.
  const keepRec = () => {
    const v = view(rec.chat);
    // The gallery's own recording leaves no trace behind it.
    if (!rec.still) {
      v.recDone = true;
      if (Date.now() - rec.from >= 1000) v.recDraft = { seconds: seconds() };
    }
    rec = null;
  };
  // Leaving the chat stops the recording; going back to the list forgets the unread line.
  document.addEventListener('painted', (event) => {
    const to = event.detail?.id;
    // After closeOverlay has put the focus back, as mount() is.
    if (event.kept || event.ready) { const page = current(); queueMicrotask(() => { if (page?.isConnected && !document.querySelector('#phone > .overlay')) page.conversations?.back(); }); }
    if (['sheet', 'dialog'].includes(S.screens.get(to)?.kind)) return;
    if (rec && !(to === ID && keyOf(resolve(event.detail.params)) === rec.key)) keepRec();
    if (to === 'conversations/list' || to === 'conversations/search' || Object.values(S.TAB_ROOTS).includes(to)) {
      for (const v of Object.values(views)) Object.assign(v, { line: undefined, above: undefined, below: undefined, placed: false, recDone: false, retry: undefined, atDone: undefined });
    }
  });

  // The list says that a recording waits in a chat, as it does of a text. It is drawn while the chat
  // is still being left, so a recording that has not stopped yet counts from one second on.
  V.recording = (chat) => {
    if (views[chat]?.recDraft) return views[chat].recDraft.seconds;
    return rec?.chat === chat && !rec.still && seconds() >= 1 ? seconds() : undefined;
  };

  /* ---- for b-over.js and b-photo.js -------------------------------------- */
  Object.assign(B, {
    view,
    listOf,
    alive,
    deliver,
    announce,
    evening: EVENING,
    writable: (chat) => writable({ id: chat, e: W.get(chat), state: view(chat).state ?? 'default' }),
    nightly: (chat) => nightly({ id: chat, e: W.get(chat), state: view(chat).state ?? 'default' }),
    ask: (chat, waiting) => ask({ id: chat, state: view(chat).state ?? 'default' }, waiting),
    /** What the server writes into a group when it is made, renamed, joined or left. Returns a way to take it back. */
    note(chat, line) {
      if (W.rooms[chat]?.kind !== 'group') return () => {};
      const list = (W.messages[chat] ??= []);
      if ([...list].reverse().find((m) => m.day)?.day !== 'today') list.push({ day: 'today' });
      // A group of my own with nothing in it yet still begins with its making.
      if (line.system !== 'created' && W.rooms[chat].owner === 'me' && !list.some((m) => m.from || m.system)) list.push({ system: 'created', time: W.now });
      const n = list.push({ by: 'me', time: W.now, ...line }) - 1;
      const tell = () => document.dispatchEvent(new CustomEvent('conversations:changed', { detail: { chat, id: n } }));
      tell();
      return () => { list[n].gone = true; tell(); };
    },
    send: (chat, payload) => send({ id: chat, e: W.get(chat), state: view(chat).state ?? 'default' }, payload),
    replyOf: (chat) => replyOf({ id: chat, state: view(chat).state ?? 'default' }),
    retry(chat, n) {
      V.set(chat, n, { state: 'sending' });
      if (view(chat).state !== 'offline') deliver(chat, n);
    },
    /** A screen opened on its own has no way back. Once touched, put the app under it. */
    adopt(...under) {
      if (!S.state.solo?.id.startsWith('conversations/')) return;
      S.state.stacks[S.state.tab] = [{ id: 'conversations/list', params: {} }, ...under];
      S.state.solo = null;
    },
  });

  /** The page, and its messages apart: under a finger it is made a few of them at a time (runtime.js). */
  const parts = (c) => {
    const ctx = resolve(c.params, c.state);
    const list = draw(ctx);
    const { all, from, ends } = list;
    lists.set(c, list);
    const [before, after] = K.page({
      ground: 'chat',
      header: header(ctx) + (ctx.state === 'offline' ? K.banner() : ''),
      children: '<!--rows-->',
      foot: foot(ctx),
    }).split('<!--rows-->');
    return { before, rows: all.slice(from).map((x) => () => x.html), after, left: ends && ((n) => { list.from += n; }) };
  };

  S.screen(ID, {
    dept: 'conversations',
    title: 'Chat',
    states: ['default', 'group', 'channel', 'saved', 'new', 'loading', 'offline', 'failed', 'recording', 'replying', 'evening', 'blocked', 'readonly', 'removed', 'uploading', 'video', 'recorded', 'no-mic', 'too-long'],
    why: 'Talk.',
    needs: 'Read ticks, last seen, the clock where they are, voice messages with their size, edit, delete, forward and send-later on the server. Text, photos, files and replies exist; retry is work in the app. Measure loudness while recording and send it with the message. A call written into the chat, with its length. A line the server writes when a group is renamed or someone is added, leaves or is removed. A way to stop an upload part way, and to take up again one that failed.',
    keep: true,
    refresh: (el, c) => el.conversations?.refresh(c.params, c.state) ?? false,
    parts,
    render(c) { const { before, rows, after } = parts(c); return before + rows.map((row) => row()).join('') + after; },
    mount,
  });
})();
