// iPhone: how tall the bars are, told to the page that runs under them. It also keeps a chat at its end
// when its foot grows, and opens «new messages» under the header and not behind it.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const STILL = ['people/call', 'people/scan']; // laid out by themselves: 50-pictures.css
  const seen = new WeakSet();
  const ios = () => S.state.platform === 'ios';
  const px = (n) => `${Math.round(n * 100) / 100}px`;

  // Where the browser can tie an animation to a scroll, 20-top.css does the titles and the ground under the
  // header by itself and no script runs for a frame of it. Not for a phone that asks for less movement. The
  // condition here is the one round those rules, word for word.
  const TIED = CSS.supports('timeline-scope: --a') && CSS.supports('animation-range: 0px 1px');
  const less = matchMedia('(prefers-reduced-motion: reduce)');
  S.iosTied = () => TIED && !less.matches;

  // The ground under the header comes with the first 16px of scrolling, by the finger and not by a clock: a page
  // that is drawn again, or comes back scrolled, has it at once.
  // Looked at once for each header, at its first scroll: style sheets can switch animations off (check.mjs does),
  // and then the ground has to be told after all.
  const driven = new WeakMap();
  const thicken = (page, body, scrolled) => {
    const head = page.querySelector(':scope > .hd');
    if (!head) return;
    if (S.iosTied()) {
      if (scrolled && !driven.has(head) && !page.matches('[data-ground=chat], [data-screen="conversations/viewer"]')) driven.set(head, head.getAnimations({ subtree: true }).some((a) => a.timeline !== document.timeline));
      if (driven.get(head) !== false) return; // and the list is not asked where it stands, which would lay the page out again
    }
    const under = String(Math.min(1, Math.max(0, body.scrollTop / 16)));
    if (head.style.getPropertyValue('--under') !== under) head.style.setProperty('--under', under);
  };

  const tell = (el, name, value) => { if (el && el.style.getPropertyValue(name) !== value) el.style.setProperty(name, value); };
  const measure = (page) => {
    const body = page.querySelector(':scope > .body');
    page.toggleAttribute('data-still', !body || STILL.includes(page.dataset.screen));
    if (!body || page.hasAttribute('data-still')) return;
    // Asked before anything is written. The chat knows whether it was at its end before its foot grew.
    const end = body.matches('.chat') && (page.conversations?.stick() || body.scrollHeight - body.scrollTop - body.clientHeight < 8);
    let above = 0; let foot = 0; let under = false;
    for (const n of page.children) {
      if (n === body) under = true;
      else if (!n.matches('.hd, .banner, .people-find, .people-callbar, .foot')) continue;
      else if (under) foot += n.offsetHeight; else above += n.offsetHeight;
    }
    // Not drawn at all, or waiting with its insides left alone while the keys are up (30-foot.css): its bars
    // have no height to tell.
    if (!page.offsetHeight || (host.dataset.keys && page.classList.contains('ready'))) return;
    // on the page for what comes into it later, and on those who use it now (11-float.css)
    for (const el of [page, page.querySelector(':scope > .hd'), body]) tell(el, '--above', px(above));
    for (const el of [page, body]) tell(el, '--foot-own', px(foot));
    if (end) body.scrollTop = body.scrollHeight; // the newest message stays above the composer
    thicken(page, body);
  };

  const sizes = new ResizeObserver((list) => { for (const page of new Set(list.map((e) => e.target.parentElement))) if (page?.isConnected && ios()) measure(page); });
  const watch = (page) => { for (const n of page.children) if (!n.matches('.body')) sizes.observe(n); };
  const parts = new MutationObserver((list) => { for (const page of new Set(list.map((m) => m.target))) if (page.isConnected && ios()) { watch(page); measure(page); } });
  const take = (page) => {
    measure(page);
    if (!seen.has(page)) { seen.add(page); watch(page); parts.observe(page, { childList: true }); }
  };

  // A chat opens with «new messages» at the top of its body (b-chat.js), and here a header stands there.
  const uncover = (page) => {
    const body = page.querySelector(':scope > .body.chat');
    const line = body?.querySelector('.unread-line');
    if (!line || !page.isConnected) return;
    const y = line.getBoundingClientRect().top - body.getBoundingClientRect().top;
    if (y >= 0 && y < 12) body.scrollTop -= parseFloat(page.style.getPropertyValue('--above')) || 0; // then 8px under it
  };

  // Only the page in front: the one that is leaving was measured when it was in front, and one that is only
  // pictured has its own event. `kept`: it is the very page that was there. `ready`: it waited, measured when it
  // was pictured. Either way nothing told to it has gone, and what changes in it is heard by the two observers
  // above. A page that waited is only now woken, so a chat among them is still looked at for its line.
  document.addEventListener('painted', (e) => {
    if (!ios()) return;
    const page = host.querySelector(':scope > .page:not(.leaving)');
    if (!page || (e.kept === true && seen.has(page))) return;
    if (!(e.ready === true && seen.has(page))) take(page);
    queueMicrotask(() => { // after the chat has put itself in its place, and once more if it does so again for the fonts
      uncover(page);
      if (document.fonts.status !== 'loaded') document.fonts.ready.then(() => uncover(page));
    });
  });
  // A picture of a page, under a finger or passing in the strip: it is measured, then put back where it was.
  document.addEventListener('pictured', (e) => {
    if (!ios()) return;
    const { entry, el } = e.detail;
    take(el);
    const body = el.querySelector(':scope > .body');
    if (body && entry.place) body.scrollTop = entry.place.end ? body.scrollHeight : entry.place.y;
    if (body) thicken(el, body);
  });
  document.addEventListener('scroll', (e) => {
    if (ios() && e.target.matches?.('#phone > .page > .body')) thicken(e.target.parentElement, e.target, true);
  }, { capture: true, passive: true });
  // The preference can change while the app is open: the ground is then told, or no longer asked for.
  less.addEventListener('change', () => {
    if (ios()) for (const page of host.querySelectorAll(':scope > .page')) measure(page);
  });
})();
