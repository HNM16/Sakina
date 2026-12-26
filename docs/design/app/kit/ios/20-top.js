// iPhone: the big title goes with the page and comes back small in the middle. 20-top.css draws it;
// here the header is only told how far its page has scrolled.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const ios = () => S.state.platform === 'ios';
  const GONE = 60; // past this nothing changes any more
  const SMALL = 36; // where the two titles swap, for a phone that asks for less movement

  const write = (head, body) => {
    const gone = Math.round(Math.min(GONE, Math.max(0, body.scrollTop)) * 10) / 10;
    head.style.setProperty('--gone', gone);
    head.toggleAttribute('data-small', gone >= SMALL);
  };

  /** A page with a big title gets the small copy of it, and both are put where its list stands. */
  const dress = (page) => {
    const head = page.querySelector(':scope > .hd.large');
    const title = head?.querySelector(':scope > .hd-title > h1');
    const body = page.querySelector(':scope > .body');
    if (!title || !body) return;
    if (!head.querySelector(':scope > .ios-small')) {
      const small = document.createElement('span');
      small.className = 'ios-small';
      small.setAttribute('aria-hidden', 'true'); // the heading itself stays for a screen reader
      const words = document.createElement('span');
      words.className = 't-title one';
      words.textContent = title.textContent;
      small.append(words);
      head.append(small);
    }
    write(head, body);
  };
  const all = () => { for (const page of host.querySelectorAll(':scope > .page')) dress(page); };

  // A page is put back where it was scrolled to after it is painted, so it is read once more.
  document.addEventListener('painted', () => { if (!ios()) return; all(); queueMicrotask(all); });
  // A picture of a page, under a finger or passing in the strip.
  document.addEventListener('pictured', (e) => { if (ios()) dress(e.detail.el); });

  const due = new Set();
  let frame = 0;
  const flush = () => {
    frame = 0;
    for (const body of due) {
      const head = body.parentElement?.querySelector(':scope > .hd.large');
      if (!head) continue;
      head.setAttribute('data-fade', '');
      write(head, body);
    }
    due.clear();
  };
  document.addEventListener('scroll', (e) => {
    if (!ios() || !e.target.matches?.('#phone > .page > .body')) return;
    due.add(e.target);
    frame ||= requestAnimationFrame(flush);
  }, { capture: true, passive: true });
})();
