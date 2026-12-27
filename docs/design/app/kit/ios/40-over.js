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
  // The phone's size and the room under its clock are asked once, until it turns or changes size: the probe
  // that answers the second would have the page styled again each time a menu opens.
  let room = null;
  new ResizeObserver(() => { room = null; }).observe(host);
  addEventListener('resize', () => { room = null; });
  const phone = () => {
    if (room) return room;
    const probe = document.createElement('div');
    probe.style.cssText = 'position:absolute;visibility:hidden;height:var(--inset-top)';
    host.append(probe);
    room = { W: host.clientWidth, H: host.clientHeight, top: probe.offsetHeight };
    probe.remove();
    return room;
  };
  /** A message's own corners. A row has none of its own. */
  const cornersOf = (el) => {
    if (el.matches('.row')) return '';
    const c = getComputedStyle(el);
    return `${c.borderTopLeftRadius} ${c.borderTopRightRadius} ${c.borderBottomRightRadius} ${c.borderBottomLeftRadius}`;
  };
  /** How the lifted copy is shaped: a message keeps its corners; a row is a card a little in from the sides. */
  const shape = (el, at, card, corners) => {
    const inset = el.matches('.row') && card ? 8 : 0;
    const borderRadius = el.matches('.row') ? (card ? '22px' : '0px') : corners;
    return { left: px(at.x + inset), top: px(at.y), width: px(at.w - 2 * inset), height: px(at.h), borderRadius, inset };
  };

  /* ---- the lifted copy ----------------------------------------------------- */
  let held = null; // { id, params, said, wrap }
  const show = () => host.querySelectorAll('[data-lifted-from]').forEach((n) => n.removeAttribute('data-lifted-from'));
  const clear = () => {
    host.querySelectorAll('.lifted, .lifted-shade').forEach((n) => n.remove());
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

  /* ---- the way of the copy --------------------------------------------------
   * Only transform and opacity, so that Safari can give it the screen's own rate. The copy is laid out once, at
   * the size and the place it ends with, and moved. Where less of it is seen at one end than at the other (a long
   * message cut, a row drawn in from the sides), two boxes that cut move against each other and the words in
   * them move back by as much. The shadow is a second piece that comes with it.
   * A state is what is seen: x and w of the words, inset at each side, y, and the height h.
   */
  const shift = (x, y) => `translate(${x}px, ${y}px)`;
  let curve = '';
  const settle = () => (curve ||= getComputedStyle(host).getPropertyValue('--settle').trim() || 'ease-out');
  /** The plain copy again, standing as `end` says: what is there while nothing moves. */
  const rest = (wrap, end) => {
    for (const a of wrap.getAnimations({ subtree: true })) a.cancel();
    const cut = wrap.querySelector(':scope > .lifted-cut');
    wrap.moving?.shade.remove();
    wrap.moving = null;
    if (cut) { wrap.append(cut.firstElementChild); cut.remove(); }
    wrap.classList.remove('morphing');
    if (end) stand(wrap, end);
  };
  const morph = (wrap, from, to, { radius, duration, shadow, fade = false, fill = 'both' }) => {
    const words = wrap.firstElementChild;
    const wide = Math.max(from.w, to.w);
    const high = Math.max(from.h, to.h);
    const cut = document.createElement('div');
    cut.className = 'lifted-cut';
    cut.append(words);
    wrap.append(cut);
    wrap.classList.add('morphing');
    Object.assign(wrap.style, { left: px(to.x), top: px(to.y), width: px(wide), height: px(high), borderRadius: radius });
    Object.assign(cut.style, { width: px(wide), height: px(high), borderRadius: radius });
    words.style.left = '';
    const seen = (s) => ({ x: s.x + s.inset, y: s.y, w: s.w - 2 * s.inset, h: s.h });
    const last = seen(to);
    const shade = document.createElement('div');
    shade.className = wrap.classList.contains('is-row') ? 'lifted-shade is-row' : 'lifted-shade';
    Object.assign(shade.style, { left: px(last.x), top: px(last.y), width: px(last.w), height: px(last.h), borderRadius: radius });
    wrap.after(shade);
    wrap.moving = { shade };
    const of = (s) => {
      const v = seen(s);
      const [x, y] = [v.x - to.x, v.y - to.y];
      return {
        wrap: { transform: shift(x, y) },
        cut: { transform: shift(v.w - wide, v.h - high) },
        words: { transform: shift(wide - v.w - s.inset, high - v.h) },
        shade: { transform: `${shift(v.x - last.x, v.y - last.y)} scale(${v.w / last.w}, ${v.h / last.h})` },
      };
    };
    const [a, b] = [of(from), of(to)];
    const time = { duration, easing: settle(), fill };
    const run = wrap.animate([{ ...a.wrap, opacity: 1 }, { ...b.wrap, opacity: fade ? 0 : 1 }], time);
    cut.animate([a.cut, b.cut], time);
    words.animate([a.words, b.words], time);
    shade.animate([{ ...a.shade, opacity: shadow[0] }, { ...b.shade, opacity: shadow[1] }], time);
    return run;
  };
  /** What is seen of the copy now, wherever on its way it is. */
  const where = (wrap) => {
    const cut = wrap.querySelector(':scope > .lifted-cut');
    const words = box((cut ?? wrap).firstElementChild);
    const a = box(wrap);
    const b = cut ? box(cut) : a;
    const x = Math.max(a.x, b.x);
    const y = Math.max(a.y, b.y);
    return {
      x: words.x, y, w: words.w, h: Math.min(a.y + a.h, b.y + b.h) - y, inset: x - words.x,
    };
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
    // Everything that can be asked before anything is written is asked first, so that the phone is laid out once
    // and not once for each question.
    const { W, H, top: clock } = phone();
    const corners = lifts ? cornersOf(anchor) : '';
    settle();
    el.setAttribute('data-menu', '');
    el.toggleAttribute('data-lifts', lifts);

    const top = Math.max(12, clock + 4);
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
      from = box(anchor); // the menu's own size is known by now, and nothing has been written since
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
    const start = shape(anchor, from, false, corners);
    const end = shape(anchor, to, true, corners);
    const wrap = copyOf(anchor, from);
    anchor.setAttribute('data-lifted-from', '');
    stand(wrap, end);
    host.append(wrap);
    held = { ...about, wrap };
    if (!entering) return;
    if (reduced()) { wrap.classList.add('enter'); return; }
    const state = (at, inset) => ({ x: from.x, y: at.y, w: from.w, h: at.h, inset });
    const run = morph(wrap, state(from, start.inset), state(to, end.inset), { radius: end.borderRadius, duration: 260, shadow: [0, 1] });
    run.finished.then(() => { if (wrap.isConnected && wrap.moving) rest(wrap, end); }, () => {});
  };

  /** The menu's copy is going back into its corner: the lifted copy goes home beside it. */
  const home = (away) => {
    const { wrap, ...about } = held;
    held = null;
    // The page under a menu stays as it was, so what was hidden for the copy is hidden still.
    show();
    const anchor = find(about);
    const now = where(wrap);
    const radius = getComputedStyle(wrap).borderRadius;
    const shadow = wrap.moving ? Number(getComputedStyle(wrap.moving.shade).opacity) : 1;
    rest(wrap, null);
    const at = anchor ? box(anchor) : null;
    const seen = at && at.y + at.h > 0 && at.y < host.clientHeight;
    let to = now; // archived, deleted or out of sight: it only goes
    if (seen) {
      to = { x: at.x, y: at.y, w: at.w, h: at.h, inset: 0 };
      anchor.setAttribute('data-lifted-from', '');
      const words = wrap.firstElementChild;
      words.style.height = px(at.h);
      const piece = wrap.querySelector('.bubble, .row');
      piece.style.height = px(at.h);
      piece.style.width = px(at.w);
    }
    // Inside the leaving layer: over its dark, under its menu, and gone with it at the latest.
    away.insertBefore(wrap, away.querySelector(':scope > .overlay'));
    const run = morph(wrap, now, to, { radius, duration: 180, shadow: [shadow, 0], fade: !seen, fill: 'forwards' });
    run.finished.then(() => { wrap.moving?.shade.remove(); wrap.remove(); if (!held) show(); }, () => {});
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
