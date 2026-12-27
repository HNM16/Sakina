// iPhone: what lies behind the glass on two screens. The call gets the person's own picture as its
// ground, and both pictures are marked data-behind, so words over them are measured over white and black.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const SVG = 'http://www.w3.org/2000/svg';

  const svg = (name, attrs) => {
    const el = document.createElementNS(SVG, name);
    for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v);
    return el;
  };

  const behindCall = (page) => {
    if (page.querySelector(':scope > .call-back')) return;
    const face = page.querySelector('.people-call > .av');
    if (!face) return;
    const layer = document.createElement('div');
    layer.className = 'call-back';
    layer.dataset.behind = '';
    layer.setAttribute('aria-hidden', 'true');
    const copy = face.cloneNode(true);
    for (const n of [...copy.childNodes]) if (!n.classList?.contains('av-photo')) n.remove(); // no letter, no icon
    // A photograph goes into a drawing too: enlarged as an <img> it would measure wider than the phone.
    const img = copy.querySelector('img');
    if (img) {
      const frame = svg('svg', { class: 'av-photo', viewBox: '0 0 1 1', preserveAspectRatio: 'xMidYMid slice' });
      frame.append(svg('image', { href: img.getAttribute('src'), width: 1, height: 1, preserveAspectRatio: 'xMidYMid slice' }));
      img.replaceWith(frame);
    }
    layer.append(copy);
    page.append(layer); // last: the screen's own rules ask which child comes first
  };

  // The photo is centred in the screen. Where the bars would then lie on it though it fits the screen
  // (a short phone, large text), it is centred between them instead. On a turned phone it is as high as the
  // screen and not as wide, so all of it is seen; the bars lie over it, and what is written on it stands
  // between them. A zoomed one takes no notice.
  const place = (page) => {
    const stage = page.querySelector('.conversations-stage');
    const photo = stage?.querySelector('.photo:not(.zoomed .photo)');
    if (!photo) return;
    const [above, below] = ['.hd', '.foot'].map((s) => page.querySelector(`:scope > ${s}`)?.offsetHeight ?? 0);
    const high = page.clientHeight;
    const ratio = parseFloat(photo.style.aspectRatio) || photo.offsetWidth / photo.offsetHeight;
    const turned = stage.clientWidth / ratio > high + 1;
    const spare = (high - photo.offsetHeight) / 2;
    const covered = !turned && spare >= 0 && Math.max(above, below) > spare;
    const say = (name, value) => { if (stage.style.getPropertyValue(name) !== value) stage.style.setProperty(name, value); };
    say('--wide', turned ? `${Math.floor(high * ratio)}px` : '100%');
    say('--clear-top', covered ? `${above}px` : '0px');
    say('--clear-bottom', covered ? `${below}px` : '0px');
    say('--in-top', turned ? `${above}px` : '0px');
    say('--in-bottom', turned ? `${below}px` : '0px');
    say('--in-soft', turned ? '24px' : '0px'); // where the dark of the bars runs out
  };
  // The words under a photo, and the photo itself, change size without the page being drawn again.
  const sizes = new ResizeObserver((list) => {
    for (const page of new Set(list.map((e) => e.target.closest('#phone > .page')))) if (page) place(page);
  });

  const dress = (page) => {
    if (S.state.platform !== 'ios') return;
    if (page.dataset.screen === 'people/call') behindCall(page);
    if (page.dataset.screen === 'conversations/viewer') {
      const stage = page.querySelector('.conversations-stage');
      if (!stage) return;
      stage.dataset.behind = '';
      place(page);
      for (const n of [page.querySelector(':scope > .foot'), stage, stage.querySelector('.photo')]) if (n) sizes.observe(n);
    }
  };

  // Only the page in front (a picture has its own event), and not one that was kept or has waited: what was added
  // is still on it, and the sizes are watched.
  document.addEventListener('painted', (e) => {
    const page = e.kept === true || e.ready === true ? null : host.querySelector(':scope > .page:not(.leaving)');
    if (page) dress(page);
  });
  document.addEventListener('pictured', (e) => dress(e.detail.el));
})();
