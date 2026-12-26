// The menu bar. It is made from the command registry (M.commands) and from nothing else: whatever a
// package registers under one of the eight menus appears here by itself, and what cannot be done now
// is there, dimmed. Press a name, or ⌃F2 and the arrows.
(() => {
  const S = window.Sakina;
  const { t, esc } = S;
  const M = S.mac;
  const B = (M.bar = {});

  B.MENUS = ['app', 'file', 'edit', 'view', 'chat', 'message', 'window', 'help'];
  const NAMES = { message: 'kit.message' };
  B.name = (menu) => t(NAMES[menu] ?? `mac.menu.${menu}`);
  // The frame files its two commands of the first menu under 'sakina'.
  B.menuOf = (c) => (c.menu === 'sakina' ? 'app' : c.menu);
  B.label = (c) => t(typeof c.label === 'function' ? c.label() : c.label);

  // Only the order of the plan's table. A command that is not named here still appears, after these,
  // in the order it was registered.
  const ORDER = ['about', 'settings', 'sign-out', 'hide', 'quit', 'new-message', 'attach', 'close-window',
    'undo', 'cut', 'copy', 'paste', 'select-all', 'find-here', 'find-next', 'find-previous', 'search',
    'list-chats', 'list-calls', 'list-archive', 'toggle-sidebar', 'toggle-details', 'back',
    'text-larger', 'text-smaller', 'text-normal', 'full-screen', 'next-chat', 'previous-chat', 'mark-read',
    'mute', 'pin', 'call', 'archive-chat', 'delete-chat', 'reply', 'edit-message', 'copy-message', 'forward',
    'record', 'delete-message', 'minimize', 'zoom', 'show-main', 'next-window', 'shortcuts'];
  const rank = (id) => { const i = ORDER.indexOf(id); return i < 0 ? ORDER.length : i; };
  B.of = (menu) => [...M.commands.values()].filter((c) => B.menuOf(c) === menu)
    .sort((a, b) => (a.group ?? 0) - (b.group ?? 0) || rank(a.id) - rank(b.id));

  /* ---- where the keys were ------------------------------------------------- */
  const inBar = (n) => !!n?.closest?.('.kb-bar, .mac-menu');
  let spot = null; // the last thing that had the keys, the bar and its menus apart
  document.addEventListener('focusin', (e) => { if (!inBar(e.target)) spot = e.target; });
  /** What a command chosen in the bar is about: what has the keys, or had them before the bar took them. */
  B.spot = () => (inBar(document.activeElement) ? spot : document.activeElement);
  const giveBack = () => { if (inBar(document.activeElement) && spot?.isConnected) spot.focus({ preventScroll: true }); };

  /* ---- the menus ------------------------------------------------------------ */
  let open = null; // { name, el, keyed }
  let selected = ''; // the words marked on the page when the menu was opened
  B.selected = () => String(getSelection()) || (open ? selected : '');
  const node = (menu) => M.root.querySelector(`.kb-name[data-menu="${menu}"]`);
  const mark = () => {
    for (const n of M.root.querySelectorAll('.kb-name')) n.setAttribute('aria-expanded', String(open?.el.isConnected && open.name === n.dataset.menu));
  };
  const watch = new MutationObserver(() => {
    if (!open || open.el.isConnected) return;
    open = null;
    mark();
  });
  let watched = null;
  const sheetUp = () => !!M.root.querySelector('.mac-sheet-layer');

  // M.menu (0-base.js) starts listening for a press outside one tick after it opens, and goes on
  // listening for good if the menu has been closed before that. So the bar never closes one sooner.
  const early = () => !!open && open.el.isConnected && !open.armed;
  const close = () => { if (early()) setTimeout(() => M.shut()); else M.shut(); };

  B.show = (name, { keyed = false } = {}) => {
    if (early()) { setTimeout(() => B.show(name, { keyed })); return null; }
    // A popover or another menu goes first; a question that is being asked stays.
    while (M.shown()?.matches('.mac-menu, .mac-popover')) M.shut();
    selected = String(getSelection());
    const held = sheetUp();
    const items = [];
    let group = null;
    for (const c of B.of(name)) {
      if (group !== null && (c.group ?? 0) !== group) items.push('-');
      group = c.group ?? 0;
      items.push({
        label: B.label(c), keys: c.keys,
        checked: c.checked ? !!c.checked() : undefined,
        disabled: held || !M.can(c.id),
        run: () => { giveBack(); M.run(c.id, null); },
      });
    }
    const anchor = node(name);
    if (!anchor) return null;
    if (keyed) anchor.focus({ preventScroll: true });
    const el = M.menu(anchor, items, { name: B.name(name), bar: true });
    const mine = (open = { name, el, keyed, armed: false });
    setTimeout(() => { mine.armed = true; });
    mark();
    const over = M.root.querySelector('.mac-over');
    if (watched !== over) { watch.observe(over, { childList: true }); watched = over; }
    el.addEventListener('keydown', (e) => {
      if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
      e.preventDefault();
      const i = B.MENUS.indexOf(name) + (e.key === 'ArrowRight' ? 1 : -1);
      const go = () => { M.shut(); B.show(B.MENUS[(i + B.MENUS.length) % B.MENUS.length], { keyed }); };
      if (early()) setTimeout(go); else go();
    });
    if (keyed) el.querySelector('.mac-menu-item:not([aria-disabled=true])')?.focus({ preventScroll: true });
    return el;
  };
  /** ⌃F2: the keys go to the bar; once more, and they go back. */
  B.focus = () => {
    if (inBar(document.activeElement)) { close(); giveBack(); return; }
    spot = document.activeElement;
    node('app')?.focus({ preventScroll: true, focusVisible: true });
  };

  /* ---- the pointer ---------------------------------------------------------- */
  let press = null;
  // Registered before any menu exists, so it runs before a menu's own «pressed outside».
  document.addEventListener('pointerdown', (e) => {
    const name = e.target.closest?.('.kb-name');
    if (!name || e.button !== 0) return;
    e.preventDefault(); // the keys and what is marked stay where they are
    if (open?.el.isConnected && open.name === name.dataset.menu) { close(); return; }
    B.show(name.dataset.menu);
    press = { x: e.clientX, y: e.clientY };
  }, true);
  // With one menu open, the next name opens by being passed over.
  document.addEventListener('pointerover', (e) => {
    const name = e.pointerType !== 'touch' && e.target.closest?.('.kb-name');
    if (name && open?.el.isConnected && open.name !== name.dataset.menu) B.show(name.dataset.menu);
  });
  // Pressed on the name, drawn down and let go on a line: that line is chosen.
  document.addEventListener('pointerup', (e) => {
    const from = press;
    press = null;
    if (from && Math.hypot(e.clientX - from.x, e.clientY - from.y) > 8) e.target.closest?.('.mac-menu-item')?.click();
  });
  // A screen reader presses without a pointer and without a key.
  M.root.addEventListener('click', (e) => {
    const name = e.target.closest('.kb-name');
    if (name && e.detail === 0) B.show(name.dataset.menu, { keyed: true });
  });

  /* ---- the keys, while they are on a name ------------------------------------ */
  M.root.addEventListener('keydown', (e) => {
    const name = e.target.closest('.kb-name');
    if (!name) return;
    const i = B.MENUS.indexOf(name.dataset.menu);
    const to = (n) => node(B.MENUS[(n + B.MENUS.length) % B.MENUS.length])?.focus({ preventScroll: true, focusVisible: true });
    if (e.key === 'ArrowRight') to(i + 1);
    else if (e.key === 'ArrowLeft') to(i - 1);
    else if (e.key === 'Home') to(0);
    else if (e.key === 'End') to(-1);
    else if (e.key === 'ArrowDown' || e.key === 'Enter' || e.key === ' ') B.show(name.dataset.menu, { keyed: true });
    else if (e.key === 'Escape') giveBack();
    else return;
    e.preventDefault();
    e.stopPropagation();
  });

  M.part('menubar', {
    render() {
      const names = B.MENUS.map((m) => `<button type="button" role="menuitem" tabindex="-1" class="kb-name${m === 'app' ? ' app' : ''}" data-menu="${m}" aria-haspopup="menu" aria-expanded="${!!open?.el.isConnected && open.name === m}">${esc(B.name(m))}</button>`).join('');
      return `<div class="kb-bar mac-glass"><div class="kb-names" role="menubar" aria-label="${esc(t('mac.menu.bar'))}">${names}</div><span class="kb-time">${esc(S.world.now)}</span></div>`;
    },
  });
})();
