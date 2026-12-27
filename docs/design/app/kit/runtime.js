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
    el.className = `page kind-${def?.kind ?? 'page'} ${def?.tab ? 'has-tabbar ' : ''}${extra}`;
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
   * The open sections lie side by side in the order of the tab bar, and changing
   * section moves that strip: with all four, from Чаты to Профиль it runs through Звонки and Обзор.
   * A tap during the run turns the strip from where it is, not from where it was going.
   */
  // Closed for the first version: drawn and kept, but nothing in the app leads to them.
  // Take a name out of this list and the section is back, with everything that opens it.
  const CLOSED = ['calls', 'explore'];
  /** Whether a section can be opened. The gallery still shows the closed ones by their address. */
  S.open = (section) => !CLOSED.includes(section);
  const STRIP = ['chats', 'calls', 'explore', 'profile'].filter(S.open);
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
      at.set(i, picture({ id: TAB_ROOTS[STRIP[i]], params: { ...left?.params }, place: left?.place }, 'passing'));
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

  /* ---- pages -----------------------------------------------------------------
   * One page lies on the other. One number says how far the upper one has gone to the right: 0 it
   * covers everything, 1 it is off the screen. The page beneath, the dark on it and the tab bar,
   * which belongs to the page it is drawn on, follow from that number, so a page that opens, one
   * that goes and one under a finger are the same picture. docs/MOTION.md; the times and the dark
   * are variables in kit.css ("movement"), so that a platform can tune them.
   */
  let turn = null; // { over, under, shade, bar, before, fresh, last } while two pages are seen
  const current = () => root().querySelector(':scope > .page:not(.leaving)');
  const barOf = () => root().querySelector(':scope > .tabbar');
  const look = (name) => getComputedStyle(root()).getPropertyValue(name).trim();
  const ms = (name) => { const v = look(name); return parseFloat(v) * (v.endsWith('ms') ? 1 : 1000) || 0; };

  /** A page as it is, without life: nothing in it wakes up and nobody takes it for the page itself. */
  const picture = (entry, extra = '') => {
    const el = page(entry, `leaving ${extra}`, false);
    el.inert = true;
    root().prepend(el);
    S.kit.dress?.(el);
    const body = el.querySelector(':scope > .body');
    if (body && entry.place) body.scrollTop = entry.place.end ? body.scrollHeight : entry.place.y;
    // For whoever adds something to a page on 'painted', which is not sent for a picture.
    root().dispatchEvent(new CustomEvent('pictured', { bubbles: true, detail: { entry, el } }));
    return el;
  };

  const across = (x) => `translate3d(${(x * 100).toFixed(3)}%, 0, 0)`;
  /** [element, how it looks with the upper page `gone` that far] for everything that moves. */
  const parts = () => [
    [turn.over, (gone) => ({ transform: across(gone) })],
    turn.under && [turn.under, (gone) => ({ transform: across((gone - 1) * turn.shift) })],
    // The dark holds until the upper page is nearly away. Falling evenly, it would pass through the tone of
    // the page above half way, and by day the edge between a list and a chat would be gone just there.
    [turn.shade, (gone) => ({ opacity: String(((1 - gone ** 3) * turn.dim).toFixed(3)) })],
    turn.bar && turn.bar.dataset.turn !== 'still' && [turn.bar, (gone) => ({ transform: across(turn.bar.dataset.turn === 'over' ? gone : (gone - 1) * turn.shift) })],
  ].filter(Boolean);
  const STEPS = [0, 0.2, 0.4, 0.6, 0.8, 1];
  const moves = (el) => el.getAnimations().filter((a) => a.id === 'turn');
  const calm = (el) => { for (const a of moves(el)) a.cancel(); el.style.transform = ''; el.style.opacity = ''; };

  const gone = () => new DOMMatrixReadOnly(getComputedStyle(turn.over).transform).m41 / root().clientWidth;
  /** Still, where the finger has it. */
  const stand = (at) => { turn.last = null; for (const [el, frame] of parts()) { calm(el); Object.assign(el.style, frame(at)); } };
  /** From there to there by itself, and then only one page is left. */
  const run = (from, to, time) => {
    const easing = look('--page-curve') || 'ease-out';
    for (const [el, frame] of parts()) { calm(el); el.animate(STEPS.map((k) => frame(from + (to - from) * k)), { duration: time, easing, fill: 'both', id: 'turn' }); }
    // The movement itself says when it is over, not a clock beside it: paused for a picture, it stays.
    // The dark is asked, because a page or the bar may be drawn again on the way.
    const last = (turn.last = moves(turn.shade)[0]);
    last.finished.then(() => { if (turn?.last === last) settleTurn(); }, () => {});
  };

  /** `bar`: whose the tab bar is. 'over' or 'under', or 'still' when both pages have it. */
  const begin = (over, under, bar, before) => {
    const shade = document.createElement('div');
    shade.className = 'shade';
    root().append(shade);
    turn = { over, under, shade, before, bar: bar ? barOf() : null, dim: parseFloat(look('--page-dim')) || 0, shift: parseFloat(look('--page-shift')) || 0 };
    over.dataset.turn = 'over';
    if (under) under.dataset.turn = 'under';
    if (bar) turn.bar.dataset.turn = bar;
    if (!before) return; // a finger has it
    const t = turn;
    t.fresh = true; // until a frame has been drawn nobody has seen the new page
    requestAnimationFrame(() => { t.fresh = false; });
  };
  /** Two pages become one: the one that was leaving is gone, and the other stands in its place. */
  const settleTurn = () => {
    if (!turn) return;
    const { over, under, shade, bar } = turn;
    turn = null;
    shade.remove();
    const left = [over, under].find((el) => el?.classList.contains('leaving'));
    const barLeft = bar && left?.dataset.turn === bar.dataset.turn;
    left?.remove();
    for (const el of [over, under, bar]) {
      if (!el || el === left) continue;
      calm(el);
      delete el.dataset.turn;
    }
    if (barLeft) drawBar();
  };
  /** The bar for the page that is there now, or for `entry`. One that is on its way goes on from where it was. */
  const drawBar = (entry) => {
    const was = barOf();
    if (!was || !S.kit.tabbar) return;
    const box = document.createElement('div'); // not a template: what is made in one belongs to no document yet, and cannot be moved
    box.innerHTML = S.kit.tabbar(context(entry ?? state.solo ?? top()), screens.get((entry ?? drawn)?.id)?.tab);
    const bar = box.firstElementChild;
    root().style.setProperty('--tab-n', bar.children.length); // the bar is as wide as its tabs need
    if (turn?.bar === was) { goOn(was, bar); turn.bar = bar; }
    was.replaceWith(bar);
  };
  /** A page or a bar drawn again while it moves goes on moving. */
  const goOn = (was, el) => {
    el.dataset.turn = was.dataset.turn;
    el.style.transform = was.style.transform;
    for (const a of moves(was)) {
      const b = el.animate(a.effect.getKeyframes(), { ...a.effect.getTiming(), id: 'turn' });
      if (a.startTime === null) b.currentTime = a.currentTime; else b.startTime = a.startTime;
      if (a.playState === 'paused') b.pause();
    }
  };

  let released = false; // Back comes from a finger that has just let go, so there is less of the way left
  function paint(motion = 'none') {
    const host = root(); if (!host) return;
    const entry = state.solo ?? top();
    const def = screens.get(entry.id);
    const overlayDef = def && ['sheet', 'dialog'].includes(def.kind) ? def : null;
    const base = overlayDef ? parse(overlayDef.over ?? TAB_ROOTS.chats) : entry;
    const baseDef = screens.get(base.id);
    // A tap during the run turns the strip; anything else ends it first.
    const turning = motion === 'section' && strip && !reduced();
    if (!turning) settleStrip();
    let old = current();
    let from = 0; // how far the page in front has already gone
    if (motion !== 'none' && turn) {
      if (motion === 'pop' && turn.over === old) from = gone(); // it was still opening, or a finger has it
      else if (turn.fresh) {
        // back() and at once go(): nobody saw the page in between, so the one still in sight makes the way.
        const seen = turn.over === old ? turn.under : turn.over;
        seen.classList.remove('leaving');
        seen.inert = false;
        old.remove();
        old = seen;
        drawn = turn.before;
        drawBar();
      }
      settleTurn();
    }
    if (motion !== 'none' && !turning) host.querySelectorAll(':scope > .page.leaving').forEach((n) => n.remove());
    const held = motion === 'none' ? keyOf(document.activeElement) : null;
    const listOf = (el) => el?.querySelector(':scope > .body:not(.chat)'); // a chat keeps its own place
    if (drawn && old?.dataset.screen === drawn.id) {
      const body = old.querySelector(':scope > .body');
      drawn.y = listOf(old)?.scrollTop ?? 0;
      if (body) drawn.place = { y: body.scrollTop, end: body.matches('.chat') && body.scrollHeight - body.scrollTop - body.clientHeight < 2 };
    }
    const next = page(base);
    const before = drawn;
    if (motion !== 'none' && base.y) queueMicrotask(() => { const body = listOf(next); if (body && !body.scrollTop) body.scrollTop = base.y; });
    drawn = base;
    host.dataset.tabbar = baseDef?.tab ? 'on' : 'off';
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());
    if (motion !== 'none') host.querySelectorAll(':scope > .away').forEach((n) => n.remove()); // the page's own movement is enough

    const place = (tab) => STRIP.indexOf(tab);
    const between = motion === 'section' && old && !past.still && !reduced() && place(shown) >= 0 && place(state.tab) >= 0 && shown !== state.tab;
    if (between) hold(slide(host, place(shown), place(state.tab), old, next), 'strip');
    else if (motion !== 'none' && !past.still) hold();
    if (motion === 'section' && !between) motion = place(state.tab) >= 0 ? 'push' : 'pop'; // in through sign-in, and out again
    shown = state.tab;
    if (between) drawBar(); // the strip moves the pages, and the bar stands
    // `still`: the phone has already slid the page itself (a swipe from the edge).
    else if (motion === 'none' || past.still || reduced() || !old) {
      if (motion === 'none' && turn && [turn.over, turn.under].includes(old) && old.dataset.screen === next.dataset.screen) {
        goOn(old, next);
        turn[turn.over === old ? 'over' : 'under'] = next;
        old.replaceWith(next);
        if (baseDef?.tab || !turn.bar) drawBar(); // otherwise it is the other page's, and leaves with that
      } else {
        settleTurn();
        host.querySelectorAll(':scope > .page').forEach((n) => n.remove());
        host.prepend(next);
        drawBar();
      }
    } else {
      const had = old.classList.contains('has-tabbar');
      const has = !!baseDef?.tab;
      const pop = motion === 'pop';
      old.classList.add('leaving');
      old.inert = true;
      if (pop) host.prepend(next); else old.after(next);
      if (has || !had) drawBar(); // a bar that leaves with its page is drawn again when it has gone
      const bar = has && had ? 'still' : has || had ? (has === pop ? 'under' : 'over') : '';
      begin(pop ? old : next, pop ? next : old, bar, before);
      if (pop) run(from, 1, released ? Math.max(ms('--page-go-least'), ms('--page-go') * (1 - from)) : Math.max(ms('--page-go-least'), ms('--page-time') * (1 - from)));
      else run(1, 0, ms('--page-time'));
    }
    if (overlayDef) openOverlay(entry);
    else if (state.overlay) openOverlay(state.overlay);
    if (motion !== 'none') { returnTo = null; focusIn(next); } else if (held) refocus(held);
    host.dispatchEvent(new CustomEvent('painted', { bubbles: true, detail: entry }));
    follow();
  }

  /* ---- a finger on the page ---------------------------------------------------
   * kit.js knows which fingers may take a page (GESTURES) and says how far they are; what that
   * does to the pages is here. The page follows exactly, and the one it goes back to is drawn
   * once, when the finger takes it.
   */
  const AWAY = 1 / 3; // let go past a third of the width it leaves,
  const FLICK = 1; // or faster than one width a second. The other way as fast, it stays.
  let finger = null; // { turn, width, from, own, still }

  /** Where Back leads from here: the same answer back() gives. */
  const beneath = () => {
    if (stack().length > 1) return stack().at(-2);
    if (!['chats', 'arrival'].includes(state.tab)) return state.stacks.chats?.at(-1) ?? { id: TAB_ROOTS.chats, params: {} };
    return state.solo ? top() : null;
  };
  S.drag = {
    /** `own`: there is no page to go back to, only something of the page's own to close. It gives a third as much. */
    start(own = false) {
      const host = root();
      const over = current();
      if (!over || strip || host.querySelector(':scope > .overlay')) return false;
      const to = own ? null : beneath();
      if (!own && !to) return false;
      finger = { own, width: host.clientWidth, from: 0, still: reduced() };
      if (finger.still) return true; // nothing follows; letting go still counts
      if (turn && turn.over !== over) settleTurn(); // the last one is still on its way out
      if (turn) finger.from = gone(); // it is still opening, or on its way home: taken from where it is
      else {
        const has = over.classList.contains('has-tabbar');
        const under = to && picture(to);
        const will = !!under?.classList.contains('has-tabbar');
        if (will && !has) { drawBar(to); barOf().inert = true; } // its bar comes with it
        begin(over, under, will && has ? 'still' : will ? 'under' : has ? 'over' : '');
      }
      finger.turn = turn;
      stand(finger.from);
      hold(Infinity);
      return true;
    },
    move(px) {
      if (!finger || finger.still || !turn || finger.turn !== turn) return;
      const at = finger.from + (px / finger.width) * (finger.own ? 1 / 3 : 1);
      stand(Math.min(1, Math.max(0, at)));
    },
    /** `speed` in px a millisecond, to the right. */
    end(px, speed) {
      const f = finger;
      finger = null;
      if (!f) return;
      if (!f.still && (!turn || f.turn !== turn)) { hold(); return; } // the page went another way meanwhile
      const pace = (speed * 1000) / f.width;
      if (pace > -FLICK && (f.from + px / f.width > AWAY || (pace > FLICK && px > 0))) {
        released = true;
        try { if (f.own) mayLeave(); else back(); } finally { released = false; }
      }
      if (!f.still && turn && turn.over === current()) { // it stays: let go early, or the page had something to close first
        const at = gone();
        const time = Math.max(ms('--page-home-least'), ms('--page-home') * at);
        run(at, 0, time);
        hold(time);
      }
    },
  };

  /**
   * A page that has just arrived takes no taps, or the second tap of a double tap presses something on it.
   * The same for what a sheet lay on. During the strip only the pages are held: the bar turns it (stage.css).
   */
  let holding = 0;
  const hold = (time = 330, what = 'all') => {
    root().dataset.moving = what;
    clearTimeout(holding);
    if (time < Infinity) holding = setTimeout(() => { delete root().dataset.moving; }, time);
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
    // One sheet after another: the dark stays as it is and does not come a second time.
    const was = host.querySelector(':scope > .scrim, :scope > .away > .scrim');
    const dark = was ? getComputedStyle(was).opacity : '0';
    host.querySelectorAll(`:scope > .scrim, :scope > .overlay${entering ? ', :scope > .away' : ''}`).forEach((n) => n.remove());
    const def = screens.get(entry.id);
    const scrim = document.createElement('div');
    scrim.className = 'scrim'; scrim.dataset.close = '';
    scrim.style.setProperty('--from-dark', dark);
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

  /**
   * A sheet leaves the way it came. The page under it is drawn anew at once; what goes down is a copy
   * without life, one level deeper, so that whoever looks for an open sheet (#phone > .overlay) finds
   * none. Its size is written on it, because a rule for the open sheet may not reach it there.
   * Call it before the paint, and what it gives back after.
   */
  const sheetLeaves = () => {
    const host = root();
    const sheet = host.querySelector(':scope > .overlay.kind-sheet');
    if (!sheet || reduced()) return () => {};
    const dark = host.querySelector(':scope > .scrim');
    const high = sheet.offsetHeight;
    const from = Math.min(high, Math.max(0, new DOMMatrixReadOnly(getComputedStyle(sheet).transform).m42)); // pulled, or still rising
    const time = Math.max(ms('--sheet-out-least'), ms('--sheet-out') * (1 - from / high));
    const away = document.createElement('div');
    away.className = 'away';
    away.inert = true;
    away.setAttribute('aria-hidden', 'true');
    away.style.setProperty('--sheet-out', `${Math.round(time)}ms`);
    away.style.setProperty('--from-y', `${from}px`);
    away.style.setProperty('--from-dark', dark ? getComputedStyle(dark).opacity : '1');
    const copy = sheet.cloneNode(true);
    const places = [sheet, ...sheet.querySelectorAll('*')].map((n) => [n.scrollTop, n.scrollLeft, n.offsetHeight]);
    // A copied radio with the same name would take the choice from the one on the page.
    for (const n of [copy, ...copy.querySelectorAll('[id], [name]')]) { if (!n.closest('svg')) { n.removeAttribute('id'); n.removeAttribute('name'); } }
    copy.classList.remove('enter');
    Object.assign(copy.style, { transform: '', transition: '', height: `${high}px` });
    [...copy.children].forEach((n, i) => { if (sheet.children[i].offsetHeight) Object.assign(n.style, { flex: 'none', height: `${sheet.children[i].offsetHeight}px` }); });
    const scrim = document.createElement('div');
    scrim.className = 'scrim';
    away.append(scrim, copy);
    return () => {
      host.querySelectorAll(':scope > .away').forEach((n) => n.remove());
      host.append(away);
      [copy, ...copy.querySelectorAll('*')].forEach((n, i) => { const [y, x] = places[i]; if (y) n.scrollTop = y; if (x) n.scrollLeft = x; });
      // A word that breathes inside it never ends, so only what does end is waited for.
      const ends = away.getAnimations({ subtree: true }).filter((a) => a.effect.getComputedTiming().endTime !== Infinity);
      Promise.allSettled(ends.map((a) => a.finished)).then(() => away.remove());
    };
  };

  function closeOverlay() {
    if (state.solo) return;
    const leave = sheetLeaves();
    state.overlay = null;
    if (['sheet', 'dialog'].includes(screens.get(top().id)?.kind)) stack().pop();
    paint('none');
    if (returnTo) refocus(returnTo);
    returnTo = null;
    leave();
    hold(); // the second tap of a double tap on the cross would press what the sheet lay on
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
      const leave = sheetLeaves();
      if (under.id !== stack()[0].id) stack().push(under);
      paint('none');
      leave();
      hold();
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
      const leave = already ? sheetLeaves() : null; // otherwise the page's own movement is enough
      state.solo = null; state.overlay = null; state.stacks[name] = undefined;
      paint(already ? 'none' : 'pop');
      if (leave) { leave(); hold(); }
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
    settleTurn();
    root().querySelectorAll(':scope > .away').forEach((n) => n.remove());
    S.set({});
  };
})();
