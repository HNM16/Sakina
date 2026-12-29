// iPhone: the tab bar. The lens travels with the strip of sections; the bar makes room while its page is
// read on; a finger that slides along it takes the lens with it. #phone keeps the truth, data-tabs=small; the
// style sheets hang on the bar (data-mini) and on the page (data-bar), so that the change styles those alone
// and not every button on the screen.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const ON = 24; // px of reading on before the bar makes room,
  const BACK = 12; // back before it opens again,
  const TOP = 8; // or this near the top;
  const SHORT = 80; // a page that scrolls less than this keeps its bar
  const ios = () => S.state.platform === 'ios';
  const still = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const barOf = () => host.querySelector(':scope > .tabbar');
  const bodyOf = () => host.querySelector(':scope > .page.has-tabbar:not(.leaving) > .body');
  const range = (body) => body.scrollHeight - body.clientHeight;
  const focusInBar = () => !!barOf()?.querySelector(':focus-visible');
  const tabs = (bar) => [...bar.children].filter((n) => n.tagName === 'BUTTON');

  /* The glass that gets shorter (12-tabbar.css): a cut that moves in, and in it the pane that moves back by as
     much, so that what is seen is one capsule at every moment; and under the pane its shadow, which rides on
     the same cut. It goes last, where no rule that counts the buttons sees it, and out of the bar's grid even
     before its style sheet is there. */
  const GLASS = '<i class="ios-glass" aria-hidden="true" style="position:absolute"><i class="ios-glass-cut"><i class="ios-glass-under"><i class="ios-glass-wide"></i></i><i class="ios-glass-cap"></i><i class="ios-glass-clip"><i class="ios-glass-pane"></i><i class="ios-glass-end"></i></i></i></i>';
  const mirror = () => {
    const on = ios() && host.dataset.tabs === 'small';
    for (const bar of host.querySelectorAll(':scope > .tabbar')) {
      if (ios() && !bar.querySelector(':scope > .ios-glass')) bar.insertAdjacentHTML('beforeend', GLASS);
      bar.toggleAttribute('data-mini', on);
    }
    for (const page of host.querySelectorAll(':scope > .page.has-tabbar')) {
      if (on && page.dataset.bar !== 'small') page.dataset.bar = 'small';
      else if (!on && page.dataset.bar) delete page.dataset.bar;
    }
    // the snack goes down with a call's capsule (11-float.css)
    host.toggleAttribute('data-callfoot', on && !!host.querySelector(':scope > .page:not(.leaving) > .foot.people-callfoot'));
  };
  // A bar or a page that comes later, however it comes, is told before it is drawn.
  new MutationObserver(mirror).observe(host, { childList: true, attributes: true, attributeFilter: ['data-tabs'] });

  let screen = ''; // the last screen with a tab bar, so that a redraw of it is told from a change
  let last = 0; // where its list stood,
  let way = 0; // how far it has gone since it last turned,
  let fresh = true; // and whether it is still being put back after a redraw
  let dropped = null; // where a sliding finger left the lens
  let want = null; // what the next frame is to make of the bar,
  let asked = 0; // and whether it is asked for

  const write = (on) => {
    want = null;
    if ((host.dataset.tabs === 'small') === on) return;
    // data-changed: only a bar that changes under the eyes moves; one that is drawn small is small at once.
    const bar = barOf(); // for a phone that asks for less movement, 12-tabbar.css fades in what has changed
    if (bar) bar.dataset.changed = on ? 'small' : 'full';
    if (bar && !still()) bar.dataset.way = ''; // while the glass is on its way it is in pieces (12-tabbar.css)
    if (on) host.dataset.tabs = 'small'; else delete host.dataset.tabs;
    mirror();
  };
  // The pieces are put away when the way has been gone. A busy browser can report an end before any of it has
  // passed (elapsedTime 0) and then go the way after all: that one is not it.
  host.addEventListener('transitionend', (e) => { if (e.propertyName === 'transform' && e.elapsedTime && e.target.classList?.contains('ios-glass-cut')) delete e.target.closest('.tabbar').dataset.way; });
  // A change turned back before any of it was seen moves nothing: no end comes, only the cancelling.
  host.addEventListener('transitioncancel', (e) => { if (e.propertyName === 'transform' && e.target.classList?.contains('ios-glass-cut') && !e.target.getAnimations().length) delete e.target.closest('.tabbar').dataset.way; });
  // From a scroll it is written after the next frame, in a piece of work of its own: whoever listens to the same
  // scroll reads first, and the browser does not match the bar's rules on top of that frame's painting. It is
  // asked for the bar at once, or it would leave the matching to the next frame after all.
  const later = () => {
    asked = 0;
    if (want === null) return;
    write(want);
    const bar = barOf();
    if (bar) void getComputedStyle(bar).opacity;
  };
  const small = (on) => {
    if ((want ?? host.dataset.tabs === 'small') === on) return;
    want = on;
    asked ||= requestAnimationFrame(() => setTimeout(later));
  };

  document.addEventListener('painted', () => {
    const at = dropped;
    dropped = null;
    if (!ios()) return;
    way = 0;
    fresh = true;
    const page = host.querySelector(':scope > .page:not(.leaving)');
    if (page?.classList.contains('has-tabbar')) {
      const now = `${S.state.tab} ${page.dataset.screen}`;
      if (now !== screen) { screen = now; want = null; delete host.dataset.tabs; }
    }
    queueMicrotask(mirror); // after everyone has put on the page what goes on it
    // Two frames on, the page stands where it was left.
    requestAnimationFrame(() => requestAnimationFrame(() => {
      const body = bodyOf();
      fresh = false;
      if (!body) return;
      last = body.scrollTop;
      if (last < TOP || range(body) < SHORT) write(false);
    }));
    // The strip is moving: the lens goes with it, same start, time and curve.
    const bar = barOf();
    const run = S.strip;
    if (!bar || !run || host.dataset.moving !== 'strip' || still()) return;
    const to = tabs(bar).findIndex((b) => b.hasAttribute('aria-current'));
    if (to < 0) return;
    const from = at ?? run.from + (to - run.to);
    const { duration, easing } = run;
    bar.animate([{ transform: `translateX(${from * 100}%)` }, { transform: `translateX(${to * 100}%)` }], { duration, easing, pseudoElement: '::after', id: 'lens' });
  });

  document.addEventListener('pictured', () => { if (ios()) queueMicrotask(mirror); });

  document.addEventListener('scroll', (e) => {
    const body = e.target;
    if (!ios() || !body.matches?.('#phone > .page.has-tabbar:not(.leaving) > .body')) return;
    const y = Math.max(0, Math.min(body.scrollTop, range(body))); // a bounce past an end is not reading
    const d = y - last;
    last = y;
    if (fresh || !d) return;
    way = Math.sign(d) === Math.sign(way) ? way + d : d;
    if (y < TOP || way <= -BACK) small(false);
    else if (way >= ON && range(body) >= SHORT && !focusInBar()) small(true); // never from under a ring
  }, { capture: true, passive: true });

  // Small, it is one button: the first tap only opens it. The keyboard opens it by arriving.
  document.addEventListener('click', (e) => {
    if (!ios() || host.dataset.tabs !== 'small' || !e.target.closest?.('#phone > .tabbar')) return;
    e.stopPropagation();
    e.preventDefault();
    way = 0;
    write(false);
  }, true);
  host.addEventListener('focusin', (e) => { if (ios() && e.target.closest('#phone > .tabbar') && e.target.matches(':focus-visible')) write(false); });

  /* ---- a finger on the bar -------------------------------------------------- */
  const SLOP = 8; // px before it is a slide and not a tap
  const AWAY = 40; // this far above the bar nothing is chosen
  let drag = null; // { bar, id, x, y, live, at }
  let swallow = false;

  const home = (bar) => { // the lens goes back under the chosen tab
    bar.setAttribute('data-home', '');
    bar.style.removeProperty('--i');
  };
  const hold = (bar, n) => tabs(bar).forEach((b, i) => b.toggleAttribute('data-held', i === n));
  const follow = (e) => {
    const { bar } = drag;
    const first = bar.firstElementChild.getBoundingClientRect();
    drag.at = bar.getBoundingClientRect().top - e.clientY > AWAY ? null : Math.min(tabs(bar).length - 1, Math.max(0, (e.clientX - first.left) / first.width - 0.5));
    if (drag.at === null) { home(bar); hold(bar, -1); return; }
    bar.removeAttribute('data-home');
    bar.style.setProperty('--i', drag.at.toFixed(3));
    hold(bar, Math.round(drag.at));
  };
  document.addEventListener('pointerdown', (e) => {
    drag = null;
    if (!ios() || !e.isPrimary || e.button !== 0 || host.dataset.tabs === 'small') return;
    const bar = e.target.closest?.('#phone > .tabbar');
    if (bar) drag = { bar, id: e.pointerId, x: e.clientX, y: e.clientY, live: false, at: null };
  });
  document.addEventListener('pointermove', (e) => {
    if (!drag || e.pointerId !== drag.id) return;
    if (!drag.live) {
      if (!e.buttons || !drag.bar.isConnected) { drag = null; return; }
      if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) <= SLOP) return;
      drag.live = true;
      drag.bar.setPointerCapture?.(e.pointerId);
    }
    follow(e);
  });
  const lift = (e) => {
    const d = drag;
    if (!d || e.pointerId !== d.id) return;
    drag = null;
    if (!d.live) return;
    swallow = true; // the slide was not a tap on the tab it began on
    setTimeout(() => { swallow = false; });
    hold(d.bar, -1);
    const to = e.type === 'pointerup' && d.at !== null ? tabs(d.bar)[Math.round(d.at)] : null;
    if (!d.bar.isConnected) return;
    if (!to || to.hasAttribute('aria-current')) { home(d.bar); return; }
    dropped = d.at; // the lens goes on from under the finger
    S.selectTab(to.dataset.tab);
  };
  document.addEventListener('pointerup', lift);
  document.addEventListener('pointercancel', lift);
  document.addEventListener('click', (e) => {
    if (!swallow || !e.isTrusted || !e.target.closest?.('#phone > .tabbar')) return;
    e.stopPropagation();
    e.preventDefault();
  }, true);
  document.addEventListener('touchstart', () => {}, { passive: true }); // without a listener Safari shows no held state
})();
