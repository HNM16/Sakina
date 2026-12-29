// The keyboard: one listener for the shortcuts of every command, F6 from pane to pane, the commands
// of the Edit menu, the next window and the list of shortcuts.
(() => {
  const S = window.Sakina;
  const { t, esc } = S;
  const M = S.mac;
  const Y = (M.keyboard = {});

  // On a Mac ⌘; anywhere else Ctrl stands in its place.
  Y.mac = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);
  const command = (e) => (Y.mac ? e.metaKey : e.ctrlKey);

  /* ---- which key is which --------------------------------------------------- */
  // By the place of the key (e.code), never by what it types: with a Russian or a Tajik layout on,
  // the key of N types «т», and ⌘N must still be ⌘N.
  const CODES = { Comma: 'Comma', ',': 'Comma', Period: 'Period', '.': 'Period', Slash: 'Slash', '/': 'Slash', Plus: 'Equal', '+': 'Equal', '=': 'Equal', Minus: 'Minus', '-': 'Minus', '−': 'Minus', '[': 'BracketLeft', ']': 'BracketRight', '`': 'Backquote', Backspace: 'Backspace', Enter: 'Enter', Esc: 'Escape', Up: 'ArrowUp', Down: 'ArrowDown', Left: 'ArrowLeft', Right: 'ArrowRight', Space: 'Space' };
  const codeOf = (k) => (/^[A-Z]$/i.test(k) ? `Key${k.toUpperCase()}` : /^\d$/.test(k) ? `Digit${k}` : CODES[k] ?? k);
  /** 'Shift+Cmd+G' -> what has to be down for it. */
  Y.wants = (keys, mac = Y.mac) => {
    const parts = keys.replace(/\+\+$/, '+Plus').split('+');
    const code = codeOf(parts.pop());
    const has = (m) => parts.includes(m);
    if (mac) return { code, meta: has('Cmd'), ctrl: has('Ctrl'), alt: has('Alt'), shift: has('Shift') };
    // ⌃⌘ has no Ctrl to spare elsewhere.
    const both = has('Cmd') && has('Ctrl');
    return { code, meta: false, ctrl: has('Cmd') || has('Ctrl'), alt: both || has('Alt'), shift: both || has('Shift') };
  };
  const match = (e, keys) => {
    const w = Y.wants(keys);
    const plus = w.code === 'Equal'; // ⌘+ is pressed with or without Shift
    const code = e.code === w.code || (plus && e.code === 'NumpadAdd') || (w.code === 'Minus' && e.code === 'NumpadSubtract') || (w.code.startsWith('Digit') && e.code === w.code.replace('Digit', 'Numpad'));
    return code && e.metaKey === w.meta && e.ctrlKey === w.ctrl && e.altKey === w.alt && (plus || e.shiftKey === w.shift);
  };

  const isField = (n) => !!n?.matches?.('textarea, input:not([type=checkbox]):not([type=radio]):not([type=button]), [contenteditable=true]');
  const sheetUp = () => !!M.root.querySelector('.mac-sheet-layer');
  const composer = () => M.root.querySelector('.mac-window[data-window="main"]:not(.minimized) .mac-compose textarea');
  // What a text field does itself with these, it goes on doing.
  const TEXT = ['KeyZ', 'KeyX', 'KeyC', 'KeyV', 'KeyA', 'Backspace'];
  const textKey = (e) => !e.altKey && TEXT.includes(e.code) && (!e.shiftKey || e.code === 'KeyZ');
  const HELD = ['next-chat', 'previous-chat', 'undo', 'find-next', 'find-previous', 'text-larger', 'text-smaller'];

  /* ---- panes ----------------------------------------------------------------- */
  const PANES = ['lead', 'sidebar', 'toolbar', 'thread', 'composer', 'inspector'];
  const seen = (n) => n.tabIndex >= 0 && !n.disabled && !n.closest('[inert], [hidden]') && n.getBoundingClientRect().width > 0 && getComputedStyle(n).visibility === 'visible';
  const stopIn = (el) => {
    const all = [...el.querySelectorAll('button, input, textarea, select, a[href], [tabindex]')].filter(seen);
    // the row or the message that the pane was left on, the field to write in, or its first button
    return all.find((n) => n.matches('.mac-list [tabindex="0"], .m2-col .bubble[tabindex="0"]'))
      ?? all.find((n) => n.matches('textarea'))
      ?? all.find((n) => !n.matches('.mac-light')) ?? all[0];
  };
  Y.panes = () => {
    const win = M.node(M.state.front ?? 'main');
    if (!win) return [];
    const boxes = win.dataset.window === 'main' ? PANES.map((p) => win.querySelector(`[data-part="${p}"]`)) : [win];
    return [...boxes, M.root.querySelector('.kb-notice')].filter((b) => b && stopIn(b));
  };
  const jump = (by) => {
    const panes = Y.panes();
    if (!panes.length) return false;
    const at = panes.findIndex((p) => p.contains(document.activeElement));
    const to = panes[at < 0 ? (by > 0 ? 0 : panes.length - 1) : (at + by + panes.length) % panes.length];
    stopIn(to).focus({ preventScroll: true, focusVisible: true });
    return true;
  };

  /* ---- the listener ----------------------------------------------------------- */
  // In the capture phase, so that a part that moves by the arrows does not eat ⌥⌘↑ on its way.
  document.addEventListener('keydown', (e) => {
    if (e.isComposing || e.keyCode === 229 || e.getModifierState?.('AltGraph')) return;
    if (e.code === 'F6' && !e.metaKey && !e.ctrlKey && !e.altKey) {
      if (!sheetUp() && !M.shown() && jump(e.shiftKey ? -1 : 1)) e.preventDefault();
      return;
    }
    if (e.code === 'F2' && e.ctrlKey && !e.metaKey && !e.altKey) { e.preventDefault(); M.bar.focus(); return; }
    if (!command(e)) return;
    // ⌘. cancels, also where that key types «ю».
    if (e.code === 'Period' && !e.shiftKey && !e.altKey && M.shown()) { e.preventDefault(); e.stopImmediatePropagation(); M.shut(); return; }
    const hit = [...M.commands.values()].find((c) => c.keys && match(e, c.keys));
    if (!hit || sheetUp()) return;
    if (textKey(e)) {
      if (isField(e.target) && !(e.code === 'KeyZ' && !e.shiftKey && lineFirst())) return;
      // Outside a field the browser copies what is marked, and pastes into the field it is given.
      if (e.code === 'KeyC' || e.code === 'KeyX') return;
      if (e.code === 'KeyV') { if (M.state.front === 'main') composer()?.focus({ preventScroll: true }); return; }
    }
    if (!M.can(hit.id)) return;
    e.preventDefault();
    e.stopPropagation();
    if (e.repeat && !HELD.includes(hit.id)) return;
    const menu = M.shown()?.matches('.mac-menu') ? M.shown() : null;
    M.run(hit.id, null, e);
    if (menu && M.shown() === menu) M.shut();
  }, true);

  // Tab walks into another window: that window takes the keys, as if it had been pressed, so that ⌘W
  // and the rest mean the window the ring is in.
  let tabbing = false;
  document.addEventListener('keydown', (e) => { tabbing = e.key === 'Tab'; }, true);
  document.addEventListener('pointerdown', () => { tabbing = false; }, true);
  document.addEventListener('focusin', (e) => {
    const win = tabbing && e.target.closest?.('.mac-window');
    if (win && win.dataset.window !== M.state.front) M.front(win.dataset.window);
  });

  /* ---- Edit -------------------------------------------------------------------- */
  const typed = new WeakSet(); // fields somebody has written in, so there is something to undo
  let typedAt = -1;
  document.addEventListener('input', (e) => { if (e.isTrusted && isField(e.target)) { typed.add(e.target); typedAt = performance.now(); } }, true);
  /** What was done last is taken back first: the line at the foot, unless words were typed after it. */
  const lineFirst = () => !!M.undo && M.saidAt > typedAt;
  const front = () => M.state.front !== null;
  const field = () => { const n = M.bar.spot(); return front() && isField(n) && n.isConnected && n.getBoundingClientRect().width > 0 ? n : null; };
  const marked = (f) => f.selectionStart != null && f.selectionStart !== f.selectionEnd;
  const messages = () => (front() ? M.root.querySelector('.mac-window[data-window="main"]:not(.minimized) .m2-col .msg')?.closest('.m2-col') : null);

  const undo = () => {
    const f = field();
    if (M.undo && (lineFirst() || !f || !typed.has(f))) {
      const button = M.root.querySelector('.mac-say > button');
      if (button) button.click(); else { const back = M.undo; M.undo = null; back(); }
    } else if (f) { f.focus({ preventScroll: true }); document.execCommand('undo'); }
  };
  const cut = () => { const f = field(); if (!f) return; f.focus({ preventScroll: true }); document.execCommand('cut'); };
  const copy = () => {
    const f = field();
    if (f && marked(f)) { f.focus({ preventScroll: true }); document.execCommand('copy'); return; }
    const words = M.bar.selected().trim();
    if (words) { if (M.chat?.copy) M.chat.copy(words); else navigator.clipboard?.writeText(words).catch(() => {}); }
  };
  const paste = async () => {
    const f = field() ?? composer();
    if (!f) return;
    f.focus({ preventScroll: true });
    try {
      const text = await navigator.clipboard.readText();
      f.focus({ preventScroll: true });
      if (text) document.execCommand('insertText', false, text);
    } catch { M.say(t('mac.keys.paste_hint')); } // the browser keeps the clipboard to itself
  };
  const selectAll = () => {
    const f = field();
    if (f) { f.focus({ preventScroll: true }); f.select(); return; }
    const col = messages();
    if (col) getSelection().selectAllChildren(col);
  };

  const edit = (id, group, label, keys, run, enabled) => M.command({ id, menu: 'edit', group, label, keys, run, enabled });
  edit('undo', 1, 'kit.undo', 'Cmd+Z', undo, () => front() && (!!M.undo || (!!field() && typed.has(field()))));
  edit('cut', 2, 'mac.keys.cut', 'Cmd+X', cut, () => { const f = field(); return !!f && !f.readOnly && marked(f); });
  edit('copy', 2, 'conversations.copy', 'Cmd+C', copy, () => { const f = field(); return (!!f && marked(f)) || (front() && !!M.bar.selected().trim()); });
  edit('paste', 2, 'mac.keys.paste', 'Cmd+V', paste, () => !!field() || (M.state.front === 'main' && !!composer()));
  edit('select-all', 2, 'mac.keys.select_all', 'Cmd+A', selectAll, () => { const f = field(); return f ? !!f.value : !!messages(); });

  /* ---- Window ------------------------------------------------------------------ */
  const windows = () => [...M.root.querySelectorAll('.mac-window:not(.minimized)')];
  M.command({
    id: 'next-window', menu: 'window', group: 2, label: 'mac.keys.next_window', keys: 'Cmd+`',
    enabled: () => windows().length > 1,
    run: () => {
      const all = windows();
      const next = all[(all.findIndex((n) => n.dataset.window === M.state.front) + 1) % all.length];
      M.front(next.dataset.window);
      (next.querySelector('[autofocus]') ?? next).focus({ preventScroll: true });
    },
  });

  /* ---- Help: the list of shortcuts, from the registry ------------------------- */
  const line = (label, keys) => `<div class="kb-row t-body"><dt>${esc(label)}</dt><dd>${esc(keys)}</dd></div>`;
  Y.list = () => M.bar.MENUS.map((menu) => {
    const rows = M.bar.of(menu).filter((c) => c.keys).map((c) => line(M.bar.label(c), M.keys(c.keys)));
    // Two keys that are no command of their own.
    if (menu === 'window') rows.push(line(t('mac.keys.next_pane'), 'F6 ⇧F6'), line(t('mac.menu.bar'), '⌃F2'));
    return rows.length ? `<section class="kb-group"><h3 class="t-label">${esc(M.bar.name(menu))}</h3><dl>${rows.join('')}</dl></section>` : '';
  }).join('');
  M.command({
    id: 'shortcuts', menu: 'help', group: 1, label: 'mac.keys.title', keys: 'Cmd+/',
    enabled: () => !sheetUp(),
    run: () => {
      if (!M.node('main') || M.node('main').classList.contains('minimized')) M.run('show-main');
      const on = M.state.front && M.node(M.state.front)?.offsetWidth >= 600 ? M.state.front : 'main';
      M.sheet(on, {
        title: t('mac.keys.title'),
        // no wider than the window it lies over, with the layer's 24 px at each side
        w: Math.min(520, M.node(on).offsetWidth - 48),
        html: `<div class="kb-scroll"><div class="kb-keys">${Y.list()}</div></div><p class="kb-note t-sub">${esc(t('mac.keys.browser'))}${Y.mac ? '' : ` ${esc(t('mac.keys.not_mac'))}`}</p>`,
        mount: (sheet) => {
          sheet.classList.add('kb-shortcuts');
          // With large text the list scrolls, and then the arrows must be able to reach it.
          const box = sheet.querySelector('.kb-scroll');
          queueMicrotask(() => { if (box.scrollHeight > box.clientHeight + 1) box.tabIndex = 0; });
        },
        actions: [{ label: t('kit.close'), kind: 'plain' }],
      });
    },
  });
})();
