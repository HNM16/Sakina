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

  // The theme is the phone's until somebody chooses one (the 'phone' choice in
  // you/appearance, which also listens for the phone changing its mind).
  const light = matchMedia('(prefers-color-scheme: light)');
  const phoneTheme = () => (light.matches ? 'day' : 'night');
  S.prefs = { theme: 'phone' };

  const state = {
    lang: 'ru', theme: phoneTheme(), colors: '', platform: 'android', tab: 'chats',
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

  const page = (entry, extra = '', awake = true) => {
    const def = screens.get(entry.id);
    const c = context(entry);
    const el = document.createElement('section');
    el.className = `page kind-${def?.kind ?? 'page'} ${extra}`;
    el.dataset.screen = entry.id;
    if (!def) { el.innerHTML = `<div class="missing-screen">${esc(entry.id)}</div>`; missing.add(`screen ${entry.id}`); return el; }
    el.innerHTML = def.render(c);
    if (awake) queueMicrotask(() => def.mount?.(el, c));
    return el;
  };

  const TAB_ROOTS = { arrival: 'arrival/language', chats: 'conversations/list', calls: 'people/calls', explore: 'people/explore', profile: 'you/profile' };
  S.TAB_ROOTS = TAB_ROOTS;

  const stack = () => (state.stacks[state.tab] ??= [{ id: TAB_ROOTS[state.tab], params: {} }]);
  const top = () => stack()[stack().length - 1];
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ---- sections -------------------------------------------------------------
   * The four sections lie side by side in the order of the tab bar, and changing
   * section moves that strip: from Чаты to Профиль it runs through Звонки and Обзор.
   * A tap during the run turns the strip from where it is, not from where it was going.
   */
  const STRIP = ['chats', 'calls', 'explore', 'profile'];
  const RUN = { 1: 280, 2: 340, 3: 400 }; // ms, by how many sections it crosses
  const GLIDE = 'cubic-bezier(.32, .08, .12, 1)'; // off at once, long and soft at the end
  let shown = null; // the section on the screen, and
  let drawn = null; // the page on it, so that each is found where it was left
  let strip = null; // { at: Map(index -> page), to, timer }

  /** Where the strip stands now, in sections: 0 is Чаты, 1.5 is halfway from Звонки to Обзор. */
  const standing = () => {
    const [i, el] = strip.at.entries().next().value;
    return i - new DOMMatrixReadOnly(getComputedStyle(el).transform).m41 / el.offsetWidth;
  };
  const settleStrip = () => {
    if (!strip) return;
    clearTimeout(strip.timer);
    for (const [i, el] of strip.at) {
      if (i !== strip.to) el.remove();
      else { for (const a of el.getAnimations()) a.cancel(); el.classList.remove('passing', 'leaving'); }
    }
    strip = null;
  };

  function slide(host, from, to, old, next) {
    const start = strip ? standing() : from;
    const at = strip?.at ?? new Map([[from, old]]);
    if (strip) clearTimeout(strip.timer);
    at.get(to)?.remove(); // it was only passing: here is the page itself
    at.set(to, next);
    for (let i = Math.min(Math.floor(start), to); i <= Math.max(Math.ceil(start), to); i += 1) {
      if (at.has(i)) continue;
      // A section on the way is drawn as it is, but nothing in it wakes up: it is only passed.
      const left = state.stacks[STRIP[i]]?.[0];
      const el = page({ id: TAB_ROOTS[STRIP[i]], params: { ...left?.params } }, 'passing leaving has-tabbar', false);
      at.set(i, el);
      host.prepend(el);
      const body = el.querySelector(':scope > .body');
      if (body && left?.y) body.scrollTop = left.y;
    }
    const time = RUN[Math.min(3, Math.max(1, Math.round(Math.abs(to - start))))];
    for (const [i, el] of at) {
      el.classList.toggle('leaving', i !== to);
      el.inert = i !== to;
      if (!el.isConnected) host.prepend(el);
      for (const a of el.getAnimations()) a.cancel();
      const place = (x) => `translate3d(${((i - x) * 100).toFixed(3)}%, 0, 0)`;
      el.animate([{ transform: place(start) }, { transform: place(to) }], { duration: time, easing: GLIDE, fill: 'both' });
    }
    strip = { at, to, timer: setTimeout(settleStrip, time + 20) };
    return time;
  }

  // PAGE travel, as docs/MOTION.md has it: the new page crosses the full width
  // from the trailing edge in 320ms, the old one moves a third as far.
  function paint(motion = 'none') {
    const host = root(); if (!host) return;
    const entry = state.solo ?? top();
    const def = screens.get(entry.id);
    const overlayDef = def && ['sheet', 'dialog'].includes(def.kind) ? def : null;
    const base = overlayDef ? parse(overlayDef.over ?? TAB_ROOTS.chats) : entry;
    const baseDef = screens.get(base.id);
    // A move made during a slide: the page already on its way out goes at once.
    const turning = motion === 'section' && strip && !reduced();
    if (!turning) {
      settleStrip();
      if (motion !== 'none') host.querySelectorAll(':scope > .page.leaving').forEach((n) => n.remove());
    }
    const old = host.querySelector(':scope > .page:not(.leaving)');
    const held = motion === 'none' ? keyOf(document.activeElement) : null;
    const listOf = (el) => el?.querySelector(':scope > .body:not(.chat)'); // a chat keeps its own place
    if (drawn && old?.dataset.screen === drawn.id) drawn.y = listOf(old)?.scrollTop ?? 0;
    const next = page(base);
    if (motion !== 'none' && base.y) queueMicrotask(() => { const body = listOf(next); if (body && !body.scrollTop) body.scrollTop = base.y; });
    drawn = base;
    host.dataset.tabbar = baseDef?.tab ? 'on' : 'off';
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());

    const place = (tab) => STRIP.indexOf(tab);
    const between = motion === 'section' && old && !past.still && !reduced() && place(shown) >= 0 && place(state.tab) >= 0 && shown !== state.tab;
    // `still`: the phone has already slid the page itself (a swipe from the edge).
    if (between) hold(slide(host, place(shown), place(state.tab), old, next));
    else if (motion !== 'none' && !past.still) hold();
    if (motion === 'section' && !between) motion = place(state.tab) >= 0 ? 'push' : 'pop'; // in through sign-in, and out again
    shown = state.tab;
    if (between) { /* the strip moves them */ }
    else if (motion === 'none' || past.still || reduced() || !old) {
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
    if (motion !== 'none') { returnTo = null; focusIn(next); } else if (held) refocus(held);
    host.dispatchEvent(new CustomEvent('painted', { bubbles: true, detail: entry }));
    follow();
  }

  /** A page that has just arrived takes no touches, or the second tap of a double tap presses something on it. */
  let holding = 0;
  const hold = (time = 330) => {
    root().dataset.moving = '1';
    clearTimeout(holding);
    holding = setTimeout(() => { delete root().dataset.moving; }, time);
  };

  let returnTo = null;
  // A repaint makes new elements, so the place is kept by what the control is, not by the element.
  const mark = (n) => JSON.stringify([n.tagName, { ...n.dataset }, n.name ?? '', n.type === 'radio' ? n.value : '', n.getAttribute('aria-label') ?? '', n.closest('[data-msg]')?.dataset.msg ?? '']);
  const keyOf = (n) => {
    const host = root();
    if (!n || n === document.body || !host.contains(n)) return null;
    const wanted = mark(n);
    const like = [...host.querySelectorAll(n.tagName)].filter((x) => mark(x) === wanted);
    return { mark: wanted, tag: n.tagName, at: like.indexOf(n), caret: [n.selectionStart, n.selectionEnd] };
  };
  const refocus = (key) => {
    const host = root();
    const layer = host.querySelector(':scope > .overlay') ?? host;
    const like = [...layer.querySelectorAll(key.tag)].filter((x) => mark(x) === key.mark);
    const to = like[Math.min(key.at, like.length - 1)] ?? layer.querySelector(':scope > .page') ?? layer;
    if (to.tabIndex < 0) to.tabIndex = -1;
    to.focus({ preventScroll: true });
    // and the place in the words, or the next letter would land at the start
    if (key.caret[0] != null && to.selectionStart != null) to.setSelectionRange(...key.caret);
  };
  const focusIn = (el) => { const f = el.querySelector('[autofocus]') ?? el; if (f === el) el.tabIndex = -1; f.focus({ preventScroll: true }); };

  /** `entering` only when a person opened it, so a repaint does not slide it up again. */
  function openOverlay(entry, entering = false) {
    const host = root();
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());
    const def = screens.get(entry.id);
    const scrim = document.createElement('div');
    scrim.className = 'scrim'; scrim.dataset.close = '';
    const el = page(entry, 'overlay'); el.classList.remove('page');
    el.setAttribute('role', 'dialog'); el.setAttribute('aria-modal', 'true');
    const name = el.querySelector('h2');
    if (name) { name.id = 'layer-name'; el.setAttribute('aria-labelledby', name.id); }
    // What is underneath can be neither read nor tabbed into. paint() builds both anew.
    if (entering) returnTo ??= keyOf(document.activeElement); // before inert takes the focus away
    host.querySelectorAll(':scope > .page, :scope > .tabbar').forEach((n) => { n.inert = true; });
    if (entering) { scrim.classList.add('enter'); el.classList.add('enter'); hold(); }
    host.append(scrim, el);
    if (entering) host.dispatchEvent(new CustomEvent('covered', { bubbles: true })); // the kit's snack steps aside
    if (entering && def) focusIn(el);
  }

  function closeOverlay() {
    if (state.solo) return;
    state.overlay = null;
    if (['sheet', 'dialog'].includes(screens.get(top().id)?.kind)) stack().pop();
    paint('none');
    if (returnTo) refocus(returnTo);
    returnTo = null;
  }
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || e.defaultPrevented) return;
    if (state.overlay) closeOverlay(); else if (stack().length > 1) back(); else mayLeave();
  });

  function go(ref) {
    const entry = parse(ref);
    const def = screens.get(entry.id);
    state.solo = null;
    if (def && ['sheet', 'dialog'].includes(def.kind)) { state.overlay = entry; openOverlay(entry, true); follow(); return; }
    state.overlay = null;
    returnTo = null;
    const tabOfRoot = Object.entries(TAB_ROOTS).find(([, id]) => id === entry.id)?.[0];
    if (tabOfRoot && !entry.params.state) { selectTab(tabOfRoot); return; }
    // A chat that is already open further down is gone back to, not opened on top of itself.
    const open = entry.id === 'conversations/chat' ? stack().findIndex((x) => x.id === entry.id && x.params.id === entry.params.id) : -1;
    if (open >= 0) {
      const onTop = open === stack().length - 1;
      stack()[open].params = entry.params;
      stack().length = open + 1;
      paint(onTop ? 'none' : 'pop');
      return;
    }
    stack().push(entry);
    paint('push');
  }

  /** A page with something of its own to close (choosing chats) cancels this, and Back closes that. */
  const mayLeave = () => root().querySelector(':scope > .page:not(.leaving)')?.dispatchEvent(new CustomEvent('leaving', { cancelable: true })) ?? true;

  function back() {
    const solo = state.solo;
    state.solo = null;
    if (root().querySelector(':scope > .menu-layer')) { S.kit.closeMenu(); return; }
    if (state.overlay) { closeOverlay(); return; }
    const alone = solo && screens.get(solo.id);
    if (alone && ['sheet', 'dialog'].includes(alone.kind)) { // opened by its address: close it onto what it lies over
      const under = parse(alone.over ?? TAB_ROOTS.chats);
      if (under.id !== stack()[0].id) stack().push(under);
      paint('none');
      return;
    }
    if (!mayLeave()) return;
    if (stack().length > 1) { stack().pop(); paint('pop'); }
    else if (!['chats', 'arrival'].includes(state.tab)) selectTab('chats');
    else if (solo) paint('pop'); // a screen opened by its address: Back shows the app under it
  }

  function selectTab(name) {
    // The section you are already at the top of: back to the start of its list, as every phone does.
    const here = root().querySelector(':scope > .page:not(.leaving)');
    if (state.tab === name && !state.solo && !state.overlay && here?.dataset.screen === TAB_ROOTS[name] && stack().length === 1) {
      here.querySelector(':scope > .body')?.scrollTo({ top: 0, behavior: reduced() ? 'auto' : 'smooth' });
      return;
    }
    if (state.tab === name) {
      const already = here?.dataset.screen === TAB_ROOTS[name];
      state.solo = null; state.overlay = null; state.stacks[name] = undefined;
      paint(already ? 'none' : 'pop');
      return;
    }
    state.solo = null; state.overlay = null;
    state.tab = name;
    paint('section');
  }
  Object.assign(S, { go, back, selectTab, closeOverlay, paint });

  /* ---- the phone's own Back ------------------------------------------------
   * The browser's history holds one entry for every step Back can take, and one
   * more under them, so that Back at the start stays in Sakina. The app always
   * moves first and history is brought into line after it, so the buttons on the
   * screen work even where a browser, or a frame on another site, refuses every
   * history call. `at` is the entry we stand on, 0 the lowest.
   */
  const newRun = () => Math.random().toString(36).slice(2);
  const past = { run: newRun(), at: 0, hash: location.hash, moving: null, queued: false, dead: false, still: false };

  const steps = () => {
    let n = stack().length - 1 + (state.overlay ? 1 : 0);
    if (!['chats', 'arrival'].includes(state.tab)) n += state.stacks.chats?.length ?? 1; // to Чаты, then through it
    return n;
  };

  const travel = (to) => {
    const move = (past.moving = { to });
    history.go(to - past.at);
    // No answer means history cannot be moved here: leave it alone from now on.
    setTimeout(() => { if (past.moving === move) { past.moving = null; past.dead = true; } }, 2000);
  };

  const sync = () => {
    past.queued = false;
    if (past.dead || past.moving) return;
    // Chrome skips entries made before the first touch, so none are made until then.
    if (navigator.userActivation && !navigator.userActivation.hasBeenActive) return;
    const want = steps() + 1;
    try {
      if (want > past.at) {
        if (!past.at) history.replaceState({ sakina: past.run, at: 0 }, '');
        while (past.at < want) { history.pushState({ sakina: past.run, at: past.at + 1 }, ''); past.at += 1; }
        if (history.state?.at !== past.at) past.dead = true;
      } else if (want < past.at) travel(want);
    } catch { past.dead = true; }
  };
  // Once per turn, so that back() followed at once by go() moves history once or not at all.
  const follow = () => { if (!past.queued) { past.queued = true; queueMicrotask(sync); } };
  for (const type of ['pointerup', 'keydown', 'click']) document.addEventListener(type, follow, true);

  addEventListener('popstate', (e) => {
    const to = e.state;
    if (past.moving && to?.sakina === past.run && to.at === past.moving.to) { past.at = to.at; past.moving = null; follow(); return; }
    if (location.hash !== past.hash || !to?.sakina) return; // a link to another screen, not Back
    past.moving = null;
    let n = 1;
    if (to.sakina === past.run) {
      if (to.at > past.at) { // Forward: there is nothing to do again, so step straight back
        const here = past.at;
        past.at = to.at;
        try { travel(here); } catch { past.dead = true; }
        return;
      }
      n = past.at - to.at;
      past.at = to.at;
    } else { // left over from before a reload: this is now the bottom
      past.run = newRun();
      past.at = 0;
    }
    past.still = !!e.hasUAVisualTransition;
    while (n-- > 0) back();
    past.still = false;
    follow();
  });

  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-go],[data-back],[data-tab],[data-close],[data-set]');
    if (!el || !root()?.contains(el)) return;
    e.preventDefault();
    if ('back' in el.dataset) back();
    else if ('close' in el.dataset) closeOverlay();
    else if (el.dataset.tab) selectTab(el.dataset.tab);
    else if (el.dataset.set) { const [k, v] = el.dataset.set.split('='); if (k === 'theme') S.prefs.theme = v; S.set({ [k]: v }); }
    else if (el.dataset.go) go(el.dataset.go);
  });

  S.set = (patch) => {
    Object.assign(state, patch);
    const host = root();
    host.dataset.theme = state.theme; host.dataset.colors = state.colors ?? ''; host.dataset.platform = state.platform; host.lang = state.lang;
    paint('none');
    document.dispatchEvent(new CustomEvent('sakina:set'));
  };

  // #conversations/list?state=empty&lang=tg&theme=day&platform=ios — used by the
  // screenshot tool. `solo` shows one screen without touching the tab stacks.
  S.boot = () => {
    const h = decodeURIComponent(location.hash.slice(1));
    const entry = h ? parse(h) : null;
    const p = entry?.params ?? {};
    for (const k of ['lang', 'theme', 'platform', 'colors']) if (p[k]) state[k] = p[k];
    if (p.theme) S.prefs.theme = p.theme; else if (S.prefs.theme === 'phone') state.theme = phoneTheme();
    Object.assign(past, { run: newRun(), at: 0, hash: location.hash, moving: null });
    if (entry?.id && screens.has(entry.id)) {
      // Stand in the screen's own tab, so that what is opened from it and Back from there make sense.
      const { tab, dept } = screens.get(entry.id);
      state.tab = tab ?? (dept === 'arrival' ? 'arrival' : 'chats');
      state.overlay = null;
      state.solo = entry;
    } else if (screens.has(TAB_ROOTS.arrival)) state.tab = 'arrival'; // the app starts where a new person does
    S.set({});
  };
})();
