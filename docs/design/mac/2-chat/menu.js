// What the right button, More, the menu key and the menu bar do to a message: the menu, delete,
// forward, and the commands.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const C = (M.chat = M.chat ?? {});
  const words = () => ({ t, kit: K });

  /* ---- again, or now -------------------------------------------------------- */
  C.retry = (n) => {
    const id = M.state.chat;
    if (C.message(id, n)?.state !== 'failed' || !C.can(id)) return;
    V.set(id, n, { state: 'sending', step: undefined, done: undefined, offline: M.state.offline || undefined });
    C.deliver(id, n);
  };
  C.now = (n) => {
    const id = M.state.chat;
    if (!C.message(id, n)?.later) return;
    V.set(id, n, { later: undefined, offline: M.state.offline || undefined });
    C.deliver(id, n);
  };

  /* ---- delete ---------------------------------------------------------------- */
  const gone = (id, n) => {
    C.forget(id, n);
    V.set(id, n, { gone: true });
    C.fill();
    M.say(t('conversations.message_deleted'), {
      undo: () => {
        V.set(id, n, { gone: false });
        const m = W.messages[id][n];
        if (m.from === 'me' && m.state === 'sending' && !m.later) C.deliver(id, n);
        C.focusField(); // the button that was pressed is gone with its line
      },
    });
    C.focusField();
  };
  C.remove = (n) => {
    const id = M.state.chat, m = C.message(id, n);
    if (!m) return;
    const own = m.from === 'me', e = W.get(id);
    // Nobody has it yet, so it goes at once and can come back.
    if (own && (m.state === 'sending' || m.state === 'failed')) { gone(id, n); return; }
    const both = own && e.kind !== 'saved';
    const label = t(e.kind === 'person' ? 'conversations.delete_both' : 'conversations.delete_all');
    M.sheet('main', {
      title: t('conversations.delete_q'),
      body: t(own && !both ? 'conversations.delete_mine_body' : 'conversations.delete_theirs_body'),
      w: 380,
      html: both ? `<label class="m2-check t-body"><span class="mark-box"><input type="checkbox" class="check">${K.icon('check', { size: 14 })}</span><span>${esc(label)}</span></label>` : '',
      mount: (sheet) => {
        sheet.classList.add('m2-delete');
        // At both ends, or only on my own devices. Undo is offered after either, so neither is called final.
        const box = sheet.querySelector('.check');
        box?.addEventListener('change', () => { sheet.querySelector('.mac-sheet-body').textContent = t(box.checked ? 'mac.chat.delete_all_body' : 'conversations.delete_theirs_body'); });
      },
      actions: [
        { label: t('kit.cancel'), kind: 'plain', focus: true },
        { label: t('conversations.delete'), kind: 'danger', run: () => { setTimeout(() => gone(id, n)); } },
      ],
    });
  };

  /* ---- forward ---------------------------------------------------------------- */
  C.forward = (n) => {
    const from = M.state.chat, m = C.message(from, n);
    if (!m) return;
    const ids = [...new Set(['saved', ...W.chats.filter((x) => !x.removed).map((x) => x.id)])].filter((id) => C.can(id));
    const picked = new Set();
    const send = () => {
      const { text, photo, voice, file, sample } = m;
      for (const id of ids.filter((x) => picked.has(x))) {
        C.say(id, { text, photo, voice, file, sample, fwd: m.fwd ?? (m.from === 'me' && id === 'saved' ? undefined : m.from) }, { still: true });
      }
      M.say(t('conversations.forwarded'));
    };
    const rows = ids.map((id) => `<label class="m2-pick" data-find="${esc(V.fold(V.name(words(), id)))}">${K.avatar(W.get(id), { size: 32 })}<span class="t-row m2-pick-name" data-may-cut>${esc(V.name(words(), id))}</span><span class="mark-box"><input type="checkbox" class="check" value="${esc(id)}">${K.icon('check', { size: 14 })}</span></label>`).join('');
    M.sheet('main', {
      title: t('conversations.forward'),
      w: 360,
      html: `<div class="field search m2-find"><div class="field-box">${K.icon('search', { size: 16 })}<input class="t-body" type="search" autofocus placeholder="${esc(t('conversations.to_whom'))}" aria-label="${esc(t('conversations.to_whom'))}"></div></div><div class="m2-picks" role="group" aria-label="${esc(t('conversations.to_whom'))}">${rows}</div>`,
      mount: (sheet) => {
        sheet.classList.add('m2-forward');
        const search = sheet.querySelector('input[type=search]');
        const go = sheet.querySelector('.mac-sheet-actions .filled');
        const shown = () => [...sheet.querySelectorAll('.m2-pick:not([hidden]) input')];
        go.disabled = true;
        sheet.addEventListener('change', (e) => {
          if (e.target.type !== 'checkbox') return;
          if (e.target.checked) picked.add(e.target.value); else picked.delete(e.target.value);
          go.disabled = !picked.size;
        });
        search.addEventListener('input', () => {
          const q = V.fold(search.value.trim());
          for (const row of sheet.querySelectorAll('.m2-pick')) row.hidden = !row.dataset.find.includes(q);
        });
        sheet.addEventListener('keydown', (e) => {
          const all = shown(), i = all.indexOf(e.target);
          if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
            if (e.target !== search && i < 0) return;
            e.preventDefault();
            (e.key === 'ArrowUp' && i === 0 ? search : all[e.target === search ? 0 : Math.min(all.length - 1, i + (e.key === 'ArrowDown' ? 1 : -1))])?.focus();
          } else if (e.key === 'Enter' && !e.repeat && (e.target === search || i >= 0)) {
            e.preventDefault();
            // Enter sends what is ticked; with nothing ticked it ticks the one at hand.
            if (picked.size && (i < 0 || e.target.checked)) go.click();
            else (i < 0 ? all[0] : e.target)?.click();
          }
        });
      },
      actions: [
        { label: t('kit.cancel'), kind: 'plain' },
        { label: t('conversations.forward'), kind: 'filled', run: () => { if (!picked.size) return false; setTimeout(send); return true; } },
      ],
    });
  };

  /* ---- the menu --------------------------------------------------------------- */
  let shown = null; // { el, n }
  C.menuFor = () => (shown?.el.isConnected ? shown.n : null);
  C.menu = (n, at) => {
    const id = M.state.chat, m = C.message(id, n);
    if (!m) return;
    const own = m.from === 'me', can = C.can(id), e = W.get(id);
    const selected = C.selection(n);
    const text = selected || m.text;
    const groups = [
      [
        can && own && m.state === 'failed' && { label: t('kit.retry'), run: () => C.retry(n) },
        own && m.state === 'sending' && m.later && { label: t('conversations.send_now'), run: () => C.now(n) },
      ],
      [
        can && { label: t('kit.reply'), run: () => C.reply(n) },
        text && { label: t('conversations.copy'), run: () => C.copy(text) },
        { label: t('conversations.forward'), run: () => C.forward(n) },
      ],
      [can && own && m.text && { label: t('conversations.edit'), run: () => C.edit(n) }],
      [e.kind !== 'channel' && { label: t('conversations.delete'), danger: true, run: () => C.remove(n) }],
    ].map((g) => g.filter(Boolean)).filter((g) => g.length);
    const el = M.menu(at, groups.flatMap((g, i) => (i ? ['-', ...g] : g)), { name: V.name(words(), m.from) });
    shown = { el, n };
  };

  /* ---- commands ---------------------------------------------------------------- */
  // The message that has the ring or the menu; else my last one, or the last one.
  let ring = null;
  document.addEventListener('focusin', (e) => {
    const msg = e.target.matches?.('.m2-col .bubble') ? e.target.closest('.msg') : null;
    if (msg) ring = msg.dataset.msg;
    else if (!e.target.closest?.('.mac-menu, .mac-menubar, .mac-over')) ring = null;
  });
  const fits = {
    reply: (id) => C.can(id),
    edit: (id, m) => C.can(id) && m.from === 'me' && !!m.text,
    copy: (id, m) => !!m.text,
    forward: () => true,
    delete: (id) => W.get(id).kind !== 'channel',
  };
  const open = () => (M.state.front === 'main' && M.state.chat && W.get(M.state.chat) && !(M.narrow && M.state.column === 'list') ? M.state.chat : null);
  const target = (kind) => {
    const id = open();
    if (!id) return null;
    const ok = (n) => { const m = C.message(id, n); return !!m && fits[kind](id, m); };
    let at = C.menuFor();
    if (at === null && ring?.startsWith(`${id}-`)) at = Number(ring.slice(id.length + 1));
    if (at !== null && C.message(id, at)) return ok(at) ? at : null;
    const all = (W.messages[id] ?? []).map((m, n) => n).filter((n) => C.message(id, n));
    if (kind === 'edit' || kind === 'delete') {
      const mine = all.findLast((n) => C.message(id, n).from === 'me' && ok(n));
      if (mine !== undefined || kind === 'edit') return mine ?? null;
    }
    return all.findLast(ok) ?? null;
  };
  const writable = () => { const id = open(); return !!id && C.can(id); };
  M.command({ id: 'attach', menu: 'file', group: 2, label: 'kit.attach', keys: 'Cmd+O', run: () => C.attach(), enabled: writable });
  const about = (command, kind, label, keys, group, run) => M.command({
    id: command, menu: 'message', group, label, keys,
    enabled: () => target(kind) !== null,
    run: () => { const n = target(kind); if (n !== null) run(n); },
  });
  about('reply', 'reply', 'kit.reply', 'Cmd+R', 1, (n) => C.reply(n));
  about('edit-message', 'edit', 'conversations.edit', undefined, 1, (n) => C.edit(n));
  about('copy-message', 'copy', 'conversations.copy', undefined, 1, (n) => C.copy(C.selection(n) || C.message(M.state.chat, n).text));
  about('forward', 'forward', 'conversations.forward', undefined, 1, (n) => C.forward(n));
  M.command({ id: 'record', menu: 'message', group: 2, label: 'kit.record', run: () => C.record(), enabled: () => writable() && !C.view(M.state.chat).rec && C.view(M.state.chat).editing === null });
  about('delete-message', 'delete', 'conversations.delete', 'Cmd+Backspace', 3, (n) => C.remove(n));
})();
