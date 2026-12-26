// iPhone: three sheets are menus here, standing by what was pressed, with that thing lifted over the dark.
// Also which sheet is too tall to float. Looks and timings are in 40-over.css. MOTION.md: a sheet leaves the
// way it came, and runtime.js makes the copy that leaves; a menu's copy goes back into its corner.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const MENUS = ['conversations/message-menu', 'conversations/row-menu', 'conversations/attach'];
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const ios = () => S.state.platform === 'ios';
  const px = (n) => `${n}px`; // unrounded: a hundredth off moves the time in a bubble by a pixel
  const clamp = (v, low, high) => Math.max(low, Math.min(v, high));

  /* ---- what was pressed ---------------------------------------------------- */
  let pressed = null; // { el, x }: the last thing a finger, or the keyboard, was on before a layer opened
  const note = (el, x) => { if (!el.closest?.('.overlay, .away')) pressed = { el, x }; };
  document.addEventListener('pointerdown', (e) => note(e.target, e.clientX), true);
  document.addEventListener('keydown', (e) => { if (['Enter', ' ', 'ContextMenu'].includes(e.key)) note(e.target, null); }, true);

  const front = () => host.querySelector(':scope > .page:not(.leaving)');
  const numberIn = (key) => Number(String(key).slice(String(key).lastIndexOf('-') + 1));
  const idIn = (go) => new URLSearchParams(String(go).split('?')[1]).get('id');

  /** The thing the menu is about, on the page as it is now. `said` is the message as the menu quotes it. */
  const find = ({ id, params, said }) => {
    const page = front();
    if (!page) return null;
    const near = pressed?.el.isConnected && page.contains(pressed.el) ? pressed.el : null;
    if (id === 'conversations/attach') return page.querySelector('[data-act=attach]');
    if (id === 'conversations/row-menu') {
      const chat = params.id || 'ocha';
      const about = (row) => !!row && [row, ...row.querySelectorAll('[data-go]')].some((n) => n.dataset.go?.startsWith('conversations/chat') && idIn(n.dataset.go) === chat);
      const row = near?.closest('.row.chat');
      return (about(row) ? row : null) ?? [...page.querySelectorAll('.row.chat')].find(about)
        ?? page.querySelector(`[data-go="conversations/row-menu?id=${CSS.escape(chat)}"]`); // the «more» button of a person or a room
    }
    const want = params.m === undefined ? null : Number(params.m);
    let msg = near?.closest('.msg[data-msg]');
    if (msg && want !== null && numberIn(msg.dataset.msg) !== want) msg = null;
    if (!msg && want !== null) msg = [...page.querySelectorAll('.msg[data-msg]')].find((n) => numberIn(n.dataset.msg) === want);
    if (!msg && want === null && said) msg = [...page.querySelectorAll('.msg[data-msg]')].filter((n) => n.querySelector('.bubble')?.textContent.includes(said)).pop();
    return msg?.querySelector('.bubble') ?? null;
  };

  /* ---- where things are ---------------------------------------------------- */
  /** An element's box in the phone's own pixels (the gallery may draw the phone smaller). */
  const box = (el) => {
    const p = host.getBoundingClientRect();
    const k = p.width / host.offsetWidth || 1;
    const r = el.getBoundingClientRect();
    return { x: (r.left - p.left) / k - host.clientLeft, y: (r.top - p.top) / k - host.clientTop, w: r.width / k, h: r.height / k };
  };
  const insetTop = () => {
    const probe = document.createElement('div');
    probe.style.cssText = 'position:absolute;visibility:hidden;height:var(--inset-top)';
    host.append(probe);
    const h = probe.offsetHeight;
    probe.remove();
    return h;
  };
  /** How the lifted copy is shaped: a message keeps its corners; a row is a card a little in from the sides. */
  const shape = (el, at, card) => {
    if (el.matches('.row')) {
      const inset = card ? 8 : 0;
      return { left: px(at.x + inset), top: px(at.y), width: px(at.w - 2 * inset), height: px(at.h), borderRadius: card ? '22px' : '0px', inset };
    }
    const c = getComputedStyle(el);
    return { left: px(at.x), top: px(at.y), width: px(at.w), height: px(at.h), borderRadius: `${c.borderTopLeftRadius} ${c.borderTopRightRadius} ${c.borderBottomRightRadius} ${c.borderBottomLeftRadius}`, inset: 0 };
  };

  /* ---- the lifted copy ----------------------------------------------------- */
  let held = null; // { id, params, said, wrap }
  const show = () => host.querySelectorAll('[data-lifted-from]').forEach((n) => n.removeAttribute('data-lifted-from'));
  const clear = () => {
    host.querySelectorAll('.lifted').forEach((n) => n.remove());
    show();
    held = null;
  };

  const copyOf = (el, at) => {
    const wrap = document.createElement('div');
    wrap.className = 'lifted';
    wrap.inert = true;
    wrap.setAttribute('aria-hidden', 'true');
    wrap.dataset.screen = front().dataset.screen; // so that a screen's own rules reach the copy
    const copy = el.cloneNode(true);
    for (const n of [copy, ...copy.querySelectorAll('[id], [name]')]) if (!n.closest('svg')) { n.removeAttribute('id'); n.removeAttribute('name'); }
    copy.removeAttribute('tabindex');
    Object.assign(copy.style, { width: px(at.w), height: px(at.h), transform: '' });
    if (el.matches('.row')) {
      wrap.classList.add('is-row');
      wrap.append(copy);
    } else {
      const msg = document.createElement('div');
      msg.className = el.closest('.msg').className;
      msg.classList.remove('moving', 'settling');
      const col = document.createElement('div');
      col.className = 'msg-col';
      col.append(copy);
      msg.append(col);
      wrap.append(msg);
    }
    return wrap;
  };
  const stand = (wrap, { inset, ...style }) => {
    Object.assign(wrap.style, style);
    if (wrap.classList.contains('is-row')) wrap.firstElementChild.style.left = px(-inset); // the words stay where they were
  };

  /* ---- a menu ---------------------------------------------------------------- */
  const crowded = (title) => {
    if (title.offsetHeight > parseFloat(getComputedStyle(title).lineHeight) * 2.5) return true;
    const text = title.firstChild;
    const range = document.createRange();
    return [...(text?.textContent ?? '').matchAll(/\S+/g)].some((word) => {
      range.setStart(text, word.index);
      range.setEnd(text, word.index + word[0].length);
      return range.getClientRects().length > 1;
    });
  };
  const place = (el, entering) => {
    const params = (S.state.overlay ?? S.state.solo)?.params ?? {};
    const said = el.querySelector('.conversations-said > :first-child')?.textContent.trim();
    const about = { id: el.dataset.screen, params, said };
    const anchor = find(about);
    const lifts = !!anchor?.matches('.bubble, .row');
    el.setAttribute('data-menu', '');
    el.toggleAttribute('data-lifts', lifts);

    const W = host.clientWidth;
    const H = host.clientHeight;
    const top = Math.max(12, insetTop() + 4);
    const bottom = H - 20;
    el.style.setProperty('--max', 'none');
    // 250 wide; wider when a row would run to three lines or a word would be broken (large text).
    for (const width of [250, 280, 320]) {
      el.style.setProperty('--w', px(Math.min(width, W - 16)));
      if (![...el.querySelectorAll('.row-title')].some(crowded)) break;
    }
    const w = el.offsetWidth;
    const h = el.offsetHeight;

    let x; let y; let max; let up = false; let right = false;
    let from = null; let to = null;
    if (!anchor) { // a picture of the screen with nothing behind it to stand by
      x = (W - w) / 2;
      y = Math.max(top, bottom - h);
      up = true;
    } else if (lifts) {
      from = box(anchor);
      const low = anchor.matches('.row') ? from.h : Math.min(from.h, 96); // a row is never cut
      const tall = Math.max(low, Math.min(from.h, H * 0.4, bottom - top - 8 - h));
      let at = Math.max(top, from.y);
      if (at + tall + 8 + h > bottom) at = Math.max(top, bottom - h - 8 - tall);
      to = { ...from, y: at, h: tall };
      y = at + tall + 8;
      max = bottom - y;
      const row = anchor.matches('.row');
      right = !row && !!anchor.closest('.msg.mine');
      x = row ? from.x + 16 : right ? from.x + from.w - w : from.x;
    } else {
      const at = box(anchor);
      const under = bottom - (at.y + at.h + 8);
      const over = at.y - 8 - top;
      up = h > under && (h <= over || over > under);
      max = up ? over : under;
      y = up ? at.y - 8 - Math.min(h, over) : at.y + at.h + 8;
      right = at.x + at.w / 2 > W / 2;
      x = right ? at.x + at.w - w : at.x;
    }
    x = clamp(x, 8, W - w - 8);
    // It grows out of the corner nearest to what was pressed; on a wide row, to the finger.
    if (anchor?.matches('.row') && pressed?.x != null) right = pressed.x - host.getBoundingClientRect().left > x + w / 2;
    for (const [name, value] of Object.entries({ '--x': px(x), '--y': px(y), '--max': max === undefined ? 'none' : px(max), '--ox': right ? '100%' : '0%', '--oy': up ? '100%' : '0%' })) el.style.setProperty(name, value);

    if (!lifts) return;
    const start = shape(anchor, from, false);
    const end = shape(anchor, to, true);
    const wrap = copyOf(anchor, from);
    anchor.setAttribute('data-lifted-from', '');
    stand(wrap, end);
    host.append(wrap);
    held = { ...about, wrap };
    if (!entering) return;
    if (reduced()) { wrap.classList.add('enter'); return; }
    const time = { duration: 260, easing: getComputedStyle(host).getPropertyValue('--settle').trim() || 'ease-out' };
    const { inset: a, ...first } = start;
    const { inset: b, ...last } = end;
    wrap.animate([{ ...first, boxShadow: 'none' }, { ...last, boxShadow: getComputedStyle(wrap).boxShadow }], time);
    if (b) wrap.firstElementChild.animate([{ left: px(-a) }, { left: px(-b) }], time);
  };

  /** The menu's copy is going back into its corner: the lifted copy goes home beside it. */
  const home = (away) => {
    const { wrap, ...about } = held;
    held = null;
    const anchor = find(about);
    const now = box(wrap);
    const look = getComputedStyle(wrap);
    const first = { left: px(now.x), top: px(now.y), width: px(now.w), height: px(now.h), borderRadius: look.borderRadius, boxShadow: look.boxShadow, opacity: 1 };
    const inner = wrap.classList.contains('is-row') ? wrap.firstElementChild : null;
    const offset = inner ? inner.style.left : null;
    for (const a of wrap.getAnimations({ subtree: false })) a.cancel();
    // Inside the leaving layer: over its dark, under its menu, and gone with it at the latest.
    away.insertBefore(wrap, away.querySelector(':scope > .overlay'));
    const at = anchor ? box(anchor) : null;
    const seen = at && at.y + at.h > 0 && at.y < host.clientHeight;
    let last;
    if (seen) {
      const { inset, ...end } = shape(anchor, at, false);
      last = { ...end, boxShadow: 'none', opacity: 1 };
      anchor.setAttribute('data-lifted-from', '');
      if (inner) inner.animate([{ left: offset }, { left: '0px' }], { duration: 180, fill: 'forwards', easing: 'ease-out' });
      wrap.firstElementChild.style.height = px(at.h);
      wrap.querySelector('.bubble, .row').style.height = px(at.h);
      wrap.querySelector('.bubble, .row').style.width = px(at.w);
    } else last = { ...first, boxShadow: 'none', opacity: 0 }; // archived, deleted or out of sight
    const run = wrap.animate([first, last], { duration: 180, easing: getComputedStyle(host).getPropertyValue('--settle').trim() || 'ease-out', fill: 'forwards' });
    run.finished.then(() => { wrap.remove(); if (!held) show(); }, () => {});
  };

  /* ---- sheets and dialogs that are too tall ---------------------------------- */
  const tall = (el) => {
    if (el.classList.contains('kind-dialog')) {
      if (el.scrollHeight <= el.clientHeight + 1) return;
      el.setAttribute('data-tall', '');
      const keys = el.querySelector('.dialog-actions'); // they stay at the foot: what the keyboard reaches stops above them
      if (keys) el.style.scrollPaddingBottom = px(keys.offsetHeight + 8);
    } else if (el.offsetHeight > host.clientHeight * 0.72) el.setAttribute('data-tall', '');
  };
  // It can grow while it is open: chosen people, larger text. It does not go back to floating.
  const grows = new ResizeObserver((list) => { for (const { target } of list) if (target.isConnected && ios() && !target.hasAttribute('data-menu')) tall(target); });

  /* ---- layers come and go -------------------------------------------------- */
  new MutationObserver((list) => {
    if (!ios()) { if (held) clear(); return; }
    const added = list.flatMap((m) => [...m.addedNodes]);
    const removed = list.some((m) => [...m.removedNodes].some((n) => n.classList?.contains('overlay')));
    const el = host.querySelector(':scope > .overlay');
    if (el && added.includes(el)) {
      clear();
      if (MENUS.includes(el.dataset.screen)) place(el, el.classList.contains('enter'));
      else { grows.disconnect(); tall(el); grows.observe(el); }
    } else if (!el && removed) {
      const away = host.querySelector(':scope > .away');
      if (held && away?.querySelector('[data-menu]') && !reduced()) home(away); else clear();
    }
  }).observe(host, { childList: true });

  // A turned phone or another text size: the menu is placed again, without coming again.
  addEventListener('resize', () => {
    const el = ios() ? host.querySelector(':scope > .overlay[data-menu]') : null;
    if (el) { el.classList.remove('enter'); clear(); place(el, false); }
  });
})();
