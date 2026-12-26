// The Mac design's plumbing: parts, windows, commands, menus, scenes. Owned by the frame
// package; the other packages call it and never edit it.
//
// The page loads the phone's kit, its people and its words as they are (tools/design-lab/mac.mjs
// lists the files). The root is still <div id="phone">, because every colour, size and part of the
// kit hangs on that name; here it is the Mac's whole screen. S.state.platform is 'mac'.
//
// NEVER on this page: data-go, data-back, data-close, data-tab, data-set, S.go, S.set, S.paint,
// kit.snack, kit.openMenu, kit.page. They belong to the phone's runtime and would draw a phone page.
//
//   const M = Sakina.mac;
//
// STATE    M.state   one object, see START below. M.put({ chat: 'oila' }) changes it and repaints.
//          M.set({ lang, theme, colors, glass, desk, ts })   how the whole screen looks.
// PARTS    M.part('sidebar', { render(c), mount(el, c) })    render returns HTML, mount binds it.
//          Slots: menubar lead sidebar toolbar thread composer inspector bench. lead is the corner of
//          the main window: its three buttons, and the sidebar button or, in one column, Back.
//          M.paint('sidebar', …) draws those again, M.paint() all of them. What scrolls carries
//          data-keep="name" and stays where it was; the focused control is found again by what it is.
//          c = { t, esc, kit, world, lang, theme, state, mac }
// WINDOWS  M.window('settings', { title: key, w, h, minW, minH, lights: 'close', render, mount })
//          M.open('settings', { …kept on M.state.windows.settings }), M.close(id), M.front(id)
//          A bar to drag it by: class "mac-bar". Its three buttons: M.lights('all' | 'close').
// COMMANDS M.command({ id: 'new-message', menu: 'file', group: 1, label: key, keys: 'Cmd+N',
//                      run(target, e) {}, enabled() {}, checked() {} })
//          label is a string key, or a function that gives one (Mute / Unmute).
//          Any control does it with data-do="new-message". The menu bar and the keyboard read the
//          same list, so a command is written once. M.run(id, target).  M.keys('Cmd+Shift+N') -> '⇧⌘N'
//          The button that opens a menu carries data-menu, so that pressing it does not close and reopen.
// PIECES   M.button({ icon, label, do, act, keys, on, disabled, small })   28 px, with a tooltip
//          M.menu(at, items)      at: an element or { x, y }. items: { label, do | run, keys,
//                                 checked, disabled, danger } or '-'
//          M.popover(anchor, { html, mount, w, name })
//          M.sheet(win, { title, body, html, mount, w, actions: [{ label, kind, run }] })
//                                 Esc and Cmd-period close the topmost of these. M.shut()
//          M.say(text, { undo })  a line at the foot of the main window; undo is also Cmd-Z
// CHATS    M.openChat(id, { at: 3 })   from anywhere; at is a message to scroll to and mark.
//          The details are about M.state.who, or about the open chat when that is null.
// SEARCH   While M.state.find is a string, the sidebar shows M.find.list(c) in place of the chats and
//          calls M.find.mount(el, c). While M.state.here is a string, the toolbar shows M.find.bar(c)
//          in place of its buttons and calls M.find.mountBar(el, c), and the thread, once drawn, calls
//          M.find.mark(el, c). The find package gives all five; the field in the sidebar is the
//          frame's. Call them with ?. so that a page without them still works.
// SIZES    M.place(id, { x, y, w, h }); M.reflow() after a change of size made any other way.
//          M.narrow: one column. M.squeezed: the sidebar is away only because the details need room.
//          The window's classes for CSS: narrow (under 640), slim (under 440).
// EVENTS   on document: mac:painted {parts}, mac:front {id}, mac:closed {id}, mac:scene {id},
//          mac:light {id, act: 'minimize' | 'zoom'}, conversations:changed {chat, id}, sakina:set
// SCENES   M.scene('message-menu', { by, name: key, why, set: {…state}, look: { w, h }, now: '21:20', after(M) {} })
//          name is a string key, for the list under the screen; why is one sentence for the team.
//          def.main === false: the scene has no main window. M.visit('search') goes to one.
//          One address each: sakina-mac.html#message-menu?lang=tg&theme=day&colors=anor&glass=clear
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc } = S;
  const M = (S.mac = {});
  S.state.platform = 'mac';
  S.state.tab = 'chats';
  S.state.stacks = { chats: [] }; // nothing for Back to do, so the runtime leaves the browser's history alone

  const w = (ru, tg, en) => ({ ru, tg, en });
  S.strings({
    'mac.window.close': w('Закрыть окно', 'Равзанаро пӯшидан', 'Close window'),
    'mac.window.minimize': w('Свернуть', 'Ғундоштан', 'Minimise'),
    'mac.window.zoom': w('На весь экран', 'Ба тамоми экран', 'Full screen'),
    'mac.window.main': w('Сакина', 'Сакина', 'Sakina'),
  });

  const root = document.getElementById('phone');
  M.root = root;
  M.reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const make = (html) => { const n = document.createElement('template'); n.innerHTML = html.trim(); return n.content.firstElementChild; };
  M.make = make;

  /* ---- state ------------------------------------------------------------- */
  const START = () => ({
    chat: 'ocha',        // the open chat, or null: nobody chosen
    list: 'chats',       // what the sidebar lists: 'chats' | 'calls' | 'archive'
    sidebar: true,       // shown; a narrow window has one column whatever this says
    inspector: false,    // the details beside the chat
    find: null,          // words typed in the sidebar's search; null while it is not in use
    here: null,          // words typed in the search of this chat; null while it is not in use
    at: null,            // the message to scroll to and mark, after a search or a quote
    who: null,           // the person the details are about, when it is not the open chat itself
    offline: false,
    empty: false,        // a new person: no chats at all
    column: 'chat',      // in a narrow window: 'list' | 'chat'
    side: 280,           // the sidebar's width, 240 to 360
    callRow: null,       // which line of the calls was pressed last
    windows: {},         // id -> what it was opened with
    front: 'main',       // the window that takes the keys; null: another app does
  });
  M.state = START();
  const look = { lang: 'ru', theme: matchMedia('(prefers-color-scheme: light)').matches ? 'day' : 'night', colors: '', glass: 'regular', desk: 'lake', ts: 1 };
  M.look = look;
  M.NARROW = 640; // narrower than this the window has one column

  const context = () => ({ t, esc, kit: K, world: S.world, lang: S.state.lang, theme: S.state.theme, state: M.state, mac: M });
  M.context = context;

  const dress = (patch = {}) => {
    Object.assign(look, patch);
    Object.assign(S.state, { lang: look.lang, theme: look.theme, colors: look.colors });
    Object.assign(root.dataset, { theme: look.theme, colors: look.colors, glass: look.glass, desk: look.desk });
    root.lang = look.lang; document.documentElement.lang = look.lang;
    root.style.setProperty('--ts', look.ts);
    root.toggleAttribute('data-large', +look.ts >= 1.3); // the kit marks it too, but a moment later, when the thread has found its place
  };
  M.set = (patch) => {
    const spoke = look.lang;
    dress(patch);
    // An open menu or sheet has its words already: draw the scene again in the new language.
    if (look.lang !== spoke && open.length) M.show(M.now, M.size()); else M.paint();
    document.dispatchEvent(new CustomEvent('sakina:set'));
  };
  /** Changes the state; with no part named, everything is drawn again. */
  M.put = (patch, ...parts) => { Object.assign(M.state, patch); M.paint(...parts); };
  /** Opens a chat, from the list, a search, a notice or a new message. It may have no messages yet. */
  M.openChat = (id, { at = null } = {}) => {
    Object.assign(M.state, { chat: id, column: 'chat', at, who: null, here: null });
    if (node('main')) { M.paint(); M.front('main'); } else M.open('main');
  };

  /* ---- parts ------------------------------------------------------------- */
  const parts = new Map();
  M.part = (name, def) => parts.set(name, def);
  const sign = (n) => JSON.stringify([n.tagName, { ...n.dataset }, n.name ?? '', n.getAttribute('aria-label') ?? '', n.closest('[data-msg]')?.dataset.msg ?? '']);
  /** Puts a fresh copy of an element in its place, filled again: scrolling, focus and the caret stay.
   *  A new element each time, or what mount bound to the old one would run twice. */
  const again = (host, html, mount) => {
    const had = document.activeElement;
    const held = had && host.contains(had) ? { mark: sign(had), tag: had.tagName, caret: [had.selectionStart, had.selectionEnd] } : null;
    const places = [...host.querySelectorAll('[data-keep]')].map((n) => [n.dataset.keep, n.scrollTop]);
    const next = host.cloneNode(false);
    host.replaceWith(next);
    next.innerHTML = html ?? '';
    mount?.(next, context());
    for (const [k, y] of places) { const n = next.querySelector(`[data-keep="${k}"]`); if (n) n.scrollTop = y; }
    const to = held && [...next.querySelectorAll(held.tag)].find((n) => sign(n) === held.mark);
    if (!to) return;
    to.focus({ preventScroll: true });
    if (held.caret[0] != null && to.selectionStart != null) try { to.setSelectionRange(...held.caret); } catch { /* not a text field */ }
  };
  M.paint = (...names) => {
    main();
    for (const host of root.querySelectorAll('[data-part]')) {
      const def = parts.get(host.dataset.part);
      if (!def || (names.length && !names.includes(host.dataset.part))) continue;
      again(host, def.render(context()), def.mount);
    }
    if (!names.length) for (const id of Object.keys(M.state.windows)) if (id !== 'main') M.redraw(id);
    document.dispatchEvent(new CustomEvent('mac:painted', { detail: names }));
  };

  /* ---- windows ------------------------------------------------------------ */
  const windows = new Map();
  M.window = (id, def) => windows.set(id, def);
  const node = (id) => root.querySelector(`.mac-window[data-window="${id}"]`);
  M.node = node;
  M.lights = (kind = 'all') => {
    const one = (act, label, on = true) => `<button type="button" class="mac-light ${act}" data-light="${act}" aria-label="${esc(t(label))}"${on ? '' : ' disabled'}></button>`;
    return `<div class="mac-lights">${one('close', 'mac.window.close')}${one('minimize', 'mac.window.minimize', kind === 'all')}${one('zoom', 'mac.window.zoom', kind === 'all')}</div>`;
  };
  const main = () => {
    const win = node('main');
    if (!win) return;
    const wide = win.offsetWidth;
    const narrow = wide > 0 && wide < M.NARROW;
    // The sidebar gives way so that the chat keeps room; with the details open it may have to go.
    const side = Math.round(Math.max(240, Math.min(M.state.side, wide ? wide - 320 : M.state.side)));
    const squeezed = !narrow && wide > 0 && !!M.state.inspector && wide - side - 280 < 320;
    if (narrow) win.style.removeProperty('--side-w'); else win.style.setProperty('--side-w', `${side}px`);
    win.classList.toggle('narrow', narrow);
    win.classList.toggle('slim', wide > 0 && wide < 440); // the narrowest: what has a second way in gives its place to the words
    win.dataset.column = M.state.chat ? M.state.column : 'list';
    win.classList.toggle('no-sidebar', !narrow && (!M.state.sidebar || squeezed));
    win.classList.toggle('has-inspector', !!M.state.inspector);
    M.narrow = narrow;
    M.squeezed = squeezed;
  };
  const place = (win, def, at = {}) => {
    const desk = root.querySelector('.mac-desk');
    const wide = Math.min(at.w ?? def.w, desk.clientWidth - 16);
    const high = Math.min(at.h ?? def.h, desk.clientHeight - 24 - 16);
    win.style.width = `${wide}px`;
    win.style.height = `${high}px`;
    win.style.left = `${Math.round(at.x ?? (desk.clientWidth - wide) / 2)}px`;
    win.style.top = `${Math.round(at.y ?? 24 + (desk.clientHeight - 24 - high) / 2)}px`;
  };
  /** After a change of size: redraws if 640 was crossed. What was being typed stays. */
  M.reflow = () => {
    const was = M.narrow;
    main();
    if (was === M.narrow) return;
    const fields = () => [...root.querySelectorAll('.mac-compose textarea')];
    const typed = fields().map((n) => n.value);
    M.paint();
    fields().forEach((n, i) => { if (!n.value && typed[i]) { n.value = typed[i]; n.dispatchEvent(new Event('input', { bubbles: true })); } });
  };
  /** Moves or sizes a window: { x, y, w, h }. Crossing 640 redraws it as one column, or as two again. */
  M.place = (id, at) => { const n = node(id); if (!n) return; place(n, windows.get(id) ?? MAIN, at); M.reflow(); };
  let placed = {}; // where each window stood when it was closed
  M.size = () => { const n = node('main'); return n ? { x: n.offsetLeft, y: n.offsetTop, w: n.offsetWidth, h: n.offsetHeight } : {}; };
  const MAIN = { title: 'mac.window.main', w: 1120, h: 676, minW: 380, minH: 480 };
  M.redraw = (id) => {
    const win = node(id), def = windows.get(id);
    if (!win || !def) return;
    again(win.querySelector('.mac-window-body'), def.render(context(), M.state.windows[id]), (el, c) => def.mount?.(el, c, M.state.windows[id]));
  };
  M.open = (id, options = {}) => {
    const def = windows.get(id);
    if (!def && id !== 'main') return null;
    M.state.windows[id] = { ...M.state.windows[id], ...options };
    let win = node(id);
    if (!win) {
      win = make(`<section class="mac-window" data-window="${id}" tabindex="-1" aria-label="${esc(t((def ?? MAIN).title))}"></section>`);
      win.innerHTML = id === 'main'
        ? '<div class="mac-lead mac-bar" data-part="lead"></div><div class="mac-side mac-glass"><div class="mac-pane" data-part="sidebar"></div></div><div class="mac-talk"><div class="mac-toolbar mac-glass mac-bar" data-part="toolbar"></div><div class="mac-thread" data-part="thread"></div><div class="mac-compose" data-part="composer"></div></div><div class="mac-inspector mac-glass"><div class="mac-pane" data-part="inspector"></div></div>'
        : '<div class="mac-window-body"></div>';
      root.querySelector('.mac-windows').append(win);
      place(win, def ?? MAIN, options.at ?? placed[id]);
      // a pane that is away from the start does not slide away on arrival
      win.classList.add('still');
      requestAnimationFrame(() => requestAnimationFrame(() => win.classList.remove('still')));
      if (!M.quiet && !M.reduced()) win.classList.add('opening');
      win.addEventListener('animationend', () => win.classList.remove('opening'), { once: true });
    }
    if (id === 'main') M.paint(); else M.redraw(id);
    M.front(id);
    return win;
  };
  M.close = (id) => {
    const win = node(id), def = windows.get(id);
    if (!win) return;
    if (def?.close?.(M.state.windows[id]) === false) return; // it asked something first
    delete M.state.windows[id];
    placed[id] = win.classList.contains('full') ? undefined : { x: win.offsetLeft, y: win.offsetTop, w: win.offsetWidth, h: win.offsetHeight };
    win.remove();
    M.shut(true);
    const next = [...root.querySelectorAll('.mac-window:not(.minimized)')].sort((a, b) => a.style.zIndex - b.style.zIndex).pop();
    M.front(next?.dataset.window ?? null);
    document.dispatchEvent(new CustomEvent('mac:closed', { detail: id }));
  };
  let layer = 1;
  M.front = (id) => {
    M.state.front = id;
    for (const n of root.querySelectorAll('.mac-window')) {
      const on = n.dataset.window === id;
      n.classList.toggle('inactive', !on);
      if (on) n.style.zIndex = ++layer;
    }
    const win = id && node(id);
    if (win && !win.contains(document.activeElement)) (win.querySelector('[autofocus]') ?? win).focus({ preventScroll: true });
    document.dispatchEvent(new CustomEvent('mac:front', { detail: id }));
  };

  /* ---- commands ------------------------------------------------------------ */
  const commands = new Map();
  M.commands = commands;
  M.command = (c) => commands.set(c.id, c);
  M.can = (id) => { const c = commands.get(id); return !!c && c.enabled?.() !== false; };
  M.run = (id, target, e) => {
    const c = commands.get(id);
    if (!c) { console.error(`Sakina for Mac: no command "${id}"`); return; }
    if (M.can(id)) c.run?.(target, e);
  };
  const SIGNS = { Ctrl: '⌃', Alt: '⌥', Shift: '⇧', Cmd: '⌘', Left: '←', Right: '→', Up: '↑', Down: '↓', Enter: '↩', Backspace: '⌫', Esc: 'esc', Comma: ',', Period: '.', Slash: '/', Plus: '+', Minus: '−' };
  M.keys = (combo = '') => { const k = combo.split('+'); return ['Ctrl', 'Alt', 'Shift', 'Cmd'].filter((m) => k.includes(m)).map((m) => SIGNS[m]).join('') + k.filter((x) => !['Ctrl', 'Alt', 'Shift', 'Cmd'].includes(x)).map((x) => SIGNS[x] ?? x).join(''); };

  M.button = ({ icon, label, do: does, act, keys, on, disabled, small, fill: full } = {}) => {
    const combo = keys ?? commands.get(does)?.keys;
    return `<button type="button" class="mac-ib${small ? ' small' : ''}" aria-label="${esc(label)}" data-tip="${esc(label)}"${combo ? ` data-keys="${esc(M.keys(combo))}"` : ''}${does ? ` data-do="${esc(does)}"` : ''}${act ? ` data-act="${esc(act)}"` : ''}${on === undefined ? '' : ` aria-pressed="${!!on}"`}${disabled ? ' disabled' : ''}>${K.icon(icon, { size: small ? 16 : 18, fill: full })}</button>`;
  };

  root.addEventListener('click', (e) => {
    const light = e.target.closest('[data-light]');
    if (light) {
      const id = light.closest('.mac-window').dataset.window;
      if (light.dataset.light === 'close') M.close(id);
      else document.dispatchEvent(new CustomEvent('mac:light', { detail: { id, act: light.dataset.light } }));
      return;
    }
    const hit = e.target.closest('[data-do]');
    if (hit && !hit.disabled && hit.getAttribute('aria-disabled') !== 'true') M.run(hit.dataset.do, hit, e);
  });

  // Our menus, not the browser's; a field keeps the Mac's own, with its spelling and its paste.
  root.addEventListener('contextmenu', (e) => { if (!e.target.closest('input, textarea')) e.preventDefault(); });

  /* ---- over everything: menu, popover, sheet -------------------------------- */
  const open = []; // { el, off, before }
  /** Closes the topmost of them, or all. Returns whether there was one. */
  M.shut = (all = false) => {
    let any = false;
    while (open.length) {
      const it = open.pop();
      any = true;
      it.off?.();
      const inside = it.el.contains(document.activeElement);
      it.el.remove();
      if (it.over) it.over.querySelectorAll(':scope > [inert]').forEach((n) => { n.inert = false; });
      if (inside) it.before?.isConnected && it.before.focus({ preventScroll: true });
      if (!all) break;
    }
    return any;
  };
  M.shown = () => open[open.length - 1]?.el;
  const over = () => root.querySelector('.mac-over');
  const put = (el, at, gap = 6) => {
    const d = over().getBoundingClientRect();
    const a = at instanceof Element ? at.getBoundingClientRect() : { left: at.x, right: at.x, top: at.y, bottom: at.y };
    const wide = el.offsetWidth, high = el.offsetHeight;
    const point = !(at instanceof Element);
    let left = a.left - d.left, top = a.bottom - d.top + (point ? 0 : gap);
    if (left + wide > d.width - 8) left = (point ? a.left : a.right) - d.left - wide;
    if (top + high > d.height - 8) top = point ? d.height - 8 - high : a.top - d.top - gap - high;
    el.style.left = `${Math.max(8, Math.round(left))}px`;
    el.style.top = `${Math.max(28, Math.round(top))}px`;
  };
  M.menu = (at, items, { name, bar = false } = {}) => {
    while (open.length && open[open.length - 1].el.classList.contains('mac-menu')) M.shut();
    const list = items.filter(Boolean);
    const rows = list.map((i, n) => (i === '-' ? '<div class="mac-menu-line" role="separator"></div>'
      : `<button type="button" role="${i.checked === undefined ? 'menuitem' : 'menuitemcheckbox'}" tabindex="-1" class="mac-menu-item t-body${i.danger ? ' danger' : ''}" data-n="${n}"${i.checked === undefined ? '' : ` aria-checked="${!!i.checked}"`}${i.disabled ? ' aria-disabled="true"' : ''}><span class="tick">${i.checked ? K.icon('check', { size: 14 }) : ''}</span><span class="label">${esc(i.label)}</span>${bar && i.keys ? `<span class="keys">${esc(M.keys(i.keys))}</span>` : ''}</button>`)).join('');
    const el = make(`<div class="mac-menu mac-glass" role="menu"${name ? ` aria-label="${esc(name)}"` : ''} tabindex="-1">${rows}</div>`);
    const before = document.activeElement;
    over().append(el);
    put(el, at, bar ? 2 : 6);
    const on = () => [...el.querySelectorAll('.mac-menu-item:not([aria-disabled=true])')];
    const pick = (b) => { const i = list[b.dataset.n]; M.shut(true); if (i.do) M.run(i.do, b); else i.run?.(b); };
    el.addEventListener('click', (e) => { const b = e.target.closest('.mac-menu-item'); if (b && b.getAttribute('aria-disabled') !== 'true') pick(b); });
    el.addEventListener('pointermove', (e) => { const b = e.target.closest('.mac-menu-item'); if (b && b.getAttribute('aria-disabled') !== 'true') b.focus({ preventScroll: true }); else el.focus({ preventScroll: true }); });
    let typed = '', last = 0;
    el.addEventListener('keydown', (e) => {
      const all = on(), i = all.indexOf(document.activeElement);
      const go = (n) => { e.preventDefault(); all[(n + all.length) % all.length]?.focus(); };
      if (e.key === 'ArrowDown') go(i + 1);
      else if (e.key === 'ArrowUp') go(i < 0 ? -1 : i - 1);
      else if (e.key === 'Home') go(0);
      else if (e.key === 'End') go(-1);
      else if (e.key === 'Tab') { e.preventDefault(); M.shut(); }
      else if ((e.key === 'Enter' || e.key === ' ') && i >= 0) { e.preventDefault(); pick(all[i]); }
      else if (e.key.length === 1 && !e.metaKey && !e.ctrlKey) {
        typed = e.timeStamp - last > 700 ? e.key : typed + e.key; last = e.timeStamp;
        all.find((b) => b.textContent.trim().toLocaleLowerCase().startsWith(typed.toLocaleLowerCase()))?.focus();
      }
    });
    // The press that closes a menu does nothing else.
    const away = (e) => {
      if (el.contains(e.target)) return;
      M.shut();
      if (e.button !== 0 || e.target.closest?.('[data-menu]')) return;
      e.preventDefault(); e.stopPropagation();
      const eat = (c) => { c.preventDefault(); c.stopPropagation(); };
      document.addEventListener('click', eat, { capture: true, once: true });
      addEventListener('pointerup', () => setTimeout(() => document.removeEventListener('click', eat, true), 60), { once: true });
    };
    setTimeout(() => { if (el.isConnected) document.addEventListener('pointerdown', away, true); }); // closed at once: nothing to wait for
    open.push({ el, before, off: () => document.removeEventListener('pointerdown', away, true) });
    el.focus({ preventScroll: true });
    return el;
  };
  M.popover = (anchor, { html, mount, w: wide = 320, name } = {}) => {
    M.shut(true);
    const el = make(`<div class="mac-popover mac-glass" role="dialog" aria-label="${esc(name ?? '')}" tabindex="-1" style="width:${wide}px">${html}</div>`);
    const before = document.activeElement;
    over().append(el);
    mount?.(el, context());
    put(el, anchor, 8);
    const away = (e) => { if (!el.contains(e.target) && !e.target.closest?.('.mac-menu')) M.shut(); };
    setTimeout(() => { if (el.isConnected) document.addEventListener('pointerdown', away, true); }); // closed at once: nothing to wait for
    open.push({ el, before, off: () => document.removeEventListener('pointerdown', away, true) });
    (el.querySelector('[autofocus]') ?? el).focus({ preventScroll: true });
    return el;
  };
  /** A card over one window; the others stay in reach. actions: the one that does it last, on the right. */
  M.sheet = (id, { title, body, html = '', mount, w: wide = 420, actions = [] } = {}) => {
    M.shut(true);
    const win = node(id) ?? node('main');
    const el = make(`<div class="mac-sheet-layer"><div class="mac-sheet" role="dialog" aria-modal="true" aria-labelledby="mac-sheet-name" tabindex="-1" style="width:${wide}px"><h2 class="t-title" id="mac-sheet-name">${esc(title ?? '')}</h2>${body ? `<p class="mac-sheet-body t-body">${esc(body)}</p>` : ''}${html}${actions.length ? `<div class="mac-sheet-actions">${actions.map((a, n) => `<button type="button" class="btn t-row ${a.kind ?? 'plain'}" data-n="${n}"${a.focus ? ' autofocus' : ''}><span>${esc(a.label)}</span></button>`).join('')}</div>` : ''}</div></div>`);
    const before = document.activeElement;
    for (const n of win.children) n.inert = true;
    win.append(el);
    mount?.(el.firstElementChild, context());
    el.addEventListener('click', (e) => { const b = e.target.closest('.mac-sheet-actions [data-n]'); if (!b) return; const a = actions[b.dataset.n]; if (a.run?.(b) !== false) M.shut(); });
    // Tab goes round inside it: what is under a sheet waits for the answer.
    el.addEventListener('keydown', (e) => {
      if (e.key !== 'Tab' || e.altKey || e.metaKey || e.ctrlKey) return;
      const all = [...el.querySelectorAll('button, input, select, textarea, [tabindex="0"]')].filter((n) => !n.disabled && n.tabIndex >= 0 && n.getClientRects().length && !(n.type === 'radio' && !n.checked));
      const first = all[0], last = all.at(-1), now = document.activeElement;
      if (!first || !(e.shiftKey ? now === first || !all.includes(now) : now === last)) return;
      e.preventDefault();
      (e.shiftKey ? last : first).focus();
    });
    open.push({ el, before, over: win });
    (el.querySelector('[autofocus]') ?? el.querySelector('.mac-sheet')).focus({ preventScroll: true });
    return el;
  };

  let said = null;
  M.undo = null; // what Cmd-Z would undo, or null
  M.saidAt = 0; // when that was done: words typed after it are undone first
  M.say = (text, { undo } = {}) => {
    said?.remove(); M.undo = undo ?? null; M.saidAt = performance.now();
    const el = make(`<div class="mac-say" role="status"><span class="t-body">${esc(text)}</span>${undo ? `<button type="button" class="t-row">${esc(t('kit.undo'))}</button>` : ''}</div>`);
    (root.querySelector('.mac-window[data-window="main"] > .mac-talk') ?? over()).append(el);
    said = el;
    const gone = () => { el.remove(); if (said === el) { said = null; M.undo = null; } };
    el.querySelector('button')?.addEventListener('click', () => { gone(); undo(); });
    let timer = setTimeout(gone, undo ? 10000 : 6000);
    el.addEventListener('pointerenter', () => clearTimeout(timer));
    el.addEventListener('pointerleave', () => { timer = setTimeout(gone, 4000); });
  };

  document.addEventListener('keydown', (e) => {
    const cancel = e.key === 'Escape' || (e.key === '.' && (e.metaKey || e.ctrlKey));
    if (cancel && open.length) { e.preventDefault(); e.stopImmediatePropagation(); M.shut(); }
  }, true);

  // Keys and glass follow the window that was pressed last.
  document.addEventListener('pointerdown', (e) => {
    const win = e.target.closest?.('.mac-window');
    if (win && win.dataset.window !== M.state.front) M.front(win.dataset.window);
  }, true);
  // A window is carried by its bar.
  document.addEventListener('pointerdown', (e) => {
    const bar = e.button === 0 && e.target.closest?.('.mac-bar');
    if (!bar || e.target.closest('button, input, textarea, a, [data-still]')) return;
    const win = bar.closest('.mac-window');
    if (!win || win.classList.contains('full')) return;
    const from = { x: e.clientX - win.offsetLeft, y: e.clientY - win.offsetTop };
    const desk = root.querySelector('.mac-desk');
    const move = (m) => {
      win.style.left = `${Math.max(80 - win.offsetWidth, Math.min(desk.clientWidth - 80, m.clientX - from.x))}px`;
      win.style.top = `${Math.max(24, Math.min(desk.clientHeight - 52, m.clientY - from.y))}px`;
    };
    const done = () => { removeEventListener('pointermove', move); removeEventListener('pointerup', done); };
    addEventListener('pointermove', move); addEventListener('pointerup', done);
  });

  /* ---- scenes -------------------------------------------------------------- */
  const NOW = S.world.now;
  const scenes = new Map();
  M.scenes = scenes;
  M.scene = (id, def) => { if (scenes.has(id)) S.missing.add(`duplicate scene:${id}`); scenes.set(id, { id, ...def }); };
  /** Draws a scene from nothing: the state as it starts, one main window, and then what the scene asks. */
  M.show = (id = 'main', size = {}) => {
    const def = scenes.get(id) ?? {};
    M.now = id;
    M.shut(true);
    M.quiet = true;
    root.querySelectorAll('.mac-window').forEach((n) => n.remove());
    placed = {};
    M.state = START();
    Object.assign(M.state, structuredClone(def.set ?? {}));
    M.state.windows = {};
    S.world.now = def.now ?? NOW;
    const at = { ...def.look, ...size };
    if (def.main !== false) M.open('main', { at }); else M.paint();
    M.quiet = false;
    def.after?.(M);
    document.dispatchEvent(new CustomEvent('mac:scene', { detail: id }));
  };

  /** The address of a scene as the screen looks now; M.visit goes there. */
  M.address = (id = M.now) => { const { ts, ...rest } = look; return `#${id}?${new URLSearchParams({ ...rest, ...(+ts !== 1 && { ts }) })}`; };
  M.visit = (id) => { if (location.hash === M.address(id)) M.show(id); else location.hash = M.address(id); };

  M.start = () => {
    root.innerHTML = '<div class="mac-desk"><div class="mac-wall" aria-hidden="true"></div><div class="mac-menubar" data-part="menubar"></div><div class="mac-windows"></div><div class="mac-over"></div></div><div class="mac-bench" data-part="bench"></div>';
    // Somebody's own desktop picture: the kit's drawing of a ridge over a lake.
    root.querySelector('.mac-wall').innerHTML = K.avatar({ kind: 'person', id: 'wall', name: '-', photo: { art: 'kuh' } }).match(/<svg.*<\/svg>/s)?.[0] ?? '';
    const go = () => {
      const [id, q = ''] = decodeURIComponent(location.hash.slice(1)).split('?');
      const p = Object.fromEntries(new URLSearchParams(q));
      root.classList.toggle('bare', 'bare' in p);
      const patch = {};
      for (const k of ['lang', 'theme', 'colors', 'glass', 'desk', 'ts']) if (k in p) patch[k] = p[k];
      dress(patch);
      M.show(scenes.has(id) ? id : 'main', { ...(p.w && { w: +p.w }), ...(p.h && { h: +p.h }) });
    };
    go();
    addEventListener('hashchange', go);
    // A smaller screen: every window is brought back inside it.
    addEventListener('resize', () => { for (const n of root.querySelectorAll('.mac-window:not(.full)')) M.place(n.dataset.window, { x: Math.max(0, Math.min(n.offsetLeft, n.parentElement.clientWidth - n.offsetWidth)), y: n.offsetTop, w: n.offsetWidth, h: n.offsetHeight }); M.reflow(); });
  };
})();
