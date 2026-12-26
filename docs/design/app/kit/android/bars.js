// Android: the tab bar's pill travels with the strip of sections, and a header over a scrolled list is told.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const on = () => S.android.on();

  /* ---- the pill ---------------------------------------------------------------
   * The strip says where the pill is: the page that is coming in starts exactly as far from its place
   * as the strip stands from its section, also when a second tap turned it on the way. So the pill
   * takes that start, that time and that curve, and nothing has to be remembered from the old bar.
   * No strip (a page opening, a repaint, in through sign-in), no travel.
   */
  const travel = () => {
    if (!on() || S.android.slow() || S.android.still() || host.dataset.moving !== 'strip') return;
    const bar = host.querySelector(':scope > .tabbar');
    const tabs = [...(bar?.querySelectorAll(':scope > button') ?? [])];
    const to = tabs.findIndex((b) => b.hasAttribute('aria-current'));
    const page = host.querySelector(':scope > .page:not(.leaving)');
    const run = page?.getAnimations().find((a) => a.id !== 'turn' && a.effect.getKeyframes()[0]?.transform?.startsWith('translate3d'));
    if (to < 0 || !run) return;
    const from = to - parseFloat(run.effect.getKeyframes()[0].transform.slice('translate3d('.length)) / 100;
    const { duration, easing } = run.effect.getTiming();
    const timing = { duration, easing, fill: 'both' };

    const whole = bar.getBoundingClientRect(), cell = tabs[to].querySelector('.tab-ic').getBoundingClientRect();
    const scale = whole.width / bar.offsetWidth; // a phone drawn smaller than it is
    const width = tabs[to].getBoundingClientRect().width / scale;
    const pill = document.createElement('span');
    pill.className = 'a-pill';
    pill.setAttribute('aria-hidden', 'true');
    pill.style.left = `${(cell.left - whole.left) / scale}px`;
    pill.style.top = `${(cell.top - whole.top) / scale}px`;
    bar.prepend(pill);
    bar.setAttribute('data-a-travel', '');

    // A number's ring is the tone it lies on: it changes as the pill comes under it, or leaves it.
    const ring = (i, a, b) => tabs[i]?.querySelector('.badge')?.animate([{ outlineColor: `var(${a})` }, { outlineColor: `var(${b})` }], timing);
    ring(to, '--bar', '--pressed');
    if (Math.round(from) !== to) ring(Math.round(from), '--pressed', '--bar');

    pill.animate([{ transform: `translateX(${(from - to) * width}px)` }, { transform: 'translateX(0px)' }], timing)
      .finished.then(() => { pill.remove(); bar.removeAttribute('data-a-travel'); }, () => {});
  };

  /* ---- a scrolled list ------------------------------------------------------- */
  const PLAIN = ['conversations/viewer', 'people/scan', 'people/call']; // their tops are pictures; a chat's is already --bar
  const tone = (page, fade) => {
    const body = page.querySelector(':scope > .body');
    const under = on() && !!body && !body.matches('.chat') && !PLAIN.includes(page.dataset.screen) && body.scrollTop >= 1;
    if (under === page.hasAttribute('data-a-scrolled')) return;
    page.toggleAttribute('data-a-fade', fade);
    page.toggleAttribute('data-a-scrolled', under);
  };

  document.addEventListener('scroll', (e) => {
    if (e.target.matches?.('#phone > .page > .body')) tone(e.target.parentElement, !e.target.parentElement.classList.contains('leaving'));
  }, { capture: true, passive: true });

  document.addEventListener('painted', () => {
    travel();
    // The list is put back where it was just after this, by the runtime or the screen itself.
    queueMicrotask(() => { for (const page of host.querySelectorAll(':scope > .page:not(.leaving)')) tone(page, false); });
  });
  // A page under a finger, or passing in the strip: it has its place already.
  document.addEventListener('pictured', (e) => tone(e.detail.el, false));
})();
