// iPhone: the big title goes with the page and comes back small in the middle. 20-top.css draws it; here the
// small one is made, and a browser that cannot tie the two to the scroll is told how far its page has scrolled.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const ios = () => S.state.platform === 'ios';
  const GONE = 60; // past this nothing changes any more
  const SMALL = 36; // where the two titles swap, for a phone that asks for less movement

  // Where the scroll drives the titles itself (20-top.css, S.iosTied) only the line is told: data-small.
  const write = (head, body) => {
    const gone = Math.round(Math.min(GONE, Math.max(0, body.scrollTop)) * 10) / 10;
    if (!S.iosTied()) head.style.setProperty('--gone', gone);
    const small = gone >= SMALL;
    if (head.hasAttribute('data-small') !== small) head.toggleAttribute('data-small', small);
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
    if (!S.iosTied()) write(head, body); // tied to the scroll, nothing has to be asked of the list
  };

  // Only the page in front: a picture has its own event, and a page that was kept or has waited has all it was given.
  document.addEventListener('painted', (e) => {
    const page = ios() && e.kept !== true && e.ready !== true ? host.querySelector(':scope > .page:not(.leaving)') : null;
    if (!page) return;
    dress(page);
    // A page is put back where it was scrolled to after it is painted, so it is read once more.
    if (!S.iosTied()) queueMicrotask(() => dress(page));
  });
  // A picture of a page, under a finger or passing in the strip.
  document.addEventListener('pictured', (e) => { if (ios()) dress(e.detail.el); });
  matchMedia('(prefers-reduced-motion: reduce)').addEventListener('change', () => {
    if (ios()) for (const page of host.querySelectorAll(':scope > .page')) dress(page);
  });

  const due = new Set();
  let frame = 0;
  const flush = () => {
    frame = 0;
    for (const body of due) {
      const head = body.parentElement?.querySelector(':scope > .hd.large');
      if (!head) continue;
      if (!head.hasAttribute('data-fade')) head.setAttribute('data-fade', '');
      write(head, body);
    }
    due.clear();
  };
  document.addEventListener('scroll', (e) => {
    if (!ios() || !e.target.matches?.('#phone > .page > .body')) return;
    if (S.iosTied()) {
      // The titles follow by themselves and only the line is to be told. It is read here, before anybody has
      // written anything for this frame: asked in the next one, it would have the phone styled in between.
      const head = e.target.parentElement.querySelector(':scope > .hd.large');
      if (head) write(head, e.target);
      return;
    }
    due.add(e.target);
    frame ||= requestAnimationFrame(flush);
  }, { capture: true, passive: true });
})();
