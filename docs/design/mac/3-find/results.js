// The results of the sidebar's search: M.find.list and M.find.mount. The field above them belongs
// to the frame. Matching reads only what is on the computer.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const M = S.mac;
  const F = (M.find ??= {});

  /* ---- shared by the four parts of this package --------------------------- */
  const V = () => S.conversations;
  const clean = (s) => String(s ?? '').normalize('NFC').replace(/\s+/g, ' ');
  /** ҷ is found by ч, and so on: half of our people type Tajik on a Russian keyboard. */
  const fold = (s) => V().fold(clean(s));
  F.fold = fold;
  F.clean = clean;
  /** The words escaped, and the part that was typed in semibold ink. `f` is already folded. */
  const bold = (text, f) => {
    const line = clean(text);
    const at = f ? fold(line).indexOf(f) : -1;
    return at < 0 ? esc(line) : `${esc(line.slice(0, at))}<b class="mac-find-b">${esc(line.slice(at, at + f.length))}</b>${esc(line.slice(at + f.length))}`;
  };
  F.bold = bold;
  F.name = (c, id) => V().name(c, id);
  F.night = (p) => V().night(p, W.now);
  /** Who is here, and their clock: by night the clock comes first. `always` gives the clock by day too. */
  F.presence = (p, offline, always) => {
    const night = F.night(p);
    const seen = offline ? '' : K.seen(p);
    const clock = always || night ? K.clock(p) : '';
    return (night ? [clock, seen] : [seen, clock]).filter(Boolean).join(', ');
  };
  /** Puts the keys in the field for writing, where the chat has one. */
  F.write = () => M.root.querySelector('.mac-window[data-window="main"] .mac-compose textarea')?.focus({ preventScroll: true });

  /* ---- what matches -------------------------------------------------------- */
  // Smaller is newer. The sample world names days, not dates.
  const RECENT = { today: 0, yesterday: 1, mon: 2, sun: 3, sat: 4, fri: 5, thu: 6, wed: 7, tue: 8 };
  const dayOf = (list, i) => {
    let day = 'today';
    for (let n = i; n >= 0; n--) if (list[n].day) { day = list[n].day; break; }
    if (day in RECENT) return RECENT[day];
    const [d, m] = day.split('.').map(Number);
    return 2000 - (m * 100 + d);
  };
  const lineOf = (m) => clean(m.text || m.file?.name || '');
  F.lineOf = lineOf;

  const chatsFound = (c, f, q) => {
    const everyone = [...new Set([...W.chats.map((x) => x.id), ...S.people.known().map((p) => p.id)])].filter((id) => id !== 'me' && W.get(id));
    const handle = f.replace(/^@/, '');
    return everyone.filter((id) => {
      const name = F.name(c, id);
      return fold(name).includes(f) || S.people.matches(name, q) || (handle && fold(W.get(id).handle).includes(handle));
    });
  };
  const messagesFound = (f) => {
    const found = [];
    for (const { id: chat } of W.chats) {
      const list = W.messages[chat] ?? [];
      if (!W.get(chat)) continue;
      list.forEach((m, i) => {
        if (!m.from || m.gone) return;
        const line = lineOf(m);
        const at = fold(line).indexOf(f);
        if (at >= 0) found.push({ chat, i, m, line, at, day: dayOf(list, i) });
      });
    }
    return found.sort((a, b) => a.day - b.day || b.m.time.localeCompare(a.m.time));
  };

  /* ---- rows ---------------------------------------------------------------- */
  // The row that was opened stays marked: a chat, or one message of it.
  const picked = (c, chat, at) => {
    const found = c.state.found?.chat === c.state.chat ? c.state.found.at : undefined;
    return c.state.chat === chat && (at === undefined ? found === undefined : found === at) ? ' aria-current="true"' : '';
  };

  const chatRow = (c, id, f) => {
    const e = W.get(id);
    const handle = f.replace(/^@/, '');
    const name = F.name(c, id);
    // Under the name only what helps to choose: a room's size, or the @name that was matched.
    const sub = e.kind === 'group' || e.kind === 'channel' ? esc(S.people.size(e))
      : handle && e.handle && fold(e.handle).includes(handle) && !fold(name).includes(f) ? `@${bold(e.handle, handle)}` : '';
    return `<button type="button" class="mac-find-row" data-chat="${esc(id)}"${picked(c, id)}>${K.avatar(e, { size: 32 })}<span class="mac-find-text"><span class="t-body mac-find-name">${bold(name, f)}</span>${sub ? `<span class="t-sub ink-2">${sub}</span>` : ''}</span></button>`;
  };

  // A line that is too long for 280 begins a word or two before what was found.
  const cut = (line, at, free) => {
    if (at <= free) return 0;
    const early = Math.max(0, at - free);
    return line.slice(early, at).includes(' ') ? line.indexOf(' ', early) + 1 : at;
  };
  const messageRow = (c, { chat, i, m, line, at }, f) => {
    const e = W.get(chat);
    const who = e.kind === 'group' ? (m.from === 'me' ? t('conversations.you') : W.get(m.from)?.name.split(' ')[0]) : m.from === 'me' && e.kind !== 'saved' ? t('conversations.you') : '';
    const from = cut(line, at, Math.max(4, 16 - (who ? who.length : 0)));
    const preview = V().preview(c, m);
    const sub = `${from ? '…' : ''}${bold(line.slice(from), f)}`;
    return `<button type="button" class="mac-find-row message" data-chat="${esc(chat)}" data-at="${i}"${picked(c, chat, i)}>${K.avatar(e, { size: 32 })}<span class="mac-find-text">`
      + `<span class="mac-find-top-line"><span class="t-body mac-find-name strong">${esc(F.name(c, chat))}</span><span class="t-num ink-2">${esc(V().when(c, chat, i))}</span></span>`
      + `<span class="t-sub ink-2 mac-find-line" data-may-cut data-from="${from}" data-hit="${at}">${who ? `<span class="who">${esc(who)}: </span>` : ''}${preview.icon ? K.icon(preview.icon, { size: 14 }) : ''}${sub}</span></span></button>`;
  };

  const group = (title, rows) => (rows.length ? `<h2 class="mac-find-h t-label ink-2">${esc(title)}</h2>${rows.join('')}` : '');

  F.list = (c) => {
    const q = clean(c.state.find).trim();
    const f = fold(q);
    let body = '';
    if (!f) {
      const recent = c.state.empty ? [] : W.chats.filter((x) => !x.archived && W.get(x.id)).slice(0, 5);
      body = group(t('conversations.recent'), recent.map((x) => chatRow(c, x.id, '')));
    } else {
      const chats = c.state.empty ? [] : chatsFound(c, f, q);
      const messages = c.state.empty ? [] : messagesFound(f);
      body = group(t('conversations.people_chats'), chats.map((id) => chatRow(c, id, f)))
        + group(t('conversations.messages'), messages.map((x) => messageRow(c, x, f)));
      if (!body) {
        body = `<div class="mac-find-none"><h2 class="t-title">${esc(t('conversations.none_title', { q }))}</h2><p class="t-body ink-2">${esc(t('mac.find.none_body'))}</p><button type="button" class="btn filled t-row" data-act="mac-find-person"><span>${esc(t('conversations.find_person'))}</span></button></div>`;
      }
    }
    const offline = c.state.offline ? `<p class="mac-find-offline t-sub ink-2">${K.icon('cloud_off', { size: 16 })}<span>${esc(t('mac.find.offline'))}</span></p>` : '';
    return `<div class="mac-find-list" role="group" aria-label="${esc(t('mac.find.results'))}">${offline}${body}</div>`;
  };

  /* ---- behaviour ------------------------------------------------------------ */
  const openRow = (row) => {
    const at = row.dataset.at === undefined ? null : Number(row.dataset.at);
    if (M.narrow) M.state.inspector = false; // in one column the details would lie over what was asked for
    M.state.found = at === null ? null : { chat: row.dataset.chat, at };
    M.openChat(row.dataset.chat, { at });
    if (M.narrow) F.write(); // the list is gone, and the keys with it
  };

  F.mount = (el) => {
    el.addEventListener('click', (e) => {
      const row = e.target.closest('.mac-find-row[data-chat]');
      if (row) openRow(row);
    });
    K.on(el, { 'mac-find-person': (e, button) => F.newMessage?.(clean(M.state.find).trim(), button) });
    // The found word is always in sight, at any text size.
    requestAnimationFrame(() => {
      for (const line of el.querySelectorAll('.mac-find-line')) {
        const b = line.querySelector('b');
        if (!b || !line.clientWidth) continue;
        const room = line.getBoundingClientRect().right - 12;
        if (b.getBoundingClientRect().right <= room) continue;
        const who = line.querySelector('.who');
        const icon = line.querySelector('.icon');
        while (b.previousSibling && b.previousSibling !== who && b.previousSibling !== icon) b.previousSibling.remove();
        b.before('…');
        if (b.getBoundingClientRect().right > room) who?.remove();
      }
    });
  };

  // The frame's field and the rows are one run of keys: Down goes into the results, Up comes back,
  // Enter opens the chosen one or the first. Esc is the frame's.
  M.root.addEventListener('keydown', (e) => {
    if (typeof M.state.find !== 'string' || e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey) return;
    const side = e.target.closest('[data-part="sidebar"]');
    if (!side) return;
    const rows = [...side.querySelectorAll('.mac-find-row[data-chat]')];
    const at = rows.indexOf(e.target);
    const field = side.querySelector('input');
    const typing = e.target === field;
    if (!typing && at < 0) return;
    const to = (n) => { e.preventDefault(); rows[n]?.focus(); rows[n]?.scrollIntoView({ block: 'nearest' }); };
    if (e.key === 'ArrowDown') to(typing ? 0 : Math.min(rows.length - 1, at + 1));
    else if (e.key === 'ArrowUp' && !typing) {
      if (at > 0) to(at - 1);
      else { e.preventDefault(); field?.focus(); field?.setSelectionRange?.(field.value.length, field.value.length); }
    } else if (e.key === 'Enter' && typing && !e.isComposing) { e.preventDefault(); if (rows[0]) openRow(rows[0]); }
    else if (e.key === 'Escape') { // on a row Esc does what it does in the field: the chats come back
      e.preventDefault();
      M.put({ find: null }, 'sidebar');
      M.root.querySelector('.mac-window[data-window="main"] .mac-list .mac-row[tabindex="0"]')?.focus({ preventScroll: true });
    }
    else if (!typing && e.key.length === 1 && e.key !== ' ') field?.focus(); // more letters go to the field
  });
})();
