// iPhone: how tall the bars are, told to the page that runs under them. It also keeps a chat at its end
// when its foot grows, and opens «new messages» under the header and not behind it.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const STILL = ['people/call', 'people/scan']; // laid out by themselves: 50-pictures.css
  const seen = new WeakSet();
  const ios = () => S.state.platform === 'ios';
  const px = (n) => `${Math.round(n * 100) / 100}px`;

  // The ground under the header comes with the first 16px of scrolling, by the finger and not by a clock: a page
  // that is drawn again, or comes back scrolled, has it at once.
  const thicken = (page, y) => {
    const head = page.querySelector(':scope > .hd');
    const under = String(Math.min(1, Math.max(0, y / 16)));
    if (head && head.style.getPropertyValue('--under') !== under) head.style.setProperty('--under', under);
  };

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
    page.style.setProperty('--above', px(above));
    page.style.setProperty('--foot-own', px(foot));
    if (end) body.scrollTop = body.scrollHeight; // the newest message stays above the composer
    thicken(page, body.scrollTop);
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

  document.addEventListener('painted', () => {
    if (!ios()) return;
    for (const page of host.querySelectorAll(':scope > .page')) take(page);
    const page = host.querySelector(':scope > .page:not(.leaving)');
    if (page) queueMicrotask(() => { // after the chat has put itself in its place, and once more if it does so again for the fonts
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
    if (body) thicken(el, body.scrollTop);
  });
  document.addEventListener('scroll', (e) => {
    if (ios() && e.target.matches?.('#phone > .page > .body')) thicken(e.target.parentElement, e.target.scrollTop);
  }, { capture: true, passive: true });
})();
