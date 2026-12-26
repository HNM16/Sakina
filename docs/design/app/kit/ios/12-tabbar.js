// iPhone: the tab bar. The lens travels with the strip of sections; the bar makes room while its page is
// read on; a finger that slides along it takes the lens with it.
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

  let screen = ''; // the last screen with a tab bar, so that a redraw of it is told from a change
  let last = 0; // where its list stood,
  let way = 0; // how far it has gone since it last turned,
  let fresh = true; // and whether it is still being put back after a redraw
  let dropped = null; // where a sliding finger left the lens

  const small = (on) => {
    if ((host.dataset.tabs === 'small') === on) return;
    if (on) host.dataset.tabs = 'small'; else delete host.dataset.tabs;
    const bar = barOf(); // for a phone that asks for less movement, 12-tabbar.css fades in what has changed
    if (bar) bar.dataset.changed = on ? 'small' : 'full';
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
      if (now !== screen) { screen = now; delete host.dataset.tabs; }
    }
    // Two frames on, the page stands where it was left.
    requestAnimationFrame(() => requestAnimationFrame(() => {
      const body = bodyOf();
      fresh = false;
      if (!body) return;
      last = body.scrollTop;
      if (last < TOP || range(body) < SHORT) small(false);
    }));
    // The strip is moving: the lens goes with it, same start, time and curve.
    const bar = barOf();
    if (!bar || host.dataset.moving !== 'strip' || still()) return;
    const to = [...bar.children].findIndex((b) => b.hasAttribute('aria-current'));
    const run = page?.getAnimations().find((a) => a.id !== 'turn' && a.effect.getKeyframes()[0]?.transform?.startsWith('translate3d'));
    if (to < 0 || !run) return;
    const from = at ?? to - parseFloat(run.effect.getKeyframes()[0].transform.slice(12)) / 100;
    const { duration, easing } = run.effect.getTiming();
    bar.animate([{ transform: `translateX(${from * 100}%)` }, { transform: `translateX(${to * 100}%)` }], { duration, easing, pseudoElement: '::after', id: 'lens' });
  });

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
    small(false);
  }, true);
  host.addEventListener('focusin', (e) => { if (ios() && e.target.closest('#phone > .tabbar') && e.target.matches(':focus-visible')) small(false); });

  /* ---- a finger on the bar -------------------------------------------------- */
  const SLOP = 8; // px before it is a slide and not a tap
  const AWAY = 40; // this far above the bar nothing is chosen
  let drag = null; // { bar, id, x, y, live, at }
  let swallow = false;

  const home = (bar) => { // the lens goes back under the chosen tab
    bar.setAttribute('data-home', '');
    bar.style.removeProperty('--i');
  };
  const hold = (bar, n) => [...bar.children].forEach((b, i) => b.toggleAttribute('data-held', i === n));
  const follow = (e) => {
    const { bar } = drag;
    const first = bar.firstElementChild.getBoundingClientRect();
    drag.at = bar.getBoundingClientRect().top - e.clientY > AWAY ? null : Math.min(bar.children.length - 1, Math.max(0, (e.clientX - first.left) / first.width - 0.5));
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
    const to = e.type === 'pointerup' && d.at !== null ? d.bar.children[Math.round(d.at)] : null;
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
