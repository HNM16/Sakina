// The frame: the corner of the window, the sidebar and its lists, sizing and moving, one column,
// the window's three buttons and the strip under the screen. The contract is 0-base.js.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc } = S;
  const W = S.world;
  const V = S.conversations;
  const P = S.people;
  const M = S.mac;
  const F = (M.frame = {});

  const root = M.root;
  const make = M.make;
  const list = () => root.querySelector('.mac-window[data-window="main"] .mac-list');
  const main = () => M.node('main');
  const hidden = () => !!main()?.classList.contains('minimized');

  // The sidebar button. The icon set has none, so this is ours: a window with its first third marked off.
  S.icons.mac_sidebar = 'M200-140q-42 0-71-29t-29-71v-480q0-42 29-71t71-29h560q42 0 71 29t29 71v480q0 42-29 71t-71 29H200Z'
    + 'M160-240q0 17 11.5 28.5T200-200h100v-560H200q-17 0-28.5 11.5T160-720v480Z'
    + 'M360-200h400q17 0 28.5-11.5T800-240v-480q0-17-11.5-28.5T760-760H360v560Z';

  /* ---- what is in the lists ------------------------------------------------ */
  const shownChats = () => (M.state.empty ? [] : W.chats.filter((x) => !x.archived && W.get(x.id)).sort((a, b) => !!b.pinned - !!a.pinned));
  const putAway = () => (M.state.empty ? [] : W.chats.filter((x) => x.archived && W.get(x.id)));
  const chatsOfView = () => (M.state.list === 'archive' ? putAway() : shownChats());

  // The same rules as the phone's row (conversations/a-list.js): the message it repeats, the draft
  // before it, the red mark before both.
  const lastOf = (chat) => {
    const all = W.messages[chat.id] ?? [];
    for (let i = all.length - 1; i >= 0; i--) if (all[i].from && !all[i].gone) return all[i];
    const l = chat.last ?? {};
    return { from: l.from, text: l.text, state: l.state, voice: l.voice != null ? { seconds: l.voice } : undefined, photo: l.photo || undefined, file: l.file ? { name: '' } : undefined };
  };
  const author = (c, from) => (from === 'me' ? c.t('conversations.you') : String(W.get(from)?.name ?? '').split(/[\s,]+/)[0]);
  const TICKS = { sending: ['schedule', 'kit.tick.sending'], sent: ['check', 'kit.tick.sent'], read: ['done_all', 'kit.tick.read'] };

  /** A kit row as one choice of the list. */
  const option = (html, attrs) => html.replace(/^<div class="/, `<div ${attrs} class="mac-row `);

  const chatRow = (c, chat, stop) => {
    const e = W.get(chat.id);
    const x = lastOf(chat);
    const mine = x.from === 'me';
    const failed = mine && x.state === 'failed';
    const kept = failed ? undefined : V.recording(chat.id);
    const line = V.preview(c, kept ? { voice: { seconds: kept } } : x);
    const draft = failed ? '' : kept ? line.text : String(chat.draft ?? '').trim();
    let html = K.row({
      lead: K.avatar(e, { size: 40 }),
      title: V.name(c, chat.id),
      meta: K.when(chat.time),
      pre: failed ? { icon: 'error', tone: 'loss' } : (kept || !draft) && line.icon ? { icon: line.icon } : undefined,
      who: draft ? c.t('conversations.draft') : e.kind === 'group' && x.from ? author(c, x.from) : undefined,
      sub: draft || line.text || '\u00a0',
      trail: K.badge(chat.unread, { muted: chat.muted }),
      unread: chat.unread > 0,
      muted: chat.muted,
      pinned: chat.pinned && !chat.archived,
    });
    const tick = mine && !draft && chat.id !== 'saved' && TICKS[x.state];
    if (tick) html = html.replace('<span class="row-meta t-num">', `<span class="row-meta t-num mac-when">${K.icon(tick[0], { size: 14, label: c.t(tick[1]) })}`);
    const open = M.state.chat === chat.id;
    if (open) html = html.replace(/^<div class="/, '<div class="open ');
    return option(html, `role="option" data-id="${esc(chat.id)}" aria-selected="${open}" tabindex="${stop === chat.id ? 0 : -1}"`);
  };

  const archiveRow = (c, stop) => {
    const away = putAway();
    if (!away.length) return '';
    const html = K.row({
      lead: `<span class="av saved" style="--av:40px" aria-hidden="true">${K.icon('archive', { size: 20 })}</span>`,
      title: c.t('conversations.archive'),
      meta: String(away.length),
      sub: away.map((x) => V.name(c, x.id)).join(', '),
    });
    return option(html, `role="option" data-row="archive" aria-selected="false" tabindex="${stop === 'archive' ? 0 : -1}"`);
  };

  /** Which row Tab stops at: the open chat if it is listed, else the first. */
  const stopAt = () => {
    const ids = chatsOfView().map((x) => x.id);
    if (M.state.list === 'chats' && putAway().length) ids.push('archive');
    return ids.includes(M.state.chat) ? M.state.chat : ids[0];
  };

  const none = (title, body, button = '') => `<div class="mac-none"><h2 class="t-title">${esc(title)}</h2><p class="t-body">${esc(body)}</p>${button}</div>`;
  const newChat = (label) => `<button type="button" class="btn filled t-row" data-do="new-message"><span>${esc(label)}</span></button>`;

  const chatList = (c) => {
    const away = c.state.list === 'archive';
    const chats = chatsOfView();
    const name = t(away ? 'conversations.archive' : 'kit.tab.chats');
    if (!chats.length) {
      if (away) return `<div class="mac-list mac-blank" data-keep="archive">${none(t('conversations.archive_empty_title'), t('conversations.archive_empty_body'), `<button type="button" class="btn plain t-row" data-frame="chats"><span>${esc(t('conversations.to_chats'))}</span></button>`)}</div>`;
      const put = putAway().length;
      const words = put ? 'all_archived' : 'list_empty';
      const block = none(t(`conversations.${words}_title`), t(`conversations.${words}_body`), newChat(t('conversations.new_chat')));
      return put
        ? `<div class="mac-list mac-blank" data-keep="list">${block}<div role="listbox" aria-label="${esc(name)}">${archiveRow(c, 'archive')}</div></div>`
        : `<div class="mac-list mac-blank" data-keep="list">${block}</div>`;
    }
    const stop = stopAt();
    const rows = chats.map((x) => chatRow(c, x, stop)).join('');
    return `<div class="mac-list" data-keep="${away ? 'archive' : 'list'}" role="listbox" aria-label="${esc(name)}">${rows}${away ? '' : archiveRow(c, stop)}</div>`;
  };

  /* ---- calls ----------------------------------------------------------------- */
  const MARK = { out: ['call_made', 'ink-2'], none: ['call_made', 'ink-2'], in: ['call_received', 'ink-2'], missed: ['call_missed', 'loss'] };
  const callWords = (call) => (call.kind === 'missed'
    ? (call.n > 1 ? t('people.calls.missed_n', { n: call.n }) : t('people.calls.missed'))
    : t(`people.calls.${call.kind}`, { min: call.min }));

  const callList = () => {
    const calls = M.state.empty ? [] : P.calls;
    if (!calls.length) return `<div class="mac-list mac-blank" data-keep="calls">${none(t('people.calls.empty_title'), t('people.calls.empty_body'), newChat(t('people.calls.empty_do')))}</div>`;
    const stop = calls[M.state.callRow] && calls[M.state.callRow].id === M.state.chat ? M.state.callRow : Math.max(0, calls.findIndex((x) => x.id === M.state.chat));
    const rows = calls.map((call, i) => {
      const p = W.people[call.id];
      const [icon, tone] = MARK[call.kind];
      const open = M.state.chat === call.id && i === stop;
      const ring = t('people.calls.ring', { name: p.name });
      return `<div role="listitem" class="mac-row mac-call row chat has-lead has-sub${call.kind === 'missed' ? ' unread' : ''}${open ? ' open' : ''}" data-call="${i}" data-id="${esc(p.id)}" tabindex="${i === stop ? 0 : -1}"${open ? ' aria-current="true"' : ''}>`
        + `<span class="row-lead">${K.avatar(p, { size: 40 })}</span><span class="row-text">`
        + `<span class="row-top"><span class="row-name"><span class="row-title t-row">${esc(p.name)}</span></span><span class="row-meta t-num">${esc(K.when(call.time))}</span></span>`
        + `<span class="row-bottom"><span class="row-pre">${K.icon(icon, { size: 16 }).replace('class="icon"', `class="icon ${tone}"`)}<span class="row-sub t-body">${esc(callWords(call))}</span></span></span></span>`
        // A button that cannot ring is not shown.
        + (M.state.offline ? '' : `<button type="button" class="mac-ib" data-do="call" data-id="${esc(p.id)}" aria-label="${esc(ring)}" data-tip="${esc(ring)}" tabindex="${i === stop ? 0 : -1}">${K.icon('call', { size: 18 })}</button>`)
        + '</div>';
    }).join('');
    return `<div class="mac-list" data-keep="calls" role="list" aria-label="${esc(t('kit.tab.calls'))}">${rows}</div>`;
  };

  /* ---- the sidebar ----------------------------------------------------------- */
  const missed = () => (M.state.empty || M.state.list === 'calls' ? 0 : P.calls.filter((x) => x.kind === 'missed' && !x.seen).reduce((n, x) => n + (x.n ?? 1), 0));

  const segments = () => {
    const tab = (id) => {
      const on = M.state.list === id;
      const n = id === 'calls' ? missed() : 0;
      const label = t(`kit.tab.${id}`);
      return `<button type="button" role="tab" class="t-label" data-list="${id}" aria-selected="${on}" tabindex="${on ? 0 : -1}"${n ? ` aria-label="${esc(`${label}. ${t('kit.missed_calls', { n })}`)}"` : ''}><span>${esc(label)}</span>${n ? `<span class="badge t-num" aria-hidden="true">${n}</span>` : ''}</button>`;
    };
    return `<div class="mac-seg" role="tablist" aria-label="${esc(t('mac.frame.sections'))}">${tab('chats')}${tab('calls')}</div>`;
  };

  const sidebar = (c) => {
    const find = M.state.find;
    const me = t('kit.tab.profile');
    const write = t(M.commands.get('new-message')?.label ?? 'conversations.new_chat');
    const combo = M.commands.get('settings')?.keys;
    const top = '<div class="mac-side-top mac-bar">'
      + `<button type="button" class="mac-ib mac-me" data-do="settings" data-pane="profile" aria-label="${esc(me)}" data-tip="${esc(me)}"${combo ? ` data-keys="${esc(M.keys(combo))}"` : ''}>${K.avatar(W.people.me, { size: 24 })}</button>`
      + M.button({ icon: 'edit_square', label: write, do: 'new-message' })
      + '</div>';
    const field = `<div class="field search mac-search"><div class="field-box">${K.icon('search', { size: 16 })}<input class="t-body" type="search" name="mac-search" aria-label="${esc(t('kit.search'))}" placeholder="${esc(t('kit.search'))}" autocomplete="off" spellcheck="false" value="${esc(find ?? '')}">`
      + `${find ? `<button type="button" class="mac-clear" data-frame="clear" aria-label="${esc(t('kit.clear'))}" data-tip="${esc(t('kit.clear'))}">${K.icon('close', { size: 14 })}</button>` : ''}</div></div>`;
    const offline = M.state.offline ? `<div class="mac-offline" role="status">${K.icon('wifi_off', { size: 16 })}<span class="t-label">${esc(t('kit.offline_since', { time: '12:58' }))}</span></div>` : '';
    let head = '';
    let body;
    if (find !== null) body = `<div class="mac-list mac-found" data-keep="found">${M.find?.list?.(c) ?? ''}</div>`;
    else if (M.state.list === 'archive') {
      head = `<div class="mac-sub"><button type="button" class="mac-ib" data-frame="chats" aria-label="${esc(t('kit.back'))}" data-tip="${esc(t('kit.back'))}">${K.icon('arrow_back_ios_new', { size: 16 })}</button><h2 class="t-row">${esc(t('conversations.archive'))}</h2></div>`;
      body = chatList(c);
    } else {
      head = segments();
      body = M.state.list === 'calls' ? callList() : chatList(c);
    }
    const grip = `<div class="mac-grip" role="separator" tabindex="0" aria-orientation="vertical" aria-label="${esc(t('mac.frame.sidebar_width'))}" aria-valuemin="240" aria-valuemax="360" aria-valuenow="${M.state.side}"></div>`;
    return `${top}${field}${offline}${head}<div class="mac-scroll">${body}</div>${grip}`;
  };

  /* ---- what a row does ------------------------------------------------------- */
  const composer = () => root.querySelector('.mac-compose textarea');
  const toComposer = () => composer()?.focus({ preventScroll: true });
  const rowOf = (key) => list()?.querySelector(key.call != null ? `[data-call="${key.call}"]` : key.row ? `[data-row="${key.row}"]` : `[data-id="${key.id}"]`);
  const keyOf = (row) => ({ id: row.dataset.id, call: row.dataset.call, row: row.dataset.row });

  /** Scrolls the list, and nothing around it, until the row is seen whole. */
  const reveal = (row) => {
    const box = row?.closest('.mac-list');
    if (!box) return;
    const r = row.getBoundingClientRect(), b = box.getBoundingClientRect();
    if (r.top < b.top) box.scrollTop -= b.top - r.top;
    else if (r.bottom > b.bottom) box.scrollTop += r.bottom - b.bottom;
  };
  const focusRow = (key) => {
    const row = rowOf(key);
    if (!row) return;
    for (const other of list().querySelectorAll('.mac-row')) {
      other.tabIndex = other === row ? 0 : -1;
      const button = other.querySelector(':scope > .mac-ib');
      if (button) button.tabIndex = other === row ? 0 : -1;
    }
    row.focus({ preventScroll: true });
    reveal(row);
  };

  const toList = (name) => {
    M.state.list = name;
    M.state.find = null;
    if (!M.narrow) M.state.sidebar = true;
    else { M.state.column = 'list'; M.state.inspector = false; }
    M.paint('lead', 'sidebar');
    if (name === 'calls') for (const x of P.calls) x.seen = true;
  };

  const openRow = (row) => {
    if (row.dataset.row === 'archive') { toList('archive'); focusRow({ id: chatsOfView()[0]?.id }); return false; }
    if (row.dataset.call != null) M.state.callRow = +row.dataset.call;
    M.openChat(row.dataset.id);
    return true;
  };

  /* ---- a row's menu, and the one thing that asks first ------------------------ */
  const change = (id, patch) => V.setChat(id, patch);
  // The row leaves the list; if it had the keyboard, its neighbour takes it, and Undo gives it back.
  const archive = (id, away = true) => {
    const rows = [...(list()?.querySelectorAll('.mac-row[data-id]') ?? [])];
    const i = rows.findIndex((r) => r.dataset.id === id);
    const had = i >= 0 && rows[i] === document.activeElement;
    const next = (rows[i + 1] ?? rows[i - 1])?.dataset.id;
    change(id, { archived: away });
    if (had) focusRow({ id: next ?? stopAt() });
    M.say(t(away ? 'mac.frame.archived' : 'conversations.unarchived'), { undo: () => { change(id, { archived: !away }); if (document.activeElement === document.body) focusRow({ id }); } });
  };
  const leaveKey = (e) => (e.kind === 'person' ? 'conversations.delete_chat'
    : e.kind === 'group' ? 'conversations.leave_group'
      : e.owner === 'me' ? 'people.room.delete' : 'conversations.leave_channel');

  const gone = (id, said) => {
    W.messages[id] = [];
    change(id, { removed: true });
    if (M.state.chat === id) M.put({ chat: null, who: null, inspector: false, column: 'list' });
    M.say(said);
    if (M.state.sidebar) focusRow({ id: stopAt() });
  };
  const ask = (id) => {
    const e = W.get(id);
    if (!e || e.kind === 'saved') return;
    const name = V.name({ t }, id);
    let title, body, label, said;
    if (e.kind === 'person') {
      [title, body, label, said] = [t('conversations.delete_chat_q'), t('conversations.delete_chat_body', { name }), t('conversations.delete_chat'), t('conversations.chat_deleted')];
    } else if (e.kind === 'group') {
      [title, body, label, said] = [t('people.leave.group_title', { name }), t('people.leave.group_body'), t('people.leave.do'), t('people.leave.left', { name })];
    } else if (e.owner === 'me') {
      [title, body, label, said] = [t('people.leave.delete_title', { name }), t('people.leave.delete_body'), t('people.room.delete'), t('people.leave.deleted', { name })];
    } else {
      [title, body, label, said] = [t('people.leave.channel_title', { name }), e.handle ? t('people.leave.channel_body', { link: P.link(e) }) : t('people.leave.closed_body'), t('conversations.leave_channel'), t('people.leave.unsubscribed', { name })];
    }
    M.sheet('main', { title, body, w: 380, actions: [{ label: t('kit.cancel'), kind: 'plain', focus: true }, { label, kind: 'danger', run: () => { M.shut(); gone(id, said); return false; } }] });
  };

  /** The three groups of a row's menu. `at` is where the pointer is; without it, under the name. */
  F.rowMenu = (row, at) => {
    const id = row?.dataset.id;
    const chat = id && V.chat(id);
    if (!chat || row.dataset.call != null) return;
    const e = W.get(id);
    // The list may be drawn again while the menu is open, so the keys go back to the chat, not to
    // the element that was there.
    const had = row === document.activeElement;
    const again = () => { if (had) focusRow({ id }); };
    const item = (key, run, more) => ({ label: t(key), run: () => { again(); run(); }, ...more });
    const groups = [
      [
        !chat.archived && item(chat.pinned ? 'conversations.unpin' : 'conversations.pin', () => change(id, { pinned: !chat.pinned })),
        e.kind !== 'saved' && item(chat.muted ? 'conversations.unmute' : 'conversations.mute', () => change(id, { muted: !chat.muted })),
        chat.unread > 0 && item('conversations.mark_read', () => change(id, { unread: 0 })),
      ],
      [chat.archived ? item('conversations.from_archive', () => archive(id, false)) : item('conversations.to_archive', () => archive(id))],
      [e.kind !== 'saved' && item(leaveKey(e), () => ask(id), { danger: true })],
    ].map((g) => g.filter(Boolean)).filter((g) => g.length);
    const items = groups.flatMap((g, i) => (i ? ['-', ...g] : g));
    const box = row.getBoundingClientRect();
    const menu = M.menu(at ?? { x: box.left + 56, y: box.top + 40 }, items, { name: V.name({ t }, id) });
    row.classList.add('menued');
    const watch = new MutationObserver(() => {
      if (menu.isConnected) return;
      row.classList.remove('menued');
      watch.disconnect();
      if (document.activeElement === document.body) again(); // closed with Esc
    });
    watch.observe(menu.parentNode, { childList: true });
  };

  /* ---- two fingers, drag left: as on the phone, into the archive and out of it - */
  let pull = null; // { row, id, at, cue, timer }
  const MOST = 96, ENOUGH = 72, REST = 120;
  const settle = () => {
    const p = pull;
    pull = null;
    if (!p) return;
    if (p.at >= ENOUGH && p.row.isConnected) { p.cue.remove(); archive(p.id, M.state.list !== 'archive'); return; }
    const done = () => { p.row.classList.remove('returning', 'pulled'); p.cue.remove(); };
    if (M.reduced()) { p.row.style.transform = ''; done(); return; }
    p.row.classList.add('returning');
    p.cue.classList.add('returning');
    p.row.style.transform = '';
    p.cue.style.width = '0px';
    setTimeout(done, 190);
  };
  const wheel = (e) => {
    const row = e.target.closest('.mac-row[data-id]:not([data-call])');
    if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return;
    e.preventDefault(); // never the browser's own way back
    if (!row || (pull && pull.row !== row)) return;
    if (!pull) {
      if (e.deltaX <= 0) return;
      const back = M.state.list === 'archive';
      const cue = make(`<div class="mac-cue" aria-hidden="true">${K.icon(back ? 'unarchive' : 'archive', { size: 18 })}<span class="t-num">${esc(t(back ? 'conversations.from_archive' : 'conversations.to_archive'))}</span></div>`);
      cue.style.top = `${row.offsetTop}px`;
      cue.style.height = `${row.offsetHeight}px`;
      row.parentElement.append(cue);
      row.classList.add('pulled');
      pull = { row, id: row.dataset.id, at: 0, cue };
    }
    clearTimeout(pull.timer);
    pull.at = Math.max(0, Math.min(MOST, pull.at + e.deltaX));
    pull.row.style.transform = `translate3d(${-pull.at}px, 0, 0)`;
    pull.cue.style.width = `${pull.at}px`;
    pull.cue.classList.toggle('armed', pull.at >= ENOUGH);
    pull.timer = setTimeout(settle, REST);
  };

  /* ---- the keys in the list --------------------------------------------------- */
  let typed = '', last = 0;
  const keys = (e) => {
    const row = e.target.closest('.mac-row');
    if (!row) return;
    const button = e.target.closest('.mac-ib');
    if (e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10')) { e.preventDefault(); F.rowMenu(row); return; }
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    if (button) { if (e.key === 'ArrowLeft') { e.preventDefault(); row.focus(); } if (['Enter', ' ', 'ArrowLeft', 'ArrowRight'].includes(e.key)) return; }
    const rows = [...row.closest('.mac-list').querySelectorAll('.mac-row')];
    const i = rows.indexOf(row);
    const go = (n) => {
      const to = rows[Math.max(0, Math.min(rows.length - 1, n))];
      if (!to) return;
      const key = keyOf(to);
      // Moving opens, at once. In one column that would leave the list, so there it only moves.
      if (!M.narrow && !to.dataset.row && to !== row) openRow(to);
      focusRow(key);
    };
    if (e.key === 'ArrowDown') { e.preventDefault(); go(i + 1); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); go(i - 1); }
    else if (e.key === 'Home') { e.preventDefault(); go(0); }
    else if (e.key === 'End') { e.preventDefault(); go(rows.length - 1); }
    else if (e.key === 'ArrowRight') { const call = row.querySelector(':scope > .mac-ib'); if (call) { e.preventDefault(); call.focus(); } }
    else if (e.key === 'Enter') { e.preventDefault(); if (openRow(row)) { if (composer()) toComposer(); else focusRow(keyOf(row)); } }
    else if (e.key === ' ' && !typed) { e.preventDefault(); if (openRow(row)) focusRow(keyOf(row)); }
    else if (e.key.length === 1) {
      e.preventDefault();
      typed = e.timeStamp - last > 700 ? e.key : typed + e.key;
      last = e.timeStamp;
      const want = V.fold(typed);
      const after = typed.length > 1 ? i : i + 1;
      const hit = [...rows.slice(after), ...rows.slice(0, after)].find((r) => V.fold(r.querySelector('.row-title').textContent).startsWith(want));
      if (hit) go(rows.indexOf(hit));
      setTimeout(() => { if (performance.now() - last >= 700) typed = ''; }, 750);
    }
  };

  /* ---- the sidebar's edge ----------------------------------------------------- */
  const widest = () => Math.max(240, Math.min(360, main().offsetWidth - 320));
  // At once: a width that is being set by hand does not trail behind the hand, and no line wraps twice.
  const setSide = (w) => {
    const win = main();
    const held = win.classList.contains('sizing');
    M.state.side = Math.round(Math.max(240, Math.min(widest(), w)));
    win.classList.add('sizing');
    win.style.setProperty('--side-w', `${M.state.side}px`);
    win.querySelector('.mac-grip')?.setAttribute('aria-valuenow', M.state.side);
    if (!held) { void win.offsetWidth; win.classList.remove('sizing'); }
  };
  const gripDown = (e) => {
    if (e.button !== 0) return;
    e.preventDefault();
    const win = main();
    const left = win.getBoundingClientRect().left;
    const edge = e.clientX - left - win.querySelector('.mac-side').offsetWidth; // where in the 8 px it was taken
    const was = M.state.side; // put back if the drag ends in hiding: it comes back as wide as it was
    win.classList.add('sizing', 'gripping');
    const done = () => { win.classList.remove('sizing', 'gripping'); removeEventListener('pointermove', move); removeEventListener('pointerup', done); removeEventListener('pointercancel', done); };
    const move = (m) => {
      const w = m.clientX - left - edge;
      if (w < 160) { done(); void win.offsetWidth; M.put({ sidebar: false, side: was }, 'lead'); return; }
      setSide(w);
    };
    addEventListener('pointermove', move); addEventListener('pointerup', done); addEventListener('pointercancel', done);
  };
  const gripKey = (e) => {
    const to = e.key === 'ArrowLeft' ? M.state.side - 16 : e.key === 'ArrowRight' ? M.state.side + 16 : e.key === 'Home' ? 240 : e.key === 'End' ? 360 : e.key === 'Enter' ? 280 : null;
    if (to === null || e.metaKey || e.altKey || e.ctrlKey) return;
    e.preventDefault();
    setSide(to);
  };

  /* ---- the sidebar, bound ----------------------------------------------------- */
  const clearSearch = () => { M.put({ find: null }, 'sidebar'); };
  const mount = (el, c) => {
    const box = el.querySelector('.mac-list');
    const frame = el.querySelector('.mac-scroll');
    const line = () => frame.classList.toggle('scrolled', box.scrollTop > 0);
    box.addEventListener('scroll', line, { passive: true });
    queueMicrotask(line); // the kept place is put back after mount

    const field = el.querySelector('.mac-search input');
    field.addEventListener('input', () => M.put({ find: field.value || null }, 'sidebar'));
    field.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape') return;
      e.preventDefault();
      if (M.state.find !== null) clearSearch();
      focusRow(M.state.list === 'calls' ? { call: M.state.callRow ?? 0 } : { id: stopAt() });
    });

    el.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-list]');
      if (tab) { toList(tab.dataset.list); return; }
      const own = e.target.closest('[data-frame]')?.dataset.frame;
      if (own === 'clear') { clearSearch(); root.querySelector('.mac-search input').focus(); return; }
      if (own === 'chats') { const had = e.detail === 0; toList('chats'); if (had) focusRow({ id: stopAt() }); return; }
      const row = e.target.closest('.mac-row');
      if (!row || e.target.closest('.mac-ib') || row.classList.contains('pulled')) return;
      const key = keyOf(row);
      if (!openRow(row)) return;
      // after a click the keys go to the message; with nowhere to type, they stay with the list
      if (composer()) toComposer(); else focusRow(key);
    });
    // a press does not move the keys by itself: the row would flash the list's colour
    el.addEventListener('mousedown', (e) => { if (e.target.closest('.mac-row') && !e.target.closest('button')) e.preventDefault(); });
    el.addEventListener('contextmenu', (e) => {
      const row = e.target.closest('.mac-row');
      if (!row) return;
      e.preventDefault();
      F.rowMenu(row, e.clientX || e.clientY ? { x: e.clientX, y: e.clientY } : undefined);
    });
    el.querySelector('.mac-seg')?.addEventListener('keydown', (e) => {
      if (!['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(e.key) || e.metaKey || e.altKey) return;
      e.preventDefault();
      const to = e.key === 'ArrowLeft' || e.key === 'Home' ? 'chats' : 'calls';
      toList(to);
      root.querySelector(`.mac-seg [data-list="${to}"]`)?.focus();
    });
    box.addEventListener('keydown', keys);
    box.addEventListener('wheel', wheel, { passive: false });
    const grip = el.querySelector('.mac-grip');
    grip.addEventListener('pointerdown', gripDown);
    grip.addEventListener('dblclick', () => setSide(280));
    grip.addEventListener('keydown', gripKey);

    if (M.state.find !== null) M.find?.mount?.(el, c);
  };

  M.part('sidebar', { render: sidebar, mount });

  /* ---- the corner: three buttons, then the sidebar or the way back ------------- */
  const alone = () => M.narrow && !!M.state.chat && M.state.column === 'chat';
  M.part('lead', {
    render() {
      let next = '';
      if (alone()) next = M.button({ icon: 'arrow_back_ios_new', label: t('kit.back'), do: 'back' });
      else if (!M.narrow) next = M.button({ icon: 'mac_sidebar', label: t(M.state.sidebar && !M.squeezed ? 'mac.frame.sidebar_hide' : 'mac.frame.sidebar_show'), do: 'toggle-sidebar' });
      return M.lights() + next;
    },
  });

  document.addEventListener('conversations:changed', () => { if (main()) M.paint('sidebar'); });

  /* ---- the edges of the window -------------------------------------------------- */
  const EDGES = ['n', 's', 'e', 'w', 'nw', 'ne', 'sw', 'se'];
  const resize = (e) => {
    const edge = e.target.dataset.edge;
    const win = main();
    if (e.button !== 0 || !edge) return;
    e.preventDefault();
    const from = M.size(), at = { x: e.clientX, y: e.clientY };
    const desk = root.querySelector('.mac-desk');
    win.classList.add('sizing');
    const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
    const move = (m) => {
      const dx = m.clientX - at.x, dy = m.clientY - at.y;
      let { x, y, w, h } = from;
      if (edge.includes('e')) w = clamp(from.w + dx, 380, desk.clientWidth - 16);
      if (edge.includes('w')) { w = clamp(from.w - dx, 380, Math.min(desk.clientWidth - 16, from.x + from.w)); x = from.x + from.w - w; }
      if (edge.includes('s')) h = clamp(from.h + dy, 480, desk.clientHeight - y);
      if (edge.includes('n')) { h = clamp(from.h - dy, 480, Math.min(desk.clientHeight - 40, from.y + from.h - 24)); y = from.y + from.h - h; }
      M.place('main', { x, y, w, h });
    };
    const done = () => { win.classList.remove('sizing'); removeEventListener('pointermove', move); removeEventListener('pointerup', done); removeEventListener('pointercancel', done); };
    addEventListener('pointermove', move); addEventListener('pointerup', done); addEventListener('pointercancel', done);
  };
  document.addEventListener('mac:painted', () => {
    const win = main();
    if (!win || win.querySelector(':scope > .mac-edges')) return;
    const box = make(`<div class="mac-edges" aria-hidden="true">${EDGES.map((d) => `<div class="mac-edge ${d}" data-edge="${d}"></div>`).join('')}</div>`);
    box.addEventListener('pointerdown', resize);
    win.append(box);
  });

  /* ---- close, minimise, fill the screen ----------------------------------------- */
  // While there is no window to be seen, one button with words brings it back. After signing out it
  // brings back the window for signing in, never the chats; while that window stands, there is no button.
  let out = false;
  const comeBack = () => {
    if (M.node('sign-in')) M.front('sign-in');
    else if (main()) { restore(); M.front('main'); }
    else if (out && M.aux?.signIn) M.aux.signIn();
    else M.open('main');
  };
  const offer = () => {
    const desk = root.querySelector('.mac-desk');
    if (!desk) return;
    if (M.node('sign-in')) out = true; else if (main()) out = false;
    let b = desk.querySelector(':scope > .mac-reopen');
    const want = (!main() || hidden()) && !M.node('sign-in');
    if (!want) { b?.remove(); return; }
    if (!b) {
      b = make('<button type="button" class="mac-reopen mac-glass t-row"></button>');
      b.addEventListener('click', () => M.run('show-main'));
      desk.append(b);
    }
    b.textContent = t('mac.frame.open');
  };
  const away = 'translateY(40px) scale(.9)';
  const nextWindow = () => [...root.querySelectorAll('.mac-window:not(.minimized)')].sort((a, b) => a.style.zIndex - b.style.zIndex).pop()?.dataset.window ?? null;

  const minimize = (quick = false) => {
    const win = main();
    if (!win || hidden()) return;
    M.shut(true);
    const done = () => {
      win.classList.add('minimized');
      for (const a of win.getAnimations()) if (a.id === 'mac-min') a.cancel();
      M.front(nextWindow());
      offer();
      root.querySelector('.mac-reopen')?.focus({ preventScroll: true });
    };
    if (quick || M.reduced()) { done(); return; }
    win.animate([{ transform: 'none' }, { transform: away }], { duration: 180, easing: 'cubic-bezier(.215, .61, .355, 1)', fill: 'forwards', id: 'mac-min' }).finished.then(done, () => {});
  };
  const restore = () => {
    const win = main();
    if (!win || !hidden()) return;
    win.classList.remove('minimized');
    if (!M.reduced()) win.animate([{ transform: away }, { transform: 'none' }], { duration: 180, easing: 'cubic-bezier(.215, .61, .355, 1)' });
    offer();
  };

  let before = null; // where the window was before it filled the screen
  const full = () => !!main()?.classList.contains('full');
  const fill = () => {
    const win = main();
    if (!win || hidden()) return;
    M.shut(true);
    const desk = root.querySelector('.mac-desk');
    const was = full();
    const to = was && before ? before : { x: 0, y: 24, w: desk.clientWidth, h: desk.clientHeight - 24 };
    if (!was) before = M.size();
    if (!M.reduced()) { win.classList.add('zooming'); void win.offsetWidth; }
    win.classList.toggle('full', !was);
    Object.assign(win.style, { left: `${to.x}px`, top: `${to.y}px`, width: `${to.w}px`, height: `${to.h}px` });
    // one column or two is decided by the size it ends at
    const end = () => { win.classList.remove('zooming'); M.reflow(); };
    if (M.reduced()) end(); else setTimeout(end, 280);
  };

  document.addEventListener('mac:light', (e) => {
    if (e.detail.id !== 'main') return;
    if (e.detail.act === 'minimize') minimize(); else fill();
  });
  document.addEventListener('mac:front', (e) => { if (e.detail === 'main') restore(); offer(); });
  document.addEventListener('mac:closed', (e) => { offer(); if (e.detail === 'main') root.querySelector('.mac-reopen')?.focus({ preventScroll: true }); });
  document.addEventListener('mac:scene', () => { before = null; out = false; offer(); });
  document.addEventListener('sakina:set', offer);
  addEventListener('resize', () => {
    const desk = root.querySelector('.mac-desk');
    if (full()) { Object.assign(main().style, { width: `${desk.clientWidth}px`, height: `${desk.clientHeight - 24}px` }); M.reflow(); }
  });

  /* ---- commands ------------------------------------------------------------------ */
  const inMain = () => !!main() && !hidden() && M.state.front === 'main';
  // the row that has the keyboard, else the open chat
  const at = () => document.activeElement?.closest?.('.mac-list .mac-row[data-id]')?.dataset.id ?? M.state.chat;
  const chatNow = () => (inMain() && at() ? V.chat(at()) : null);
  const entity = () => (at() ? W.get(at()) : null);
  const cmd = (id, menu, group, label, combo, run, more) => M.command({ id, menu, group, label, keys: combo, run, ...more });

  const step = (by) => {
    const chats = shownChats();
    const i = chats.findIndex((x) => x.id === M.state.chat);
    const to = chats[i < 0 ? (by > 0 ? 0 : chats.length - 1) : (i + by + chats.length) % chats.length];
    if (!to) return;
    const had = !!document.activeElement?.closest?.('.mac-list');
    M.openChat(to.id);
    if (had) focusRow({ id: to.id }); else reveal(rowOf({ id: to.id }));
  };
  // Only the corner is drawn again, so that the pane slides. The keys stay where a person can see them.
  const toggleSidebar = () => {
    const held = document.activeElement;
    const onButton = !!held?.closest?.('.mac-lead');
    const inPane = !!held?.closest?.('.mac-side');
    if (M.squeezed) M.put({ sidebar: true, inspector: false }, 'lead', 'toolbar');
    else M.put({ sidebar: !M.state.sidebar }, 'lead');
    if (onButton) root.querySelector('.mac-lead [data-do="toggle-sidebar"]')?.focus({ preventScroll: true });
    else if (inPane && !M.state.sidebar) toComposer();
  };
  const back = () => {
    if (M.state.inspector) { M.put({ inspector: false, who: null }, 'lead', 'toolbar'); return; }
    M.put({ column: 'list', find: null, here: null }, 'lead', 'sidebar', 'toolbar');
    focusRow(M.state.list === 'calls' ? { call: M.state.callRow ?? 0 } : { id: stopAt() });
  };

  cmd('search', 'edit', 3, 'kit.search', 'Alt+Cmd+F', () => {
    if (M.narrow) M.put({ column: 'list', inspector: false }, 'lead', 'sidebar', 'toolbar');
    else if (!M.state.sidebar || M.squeezed) toggleSidebar();
    const field = root.querySelector('.mac-search input');
    field?.focus({ preventScroll: true });
    field?.select();
  }, { enabled: inMain });
  // By key or from the menu: if the keys were in the list, they are in the new one.
  const show = (name) => {
    const had = !!document.activeElement?.closest?.('.mac-list, .mac-sub');
    toList(name);
    if (had) focusRow(name === 'calls' ? { call: M.state.callRow ?? 0 } : { id: stopAt() });
  };
  cmd('list-chats', 'view', 1, 'kit.tab.chats', 'Cmd+1', () => show('chats'), { enabled: inMain, checked: () => M.state.list === 'chats' });
  cmd('list-calls', 'view', 1, 'kit.tab.calls', 'Cmd+2', () => show('calls'), { enabled: inMain, checked: () => M.state.list === 'calls' });
  cmd('list-archive', 'view', 1, 'conversations.archive', 'Cmd+3', () => show('archive'), { enabled: inMain, checked: () => M.state.list === 'archive' });
  cmd('toggle-sidebar', 'view', 2, () => (M.state.sidebar && !M.squeezed ? 'mac.frame.sidebar_hide' : 'mac.frame.sidebar_show'), 'Ctrl+Cmd+S', toggleSidebar, { enabled: () => inMain() && !M.narrow });
  cmd('toggle-details', 'view', 2, () => (M.state.inspector ? 'mac.frame.details_hide' : 'mac.frame.details_show'), 'Alt+Cmd+I', () => {
    // while it closes it keeps what it shows, so that it slides out whole
    if (M.state.inspector) M.put({ inspector: false, who: null }, 'lead', 'toolbar');
    else M.put({ inspector: true }, 'lead', 'toolbar', 'inspector');
  }, { enabled: () => inMain() && !!M.state.chat });
  cmd('full-screen', 'view', 4, () => (full() ? 'mac.frame.full_leave' : 'mac.window.zoom'), 'Ctrl+Cmd+F', fill, { enabled: inMain });

  cmd('next-chat', 'chat', 1, 'mac.frame.next', 'Alt+Cmd+Down', () => step(1), { enabled: () => inMain() && shownChats().length > 0 });
  cmd('previous-chat', 'chat', 1, 'mac.frame.previous', 'Alt+Cmd+Up', () => step(-1), { enabled: () => inMain() && shownChats().length > 0 });
  cmd('mark-read', 'chat', 2, 'conversations.mark_read', 'Shift+Cmd+U', () => change(at(), { unread: 0 }), { enabled: () => chatNow()?.unread > 0 });
  cmd('mute', 'chat', 2, () => (chatNow()?.muted ? 'conversations.unmute' : 'conversations.mute'), undefined, () => change(at(), { muted: !V.chat(at()).muted }), { enabled: () => !!chatNow() && entity().kind !== 'saved' });
  cmd('pin', 'chat', 2, () => (chatNow()?.pinned ? 'conversations.unpin' : 'conversations.pin'), undefined, () => change(at(), { pinned: !V.chat(at()).pinned }), { enabled: () => !!chatNow() && !chatNow().archived });
  cmd('archive-chat', 'chat', 3, () => (chatNow()?.archived ? 'conversations.from_archive' : 'conversations.to_archive'), undefined, () => archive(at(), !V.chat(at()).archived), { enabled: () => !!chatNow() });
  cmd('delete-chat', 'chat', 3, () => (entity() && entity().kind !== 'saved' ? leaveKey(entity()) : 'conversations.delete_chat'), undefined, () => ask(at()), { enabled: () => !!chatNow() && entity().kind !== 'saved' });
  cmd('back', 'view', 2, 'kit.back', 'Cmd+[', back, { enabled: () => inMain() && M.narrow && (M.state.inspector || alone()) });

  cmd('close-window', 'file', 2, 'mac.window.close', 'Cmd+W', () => M.close(M.state.front), { enabled: () => !!M.state.front });
  cmd('minimize', 'window', 1, 'mac.window.minimize', 'Cmd+M', () => minimize(), { enabled: inMain });
  cmd('zoom', 'window', 1, 'mac.frame.zoom', undefined, fill, { enabled: inMain });
  cmd('show-main', 'window', 2, 'mac.frame.show_main', undefined, comeBack, { checked: () => M.state.front === 'main' });
  cmd('hide', 'sakina', 3, 'mac.frame.hide', 'Cmd+H', () => {
    for (const n of root.querySelectorAll('.mac-window:not([data-window="main"])')) M.close(n.dataset.window);
    minimize(true);
  });
  cmd('quit', 'sakina', 4, 'mac.frame.quit', 'Cmd+Q', () => {
    for (const n of root.querySelectorAll('.mac-window')) M.close(n.dataset.window);
  });

  /* ---- the strip under the screen --------------------------------------------- */
  const PICKS = {
    theme: { label: 'you.theme', options: [['night', 'mac.frame.theme.night'], ['day', 'mac.frame.theme.day']] },
    lang: { label: 'mac.frame.pick.lang', options: [['ru', 'mac.frame.lang.ru'], ['tg', 'mac.frame.lang.tg'], ['en', 'mac.frame.lang.en']] },
    colors: { label: 'mac.frame.pick.colors', options: ['', 'firuza', 'anor', 'zardolu', 'lojvard'].map((v) => [v, `mac.frame.colors.${v || 'black'}`]) },
    glass: { label: 'mac.frame.pick.glass', options: ['clear', 'regular', 'tinted', 'solid'].map((v) => [v, `mac.frame.glass.${v}`]) },
    desk: { label: 'mac.frame.pick.desk', options: ['lake', 'light', 'dark'].map((v) => [v, `mac.frame.desk.${v}`]) },
  };
  const select = (name, label, options, value) => `<select name="${name}" aria-label="${esc(label)}">${options.map(([v, words]) => `<option value="${esc(v)}"${v === value ? ' selected' : ''}>${esc(words)}</option>`).join('')}</select>`;
  const picks = () => Object.entries(PICKS).map(([name, p]) => select(name, t(p.label), p.options.map(([v, key]) => [v, t(key)]), M.look[name])).join('');
  const picked = (e) => {
    const s = e.target.closest('select');
    if (!s) return;
    if (s.name === 'scene') { M.visit(s.value); return; }
    M.shut(true);
    M.set({ [s.name]: s.value });
  };
  M.part('bench', {
    render() {
      const scenes = [...M.scenes.values()].map((x) => [x.id, t(x.name)]);
      return `<p class="mac-note">${esc(t('mac.frame.note'))}</p><div class="mac-picks">${select('scene', t('mac.frame.pick.scene'), scenes, M.now ?? 'main')}<div class="mac-looks">${picks()}</div>`
        + `<button type="button" class="mac-more" aria-haspopup="dialog">${esc(t('mac.frame.pick.view'))}</button></div>`;
    },
    mount(el) {
      el.addEventListener('change', picked);
      el.querySelector('.mac-more').addEventListener('click', (e) => {
        const more = e.currentTarget;
        M.popover(more, { w: 240, name: t('mac.frame.pick.view'), html: `<div class="mac-popped">${picks()}</div>`, mount: (p) => p.addEventListener('change', (ev) => { picked(ev); root.querySelector('.mac-bench .mac-more')?.focus(); }) });
      });
    },
  });
  // The strip is drawn before the scene's id is known to it: put the choice right.
  document.addEventListener('mac:scene', (e) => {
    const s = root.querySelector('.mac-bench select[name=scene]');
    if (s) s.value = e.detail; else M.paint('bench');
  });
})();
