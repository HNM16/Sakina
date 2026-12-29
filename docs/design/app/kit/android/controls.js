// Android: what the controls need a script for. controls.css has the look.
//   1. In a pair of buttons the held one grows 12 px and its neighbour gives 12.
//   2. The text size slider gets its own track, drawn under the real range input.
//   3. A field that already had the focus before a repaint does not fade its ring in again.
(() => {
  const S = window.Sakina;
  const A = S.android;
  const phone = () => document.getElementById('phone');

  /* ---- pairs ------------------------------------------------------------- */
  const PAIR = '.people-pair, .conversations-two, .people-keys';
  let held = null; // the pair that is leaning

  const release = () => { held?.removeAttribute('data-a-held'); held = null; };

  /** Where every word stands: the lines of both labels, and the pair's own size. */
  const words = (pair, two) => {
    const range = document.createRange();
    return JSON.stringify([pair.offsetWidth, pair.offsetHeight, two.map((b) => {
      range.selectNodeContents(b.querySelector('span') ?? b);
      return [...range.getClientRects()].map((r) => Math.round(r.width));
    })]);
  };

  document.addEventListener('pointerdown', (e) => {
    release();
    const button = e.button === 0 && e.target.closest?.('button');
    const pair = button && button.parentElement.closest(PAIR);
    if (!pair || pair !== button.parentElement || !A.on() || A.still() || phone().hasAttribute('data-slow')) return;
    if (button.matches(':disabled, .busy, [aria-busy=true]')) return;
    const two = [...pair.children].filter((n) => n.matches('button:not(.wide)')).slice(0, 2);
    const at = two.indexOf(button);
    // one above the other (large text): only the corner answers
    if (at < 0 || two.length < 2 || two[0].offsetTop !== two[1].offsetTop) return;

    // Try it with nothing moving: if a word would wrap differently, this pair keeps its widths.
    const side = at ? 'second' : 'first';
    pair.setAttribute('data-a-try', '');
    const before = words(pair, two);
    const wide = two.map((b) => b.offsetWidth);
    pair.setAttribute('data-a-held', side);
    const fits = words(pair, two) === before && two.every((b, i) => Math.abs(b.offsetWidth - wide[i] - (i === at ? 12 : -12)) <= 1);
    pair.removeAttribute('data-a-held');
    void pair.offsetWidth; // back at the start before anything may move again
    pair.removeAttribute('data-a-try');
    if (!fits) return;
    held = pair;
    pair.setAttribute('data-a-held', side);
  }, true);

  for (const type of ['pointerup', 'pointercancel', 'dragstart', 'contextmenu']) document.addEventListener(type, release, true);
  addEventListener('blur', release);

  /* ---- the text size slider ---------------------------------------------- */
  const slider = (range) => {
    const min = Number(range.min || 0);
    const max = Number(range.max || 100);
    const steps = Math.round((max - min) / Number(range.step || 1));
    const track = document.createElement('span');
    track.className = 'a-track';
    track.setAttribute('aria-hidden', 'true');
    const stops = Array.from({ length: steps + 1 }, (_, i) => `<i class="a-stop" style="--a-at:${i / steps}"></i>`).join('');
    track.innerHTML = `<i class="a-rest"></i>${stops}<i class="a-fill"></i><i class="a-handle"></i>`;
    const set = () => track.style.setProperty('--a-p', (Number(range.value) - min) / (max - min));
    set();
    // before, not around: moving the input would take the focus from somebody using the arrow keys
    range.before(track);
    range.addEventListener('input', set);
    // the two А buttons set the value without an 'input'; the screen rewrites the spoken value every time
    new MutationObserver(set).observe(range, { attributes: true, attributeFilter: ['aria-valuetext'] });
  };

  const dress = (root) => {
    if (!A.on()) return;
    for (const range of root.querySelectorAll('.you-size > .you-range')) {
      if (!range.parentElement.querySelector(':scope > .a-track')) slider(range);
    }
  };

  /* ---- a field that was already focused ---------------------------------- */
  const stand = () => {
    const box = document.activeElement?.closest?.('.field-box');
    if (!box || !A.on()) return;
    box.setAttribute('data-a-still', '');
    // two frames: by then the ring is drawn, and giving the fade back cannot run it again
    requestAnimationFrame(() => requestAnimationFrame(() => box.removeAttribute('data-a-still')));
  };

  /* ---- what opened something is back in its shape at once ------------------
   * A held control goes back to its shape and tone when it is let go. Where letting go opened a page or a sheet,
   * that would be drawn anew in every frame of the larger movement, so there it goes back in one step. Only the
   * one control, with the pair it leans in or the bubble around it, and only until something is pressed again. */
  let pressed = null;
  let quiet = [];
  const loud = () => { for (const el of quiet) el.classList.remove('a-at-once'); quiet = []; };
  document.addEventListener('pointerdown', loud, true);
  document.addEventListener('keydown', loud, true);
  document.addEventListener('click', (e) => { pressed = e.target.closest?.('button, a, .row, .bubble') ?? null; }, true);
  const atOnce = () => {
    const from = pressed;
    pressed = null;
    if (!A.on() || !from?.isConnected) return;
    loud();
    quiet = from.parentElement.matches(PAIR) ? [...from.parentElement.children] : [from];
    const bubble = from.closest('.bubble'); // a held photo darkens its bubble too
    if (bubble && bubble !== from) quiet.push(bubble);
    for (const el of quiet) el.classList.add('a-at-once');
  };
  document.addEventListener('covered', atOnce); // a sheet has just come

  document.addEventListener('painted', (e) => {
    release();
    if (S.strip || phone().querySelector(':scope > .page[data-turn]') || phone().dataset.moving === 'strip') atOnce();
    // What is in sight. A page that leaves or waits is not looked through, and a kept one is dressed already;
    // a sheet over a kept page is new all the same.
    const sight = e.kept ? ':scope > .overlay' : ':scope > .page:not(.leaving), :scope > .overlay';
    for (const root of phone().querySelectorAll(sight)) dress(root);
    stand();
    queueMicrotask(stand); // a screen that focuses its field in mount()
  });
  // a page drawn only as a picture, under a finger or passing in the strip
  document.addEventListener('pictured', (e) => dress(e.detail.el));
})();
