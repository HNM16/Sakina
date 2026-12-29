// Android: the tab bar's pill travels with the strip of sections, and a header over a scrolled list is told.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const on = () => S.android.on();

  /* ---- the pill ---------------------------------------------------------------
   * The strip says where it goes: from where (a second tap turns it on the way, so this may be half a tab),
   * to which tab, how long and on what curve. The pill goes by the same, so it stands with the pages.
   * No strip (a page opening, a repaint, in through sign-in), no travel.
   * Nothing is measured here, so nothing is laid out before the first frame: the pill lies in the tab it
   * goes to, in a box as wide as a tab, and one tab of the way is 100% of it (bars.css).
   */
  let wide = 0; // the phone's width, told by the browser when it changes
  new ResizeObserver(([e]) => { wide = e.contentRect.width; }).observe(host);

  const travel = () => {
    const strip = S.strip; // the kit's: there only while the sections move
    if (!strip || !on() || S.android.slow() || S.android.still()) return;
    const bar = host.querySelector(':scope > .tabbar');
    const tabs = [...(bar?.querySelectorAll(':scope > button') ?? [])];
    const home = tabs[strip.to]?.querySelector('.tab-ic');
    if (!home || bar.hasAttribute('data-a-travel')) return;
    const { from, to, duration, easing } = strip;
    const timing = { duration, easing, fill: 'both' };
    const pill = document.createElement('span');
    pill.className = 'a-pill';
    pill.setAttribute('aria-hidden', 'true');
    home.prepend(pill);
    bar.setAttribute('data-a-travel', '');

    // A number's ring is the tone it lies on. On the way every ring is the bar's, and on it lies a second one
    // in the pill's tone, there only while the pill is under the number. It comes and goes in one step, by
    // opacity, on the pill's own timing, whose offsets are shares of the way.
    const tab = wide / tabs.length || 180; // px
    const rings = [];
    tabs.forEach((button, i) => {
      const badge = button.querySelector('.badge');
      if (!badge) return;
      // where the pill's middle is, in tabs, while its 56 px lie under the number, 12 px past the tab's middle
      const low = i + (12 - 28) / tab, high = i + (12 + 28) / tab;
      const [start, end] = from === to
        ? (to > low && to < high ? [0, 1] : [1, 1])
        : [(low - from) / (to - from), (high - from) / (to - from)].sort((a, b) => a - b).map((p) => Math.min(1, Math.max(0, p)));
      if (start >= end) return; // the pill never comes under it
      const steps = [[0, start > 0 ? 0 : 1], ...(start > 0 ? [[start, 0], [start, 1]] : []), ...(end < 1 ? [[end, 1], [end, 0]] : []), [1, end < 1 ? 0 : 1]];
      const ring = document.createElement('i');
      ring.className = 'a-ring';
      ring.setAttribute('aria-hidden', 'true');
      badge.append(ring);
      rings.push(ring);
      ring.animate(steps.map(([offset, opacity]) => ({ offset, opacity })), timing);
    });

    pill.animate([{ transform: `translateX(${(from - to) * 100}%)` }, { transform: 'translateX(0%)' }], timing)
      .finished.then(() => { for (const n of [pill, ...rings]) n.remove(); bar.removeAttribute('data-a-travel'); }, () => {});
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

  // Every frame of a scroll comes here: a chat is nothing to it, and the rest is one question, whether the
  // line at 1 px has been crossed.
  document.addEventListener('scroll', (e) => {
    const body = e.target;
    if (!on() || !body.matches?.('#phone > .page > .body:not(.chat)')) return;
    const page = body.parentElement;
    if ((body.scrollTop >= 1) !== page.hasAttribute('data-a-scrolled')) tone(page, !page.classList.contains('leaving'));
  }, { capture: true, passive: true });

  document.addEventListener('painted', (e) => {
    if (e.kept) return; // the page in front is the one that was there: its bar and its tone are as they were
    travel();
    // The list is put back where it was just after this, by the runtime or the screen itself.
    queueMicrotask(() => { for (const page of host.querySelectorAll(':scope > .page:not(.leaving)')) tone(page, false); });
  });
  // A page under a finger, passing in the strip, or waiting: the kit has put it where it was left. One left at
  // the top needs no question, which would lay it out.
  document.addEventListener('pictured', (e) => { if (e.detail.entry.place?.y >= 1) tone(e.detail.el, false); });
})();
