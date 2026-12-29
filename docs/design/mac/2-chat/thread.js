// The Mac chat: what it remembers, who may write, sending, and the messages with everything a pointer
// and a keyboard do to them. composer.js, menu.js and toolbar.js stand on what is here (M.chat).
//
// MOTION: ENTRANCE, the rise: what I send comes up out of the field (docs/MOTION.md). The light pass
// (kit.light) runs here once, when a message of mine has gone. Nothing else uses it.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const C = (M.chat = M.chat ?? {});

  /* ---- what is half done -------------------------------------------------- */
  let store = null;
  const patched = []; // [person, lastSeen] a scene changed
  /** A scene starts from nothing (M.show makes a new state), and so does everything kept here. */
  C.store = () => {
    if (store?.state === M.state) return store;
    for (const v of Object.values(store?.views ?? {})) C.release?.(v.files);
    for (const [p, seen] of patched.splice(0)) p.lastSeen = seen;
    store = { state: M.state, views: {}, root: null, shown: undefined };
    return store;
  };
  /** A scene's own hour: somebody who is online at one o'clock is not online at night. */
  C.lastSeen = (id, value) => { C.store(); const p = W.get(id); patched.push([p, p.lastSeen]); p.lastSeen = value; };
  C.view = (id) => (C.store().views[id] ??= {
    draft: V.chat(id)?.draft ?? '', reply: null, editing: null, edit: '', before: '',
    files: [], rec: null, asked: null, line: null, above: null, placed: false, end: true, top: 0, ring: null,
  });
  const inChat = () => M.state.chat;
  C.win = () => M.node('main');
  C.talk = () => C.win()?.querySelector(':scope > .mac-talk');
  const list = (id) => W.messages[id] ?? [];
  C.message = (id, n) => { const m = list(id)[n]; return m?.from && !m.gone ? m : undefined; };

  /* ---- who may write ------------------------------------------------------ */
  C.can = (id) => {
    const e = id && W.get(id);
    if (!e || V.blocked(id)) return false;
    if (e.kind === 'channel') return e.owner === 'me' || !!e.admins?.includes('me');
    if (e.kind !== 'group') return true;
    return e.members.includes('me') && (S.people.rule(e, 'write') === 'all' || ['owner', 'admin'].includes(S.people.role(e)));
  };

  /* ---- sending ------------------------------------------------------------ */
  const inflight = new Set();
  const light = (chat, n) => {
    if (inChat() !== chat) return;
    const bubble = C.store().root?.querySelector(`.msg[data-msg="${chat}-${n}"] .bubble`);
    if (bubble) K.light(bubble);
  };
  // How much of '3,1 МБ' has gone, as the bare number the kit writes before the slash.
  const share = (size, part) => {
    const [num] = String(size).split(/\s+/);
    const value = (Number(num.replace(',', '.')) || 0) * part;
    return /[.,]/.test(num) ? value.toFixed(1).replace('.', ',') : String(Math.round(value));
  };
  /** Stand-in for the server: one tick after 900 ms. A photo or a file goes in four steps of 700 ms
   *  and can be stopped between two of them. Without a network it goes on waiting, where it was. */
  C.deliver = (chat, n) => {
    const key = `${chat}-${n}`;
    const first = C.message(chat, n);
    if (inflight.has(key) || !first) return;
    inflight.add(key);
    const media = first.photo || first.file;
    const timer = setInterval(() => {
      const m = C.message(chat, n);
      const stop = () => { clearInterval(timer); inflight.delete(key); };
      if (!m || m.state !== 'sending' || m.later) { stop(); return; }
      if (M.state.offline) { stop(); if (!m.offline) V.set(chat, n, { offline: true }); return; }
      const step = (m.step ?? 0) + 1;
      if (media && step < 4) { V.set(chat, n, { step, done: share(media.size, step / 4), offline: undefined }); return; }
      stop();
      V.set(chat, n, { state: 'sent', step: undefined, done: undefined, offline: undefined });
      light(chat, n);
    }, media ? 700 : 900);
  };

  /* ---- the rise ------------------------------------------------------------ */
  // What I send comes up out of the field, and what was there goes up with it as one block: once, and
  // nothing else in a chat moves. What arrives appears. docs/MOTION.md has the whole of it.
  const RISE = 200;
  const rows = (col) => [...col.children].filter((x) => x._key !== undefined);
  const rising = (node) => node?.getAnimations().find((a) => a.id === 'rise');
  const endRise = (col) => { for (const node of rows(col)) rising(node)?.finish(); };
  // The «waits for the network» line is not a row: it always stands under the last that waits.
  const newest = (nodes) => nodes.findLast((x) => x._key !== 'note');
  const top = (node) => node.getBoundingClientRect().top;
  // While it lasts, a waiting line that stands hides what is under it (chat.css).
  const move = (col, node, frames, timing) => {
    const run = node.animate(frames, { ...timing, id: 'rise' });
    run.finished.then(() => { if (!rows(col).some(rising)) col.classList.remove('m2-behind'); }, () => {});
    return run;
  };
  let sent = null; // where the thread stood before what is being sent was added
  /** Asked before the field is emptied and the message is added. Once for all that one press sends. */
  C.stand = (chat) => {
    const root = C.store().root;
    if (sent || chat !== inChat() || !root?.isConnected || !parts().scroll.clientHeight) return;
    const nodes = rows(parts().col);
    const row = newest(nodes);
    const note = nodes.find((x) => x._key === 'note');
    sent = {
      chat, state: M.state, end: C.view(chat).end, had: new Set(nodes.map((x) => x._key)),
      key: row?._key, top: row && top(row), note: note && note === nodes.at(-1) ? top(note) : undefined,
    };
    // A frame later the field is empty, the question about the night is gone and the thread is placed.
    requestAnimationFrame(rise);
  };
  const rise = () => {
    const was = sent;
    sent = null;
    if (!was || was.state !== M.state || was.chat !== inChat() || !C.store().root?.isConnected) return;
    const { col } = parts();
    endRise(col); // `was` has where they had got to
    C.place();
    // From further up the chat goes to the end in one step, and nothing moves.
    if (!was.end || M.reduced()) return;
    const nodes = rows(col);
    const at = nodes.findIndex((x) => x._key !== 'note' && !was.had.has(x._key));
    if (at < 0) return;
    const last = newest(nodes.slice(0, at)); // of what was there
    const lowest = nodes.at(-1);
    // A line that waited at the field already goes on standing there: mine comes up from behind it.
    const stood = lowest._key === 'note' && was.note !== undefined;
    // The height of what is new; after a field that shrank, from where the last one was seen, so nothing jumps.
    const by = last && last._key === was.key ? was.top - top(last)
      : (stood ? nodes.at(-2) : lowest).getBoundingClientRect().bottom - (last ? last.getBoundingClientRect().bottom : top(nodes[at]));
    const line = stood ? Math.max(0, was.note - top(lowest)) : by; // it may still be on its way up itself
    const easing = getComputedStyle(M.root).getPropertyValue('--settle').trim() || 'ease-out';
    col.classList.toggle('m2-behind', stood);
    for (const node of nodes) {
      const from = stood && node === lowest ? line : by;
      if (Math.abs(from) >= 1) move(col, node, [{ transform: `translateY(${from}px)` }, { transform: 'none' }], { duration: RISE, easing, fill: 'backwards' });
    }
  };

  /** Adds my message and sends it. `later` keeps it until morning; `still` moves nothing (forward). */
  C.say = (chat, message, { later, still } = {}) => {
    if (!still) C.stand(chat);
    const v = C.view(chat);
    v.end = true;
    const n = V.say(chat, { ...message, time: W.now, later: later || undefined, offline: M.state.offline || undefined });
    if (!later && !M.state.offline) C.deliver(chat, n);
    return n;
  };
  /** Once there is a network again, what waited for it goes. */
  const goOn = () => {
    if (M.state.offline) return;
    for (const [chat, messages] of Object.entries(W.messages)) {
      messages.forEach((m, n) => { if (m.from === 'me' && m.offline && m.state === 'sending' && !m.later && !m.gone) C.deliver(chat, n); });
    }
  };

  /* ---- what is in the thread ---------------------------------------------- */
  const words = () => ({ t, kit: K });
  const clockTime = (v) => /^\d\d:\d\d$/.test(v ?? '');
  const WEEK = ['sat', 'sun', 'mon', 'tue', 'wed', 'thu', 'fri']; // today is a Saturday
  const rank = (day) => {
    if (day === 'today') return 9000;
    if (day === 'yesterday') return 8000;
    if (WEEK.includes(day)) return 7000 + WEEK.indexOf(day);
    const [d, month] = String(day).split('.').map(Number);
    return month * 100 + d;
  };
  /** Each call with this person goes under its day, at its hour, as on the phone. */
  const withCalls = (items, id) => {
    const all = S.people?.calls ?? [];
    const out = [...items];
    for (let i = all.length - 1; i >= 0; i--) {
      const call = all[i];
      if (call.id !== id) continue;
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
  const callLine = (call) => {
    const missed = call.kind === 'missed';
    let text = missed ? (call.n > 1 ? t('conversations.call_missed_n', { n: call.n }) : t('conversations.call_missed'))
      : t(`conversations.call_${call.kind}`, { min: call.min });
    if ((missed || call.kind === 'none') && clockTime(call.time)) text += `, ${call.time}`;
    const icon = missed ? 'call_missed' : call.kind === 'in' ? 'call_received' : 'call_made';
    // The button does what the call button of the bar does: the command 'call'.
    const action = missed && !V.blocked(inChat()) ? { label: t('conversations.call_back'), act: 'call-back' } : undefined;
    return K.systemLine(text, { icon, tone: missed ? 'loss' : 'ink-2', action }).replace('data-act="call-back"', 'data-do="call" tabindex="-1"');
  };
  const systemWords = (m) => {
    const who = Array.isArray(m.who) ? m.who[0] : m.who;
    const vars = { by: m.by ? V.name(words(), m.by) : '', who: who ? V.name(words(), who) : '', n: Array.isArray(m.who) ? m.who.length : 1, title: m.title };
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
  /** A message in one breath, for someone who cannot see whose side it is on. */
  const spoken = (id, m, a) => {
    const who = m.from === 'me' ? t('conversations.you') : V.name(words(), m.from);
    const what = m.voice || (m.photo && !m.text) ? [V.preview(words(), m).text] : m.file ? [t('kit.file'), m.file.name, m.text] : [m.photo && t('kit.photo'), m.text];
    if (a.reply) what.unshift(m.fwd ? `${t('conversations.forwarded')}: ${a.reply.text}` : t('conversations.said_reply', { who: a.reply.author }));
    if (m.edited) what.push(t('kit.edited'));
    if (a.state) what.push(t(a.state === 'failed' ? 'kit.not_sent' : `kit.tick.${a.state}`));
    return `${who}, ${m.time}: ${what.filter(Boolean).join(', ')}`;
  };

  /** A picture somebody chose here: itself, not one of the drawings. On its way it wears the kit's chip. */
  const shot = (p, a, part) => {
    const img = `<img class="m2-shot" src="${esc(p.url)}" alt="" draggable="false">`;
    const time = a.text ? undefined : a.time;
    if (part.state !== 'uploading') {
      const ratio = Math.min(16 / 9, Math.max(3 / 4, p.w / p.h));
      const stamp = time ? `<span class="chip time t-num">${K.stamp({ time, state: a.state, offline: a.offline })}</span>` : '';
      return `<div class="photo here" style="aspect-ratio:${ratio.toFixed(4)}" role="img" aria-label="${esc(p.alt ?? t('kit.photo'))}">${img}${stamp}</div>`;
    }
    const el = M.make(K.photo({ key: `p|${a.id}`, size: p.size, w: p.w, h: p.h, alt: p.alt, ...part, time, tick: a.state, mine: true }));
    el.querySelector(':scope > .icon')?.remove();
    el.querySelector(':scope > .photo-alt')?.remove();
    el.insertAdjacentHTML('afterbegin', img);
    return el.outerHTML;
  };

  const message = (id, e, m, n, chain) => {
    const own = m.from === 'me';
    const a = { id: `${id}-${n}`, mine: own, chain, time: m.time, text: m.text ?? undefined, edited: m.edited, swipe: false };
    if (own && e.kind !== 'saved') a.state = m.state;
    if (own && m.state === 'sending' && (m.later || m.offline || M.state.offline)) a.offline = true;
    if (e.kind === 'group' && !own) { a.author = V.name(words(), m.from); a.picture = W.get(m.from); }
    let to;
    if (m.fwd) a.reply = { author: t('conversations.forwarded'), text: V.name(words(), m.fwd) };
    else if (m.reply !== undefined && m.reply !== null) {
      const o = list(id)[m.reply];
      if (C.message(id, m.reply)) { a.reply = { author: V.name(words(), o.from), ...V.preview(words(), o) }; to = m.reply; }
      else a.reply = { author: o?.from ? V.name(words(), o.from) : '', text: t('conversations.original_gone') };
    }
    if (m.voice) a.voice = { ...m.voice };
    // My own photo or file on its way: how much has gone, and a cross that stops it.
    const going = own && m.state === 'sending' && !m.later && !!(m.photo || m.file);
    const draw = (done) => {
      const part = going ? { state: 'uploading', done, offline: !!a.offline } : {};
      if (m.photo?.url) a.photo = shot(m.photo, a, part);
      else if (m.photo) a.photo = { ...m.photo, ...part };
      if (m.file) a.file = { ...m.file, ...part };
      return K.bubble(a);
    };
    // Everything but the figures: while only those change, the bubble is not drawn again.
    const frame = going ? draw('0') + (to ?? '') : undefined;
    let html = draw(m.done ?? '0');
    // A voice message recorded on this page is the prototype's sample wave, and says so.
    if (m.sample) html = html.replace('<span class="meta t-num">', `<span class="meta t-num"><span class="m2-tag">${esc(t('kit.sample'))}</span>`);
    return { key: `m${n}`, sig: html + (to ?? ''), frame, html, to, label: spoken(id, m, a) };
  };

  const piece = (key, html) => ({ key, sig: html, html });
  const empty = (id, e) => {
    const clock = V.clock(words(), e);
    return `<div class="m2-new"><h2 class="t-title">${esc(V.name(words(), id))}</h2>${clock ? `<p class="t-sub ink-2">${esc(clock)}</p>` : ''}<p class="t-body ink-2">${esc(t('conversations.new_title'))}</p></div>`;
  };
  const items = (id) => {
    const e = W.get(id);
    const v = C.view(id);
    let all = list(id).map((m, n) => ({ m, n })).filter((x) => !x.m.gone);
    const unread = v.line ?? 0;
    const marked = all.some((x) => x.m.unread !== undefined);
    all = all.filter((x) => x.m.unread === undefined || unread > 0);
    if (unread > 0 && !marked) {
      const incoming = all.filter((x) => x.m.from && x.m.from !== 'me');
      v.above ??= incoming[Math.max(0, incoming.length - unread)]?.n;
      const first = incoming.find((x) => x.n >= v.above);
      if (first) all.splice(all.indexOf(first), 0, { m: { unread }, n: 'u' });
    }
    if (e.kind === 'person') all = withCalls(all, id);
    const real = all.some((x) => x.m.from || x.m.system || x.m.call);
    if (!real && e.kind === 'person') return [piece('new', empty(id, e))];
    all = all.filter((x, i) => !x.m.day || (all[i + 1] ? !all[i + 1].m.day : false));
    const chains = K.chains(all.map((x) => x.m));
    const waiting = all.findLast((x) => x.m.from === 'me' && x.m.state === 'sending' && (x.m.later || x.m.offline || M.state.offline));
    const out = [];
    all.forEach((x, i) => {
      const { m, n } = x;
      if (m.day) out.push(piece(`d${n}`, K.dayLine(V.dayName(words(), m.day))));
      else if (m.unread !== undefined) out.push(piece('line', K.unreadLine()));
      else if (m.system) out.push(piece(`s${n}`, K.systemLine(systemWords(m))));
      else if (m.call) out.push(piece(n, callLine(m.call)));
      else out.push(message(id, e, m, n, chains[i]));
      if (x === waiting) {
        const text = !M.state.offline && m.later ? t('conversations.waits_morning', { there: V.morning(e).there }) : t('conversations.waits_network');
        out.push(piece('note', `<p class="m2-note t-sub ink-2">${esc(text)}</p>`));
      }
    });
    if (!out.length && e.kind !== 'person') out.push(piece('made', K.systemLine(t(e.kind === 'group' ? 'conversations.group_made' : e.kind === 'channel' ? 'conversations.channel_made' : 'conversations.only_you'))));
    return out;
  };

  /* ---- drawing: only what changed, so a voice message that is playing plays on ---- */
  const tag = (node, item) => {
    node._key = item.key;
    node._sig = item.sig;
    node._frame = item.frame;
    const bubble = node.querySelector(':scope .bubble');
    if (!bubble) return;
    bubble.tabIndex = -1;
    bubble.setAttribute('role', 'group');
    bubble.setAttribute('aria-label', item.label);
    bubble.setAttribute('aria-haspopup', 'menu');
    const quote = bubble.querySelector('.quote');
    if (quote && item.to !== undefined) {
      quote.setAttribute('role', 'link');
      quote.dataset.act = 'original';
      quote.dataset.to = item.to;
    }
  };
  /** A step of an upload: the new figures are written where the old ones stand. */
  const count = (node, item) => {
    const next = M.make(item.html);
    for (const at of ['.photo-size', '.file .meta > span']) {
      const from = next.querySelector(at), to = node.querySelector(at);
      if (from && to) to.textContent = from.textContent;
    }
    node.querySelector('[data-act=cancel-upload]').setAttribute('aria-label', next.querySelector('[data-act=cancel-upload]').getAttribute('aria-label'));
    node._sig = item.sig;
  };
  /** Says whether anything was added, taken away, moved or drawn again. */
  const patch = (col, wanted) => {
    const old = new Map(rows(col).map((n) => [n._key, n]));
    let previous = null, changed = false;
    for (const item of wanted) {
      let node = old.get(item.key);
      old.delete(item.key);
      if (node && item.frame && node._frame === item.frame) {
        if (node._sig !== item.sig) count(node, item);
      } else if (!node || node._sig !== item.sig) {
        const next = M.make(item.html);
        tag(next, item);
        const held = node?.contains(document.activeElement);
        const run = rising(node);
        node?.replaceWith(next);
        if (held) next.querySelector('.bubble')?.focus({ preventScroll: true });
        // One that is drawn again while it rises (an earlier message got its tick) goes on rising.
        if (run) {
          const onward = move(col, next, run.effect.getKeyframes(), run.effect.getTiming());
          if (run.startTime === null) onward.currentTime = run.currentTime;
          else onward.startTime = run.startTime;
        }
        node = next;
        changed = true;
      }
      const place = previous ? previous.nextSibling : col.firstChild;
      if (node !== place) { col.insertBefore(node, place); changed = true; }
      previous = node;
    }
    for (const node of old.values()) { node.remove(); changed = true; }
    return changed;
  };
  const msgNode = (n) => C.store().root?.querySelector(`.msg[data-msg="${inChat()}-${n}"]`);
  const numberOf = (msg) => Number(msg.dataset.msg.slice(msg.dataset.msg.lastIndexOf('-') + 1));
  const bubbles = () => [...C.store().root.querySelectorAll('.msg > .msg-col > .bubble')];
  /** The thread is one stop for Tab: one bubble takes it, and nothing inside the others does. */
  const stops = () => {
    const id = inChat();
    const all = bubbles();
    const ring = all.find((b) => numberOf(b.closest('.msg')) === C.view(id).ring) ?? all.at(-1);
    for (const b of all) b.tabIndex = b === ring ? 0 : -1;
    for (const b of C.store().root.querySelectorAll('.m2-col button')) if (b.tabIndex !== -1) b.tabIndex = -1;
  };

  /* ---- where it is scrolled ----------------------------------------------- */
  const parts = () => {
    const root = C.store().root;
    return { root, scroll: root.firstElementChild, col: root.firstElementChild.firstElementChild, down: root.querySelector('.m2-down') };
  };
  const barHigh = (col) => parseFloat(getComputedStyle(col).paddingTop) - 12;
  const distance = (s) => s.scrollHeight - s.scrollTop - s.clientHeight;
  /** The bar is glass only while a message lies under it. */
  C.under = () => {
    const bar = C.talk()?.querySelector(':scope > .mac-toolbar');
    if (!bar) return;
    const s = inChat() && C.store().root?.isConnected ? parts().scroll : null;
    bar.classList.toggle('mac-glass', !!s && s.scrollTop > 12);
  };
  const settle = () => {
    const { scroll, down } = parts();
    down.hidden = distance(scroll) < 400;
    C.under();
  };
  /** Puts the thread where it belongs: at the new messages or the end when it is opened, else where it was. */
  C.place = () => {
    if (!C.store().root?.isConnected || !inChat()) return;
    const { scroll, col } = parts();
    if (!scroll.clientHeight) return;
    const v = C.view(inChat());
    if (!v.placed) {
      const line = col.querySelector('.unread-line');
      scroll.scrollTop = line ? line.offsetTop - barHigh(col) - 12 : scroll.scrollHeight;
      v.placed = true;
      v.end = distance(scroll) < 24;
      v.top = scroll.scrollTop;
    } else scroll.scrollTop = v.end ? scroll.scrollHeight : v.top;
    v.put = scroll.scrollTop;
    settle();
  };
  const goTo = (n) => {
    const msg = msgNode(n);
    if (!msg) return;
    const { scroll } = parts();
    const v = C.view(inChat());
    scroll.scrollTop = msg.offsetTop - (scroll.clientHeight - msg.offsetHeight) / 2;
    v.end = distance(scroll) < 24;
    v.top = scroll.scrollTop;
    const bubble = msg.querySelector('.bubble');
    bubble.classList.add('m2-marked');
    clearTimeout(bubble._mark);
    bubble._mark = setTimeout(() => bubble.classList.remove('m2-marked'), 1600);
    settle();
  };
  C.goTo = goTo;

  C.draw = () => {
    const id = inChat();
    const { col } = parts();
    const here = typeof M.state.here === 'string';
    // What a search wrote into the bubbles goes when the words change.
    if (here || C.store().searched) col.replaceChildren();
    C.store().searched = here;
    // The two buttons beside a message go when something moves, not while an upload counts.
    if (patch(col, items(id)) || here) hideActs();
    col.classList.toggle('m2-empty', !!col.querySelector(':scope > .m2-new'));
    stops();
    C.place();
    if (M.state.at !== null && M.state.at !== undefined && parts().scroll.clientHeight) {
      const at = M.state.at;
      M.state.at = null;
      goTo(at);
    }
    if (here) M.find?.mark?.(C.store().root.parentElement, M.context());
  };

  /* ---- the two buttons beside a message ------------------------------------ */
  let hovered = null, timer = 0;
  const hideActs = () => {
    clearTimeout(timer);
    hovered = null;
    C.store().root?.querySelector('.m2-acts')?.remove();
  };
  const showActs = (msg) => {
    const { col, scroll } = parts();
    let acts = col.querySelector(':scope > .m2-acts');
    if (acts && acts._msg === msg) return;
    acts?.remove();
    const id = inChat();
    const n = numberOf(msg);
    const bubble = msg.querySelector('.bubble');
    const button = (act, icon, label) => `<button type="button" tabindex="-1" data-act="${act}" data-n="${n}" aria-label="${esc(label)}" data-tip="${esc(label)}"${act === 'more' ? ' data-menu' : ''}>${K.icon(icon, { size: 16 })}</button>`;
    const reply = C.can(id) ? button('act-reply', 'reply', t('kit.reply')) : '';
    acts = M.make(`<div class="m2-acts">${reply}${button('more', 'more_horiz', t('mac.chat.more'))}</div>`);
    acts._msg = msg;
    col.append(acts);
    const left = msg.offsetLeft + bubble.offsetLeft;
    const top = msg.offsetTop + bubble.offsetTop;
    // Beside the middle of what can be seen of the bubble.
    const from = Math.max(top, scroll.scrollTop + barHigh(col));
    const to = Math.min(top + bubble.offsetHeight, scroll.scrollTop + scroll.clientHeight - parseFloat(getComputedStyle(col).paddingBottom) + 12);
    acts.style.top = `${Math.round(Math.max(top, Math.min(top + bubble.offsetHeight - 24, (from + to) / 2 - 12)))}px`;
    acts.style.left = `${Math.round(msg.classList.contains('mine') ? left - 4 - acts.offsetWidth : left + bubble.offsetWidth + 4)}px`;
    acts.getBoundingClientRect(); // so that it fades in from nothing
    acts.classList.add('on');
  };

  /* ---- copy ---------------------------------------------------------------- */
  C.copy = async (text) => {
    let ok = false;
    try { await navigator.clipboard.writeText(text); ok = true; } catch {
      const box = M.make('<textarea class="sr" aria-hidden="true"></textarea>');
      box.value = text;
      M.root.append(box);
      const before = document.activeElement;
      box.select();
      try { ok = document.execCommand('copy'); } catch { /* not allowed */ }
      box.remove();
      before?.focus?.({ preventScroll: true });
    }
    if (ok) M.say(t('conversations.copied'));
  };
  /** The words selected in the thread, if they touch this message. */
  C.selection = (n) => {
    const s = getSelection();
    const msg = msgNode(n);
    if (!msg || !s.rangeCount || s.isCollapsed || !s.getRangeAt(0).intersectsNode(msg.querySelector('.bubble'))) return '';
    return s.toString().trim();
  };

  /* ---- the thread itself --------------------------------------------------- */
  const onKey = (e) => {
    const bubble = e.target.closest?.('.bubble');
    if (!bubble || e.target !== bubble) return;
    const all = bubbles();
    const i = all.indexOf(bubble);
    const n = numberOf(bubble.closest('.msg'));
    const move = (to) => {
      e.preventDefault();
      const next = all[Math.max(0, Math.min(all.length - 1, to))];
      C.view(inChat()).ring = numberOf(next.closest('.msg'));
      stops();
      next.focus({ preventScroll: true });
      next.scrollIntoView({ block: 'nearest' });
    };
    if (e.key === 'ArrowUp') move(i - 1);
    else if (e.key === 'ArrowDown') move(i + 1);
    else if (e.key === 'Home') move(0);
    else if (e.key === 'End') move(all.length - 1);
    else if ((e.key === 'Enter' && !e.metaKey && !e.ctrlKey) || e.key === 'ContextMenu' || (e.key === 'F10' && e.shiftKey)) {
      e.preventDefault();
      if (!e.repeat) { C.keyed = e.timeStamp; C.menu(n, bubble); }
    } else if (e.key === ' ') {
      // Space presses what there is to press inside: play, download, stop an upload, or the message answered.
      e.preventDefault();
      (bubble.querySelector('.ctl[data-act], .photo[data-act], [data-act=cancel-upload]') ?? bubble.querySelector('[data-act=original]'))?.click();
    } else if (e.key === 'Escape') { e.preventDefault(); C.focusField(); }
  };

  /* Two fingers to the left reply. The bubble follows at half the speed, up to 56px; past 40 it counts. */
  let swipe = null;
  const rest = () => {
    const { msg, shift } = swipe;
    swipe = null;
    const col = msg.querySelector('.msg-col');
    col.classList.add('m2-back');
    col.style.transform = '';
    msg.querySelector('.m2-swipe')?.remove();
    setTimeout(() => col.classList.remove('m2-back'), 200);
    if (shift > 40) C.reply(numberOf(msg));
  };
  const onWheel = (e) => {
    if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return;
    const msg = swipe?.msg ?? e.target.closest?.('.msg');
    if (!msg) return;
    e.preventDefault(); // or the browser takes it for Back
    if (!C.can(inChat())) return;
    swipe ??= { msg, dx: 0, shift: 0 };
    swipe.dx = Math.max(0, Math.min(112, swipe.dx + e.deltaX * (e.deltaMode ? 16 : 1)));
    swipe.shift = swipe.dx / 2;
    hideActs();
    msg.querySelector('.msg-col').style.transform = `translateX(${-swipe.shift}px)`;
    let mark = msg.querySelector('.m2-swipe');
    if (!mark) msg.append((mark = M.make(`<span class="m2-swipe" aria-hidden="true">${K.icon('reply', { size: 16 })}</span>`)));
    const bubble = msg.querySelector('.bubble');
    mark.style.left = `${Math.min(msg.offsetWidth - 24, bubble.offsetLeft + bubble.offsetWidth - swipe.shift + 8)}px`;
    mark.classList.toggle('on', swipe.shift > 40);
    clearTimeout(swipe.timer);
    swipe.timer = setTimeout(rest, 120);
  };

  /** The cross on a photo or a file on its way: it is not sent, and it is gone. */
  C.stop = (n) => {
    const id = inChat();
    if (C.message(id, n)?.state !== 'sending') return;
    C.forget(id, n);
    V.set(id, n, { gone: true });
    C.fill();
    C.focusField(); // what had the keys went with it
  };

  const build = () => {
    const root = M.make(`<div class="m2-thread"><div class="m2-scroll"><div class="thread m2-col" role="log" aria-live="off"></div></div><button type="button" class="m2-down" data-act="down" hidden>${K.icon('keyboard_arrow_down', { size: 20 })}</button></div>`);
    const scroll = root.firstElementChild;
    const col = scroll.firstElementChild;
    scroll.addEventListener('scroll', () => {
      if (!root.isConnected || !scroll.clientHeight || !inChat()) return;
      const v = C.view(inChat());
      v.top = scroll.scrollTop;
      // The news of our own placing comes a frame later. If the field has grown since, the end has only
      // moved away: nobody scrolled up, and the thread still belongs at its end.
      v.end = distance(scroll) < 24 || (v.end && v.top === v.put);
      settle();
    });
    const sized = new ResizeObserver(() => { if (root.isConnected && inChat() && scroll.clientHeight) C.place(); });
    sized.observe(scroll);
    sized.observe(col);
    scroll.addEventListener('wheel', onWheel, { passive: false });
    col.addEventListener('keydown', onKey);
    col.addEventListener('focusin', (e) => {
      const bubble = e.target.closest?.('.bubble');
      if (!bubble || e.target !== bubble) return;
      C.view(inChat()).ring = numberOf(bubble.closest('.msg'));
      stops();
      if (bubble.matches(':focus-visible')) showActs(bubble.closest('.msg'));
    });
    col.addEventListener('pointerover', (e) => {
      if (e.pointerType === 'touch' || e.buttons) return;
      const msg = e.target.closest('.msg');
      if (!msg || msg === hovered) return; // over the buttons, or between two rows: they stay
      clearTimeout(timer);
      hovered = msg;
      col.querySelector(':scope > .m2-acts')?.remove();
      timer = setTimeout(() => { if (msg.isConnected) showActs(msg); }, 80);
    });
    scroll.addEventListener('pointerleave', hideActs);
    col.addEventListener('contextmenu', (e) => {
      const msg = e.target.closest('.msg');
      if (!msg) return;
      e.preventDefault();
      if (e.timeStamp - (C.keyed ?? -1000) < 300) return; // the menu key has opened it already
      const at = e.clientX || e.clientY ? { x: e.clientX, y: e.clientY } : msg.querySelector('.bubble');
      C.menu(numberOf(msg), at);
    });
    K.on(root, {
      'act-reply': (e, b) => C.reply(Number(b.dataset.n)),
      more: (e, b) => C.menu(Number(b.dataset.n), b),
      retry: (e, b) => C.retry(numberOf(b.closest('.msg'))),
      original: (e, b) => goTo(Number(b.dataset.to)),
      'cancel-upload': (e, b) => C.stop(numberOf(b.closest('.msg'))),
      down: () => { const v = C.view(inChat()); v.end = true; C.place(); C.focusField(); },
    });
    return root;
  };

  /* ---- the part ------------------------------------------------------------ */
  /** 600 ms after it is opened a chat is read. The one that is already open when the page is drawn
   *  waits for a hand: nobody has read a picture. */
  const read = (id, s, atOnce) => {
    const later = () => setTimeout(() => {
      if (C.store() === s && inChat() === id && V.chat(id)?.unread && s.root?.isConnected && s.root.firstElementChild.clientHeight) V.setChat(id, { unread: 0 });
    }, 600);
    if (atOnce) { later(); return; }
    const hand = ['pointermove', 'pointerdown', 'keydown', 'wheel'];
    const touched = () => { hand.forEach((type) => removeEventListener(type, touched, true)); later(); };
    hand.forEach((type) => addEventListener(type, touched, true));
  };
  const opened = (id) => {
    const s = C.store();
    if (s.shown === id) return;
    const first = s.shown === undefined;
    const last = first ? null : s.shown;
    s.shown = id;
    if (last) {
      const was = C.view(last);
      was.line = was.above = null;
      was.placed = false;
      was.ring = null;
      // The list says what was left half written.
      const draft = (was.editing === null ? was.draft : was.before).trim() || undefined;
      queueMicrotask(() => { if (V.chat(last) && V.chat(last).draft !== draft) V.setChat(last, { draft }); });
    }
    if (!id) return;
    const v = C.view(id);
    v.line = V.chat(id)?.unread ?? 0;
    v.placed = false;
    s.root?.querySelector('.m2-col').replaceChildren();
    if (v.line) read(id, s, !first);
  };

  M.part('thread', {
    render: () => '',
    mount(el) {
      const id = inChat();
      C.watch?.();
      opened(id);
      if (!id || !W.get(id)) {
        el.innerHTML = `<p class="m2-none t-body ink-2">${esc(t('mac.chat.none'))}</p>`;
        C.under();
        return;
      }
      const s = C.store();
      s.root ??= build();
      const down = s.root.querySelector('.m2-down');
      down.setAttribute('aria-label', t('conversations.to_newest'));
      down.dataset.tip = t('conversations.to_newest');
      el.append(s.root);
      C.draw();
      // Letters that arrive late move the line the chat was opened at.
      if (document.fonts.status !== 'loaded') {
        const v = C.view(id);
        const at = v.top;
        document.fonts.ready.then(() => { if (s.root.isConnected && inChat() === id && v.top === at) { v.placed = false; C.place(); } });
      }
    },
  });

  document.addEventListener('conversations:changed', (e) => {
    const s = C.store();
    const { chat, id: n } = e.detail;
    if (!s.root?.isConnected || chat !== inChat() || s.shown !== inChat()) return;
    // What arrives during a rise appears under it: what was there stands in its place first.
    const m = n === undefined ? null : W.messages[chat]?.[n];
    const { col } = parts();
    if (m && m.from !== 'me' && !rows(col).some((x) => x._key === `m${n}` || x._key === `s${n}`)) endRise(col);
    C.draw();
  });
  document.addEventListener('mac:painted', goOn);
})();
