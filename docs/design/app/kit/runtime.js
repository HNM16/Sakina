// The prototype's plumbing: strings, screens, navigation, transitions.
// Owned by the design director. Departments add files under screens/<dept>/
// and never edit this one; ask for a change instead.
(() => {
  const screens = new Map();
  const strings = {};
  const missing = new Set();
  const LANGS = ['ru', 'tg', 'en'];

  const S = (window.Sakina = {
    kit: {},      // components, filled in by kit.js
    world: {},    // the shared sample people and conversations, filled by data/world.js
    icons: {},    // name -> svg, filled by the build
    missing,
    screens,
  });

  const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  S.esc = esc;

  /** Sakina.strings({ key: { ru, tg, en } }) — every user-facing word goes through here. */
  S.strings = (table) => {
    for (const [key, v] of Object.entries(table)) {
      if (strings[key] && JSON.stringify(strings[key]) !== JSON.stringify(v)) missing.add(`conflict:${key}`);
      for (const l of LANGS) if (typeof v[l] !== 'string' || !v[l]) missing.add(`${key}.${l}`);
      strings[key] = v;
    }
  };
  S.allStrings = strings;

  /**
   * Sakina.screen('conversations/list', {
   *   dept, title,                   // English, for the gallery only
   *   tab: 'chats',                  // which bottom tab is lit; omit to hide the bar
   *   kind: 'page' | 'sheet' | 'dialog' | 'full',   // default page
   *   over: 'conversations/list',    // for sheet/dialog: the page drawn behind it
   *   states: ['default', 'empty'],  // every state this screen can be in
   *   why: '…',                      // one sentence: the job of this screen
   *   needs: '…',                    // what has to exist on the server first, if it does not yet
   *   render(c) { return html },     // c: { t, lang, theme, platform, state, params, world, kit, esc }
   *   mount(el, c) {},               // optional behaviour
   * })
   */
  S.screen = (id, def) => { if (screens.has(id)) missing.add(`duplicate screen:${id}`); screens.set(id, { id, kind: 'page', states: ['default'], ...def }); };

  const state = {
    lang: 'ru', theme: 'night', platform: 'android', tab: 'chats',
    stacks: {}, overlay: null,
  };
  S.state = state;

  const t = (key, vars) => {
    const row = strings[key];
    if (!row) { missing.add(`${key} (undefined)`); return key; }
    let s = row[state.lang] ?? row.ru ?? key;
    if (vars) for (const [k, v] of Object.entries(vars)) s = s.replaceAll(`{${k}}`, v);
    return s;
  };
  S.t = t;

  const parse = (ref) => {
    const [id, q = ''] = ref.split('?');
    return { id, params: Object.fromEntries(new URLSearchParams(q)) };
  };

  const context = (entry) => ({
    t, esc, lang: state.lang, theme: state.theme, platform: state.platform,
    state: entry.params.state || 'default', params: entry.params,
    world: S.world, kit: S.kit, go, back, tab: selectTab, closeOverlay, rerender: () => paint('none'),
  });

  const root = () => document.getElementById('phone');

  const page = (entry, extra = '') => {
    const def = screens.get(entry.id);
    const c = context(entry);
    const el = document.createElement('section');
    el.className = `page kind-${def?.kind ?? 'page'} ${extra}`;
    el.dataset.screen = entry.id;
    if (!def) { el.innerHTML = `<div class="missing-screen">${esc(entry.id)}</div>`; missing.add(`screen ${entry.id}`); return el; }
    el.innerHTML = def.render(c);
    queueMicrotask(() => def.mount?.(el, c));
    return el;
  };

  const TAB_ROOTS = { arrival: 'arrival/language', chats: 'conversations/list', calls: 'people/calls', explore: 'people/explore', profile: 'you/profile' };
  S.TAB_ROOTS = TAB_ROOTS;

  const stack = () => (state.stacks[state.tab] ??= [{ id: TAB_ROOTS[state.tab], params: {} }]);
  const top = () => stack()[stack().length - 1];
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

  // PAGE travel, as docs/MOTION.md has it: the new page crosses the full width
  // from the trailing edge in 320ms, the old one moves a third as far.
  function paint(motion = 'none') {
    const host = root(); if (!host) return;
    const entry = state.solo ?? top();
    const def = screens.get(entry.id);
    const overlayDef = def && ['sheet', 'dialog'].includes(def.kind) ? def : null;
    const base = overlayDef ? parse(overlayDef.over ?? TAB_ROOTS.chats) : entry;
    const baseDef = screens.get(base.id);
    const old = host.querySelector(':scope > .page:not(.leaving)');
    const next = page(base);
    host.dataset.tabbar = baseDef?.tab ? 'on' : 'off';
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());

    if (motion === 'none' || reduced() || !old) {
      host.querySelectorAll(':scope > .page').forEach((n) => n.remove());
      host.prepend(next);
    } else {
      old.classList.add('leaving', `${motion}-out`);
      next.classList.add(`${motion}-in`);
      if (motion === 'pop') host.prepend(next); else old.after(next);
      setTimeout(() => { old.remove(); next.classList.remove(`${motion}-in`); }, 330);
    }
    const bar = host.querySelector('.tabbar');
    if (bar) bar.outerHTML = S.kit.tabbar ? S.kit.tabbar(context(entry), baseDef?.tab) : '';
    if (overlayDef) openOverlay(entry);
    else if (state.overlay) openOverlay(state.overlay);
    if (motion !== 'none') focusIn(next);
    host.dispatchEvent(new CustomEvent('painted', { bubbles: true, detail: entry }));
  }

  let returnTo = null;
  const focusIn = (el) => { const f = el.querySelector('[autofocus]') ?? el; if (f === el) el.tabIndex = -1; f.focus({ preventScroll: true }); };

  /** `entering` only when a person opened it, so a repaint does not slide it up again. */
  function openOverlay(entry, entering = false) {
    const host = root();
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());
    const def = screens.get(entry.id);
    const scrim = document.createElement('div');
    scrim.className = 'scrim'; scrim.dataset.close = '';
    const el = page(entry, 'overlay'); el.classList.remove('page');
    el.setAttribute('role', 'dialog');
    if (entering) { scrim.classList.add('enter'); el.classList.add('enter'); returnTo = document.activeElement; }
    host.append(scrim, el);
    if (entering) host.dispatchEvent(new CustomEvent('covered', { bubbles: true })); // the kit's snack steps aside
    if (entering && def) focusIn(el);
  }

  function closeOverlay() {
    if (state.solo) return;
    state.overlay = null;
    if (['sheet', 'dialog'].includes(screens.get(top().id)?.kind)) stack().pop();
    paint('none');
    if (returnTo?.isConnected) returnTo.focus({ preventScroll: true });
    returnTo = null;
  }
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || e.defaultPrevented) return;
    if (state.overlay) closeOverlay(); else if (stack().length > 1) back();
  });

  function go(ref) {
    const entry = parse(ref);
    const def = screens.get(entry.id);
    state.solo = null;
    if (def && ['sheet', 'dialog'].includes(def.kind)) { state.overlay = entry; openOverlay(entry, true); return; }
    state.overlay = null;
    const tabOfRoot = Object.entries(TAB_ROOTS).find(([, id]) => id === entry.id)?.[0];
    if (tabOfRoot && !entry.params.state) { selectTab(tabOfRoot); return; }
    stack().push(entry);
    paint('push');
  }
  function back() {
    state.solo = null;
    if (state.overlay) { closeOverlay(); return; }
    if (stack().length > 1) { stack().pop(); paint('pop'); }
    else if (!['chats', 'arrival'].includes(state.tab)) selectTab('chats');
  }
  function selectTab(name) {
    state.solo = null; state.overlay = null;
    if (state.tab === name) state.stacks[name] = undefined;
    state.tab = name;
    paint('section');
  }
  Object.assign(S, { go, back, selectTab, closeOverlay, paint });

  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-go],[data-back],[data-tab],[data-close],[data-set]');
    if (!el || !root()?.contains(el)) return;
    e.preventDefault();
    if ('back' in el.dataset) back();
    else if ('close' in el.dataset) closeOverlay();
    else if (el.dataset.tab) selectTab(el.dataset.tab);
    else if (el.dataset.set) { const [k, v] = el.dataset.set.split('='); S.set({ [k]: v }); }
    else if (el.dataset.go) go(el.dataset.go);
  });

  S.set = (patch) => {
    Object.assign(state, patch);
    const host = root();
    host.dataset.theme = state.theme; host.dataset.platform = state.platform; host.lang = state.lang;
    paint('none');
    document.dispatchEvent(new CustomEvent('sakina:set'));
  };

  // #conversations/list?state=empty&lang=tg&theme=day&platform=ios — used by the
  // screenshot tool. `solo` shows one screen without touching the tab stacks.
  S.boot = () => {
    const h = decodeURIComponent(location.hash.slice(1));
    const entry = h ? parse(h) : null;
    const p = entry?.params ?? {};
    for (const k of ['lang', 'theme', 'platform']) if (p[k]) state[k] = p[k];
    if (entry?.id && screens.has(entry.id)) state.solo = entry;
    else if (screens.has(TAB_ROOTS.arrival)) state.tab = 'arrival'; // the app starts where a new person does
    S.set({});
  };
})();
