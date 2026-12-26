// conversations/chat. Employee B of Conversations; see docs/design/reports/conversations-brief.md.
// Everything a person has half done is kept in `views`, because closing a sheet draws the page again.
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
  const DEFAULT_CHAT = { default: 'ocha', group: 'oila', channel: 'mahalla', saved: 'saved', new: 'alisher', loading: 'ocha', offline: 'ocha', failed: 'ocha', recording: 'ocha', replying: 'oila', evening: 'ocha', blocked: 'umed' };
  // Sample content, not interface words.
  const EVENING = { now: '21:40', draft: 'Оча, пул фиристодам. Фардо занг мезанам' };
  const WAITING = { text: 'Расидам, ҳамааш хуб', time: '13:02' };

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
  const mine = (e) => e.kind !== 'channel' || e.owner === 'me' || !!e.admins?.includes('me');
  const barred = ({ id, e, state }) => e.kind === 'person' && ((state === 'blocked' && !view(id).unblocked) || V.blocked(id));
  const writable = (ctx) => mine(ctx.e) && !barred(ctx);
  const listOf = (id) => W.messages[id] ?? [];
  const alive = (id, n) => { const m = listOf(id)[n]; return m?.from && !m.gone ? m : undefined; };

  const draftOf = ({ id, state }) => view(id).draft ?? (state === 'evening' ? EVENING.draft : V.chat(id)?.draft ?? '');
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

  /* ---- sending ----------------------------------------------------------- */
  const inflight = new Set();
  // Stand-in for the server: one tick after 900 ms.
  const deliver = (chat, n) => {
    const key = `${chat}-${n}`;
    if (inflight.has(key)) return;
    inflight.add(key);
    setTimeout(() => {
      inflight.delete(key);
      const m = listOf(chat)[n];
      if (m && !m.gone && m.state === 'sending' && !m.later) V.set(chat, n, { state: 'sent', offline: undefined });
    }, 900);
  };
  // The offline sample is only drawn until a person touches something; then it is a real message.
  const materialise = ({ id, state }) => {
    const v = view(id);
    if (state !== 'offline' || v.offlineAdded) return;
    v.offlineAdded = true;
    V.say(id, { ...WAITING, offline: true, typed: true });
  };
  const send = (ctx, message) => {
    const { id, e, state } = ctx;
    materialise(ctx);
    const v = view(id);
    const now = nowFor(state);
    const later = v.tonight === 'morning' && V.night(e, now);
    const reply = replyOf(ctx);
    v.reply = null;
    v.line = 0;
    v.top = null;
    const n = V.say(id, { ...message, reply, time: now, later: later || undefined, offline: state === 'offline' || undefined, typed: true });
    if (!later && state !== 'offline') deliver(id, n);
    return n;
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
      sub = p.stranger || closed ? [p.handle && `@${p.handle}`] : [cut ? '' : K.seen(p), V.clock(C, p)];
      go = `people/person?id=${id}`;
      if (!closed) action = { icon: 'call', label: t('conversations.call'), ...(state === 'offline' ? { act: 'no-call' } : { go: V.night(p, W.now) ? `people/call-late?id=${id}` : `people/call?id=${id}&state=calling` }) };
    } else if (e.kind === 'group') {
      sub = [t('conversations.members', { n: e.members.length }), V.clock(C, e)];
      go = `people/room?id=${id}`;
    } else if (e.kind === 'channel') {
      sub = [t('conversations.subscribers', { n: e.subscribers ?? 1 })];
      go = `people/room?id=${id}&state=channel`;
    } else sub = [t('conversations.only_you')];
    W.now = keep;
    return K.header({ back: true, lead: K.avatar(e, { size: 40 }), title: V.name(C, id), subtitle: sub.filter(Boolean).join(', '), go, actions: [action] });
  };

  /* ---- the thread -------------------------------------------------------- */
  const piece = (key, html) => ({ key, sig: html, html });

  const message = (ctx, m, n, chain) => {
    const { id, e, state } = ctx;
    const own = m.from === 'me';
    const a = { id: `${id}-${n}`, mine: own, chain, time: m.time, text: m.text ?? undefined, edited: m.edited };
    if (e.kind === 'saved') a.state = undefined;
    else if (own) a.state = m.state;
    if (own && m.state === 'sending' && (state === 'offline' || m.later || m.offline)) a.offline = true;
    if (e.kind === 'group' && !own) { a.author = V.name(C, m.from); a.picture = W.get(m.from); }
    let to;
    if (m.fwd) a.reply = { author: t('conversations.forwarded'), text: V.name(C, m.fwd) };
    else if (m.reply !== undefined && m.reply !== null) {
      const o = listOf(id)[m.reply];
      if (alive(id, m.reply)) { a.reply = { author: V.name(C, o.from), ...V.preview(C, o) }; to = m.reply; }
      else a.reply = { author: o?.from ? V.name(C, o.from) : '', text: t('conversations.original_gone') };
    }
    if (m.photo) a.photo = { ...m.photo, go: `conversations/viewer?chat=${id}&m=${n}` };
    if (m.voice) a.voice = { ...m.voice };
    if (m.file) a.file = { ...m.file, act: 'open-file' };
    if (e.kind === 'channel' || barred(ctx)) a.swipe = false;
    return { key: `m${n}`, sig: JSON.stringify({ ...a, picture: a.picture?.id }), html: K.bubble(a), to, state: m.state };
  };

  const quietNew = (e) => {
    const room = Object.values(W.rooms).find((r) => r.kind === 'group' && r.members.includes('me') && r.members.includes(e.id));
    return `<div class="conversations-new">${K.avatar(e, { size: 96 })}<h2 class="t-title">${esc(t('conversations.new_title'))}</h2>${e.handle ? `<p class="t-body ink-2">@${esc(e.handle)}</p>` : ''}${room ? `<p class="t-body ink-2">${esc(t('conversations.new_common', { room: room.name }))}</p>` : ''}</div>`;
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
    if (state === 'offline' && !v.offlineAdded) list.push({ m: { from: 'me', state: 'sending', ...WAITING }, n: listOf(id).length });

    const unread = state === 'evening' || mode ? 0 : v.line ?? V.chat(id)?.unread ?? 0;
    const marked = list.some((x) => x.m.unread !== undefined);
    list = list.filter((x) => x.m.unread === undefined || unread > 0);
    if (unread > 0 && !marked) {
      const incoming = list.filter((x) => x.m.from && x.m.from !== 'me');
      const first = incoming[Math.max(0, incoming.length - unread)];
      if (first) list.splice(list.indexOf(first), 0, { m: { unread }, n: 'u' });
    }

    const real = list.some((x) => x.m.from || x.m.system);
    if (!real && !mode && e.kind === 'person') return [piece('quiet', quietNew(e))];
    // A day line with nothing under it says nothing.
    list = list.filter((x, i) => !x.m.day || (list[i + 1] ? !list[i + 1].m.day : !real && e.owner === 'me'));

    const chains = K.chains(list.map((x) => x.m));
    const waiting = list.filter((x) => x.m.from === 'me' && x.m.state === 'sending' && (state === 'offline' || x.m.later || x.m.offline)).pop();
    list.forEach((x, i) => {
      const { m, n } = x;
      if (m.day) out.push(piece(`d${n}`, K.dayLine(V.dayName(C, m.day))));
      else if (m.unread !== undefined) out.push(piece('line', K.unreadLine()));
      else if (m.system) out.push(piece(`s${n}`, K.systemLine(t('conversations.joined', { who: V.name(C, m.who) }))));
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

  const tag = (node, item) => {
    node._key = item.key;
    node._sig = item.sig;
    node._state = item.state;
    const bubble = node.querySelector(':scope .bubble');
    if (bubble && node.classList.contains('msg')) {
      bubble.tabIndex = 0;
      const quote = bubble.querySelector('.quote');
      if (quote && item.to !== undefined) {
        quote.setAttribute('role', 'link'); // it goes to the original; its preview may be cut short
        quote.tabIndex = 0;
        quote.dataset.act = 'original';
        quote.dataset.to = item.to;
      }
    }
  };
  // Only what changed is drawn again, so a voice message that is playing plays on.
  const patch = (thread, list) => {
    const old = new Map([...thread.children].map((n) => [n._key, n]));
    let previous = null;
    for (const item of list) {
      let node = old.get(item.key);
      old.delete(item.key);
      if (!node || node._sig !== item.sig) {
        const made = document.createElement('template');
        made.innerHTML = item.html.trim();
        const next = made.content.firstElementChild;
        tag(next, item);
        node?.replaceWith(next);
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
    if (state === 'recording' && !v.recDone && !rec) return K.composer({ state: 'recording', seconds: params.id ? 0 : 7 });
    const editing = editingOf(id);
    let reply;
    if (editing !== undefined) reply = { author: t('conversations.editing'), text: V.preview(C, listOf(id)[editing]).text };
    else {
      const n = replyOf(ctx);
      if (n !== undefined) reply = { author: V.name(C, listOf(id)[n].from), ...V.preview(C, listOf(id)[n]) };
    }
    return K.composer({ value: editing !== undefined ? v.edit : draftOf(ctx), reply });
  };
  const muteButton = (id) => K.button({ label: t(V.chat(id)?.muted ? 'conversations.unmute' : 'conversations.mute'), act: 'mute' });
  const foot = (ctx) => {
    const down = `<button type="button" class="conversations-down" data-act="down" aria-label="${esc(t('conversations.to_newest'))}" hidden></button>`;
    if (barred(ctx)) return `${down}<div class="conversations-mute">${K.button({ label: t('conversations.unblock'), act: 'unblock' })}</div>`;
    return down + (mine(ctx.e) ? composer(ctx) : `<div class="conversations-mute">${muteButton(ctx.id)}</div>`);
  };

  /* ---- recording --------------------------------------------------------- */
  let ticking = 0;
  const tick = () => {
    clearInterval(ticking);
    ticking = setInterval(() => {
      if (!rec) { clearInterval(ticking); return; }
      const time = current()?.querySelector('.composer .rec .t-row');
      if (time) time.textContent = mmss(seconds());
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
    el.dataset.chat = id;
    v.state = state;

    const drawn = items(ctx);
    [...thread.children].forEach((node, i) => drawn[i] && tag(node, drawn[i]));

    // A person opening a chat has read it. A photograph has not.
    if (!solo) {
      const row = V.chat(id);
      v.line ??= row?.unread ?? 0;
      if (row?.unread) V.setChat(id, { unread: 0 });
    }

    const distance = () => body.scrollHeight - body.scrollTop - body.clientHeight;
    const offset = (node) => node.getBoundingClientRect().top - body.getBoundingClientRect().top + body.scrollTop;
    const toNewest = (smooth) => body.scrollTo({ top: body.scrollHeight, behavior: smooth && !reduced() ? 'smooth' : 'auto' });
    let stick = true;
    let below = solo ? undefined : v.below;

    const update = () => {
      const button = bottomBar.querySelector('.conversations-down');
      const line = thread.querySelector('.unread-line');
      let n = 0;
      if (line) {
        const edge = body.getBoundingClientRect().bottom;
        const after = [...thread.querySelectorAll('.msg.theirs')].filter((m) => line.compareDocumentPosition(m) & Node.DOCUMENT_POSITION_FOLLOWING);
        n = after.filter((m) => m.getBoundingClientRect().top >= edge - 4).length;
        below = Math.min(below ?? n, n); // only ever goes down
        n = below;
        if (!S.state.solo) v.below = below;
      }
      button.hidden = distance() <= 160;
      if (button.dataset.n !== String(n)) {
        button.dataset.n = n;
        button.innerHTML = `${K.icon('keyboard_arrow_down')}${K.badge(n)}`;
        button.setAttribute('aria-label', n ? t('conversations.to_newest_n', { n }) : t('conversations.to_newest'));
      }
    };

    const goTo = (n, smooth) => {
      const node = [...thread.querySelectorAll('.msg')].find((m) => m.dataset.msg === `${id}-${n}`);
      if (!node) return;
      const a = node.getBoundingClientRect();
      const b = body.getBoundingClientRect();
      body.scrollTo({ top: body.scrollTop + (a.top + a.height / 2) - (b.top + b.height / 2), behavior: smooth && !reduced() ? 'smooth' : 'auto' });
      const bubble = node.querySelector('.bubble');
      bubble.classList.add('conversations-found');
      setTimeout(() => bubble.classList.remove('conversations-found'), 900);
    };

    const first = solo || !v.placed;
    const was = solo ? null : v.top;
    const place = () => {
      const line = thread.querySelector('.unread-line');
      if (was !== null && was !== undefined) body.scrollTop = was;
      else if (line && first) body.scrollTop = offset(line) - 8;
      else body.scrollTop = body.scrollHeight;
      stick = distance() < 2;
      update();
    };
    place();
    if (document.fonts.status !== 'loaded') document.fonts.ready.then(place);
    if (!solo) v.placed = true;
    const at = c.params.at;
    if (at !== undefined && (solo || v.atDone !== at)) {
      goTo(Number(at));
      if (!solo) v.atDone = at;
    }

    body.addEventListener('scroll', () => {
      stick = distance() < 2;
      if (!S.state.solo && el.isConnected && !el.classList.contains('leaving')) v.top = stick ? null : body.scrollTop;
      update();
    });
    // The composer grows, the keyboard opens: at the newest, stay at the newest.
    new ResizeObserver(() => { if (stick) body.scrollTop = body.scrollHeight; update(); }).observe(body);

    const textarea = () => bottomBar.querySelector('.composer textarea');
    const focusField = () => {
      const field = textarea();
      if (!field) return;
      field.focus({ preventScroll: true });
      field.setSelectionRange(field.value.length, field.value.length);
    };
    const redrawComposer = () => {
      const old = bottomBar.querySelector('.composer');
      if (!old) return;
      old.outerHTML = composer(ctx);
      const field = textarea();
      if (field?.value) { field.style.height = ''; field.style.height = `${field.scrollHeight}px`; }
    };

    el.conversations = {
      changed(n) {
        if (n === undefined) {
          const button = bottomBar.querySelector('.conversations-mute');
          if (button && !barred(ctx)) button.innerHTML = muteButton(id);
          return;
        }
        const before = [...thread.children].find((x) => x._key === `m${n}`)?._state;
        const atEnd = distance() < 2;
        patch(thread, items(ctx));
        const after = [...thread.children].find((x) => x._key === `m${n}`);
        // Once, when it became true.
        if (before && before !== 'sent' && after?._state === 'sent') K.light(after.querySelector('.bubble'));
        if (atEnd) body.scrollTop = body.scrollHeight;
        update();
      },
    };

    /* someone who opened this on its own (gallery, a link) now stands in the app */
    const touched = () => B.adopt(S.state.solo);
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
    const voice = () => {
      if (Date.now() - rec.from < 700) return false; // too short to be anything
      const s = Math.max(1, seconds());
      stopRec();
      send(ctx, { voice: { seconds: s, size: `${s * 2} КБ` } });
      return true;
    };
    const handsFree = () => {
      if (rec) rec.mode = 'hands';
      else { dropEdit(); rec = { key: keyOf(ctx), from: Date.now(), mode: 'hands' }; }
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
      rec = { key: keyOf(ctx), from: Date.now(), mode: 'held', x: event.clientX, y: event.clientY };
      const row = mic.parentElement;
      for (const n of row.children) if (n !== mic && !n.hidden) { n.hidden = true; n.dataset.away = ''; }
      mic.insertAdjacentHTML('beforebegin', `<div class="rec conversations-rec" role="status" aria-label="${esc(t('kit.record'))}"><span class="rec-mic">${K.icon('mic', { fill: true })}</span><span class="t-row t-num">${mmss(0)}</span></div><span class="conversations-slide t-sub ink-2"><span>${esc(t('conversations.slide_cancel'))}</span></span>`);
      mic.classList.add('conversations-held');
      mic.innerHTML = K.icon('mic', { fill: true });
      tick();
    };
    el.addEventListener('pointerdown', (event) => {
      const mic = event.target.closest('[data-act=record]');
      if (!mic || !event.isPrimary || event.button !== 0 || rec?.key === keyOf(ctx)) return;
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
    if (state === 'recording' && !v.recDone && !rec && writable(ctx)) {
      rec = { key: keyOf(ctx), from: Date.now() - (c.params.id ? 0 : 7000), mode: 'hands' };
      tick();
    } else if (rec?.key === keyOf(ctx)) tick();

    /* ---- writing ---- */
    const submit = () => {
      if (rec?.key === keyOf(ctx)) { if (voice()) redrawComposer(); return; }
      const field = textarea();
      const text = field?.value.trim();
      if (!text) return;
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
      const p = personFor(e, state);
      if (e.kind === 'person' && !v.tonight && p.lastSeen !== 'online' && V.night(p, nowFor(state))) {
        v.draft = field.value;
        c.go(`conversations/late?chat=${id}&now=${nowFor(state)}`);
        return;
      }
      const quoted = replyOf(ctx) !== undefined;
      v.draft = '';
      V.setChat(id, { draft: undefined });
      send(ctx, { text });
      if (quoted) redrawComposer();
      else { field.value = ''; field.dispatchEvent(new Event('input', { bubbles: true })); }
      toNewest();
      focusField();
    };
    // Pressing send must not take the keyboard away.
    el.addEventListener('pointerdown', (event) => { if (event.target.closest('.composer .send')) event.preventDefault(); });
    el.addEventListener('input', (event) => {
      if (!event.target.matches('.composer textarea')) return;
      const value = event.target.value;
      if (v.editing !== undefined) { v.edit = value; return; }
      v.draft = value;
      V.setChat(id, { draft: value.trim() ? value : undefined });
    });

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
      } else if (event.key === 'Enter' && target.matches('.bubble')) { event.preventDefault(); menu(target.closest('.msg')); }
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
      // Pointers are handled above; this is the keyboard and the screen reader.
      record(event) { if (event.detail === 0) handsFree(); },
      'cancel-record'() { stopRec(); redrawComposer(); },
      'cancel-reply'() {
        if (v.editing !== undefined) dropEdit();
        else v.reply = null;
        redrawComposer();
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

    if (!solo) {
      // Back online: what waited for the network goes.
      if (state !== 'offline') listOf(id).forEach((m, n) => { if (m.offline && m.state === 'sending' && !m.later) deliver(id, n); });
      if (v.focus || (thread.querySelector('.conversations-new') && writable(ctx))) focusField();
      v.focus = false;
    }
  };

  document.addEventListener('conversations:changed', (event) => {
    const page = current();
    if (page && page.dataset.chat === event.detail.chat) page.conversations?.changed(event.detail.id);
  });
  // Leaving the chat stops the recording; going back to the list forgets the unread line.
  document.addEventListener('painted', (event) => {
    const to = event.detail?.id;
    if (['sheet', 'dialog'].includes(S.screens.get(to)?.kind)) return;
    if (to !== ID) rec = null;
    if (to === 'conversations/list' || to === 'conversations/search' || Object.values(S.TAB_ROOTS).includes(to)) {
      for (const v of Object.values(views)) Object.assign(v, { line: undefined, below: undefined, placed: false, recDone: false, retry: undefined, atDone: undefined });
    }
  });

  /* ---- for b-over.js and b-photo.js -------------------------------------- */
  Object.assign(B, {
    view,
    listOf,
    alive,
    deliver,
    evening: EVENING,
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

  S.screen(ID, {
    dept: 'conversations',
    title: 'Chat',
    states: ['default', 'group', 'channel', 'saved', 'new', 'loading', 'offline', 'failed', 'recording', 'replying', 'evening', 'blocked'],
    why: 'Talk.',
    needs: 'Read ticks, last seen, voice messages, edit, delete, forward and send-later on the server. Text, photos, files and replies exist; retry is work in the app.',
    render(c) {
      const ctx = resolve(c.params, c.state);
      return K.page({
        ground: 'chat',
        header: header(ctx) + (ctx.state === 'offline' ? K.banner() : ''),
        children: items(ctx).map((x) => x.html),
        foot: foot(ctx),
      });
    },
    mount,
  });
})();
