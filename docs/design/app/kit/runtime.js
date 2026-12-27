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
    strip: null,  // { from, to, duration, easing } while the strip of sections moves, from before 'painted'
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
   *   parts(c) { return { before, rows, after, left } }, // for a long page, what render() gives in parts: rows is a
   *                                  // list of functions, one for each thing in the body. Made a few at a time under a
   *                                  // finger. left(n): only for a page that opens at its end. Then the last row is
   *                                  // made first, and no more of them than fill the phone: the n first ones were left out
   *   mount(el, c) {},               // optional behaviour
   *   keep: true,                    // with a mount: the page may wait out of sight and be come back to as it is.
   *                                  // mount is not run again, so nothing in it may stop while the page waits
   *   refresh(el, c) { return true },// brings the page it made up to date in place, instead of being drawn again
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

  /* What each page was drawn from: its entry, the words render() gave, and how it is woken (mount). By that a page
   * is known again: what would be drawn the same is not drawn again. */
  const made = new WeakMap();
  const blank = (entry, extra) => {
    const def = screens.get(entry.id);
    const el = document.createElement('section');
    el.className = `page kind-${def?.kind ?? 'page'} ${def?.tab ? 'has-tabbar ' : ''}${extra}`;
    el.dataset.screen = entry.id;
    return el;
  };
  const know = (el, entry, c, text) => {
    const def = screens.get(entry.id);
    made.set(el, { entry, def, text, mount: () => def.mount?.(el, c), awake: false });
    note(el);
  };
  const page = (entry, extra = '', awake = true) => {
    const def = screens.get(entry.id);
    const c = context(entry);
    const el = blank(entry, extra);
    if (!def) { el.innerHTML = `<div class="missing-screen">${esc(entry.id)}</div>`; missing.add(`screen ${entry.id}`); return el; }
    const text = def.render(c);
    el.innerHTML = text;
    know(el, entry, c, text);
    if (awake) wake(el);
    return el;
  };
  const wake = (el) => { const m = made.get(el); if (m && !m.awake) { m.awake = true; queueMicrotask(m.mount); } };
  /** Whether this page is what would be drawn for `entry` now. One that can, brings itself up to date. */
  const asDrawn = (el, entry) => {
    const m = made.get(el);
    if (m?.entry !== entry || m.stale) return false;
    if (m.until > performance.now()) return true; // built or looked through a moment ago under a finger, and nothing has changed since
    return m.awake && m.def.refresh ? m.def.refresh(el, context(entry)) === true : m.text === m.def.render(context(entry));
  };
  /** Whether this very page may be shown again. A screen with a mount of its own counts on being made anew, unless it says otherwise. */
  const lasts = (el) => { const m = made.get(el); return !!m && (!m.awake || !m.def.mount || !!m.def.keep); };
  /** What a style sheet would otherwise have to ask with :has(), which costs a pass over the page at every change:
   *  data-ground=chat for a chat; data-leave=back or cross for a page that a finger can take (kit.js). */
  const note = (el) => {
    if (el.querySelector(':scope > .body.chat')) el.dataset.ground = 'chat';
    const leave = el.querySelector(':scope > header [data-back]') ? 'back' : el.querySelector(':scope > header > .ib:first-child') ? 'cross' : '';
    if (leave) el.dataset.leave = leave;
  };

  const TAB_ROOTS = { arrival: 'arrival/language', chats: 'conversations/list', calls: 'people/calls', explore: 'people/explore', profile: 'you/profile' };
  S.TAB_ROOTS = TAB_ROOTS;

  const stack = () => (state.stacks[state.tab] ??= [{ id: TAB_ROOTS[state.tab], params: {} }]);
  const top = () => stack()[stack().length - 1];
  const lastOf = (tab) => (state.stacks[tab] ??= [{ id: TAB_ROOTS[tab], params: {} }]).at(-1);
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
  let strip = null; // { at: Map(index -> page), from, to, run, timer }

  /** How far a movement has come, 0 to 1. Asked of the movement and not of the element, which would be styled for the answer. */
  const come = (a) => a.effect.getComputedTiming().progress ?? 1;
  /** Where the strip stands now, in sections: 0 is Чаты, 1.5 is halfway from Звонки to Обзор. */
  const standing = () => strip.from + (strip.to - strip.from) * come(strip.run);
  const settleStrip = () => {
    if (!strip) return;
    clearTimeout(strip.timer);
    const { at, to } = strip;
    strip = null;
    S.strip = null;
    for (const [i, el] of at) { calm(el); if (i !== to) retire(el, !el.classList.contains('passing')); else el.classList.remove('leaving'); }
    ask();
  };

  function slide(host, from, to, old, next) {
    const start = strip ? standing() : from;
    const at = strip?.at ?? new Map([[from, old]]);
    if (strip) clearTimeout(strip.timer);
    if (at.get(to) !== next) at.get(to)?.remove(); // it was only passing: here is the page itself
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
      if (!el.isConnected) host.prepend(el);
      const place = (x) => `translate3d(${((i - x) * 100).toFixed(3)}%, 0, 0)`;
      move(el, [{ transform: place(start) }, { transform: place(to) }], { duration: time, easing: GLIDE, fill: 'both' });
    }
    strip = { at, from: start, to, run: moving.get(next), timer: setTimeout(settleStrip, time + 20) };
    S.strip = { from: start, to, duration: time, easing: GLIDE }; // for whatever goes along with it: the bar's pill, the lens
    return time;
  }

  /* ---- pages -----------------------------------------------------------------
   * One page lies on the other. One number says how far the upper one has gone to the right: 0 it
   * covers everything, 1 it is off the screen. The page beneath, the dark on it and the tab bar,
   * which belongs to the page it is drawn on, follow from that number, so a page that opens, one
   * that goes and one under a finger are the same picture. docs/MOTION.md; the times and the dark
   * are variables in kit.css ("movement"), so that a platform can tune them.
   */
  let turn = null; // { over, under, shade, bar, before, fresh, at } while two pages are seen; at: a number, or { from, to, run }
  const current = () => root().querySelector(':scope > .page:not(.leaving)');
  const barOf = () => root().querySelector(':scope > .tabbar');
  // The variables are read together, before anything is changed. Asked for in the middle of the work, they would
  // have the browser style the new page once more before its first frame.
  const TUNED = ['--page-time', '--page-curve', '--page-go', '--page-go-least', '--page-home', '--page-home-least', '--page-shift', '--page-dim', '--sheet-out', '--sheet-out-least', '--sheet-out-curve'];
  let tuned = {};
  // They differ by platform and by theme and by nothing else, so in the first frame of a movement nothing is asked at
  // all: the answer is there from the last time, and is looked up again when nothing moves (rest).
  let tunedFor = '';
  const tune = (again) => {
    const now = `${root().dataset.platform} ${root().dataset.theme}`;
    if (!again && now === tunedFor) return;
    const is = getComputedStyle(root());
    tuned = Object.fromEntries(TUNED.map((n) => [n, is.getPropertyValue(n).trim()]));
    tunedFor = now;
  };
  const look = (name) => tuned[name] ?? '';
  const ms = (name) => { const v = look(name); return parseFloat(v) * (v.endsWith('ms') ? 1 : 1000) || 0; };

  /** A page as it is, without life: nothing in it wakes up and nobody takes it for the page itself. */
  const picture = (entry, extra = '') => {
    const el = page(entry, `leaving ${extra}`, false);
    el.setAttribute('aria-hidden', 'true');
    root().prepend(el);
    dress(el, entry);
    return el;
  };
  /** What a page needs once it is in place, though nobody has come to it yet. */
  const dress = (el, entry) => {
    S.kit.dress?.(el);
    const body = el.querySelector(':scope > .body');
    if (body && entry.place) body.scrollTop = entry.place.end ? body.scrollHeight : entry.place.y;
    // For whoever adds something to a page on 'painted', which is not sent for a picture.
    root().dispatchEvent(new CustomEvent('pictured', { bubbles: true, detail: { entry, el } }));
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
  // element -> the one movement that carries it. getAnimations() would tell it too, but styles everything first.
  const moving = new WeakMap();
  const move = (el, frames, timing) => { moving.get(el)?.cancel(); const a = el.animate(frames, timing); moving.set(el, a); return a; };
  const free = (el) => { moving.get(el)?.cancel(); moving.delete(el); };
  const calm = (el) => { free(el); el.style.transform = ''; el.style.opacity = ''; };

  /** How far the upper page has gone. */
  const gone = () => (typeof turn.at === 'number' ? turn.at : turn.at.from + (turn.at.to - turn.at.from) * come(turn.at.run));
  /** Still, where the finger has it. The movement it may have been in is ended once, when the finger takes it. */
  const stand = (at, taken) => { turn.at = at; for (const [el, frame] of parts()) { if (taken) calm(el); Object.assign(el.style, frame(at)); } };
  /** From there to there by itself, and then only one page is left. */
  const run = (from, to, time) => {
    const easing = look('--page-curve') || 'ease-out';
    for (const [el, frame] of parts()) { calm(el); move(el, STEPS.map((k) => frame(from + (to - from) * k)), { duration: time, easing, fill: 'both', id: 'turn' }); }
    // The movement itself says when it is over, not a clock beside it: paused for a picture, it stays.
    // The dark is asked, because a page or the bar may be drawn again on the way.
    const last = moving.get(turn.shade);
    turn.at = { from, to, run: last };
    last.finished.then(() => { if (turn?.at.run === last) settleTurn(true); }, () => {});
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
    if (!under) for (const el of waits()) el.style.transform = across(-1); // it leads nowhere, so nothing is seen beneath
    if (before) unseen(turn); // otherwise a finger has it
  };
  /** Until a frame has been drawn nobody has seen where this leads. */
  const unseen = (t) => { t.fresh = true; requestAnimationFrame(() => { t.fresh = false; }); };
  /** Two pages become one: the one that was leaving is gone, and the other stands in its place.
   *  `landed`: it has just come to rest by itself. Everything stands where it will stand, so what the pages and the
   *  bar carried on the way is taken off them in the frames after it, one at a time, and not all in the frame in
   *  which they land. Whoever moves anything next has it done first (tidied). */
  const settleTurn = (landed) => {
    tidied();
    if (!turn) return;
    const { over, under, shade, bar } = turn;
    turn = null;
    const left = [over, under].find((el) => el?.classList.contains('leaving'));
    const barLeft = bar && left?.dataset.turn === bar.dataset.turn;
    const off = (el) => { calm(el); delete el.dataset.turn; };
    tidy.push(() => shade.remove()); // first: it lies over a page that is no longer marked as the upper one
    if (barLeft) tidy.push(() => drawBar()); // it lies under the page that landed, or beside it
    for (const el of [over, under, !barLeft && bar]) if (el && el !== left) tidy.push(() => off(el));
    if (!under) tidy.push(() => { for (const el of waits()) aside(el); });
    if (left) { retire(left, left === under); tidy.push(() => { free(left); delete left.dataset.turn; }); } // aside it goes by a style of its own
    if (landed) requestAnimationFrame(tidyNext); else tidied(); // twice: a movement ends at the start of a frame, and the first one is that same frame
    ask();
  };
  const tidy = [];
  const tidied = () => { for (const job of tidy.splice(0)) job(); };
  const tidyNext = () => requestAnimationFrame(() => { tidy.shift()?.(); if (tidy.length) tidyNext(); });
  let barText = '';
  /** The bar for the page that is there now, or for `entry`. One that is on its way goes on from where it was. */
  const drawBar = (entry, changed) => {
    const was = barOf();
    if (!was || !S.kit.tabbar) return;
    const text = S.kit.tabbar(context(entry ?? state.solo ?? top()), screens.get((entry ?? drawn)?.id)?.tab);
    if (changed && text === barText) return; // only if it is another one now
    barText = text;
    const box = document.createElement('div'); // not a template: what is made in one belongs to no document yet, and cannot be moved
    box.innerHTML = text;
    const bar = box.firstElementChild;
    root().style.setProperty('--tab-n', bar.children.length); // the bar is as wide as its tabs need
    if (turn?.bar === was) { goOn(was, bar); turn.bar = bar; }
    was.replaceWith(bar);
  };
  /** A page or a bar drawn again while it moves goes on moving. */
  const goOn = (was, el) => {
    el.dataset.turn = was.dataset.turn;
    el.style.transform = was.style.transform;
    const a = moving.get(was);
    if (a) {
      const b = move(el, a.effect.getKeyframes(), { ...a.effect.getTiming(), id: 'turn' });
      if (a.startTime === null) b.currentTime = a.currentTime; else b.startTime = a.startTime;
      if (a.playState === 'paused') b.pause();
    }
  };

  /* ---- who can be read and reached --------------------------------------------
   * Only what is in front: the open sheet, or else the page in front and its bar. The rest is told so with
   * aria-hidden. Not with `inert`: that is inherited, so every element of the page would be styled again, in the
   * first frame of a movement and once more at its end. What `inert` did besides is done by the veil, which takes
   * the fingers (hold), and by two rules for the keyboard at the end of this part.
   */
  const layerOf = () => root().querySelector(':scope > .overlay');
  const cover = () => {
    const layer = layerOf();
    const owner = (n) => (turn?.bar === n && n.dataset.turn !== 'still' ? turn[n.dataset.turn] : n); // a bar goes with its page
    const all = [...root().querySelectorAll(':scope > .page, :scope > .tabbar')];
    const shut = all.filter((n) => layer || owner(n)?.classList.contains('leaving'));
    for (const n of all) if (!shut.includes(n)) { n.removeAttribute('aria-hidden'); if (n.inert) n.inert = false; } // Escape right after Tab (below)
    for (const n of shut) {
      if (n.contains(document.activeElement)) focusIn(layer ?? current()); // before it is hidden, or a browser refuses to hide it
      n.setAttribute('aria-hidden', 'true');
    }
  };
  // Tab goes past what is covered, both ways. It is made inert for the length of that one step.
  document.addEventListener('keydown', (e) => {
    const host = root();
    if (e.key !== 'Tab' || e.defaultPrevented || e.altKey || e.ctrlKey || e.metaKey || !drawn || !host) return;
    const layer = layerOf();
    if (layer) { // and does not leave an open sheet, or what is said over it
      const all = [layer, ...host.querySelectorAll(':scope > .snack-host')].flatMap((n) => [...n.querySelectorAll('a[href], button, input, textarea, select, [tabindex]')])
        .filter((n) => n.tabIndex >= 0 && !n.disabled && n.getClientRects().length && getComputedStyle(n).visibility === 'visible');
      const stop = (n) => (n?.type === 'radio' ? `radio ${n.name}` : n); // a group of them is one stop
      const [end, start] = e.shiftKey ? [all[0], all.at(-1)] : [all.at(-1), all[0]];
      const at = document.activeElement;
      if (start && (stop(at) === stop(end) || (e.shiftKey && at === layer))) {
        e.preventDefault();
        (all.find((n) => stop(n) === stop(start) && n.checked) ?? start).focus();
        return;
      }
    }
    const shut = [...host.querySelectorAll(':scope > [aria-hidden=true]')].filter((n) => !n.inert);
    for (const n of shut) n.inert = true;
    setTimeout(() => { for (const n of shut) n.inert = false; });
  });
  // However it got there, the focus does not stay in what is covered.
  document.addEventListener('focusin', (e) => {
    if (drawn && e.target.closest?.('#phone > [aria-hidden=true]')) { const to = layerOf() ?? current(); if (to) focusIn(to); }
  });

  /* ---- a page that waits --------------------------------------------------------
   * Nothing is worked at while something moves, and the least of all in its first frame. So the page Back leads
   * to and, at the start of a section, the other section lie ready under the page in front: built, dressed
   * ('pictured'), painted, and as far aside as the page beneath stands when a movement begins. `leaving ready`
   * says so. After a push it is the page that was just left; otherwise one is made when nobody has touched
   * anything for a quarter of a second and nothing moves, one thing at a time.
   */
  const REST = 250; // ms without a touch, a key or a scroll,
  const WRITING = 1000; // and longer while somebody writes: the next letter must not have to wait
  const SEEN = 1000; // how long a page that was looked through under a finger is taken as it is, unless whenStill() says otherwise
  const waiting = new Set();
  let begun = null; // { entry, run, el }: the one that is being made (rest)
  const roomy = !(navigator.deviceMemory <= 2);
  const aside = (el) => {
    el.classList.add('leaving', 'ready');
    el.setAttribute('aria-hidden', 'true');
    el.style.transform = 'translate3d(-33.33%, 0, 0)';
  };
  const park = (el) => { aside(el); waiting.add(el); };
  /** Every page that lies out of sight under the one in front, also one that is half made or made for nothing. */
  const waits = () => root().querySelectorAll(':scope > .page.ready:not(.gone)');
  /** The page for `entry` that waits, if it is still what would be drawn. It is `leaving` until it is in front. */
  const take = (entry) => {
    if (begun?.entry === entry) { const { run } = begun; begun = null; while (!run.next(true).done); }
    for (const el of waiting) {
      if (made.get(el).entry !== entry) continue;
      waiting.delete(el);
      if (el.isConnected && asDrawn(el, entry)) { el.classList.remove('ready'); el.style.transform = ''; return el; }
      el.remove();
    }
    return null;
  };
  /** A page that is no longer seen. One that was beneath may wait there. One that is long is taken out later: that costs a frame. */
  const retire = (el, beneath) => {
    if (beneath && roomy && lasts(el)) { park(el); return; }
    if (!made.get(el)?.def.keep) { el.remove(); return; }
    root().querySelectorAll(':scope > .page.gone').forEach((n) => n.remove());
    el.classList.add('leaving', 'ready', 'gone');
    el.setAttribute('aria-hidden', 'true');
    el.style.transform = across(1);
  };
  /** What waits was drawn for another size of phone or of text (kit.js tells): it is drawn again before it is used.
   *  `all`: the page in front too. */
  S.stale = (all) => {
    toss();
    begun?.el?.remove();
    begun = null;
    for (const el of root()?.querySelectorAll(`:scope > .page${all ? '' : '.leaving'}`) ?? []) if (made.has(el)) made.get(el).stale = true;
    if (drawn) ask();
  };

  const jobs = new Set();
  /** Work for when nothing happens: one short piece of it at a time. `job` gives back true while there is more to do.
   *  Without a job: something a page shows has changed, so look through the pages that wait. */
  S.whenStill = (job) => {
    if (job) jobs.add(job);
    else {
      for (const el of [...waiting, turn?.under]) if (el && made.get(el).until) made.get(el).until = 0;
      if (press) press.old = true; // half made, of what was true a moment ago
    }
    ask();
  };
  /** For what comes by itself and not from a finger: a tick, how much of a photo has gone. At once, or as soon as no
   *  finger is down, no list runs and nothing moves: a frame of a movement has no room for a chat that is drawn anew. */
  S.whenCalm = (job) => {
    if (down || turn || strip || root()?.dataset.moving || performance.now() - ran < CALM) setTimeout(() => S.whenCalm(job), CALM); else job();
  };
  const CALM = 100; // ms since the last scroll
  let ran = 0; // when a list last scrolled
  let touched = 0;
  let resting = 0;
  let down = false;
  let sure = false; // what waits was looked through, and nobody has touched anything since
  let ours = 0; // when a job last ran: it may put a page back in its place, and that scroll is nobody's
  const ask = () => { touched = performance.now(); sure = false; resting ||= setTimeout(rested, REST); };
  for (const type of ['pointerdown', 'pointerup', 'scroll', 'keydown']) {
    addEventListener(type, (e) => {
      if (type.startsWith('pointer') && e.isPrimary) down = type === 'pointerdown';
      if (type === 'scroll') ran = performance.now();
      if (drawn && !(type === 'scroll' && performance.now() - ours < 100)) ask();
    }, { capture: true, passive: true });
  }
  // A finger that scrolls is told to have left (pointercancel), though it is still there. When it really goes is said by
  // its touch, and to what it came down on, which may have been drawn anew meanwhile and be in the page no longer.
  const lifted = (e) => { down = e.touches.length > 0; if (drawn) ask(); };
  addEventListener('touchstart', (e) => { for (const type of ['touchend', 'touchcancel']) e.target.addEventListener(type, lifted, { passive: true }); }, { capture: true, passive: true });
  addEventListener('pointercancel', (e) => { if (e.isPrimary && e.pointerType !== 'touch') { down = false; if (drawn) ask(); } }, { capture: true, passive: true });
  const busy = () => turn || strip || root().dataset.moving
    || document.getAnimations().some((a) => a.timeline === document.timeline && a.playState === 'running' && a.effect.getComputedTiming().endTime !== Infinity);
  const rested = () => {
    resting = 0;
    if (!drawn || down) return; // the finger's going up asks again
    const early = (document.activeElement?.matches('input, textarea') ? WRITING : REST) - (performance.now() - touched);
    if (early > 1) { resting = setTimeout(rested, early); return; }
    if (busy()) { ask(); return; }
    if (rest()) resting = setTimeout(rested);
  };
  /** One piece of what is to be done. Gives back whether there may be more. */
  const rest = () => {
    if (press) toss(); // nobody has a finger on it any more
    const over = litter.pop() ?? root().querySelector(':scope > .page.gone');
    if (over) { over.remove(); return true; }
    if (!sure && roomy && !state.solo && !state.overlay) {
      const beside = stack().length === 1 && STRIP.includes(state.tab) ? STRIP.filter((tab) => tab !== state.tab).map(lastOf) : [];
      const want = [beneath(), ...beside].filter((x) => x && x !== drawn && screens.has(x.id));
      for (const el of waiting) if (!want.includes(made.get(el).entry) || !asDrawn(el, made.get(el).entry)) { waiting.delete(el); el.remove(); return true; }
      const next = want.find((x) => ![...waiting].some((el) => made.get(el).entry === x));
      if (begun && begun.entry !== next) { begun.el?.remove(); begun = null; return true; }
      if (next) { // in pieces as well: a finger that comes down in the middle of it waits for one of them and not for the page
        if (!begun) { begun = { entry: next }; begun.run = pieces(begun); }
        const until = performance.now() + PIECE;
        do { if (begun.run.next(false).done) { begun = null; break; } } while (performance.now() < until);
        return true;
      }
      sure = true;
      tune(true);
    }
    for (const job of jobs) {
      const until = performance.now() + PIECE;
      let more;
      do more = job() === true; while (more && performance.now() < until);
      if (!more) jobs.delete(job);
      ours = performance.now();
      return jobs.size > 0;
    }
    return false;
  };

  /* A page somebody is about to open. A finger that lies still on the way into one will most likely lift there, so the
   * page is made under it, as one that waits. When it lifts, the first frame has only to show it. It is made in
   * pieces, each shorter than a frame, and between two of them the finger is asked: gone elsewhere, not one more is
   * made; lifted, the rest is made at once. What was made for nothing is thrown away when nothing happens.
   */
  const SLIP = 8; // px
  const PIECE = 4; // ms of work, after which the finger is asked. The last bit of work may run over it by as much again
  const HURRY = 3; // rows at a time after the lift
  let press = null; // { ref, entry, x, y, off, old, run, el }
  const litter = []; // pages made for nothing
  /** A page in pieces: after each `yield` somebody else may have the phone. A piece leaves the phone styled and laid
   *  out, so that no more than the painting is left to the frame; `next(true)` says that there is no time for that. */
  const pieces = function* (mine) {
    const { entry } = mine;
    const def = screens.get(entry.id);
    const c = context(entry);
    const whole = def.parts ? null : def.render(c);
    const { before, rows, after, left } = def.parts?.(c) ?? { before: whole, after: '' };
    const up = mine.ref && left; // one that waits is compared with what render() gives, so it is made to its beginning
    let hurry = yield;
    const el = (mine.el = blank(entry, ''));
    aside(el);
    el.innerHTML = before + after;
    note(el);
    if (mine.ref) el.dataset.turn = 'over'; // as it will be on its way: set later, it would be styled twice
    const body = el.querySelector(':scope > .body');
    const box = body?.childNodes.length === 1 && body.firstElementChild ? body.firstElementChild : body;
    const all = rows ?? (box && box.childNodes.length === box.children.length ? [...box.children] : []);
    if (!rows && all.length) box.replaceChildren(); // they go in again a few at a time
    const foot = hurry || !body ? [] : [...el.children].slice([...el.children].indexOf(body) + 1); // and what stands under it by itself
    for (const n of foot) n.remove();
    let text = '';
    const put = (list) => {
      if (!rows) { box.append(...list); return; }
      const html = list.map((row) => row()).join('');
      text = up ? html + text : text + html;
      box.insertAdjacentHTML(up ? 'afterbegin' : 'beforeend', html);
    };
    let done = 0;
    const more = (n) => { put(up ? all.slice(Math.max(0, all.length - done - n), all.length - done) : all.slice(done, done + n)); done += n; };
    if (up && hurry) more(HURRY); // lifted before anything was made: laid out in one go with the bars
    root().prepend(el);
    if (foot.length) { el.offsetHeight; hurry = yield; el.append(...foot); }
    if (!hurry) { el.offsetHeight; hurry = yield; }
    // Whoever measures the bars of a page and tells it does so while it is empty, or all of it would be laid out twice.
    if (rows) dress(el, entry);
    while (done < all.length) {
      const missing = all.length - done;
      if (up && done && box.offsetHeight >= body.clientHeight) { left(missing); break; }
      if (!hurry) { el.offsetHeight; hurry = yield; }
      more(!hurry ? 1 : up ? HURRY : missing);
    }
    if (!hurry) { el.offsetHeight; hurry = yield; }
    if (!rows) dress(el, entry);
    else if (entry.place) body.scrollTop = entry.place.end ? body.scrollHeight : entry.place.y;
    if (!hurry) el.offsetHeight;
    know(el, entry, c, whole ?? before + text + after);
    if (mine.ref && !mine.old) made.get(el).until = performance.now() + SEEN;
    waiting.add(el);
  };
  const toss = () => { if (press?.el) { waiting.delete(press.el); litter.push(press.el); } press = null; };
  const askMe = new MessageChannel(); // not a timer: Chrome holds timers back until it knows what a touch is going to be
  askMe.port1.onmessage = () => {
    const mine = press;
    if (!mine?.run || mine.off || mine.up || turn || strip || state.overlay || root().dataset.moving) return;
    const until = performance.now() + PIECE;
    do { if (mine.run.next(false).done) return; } while (performance.now() < until);
    askMe.port2.postMessage(0);
  };
  addEventListener('pointerdown', (e) => {
    toss();
    const way = e.isPrimary && e.button === 0 && drawn && roomy && !turn && !strip ? e.target.closest?.('#phone > .page:not(.leaving) [data-go]') : null;
    const to = way && parse(way.dataset.go);
    if (!to || ['sheet', 'dialog', undefined].includes(screens.get(to.id)?.kind) || Object.values(TAB_ROOTS).includes(to.id) || opened(to) >= 0) return;
    const mine = (press = { ref: way.dataset.go, entry: to, x: e.clientX, y: e.clientY });
    if (performance.now() - ran < CALM) return; // this finger stops a list that runs, and opens nothing
    // From the next frame on: a finger that has not moved by then is not on its way to a scroll.
    requestAnimationFrame(() => { if (press === mine && !mine.off) { mine.run = pieces(mine); askMe.port2.postMessage(0); } });
  }, { capture: true, passive: true });
  // Gone elsewhere: what there is of the page is not even painted, or the scroll that begins here would pay for it.
  const drop = () => { if (!press || press.off) return; press.off = true; if (press.el) press.el.style.contentVisibility = 'hidden'; };
  const unhide = (mine) => { mine.off = false; if (mine.el) mine.el.style.contentVisibility = ''; };
  addEventListener('pointermove', (e) => { if (press && Math.hypot(e.clientX - press.x, e.clientY - press.y) > SLIP) drop(); }, { capture: true, passive: true });
  addEventListener('pointercancel', drop, { capture: true, passive: true });
  addEventListener('pointerup', () => { if (press) press.up = true; }, { capture: true, passive: true });
  /** What `ref` leads to. The page that was begun under the finger is made to its end, and it waits. One that comes
   *  in parts is made the same way when no finger was there, because it is laid out only once so. */
  const pressed = (ref) => {
    let mine = press?.ref === ref && press.run ? press : null;
    if (!mine) toss();
    press = null; // an entry is one step on the way: it is never used twice
    if (!mine) {
      mine = { ref, entry: parse(ref) };
      if (!drawn || !screens.get(mine.entry.id)?.parts || opened(mine.entry) >= 0) return mine.entry;
      mine.run = pieces(mine);
    }
    if (mine.off) unhide(mine);
    keepPlace(current());
    asked = drawn;
    while (!mine.run.next(true).done);
    return mine.entry;
  };

  const listOf = (el) => el?.querySelector(':scope > .body:not(.chat)'); // a chat keeps its own place
  let asked = null; // the entry whose page was asked where it stands before the next one was put in: after that, the
  // answer would have the whole phone laid out in the middle of the work
  const keepPlace = (el) => {
    if (!drawn || el?.dataset.screen !== drawn.id) return;
    const body = el.querySelector(':scope > .body');
    drawn.y = listOf(el)?.scrollTop ?? 0;
    if (body) drawn.place = { y: body.scrollTop, end: body.matches('.chat') && body.scrollHeight - body.scrollTop - body.clientHeight < 2 };
  };

  let released = false; // Back comes from a finger that has just let go, so there is less of the way left
  function paint(motion = 'none') {
    const host = root(); if (!host) return;
    tidied();
    if (motion !== 'none') tune();
    const entry = state.solo ?? top();
    const def = screens.get(entry.id);
    const overlayDef = def && ['sheet', 'dialog'].includes(def.kind) ? def : null;
    const base = overlayDef ? parse(overlayDef.over ?? TAB_ROOTS.chats) : entry;
    const baseDef = screens.get(base.id);
    const place = (tab) => STRIP.indexOf(tab);
    // A tap during the run turns the strip; anything else ends it first.
    const turning = motion === 'section' && strip && !reduced();
    if (!turning) settleStrip();
    let old = current();
    let from = 0; // how far the page in front has already gone
    // Back while the page beneath is in sight, by a finger that has let go or because the page was still opening:
    // it is there already, and it is the one that stays.
    let goes = motion === 'pop' && !past.still && turn?.over === old && turn.under && lasts(turn.under) && asDrawn(turn.under, base) ? turn.under : null;
    // The focus goes there before anything is changed: a browser styles all that has changed before it moves the focus.
    if (goes) { goes.removeAttribute('aria-hidden'); focusIn(goes); }
    if (motion !== 'none' && turn) {
      if (motion === 'pop' && turn.over === old) from = gone(); // it was still opening, or a finger has it
      else if (turn.fresh) {
        // back() and at once go(): nobody saw the page in between, so the one still in sight makes the way.
        const seen = turn.over === old ? turn.under : turn.over;
        seen.classList.remove('leaving');
        old.remove();
        old = seen;
        drawn = turn.before;
        drawBar();
      }
      if (!goes) settleTurn();
    }
    if (motion !== 'none' && !turning && !goes) host.querySelectorAll(':scope > .page.leaving:not(.ready)').forEach((n) => n.remove());
    const wasOver = layerOf();
    // On its way out of a sheet the focus goes back to what opened it: closeOverlay sees to that.
    const held = motion === 'none' && !(wasOver && !state.overlay && returnTo) ? keyOf(document.activeElement) : null;
    if (asked !== drawn) keepPlace(old);
    asked = null;
    // The page that a sheet lies on, or lay on, is left alone when it would be drawn the same.
    const kept = motion === 'none' && (wasOver || state.overlay) && !turn && old && lasts(old) && asDrawn(old, base);
    const passed = turning ? strip.at.get(place(state.tab)) : null; // the section the strip has only just left
    const had = goes ?? (passed && lasts(passed) && asDrawn(passed, base) ? passed : motion === 'none' ? null : take(base));
    const next = kept ? old : had ?? page(base);
    if (had) { had.classList.remove('leaving'); wake(had); }
    const before = drawn;
    if (motion !== 'none' && base.y && !had) queueMicrotask(() => { const body = listOf(next); if (body && !body.scrollTop) body.scrollTop = base.y; });
    drawn = base;
    host.dataset.tabbar = baseDef?.tab ? 'on' : 'off';
    host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());
    if (motion !== 'none') host.querySelectorAll(':scope > .away').forEach((n) => n.remove()); // the page's own movement is enough

    const between = motion === 'section' && old && !past.still && !reduced() && place(shown) >= 0 && place(state.tab) >= 0 && shown !== state.tab;
    if (between) hold(slide(host, place(shown), place(state.tab), old, next), 'strip');
    else if (motion !== 'none' && !past.still) hold();
    if (motion === 'section' && !between) motion = place(state.tab) >= 0 ? 'push' : 'pop'; // in through sign-in, and out again
    shown = state.tab;
    if (between) drawBar(); // the strip moves the pages, and the bar stands
    else if (kept) drawBar(null, true); // a number on it may have changed
    else if (goes) {
      old.classList.add('leaving');
      turn.before = before;
      unseen(turn);
      run(from, 1, wayOut(from));
    }
    // `still`: the phone has already slid the page itself (a swipe from the edge).
    else if (motion === 'none' || past.still || reduced() || !old) {
      if (motion === 'none' && turn && [turn.over, turn.under].includes(old) && old.dataset.screen === next.dataset.screen) {
        goOn(old, next);
        turn[turn.over === old ? 'over' : 'under'] = next;
        old.replaceWith(next);
        if (baseDef?.tab || !turn.bar) drawBar(); // otherwise it is the other page's, and leaves with that
      } else {
        settleTurn();
        host.querySelectorAll(':scope > .page:not(.ready)').forEach((n) => { if (n !== next) n.remove(); });
        delete next.dataset.turn; // it was made for a movement (pieces)
        if (!next.isConnected) host.prepend(next);
        drawBar();
      }
    } else {
      const hadBar = old.classList.contains('has-tabbar');
      const has = !!baseDef?.tab;
      const pop = motion === 'pop';
      old.classList.add('leaving');
      // A page that is in the document already is not moved: put in again, it would be styled and laid out from nothing.
      if (!next.isConnected) { if (pop) host.prepend(next); else old.after(next); }
      if (has || !hadBar) drawBar(); // a bar that leaves with its page is drawn again when it has gone
      const bar = has && hadBar ? 'still' : has || hadBar ? (has === pop ? 'under' : 'over') : '';
      begin(pop ? old : next, pop ? next : old, bar, before);
      if (pop) run(from, 1, wayOut(from));
      else run(1, 0, ms('--page-time'));
    }
    if (overlayDef) openOverlay(entry);
    else if (state.overlay) openOverlay(state.overlay);
    cover();
    if (motion !== 'none') { returnTo = null; focusIn(next); } else if (held) refocus(held);
    // kept: the page in front is the very one that was there. ready: it had been waiting, dressed and in its place.
    host.dispatchEvent(Object.assign(new CustomEvent('painted', { bubbles: true, detail: entry }), { kept: !!kept, ready: !!had }));
    follow();
    ask();
  }
  /** The time a page takes to leave from where it is: less when a finger has just brought it there. */
  const wayOut = (from) => Math.max(ms('--page-go-least'), ms(released ? '--page-go' : '--page-time') * (1 - from));

  /* ---- a finger on the page ---------------------------------------------------
   * kit.js knows which fingers may take a page (GESTURES) and says how far they are; what that
   * does to the pages is here. The page follows exactly. The one it goes back to was waiting, or is
   * drawn once, when the finger takes it; let go, it is the page that stays.
   */
  const AWAY = 1 / 3; // let go past a third of the width it leaves,
  const FLICK = 1; // or faster than one width a second. The other way as fast, it stays.
  let finger = null; // { turn, width, from, own, still }

  /** Where Back leads from here: the same answer back() gives. */
  const beneath = () => {
    if (stack().length > 1) return stack().at(-2);
    if (!['chats', 'arrival'].includes(state.tab)) return lastOf('chats');
    return state.solo ? top() : null;
  };
  S.drag = {
    /** `own`: there is no page to go back to, only something of the page's own to close. It gives a third as much. */
    start(own = false) {
      const host = root();
      tidied();
      const over = current();
      if (!over || strip || host.querySelector(':scope > .overlay')) return false;
      const to = own ? null : beneath();
      if (!own && !to) return false;
      tune();
      finger = { own, width: host.clientWidth, from: 0, still: reduced() };
      if (finger.still) return true; // nothing follows; letting go still counts
      if (turn && turn.over !== over) settleTurn(); // the last one is still on its way out
      if (turn) finger.from = gone(); // it is still opening, or on its way home: taken from where it is
      else {
        const has = over.classList.contains('has-tabbar');
        const under = to && (take(to) ?? picture(to));
        if (under) made.get(under).until = performance.now() + SEEN; // let go, it need not be compared again
        const will = !!under?.classList.contains('has-tabbar');
        if (will && !has) drawBar(to); // its bar comes with it
        begin(over, under, will && has ? 'still' : will ? 'under' : has ? 'over' : '');
        cover();
      }
      finger.turn = turn;
      stand(finger.from, true);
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
   * The same for what a sheet lay on. A veil over the phone takes them (stage.css): one element, where a rule
   * for everything under it would style the whole phone again, at the start and at the end. During the strip it
   * lies over the pages only: the bar turns it.
   */
  let holding = 0;
  const hold = (time = 330, what = 'all') => {
    if (!root().querySelector(':scope > .hold')) {
      const veil = document.createElement('div');
      veil.className = 'hold';
      veil.addEventListener('mousedown', (e) => e.preventDefault()); // nor does it take the focus from where it has just been put
      root().append(veil);
    }
    root().dataset.moving = what;
    clearTimeout(holding);
    if (time < Infinity) holding = setTimeout(() => { delete root().dataset.moving; }, time);
  };

  let returnTo = null;
  // A repaint makes new elements, so what had the focus is found again by what it is; the element itself if it is still there.
  const mark = (n) => JSON.stringify([n.tagName, { ...n.dataset }, n.name ?? '', n.type === 'radio' ? n.value : '', n.getAttribute('aria-label') ?? '', n.closest('[data-msg]')?.dataset.msg ?? '']);
  const keyOf = (n) => (!n || n === document.body || !root().contains(n) ? null : { el: n, layer: n.closest('#phone > *'), caret: [n.selectionStart, n.selectionEnd] });
  const refocus = ({ el, layer, caret }) => {
    const front = layerOf() ?? current() ?? root();
    let to = el;
    if (!el.isConnected || el.closest('#phone > [aria-hidden=true]')) {
      const wanted = mark(el);
      const like = (box) => [...(box?.querySelectorAll(el.tagName) ?? [])].filter((x) => mark(x) === wanted);
      const all = [front, ...(layerOf() ? [] : [barOf()])].flatMap(like);
      to = all[Math.max(0, Math.min(like(layer).indexOf(el), all.length - 1))] ?? front;
    }
    if (to.tabIndex < 0) to.tabIndex = -1;
    to.focus({ preventScroll: true });
    // and the place in the words, or the next letter would land at the start
    if (to !== el && caret[0] != null && to.selectionStart != null) to.setSelectionRange(...caret);
  };
  const focusIn = (el) => {
    const f = el.querySelector('[autofocus]') ?? el;
    if (f === document.activeElement) return;
    if (f === el) el.tabIndex = -1;
    f.focus({ preventScroll: true });
  };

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
    if (entering) returnTo ??= keyOf(document.activeElement); // before the focus goes into the sheet
    if (entering) { scrim.classList.add('enter'); el.classList.add('enter'); hold(); }
    host.append(scrim, el);
    if (entering) host.dispatchEvent(new CustomEvent('covered', { bubbles: true })); // the kit's snack steps aside
    if (entering && def) focusIn(el);
    cover(); // what is underneath can be neither read nor tabbed into
  }

  /**
   * A sheet leaves the way it came. The page under it is itself again at once; what goes down is a copy
   * without life, one level deeper, so that whoever looks for an open sheet (#phone > .overlay) finds
   * none. Its size is written on it, because a rule for the open sheet may not reach it there.
   * Call it before the paint, and what it gives back after.
   */
  const sheetLeaves = () => {
    const host = root();
    const sheet = host.querySelector(':scope > .overlay.kind-sheet');
    if (!sheet || reduced()) return () => {};
    tune();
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

  /** A sheet a finger has pulled `by` px down and let go of: it goes on from there itself, and is closed when it is away.
   *  A copy of it, made in the frame in which it is let go, would hold it still in the hand first. Where the page behind
   *  has something new to show it does not wait for that: then it is closed at once, like any other. */
  S.dropSheet = (by) => {
    const sheet = layerOf();
    if (state.solo || !sheet) return false; // one in the gallery stays
    const page = current();
    if (reduced() || !page || !asDrawn(page, drawn)) { closeOverlay(); return true; }
    made.get(page).until = performance.now() + SEEN; // it need not be compared again when the sheet is away
    tune();
    const high = sheet.offsetHeight;
    const timing = { duration: Math.max(ms('--sheet-out-least'), ms('--sheet-out') * (1 - by / high)), easing: look('--sheet-out-curve') || 'ease-out', fill: 'both' };
    root().querySelector(':scope > .scrim')?.animate([{ opacity: Math.max(0, 1 - by / high) }, { opacity: 0 }], timing);
    const falls = sheet.animate([{ transform: `translateY(${by}px)` }, { transform: 'translateY(calc(100% + 32px))' }], timing); // and its shadow
    falls.finished.then(() => setTimeout(() => { if (layerOf() === sheet) shut(); }), () => {});
    hold();
    return true;
  };

  function closeOverlay() {
    if (state.solo) return;
    const leave = sheetLeaves();
    shut();
    leave();
    hold(); // the second tap of a double tap on the cross would press what the sheet lay on
  }
  const shut = () => {
    state.overlay = null;
    if (['sheet', 'dialog'].includes(screens.get(top().id)?.kind)) stack().pop();
    paint('none');
    if (returnTo) refocus(returnTo);
    returnTo = null;
  };
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || e.defaultPrevented) return;
    if (state.overlay) closeOverlay(); else if (stack().length > 1) back(); else mayLeave();
  });

  const opened = (entry) => (entry.id === 'conversations/chat' ? stack().findIndex((x) => x.id === entry.id && x.params.id === entry.params.id) : -1);

  function go(ref) {
    const entry = pressed(ref);
    const def = screens.get(entry.id);
    state.solo = null;
    if (def && ['sheet', 'dialog'].includes(def.kind)) { state.overlay = entry; openOverlay(entry, true); follow(); return; }
    state.overlay = null;
    returnTo = null;
    const tabOfRoot = Object.entries(TAB_ROOTS).find(([, id]) => id === entry.id)?.[0];
    if (tabOfRoot && !entry.params.state) { selectTab(tabOfRoot); return; }
    // A chat that is already open further down is gone back to, not opened on top of itself.
    const open = opened(entry);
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
  // Once per turn, so that back() followed at once by go() moves history once or not at all. And not in the first frame of
  // a movement, nor in any other of it: a history call costs half of one. Back that comes before it finds one entry less,
  // and goes one step back all the same.
  const follow = () => { if (!past.queued) { past.queued = true; queueMicrotask(() => S.whenCalm(sync)); } };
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

  // Both platforms' style sheets are in the page; the other one's are off, or every element would be tried
  // against their rules as well. The sheet and not the element: a link that is switched on again is fetched again.
  const wear = () => {
    for (const n of document.querySelectorAll('[data-kit]')) if (n.sheet) n.sheet.disabled = n.dataset.kit !== state.platform;
  };
  S.set = (patch) => {
    Object.assign(state, patch);
    wear();
    S.stale(true); // drawn in the old language, or for the other phone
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
