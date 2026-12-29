// Search inside the open chat: M.find.bar stands in the chat's bar where its buttons were, and
// M.find.mark shows what was found in the messages. M.state.here is the words; M.state.hit is which
// match is the current one, 0 being the newest.
//
// MOTION: the thread travels to the current hit, 260 ms. Instant with reduced motion. Nothing loops.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const M = S.mac;
  const F = (M.find ??= {});

  const words = () => (typeof M.state.here === 'string' ? F.fold(M.state.here.trim()) : '');
  /** The messages of the open chat that hold the words, newest first. */
  const hits = () => {
    const f = words();
    if (!f) return [];
    return (W.messages[M.state.chat] ?? []).map((m, i) => (m.from && !m.gone && F.fold(F.lineOf(m)).includes(f) ? i : -1)).filter((i) => i >= 0).reverse();
  };
  const current = (list) => Math.min(Math.max(0, M.state.hit ?? 0), Math.max(0, list.length - 1));
  const count = (list) => (words() ? t('mac.find.of', { n: list.length ? current(list) + 1 : 0, total: list.length }) : '');

  const node = (sel) => M.root.querySelector(`.mac-window[data-window="main"] ${sel}`);
  const thread = () => node('[data-part="thread"]');
  // The thread names a message by its chat and its number.
  const bubbleOf = (el, i) => el?.querySelector(`[data-msg="${M.state.chat}-${i}"], [data-msg="${i}"]`);

  /** The count and the arrows, changed where they stand: the field is never drawn again while typing. */
  const update = () => {
    const bar = node('.mac-find-bar');
    if (!bar) return;
    const list = hits();
    bar.querySelector('.mac-find-count').textContent = count(list);
    for (const b of bar.querySelectorAll('[data-do]')) b.disabled = !list.length;
  };

  /* ---- the bar --------------------------------------------------------------- */
  F.bar = () => {
    const list = hits();
    const label = t('conversations.search_here');
    return `<div class="mac-find-bar" role="search"><div class="field search mac-find-field"><div class="field-box">${K.icon('search')}<input class="t-body" type="search" name="here" value="${esc(M.state.here ?? '')}" placeholder="${esc(label)}" aria-label="${esc(label)}" autocomplete="off" spellcheck="false"></div></div>`
      + `<span class="mac-find-count t-sub" role="status">${esc(count(list))}</span>`
      + M.button({ icon: 'keyboard_arrow_up', label: t('mac.find.older'), do: 'find-next', disabled: !list.length })
      + M.button({ icon: 'keyboard_arrow_down', label: t('mac.find.newer'), do: 'find-previous', disabled: !list.length })
      + M.button({ icon: 'close', label: t('kit.close'), act: 'find-close' })
      + '</div>';
  };

  const step = (by) => {
    const list = hits();
    if (!list.length) return;
    M.state.hit = (current(list) + by + list.length) % list.length;
    update();
    F.mark(thread());
  };

  const close = () => {
    Object.assign(M.state, { here: null, hit: 0, sought: null });
    M.paint('toolbar');
    F.mark(thread()); // takes the marks away
    F.write();
  };
  F.close = close;

  F.mountBar = (el) => {
    const input = el.querySelector('.mac-find-bar input');
    if (!input) return;
    input.addEventListener('input', (e) => {
      if (M.state.here === input.value) return;
      M.state.here = input.value;
      M.state.hit = 0;
      update();
      F.mark(thread());
      e.stopPropagation();
    });
    el.querySelector('.mac-find-bar').addEventListener('keydown', (e) => {
      if (e.defaultPrevented || e.isComposing) return;
      const cmd = e.metaKey || e.ctrlKey;
      const done = () => { e.preventDefault(); e.stopPropagation(); };
      if (e.key === 'Enter' && e.target === input) { done(); step(e.shiftKey ? -1 : 1); }
      else if (cmd && e.key.toLowerCase() === 'g') { done(); step(e.shiftKey ? -1 : 1); }
      else if (e.key === 'Escape' || (cmd && e.key === '.')) { done(); close(); }
    });
    S.kit.on(el.querySelector('.mac-find-bar'), { 'find-close': close });
    // Asked for once, when the search opens: a later repaint must not take the keys from elsewhere.
    if (M.state.barFocus) {
      M.state.barFocus = false;
      input.focus({ preventScroll: true });
      input.select();
    }
  };

  /* ---- the words in the messages --------------------------------------------- */
  const SKIP = '.stamp, .author, .quote, .meta, .retry, .chip, button.ctl, svg';
  const unmark = (el) => {
    for (const m of el.querySelectorAll('mark.mac-find-hit')) {
      const host = m.parentNode;
      m.replaceWith(...m.childNodes);
      host.normalize();
    }
  };
  /** Wraps every place the words stand in one message, also where the words cross two elements. */
  const wrap = (msg, f, on) => {
    const nodes = [];
    const walk = document.createTreeWalker(msg, NodeFilter.SHOW_TEXT);
    while (walk.nextNode()) if (!walk.currentNode.parentElement.closest(SKIP)) nodes.push(walk.currentNode);
    const whole = F.fold(nodes.map((n) => n.data).join(''));
    const found = [];
    for (let at = whole.indexOf(f); at >= 0; at = whole.indexOf(f, at + f.length)) found.push(at);
    let end = nodes.reduce((n, x) => n + x.data.length, 0);
    // from the end, so that what is cut off does not move what is still to be cut
    for (let i = nodes.length - 1; i >= 0; i--) {
      const start = end - nodes[i].data.length;
      for (let k = found.length - 1; k >= 0; k--) {
        const from = Math.max(found[k], start);
        const to = Math.min(found[k] + f.length, end);
        if (from >= to) continue;
        const range = document.createRange();
        range.setStart(nodes[i], from - start);
        range.setEnd(nodes[i], to - start);
        const mark = document.createElement('mark');
        mark.className = `mac-find-hit${on ? ' current' : ''}`;
        range.surroundContents(mark);
      }
      end = start;
    }
  };

  const scroller = (el) => {
    for (let n = el.parentElement; n && n !== M.root; n = n.parentElement) {
      if (/(auto|scroll)/.test(getComputedStyle(n).overflowY) && n.scrollHeight > n.clientHeight) return n;
    }
    return null;
  };
  let running = 0;
  /** Brings a message to the middle of what can be seen: under the bar, above the field for writing. */
  const middle = (msg, still) => {
    const box = scroller(msg);
    if (!box) return;
    const r = box.getBoundingClientRect();
    const top = Math.max(r.top, node('.mac-toolbar')?.getBoundingClientRect().bottom ?? r.top);
    const bottom = Math.min(r.bottom, node('.mac-compose')?.getBoundingClientRect().top || r.bottom);
    const m = msg.getBoundingClientRect();
    const from = box.scrollTop;
    // a list may run from the bottom up, where the far end is below zero
    const back = getComputedStyle(box).flexDirection === 'column-reverse';
    const far = box.scrollHeight - box.clientHeight;
    const to = Math.min(back ? 0 : far, Math.max(back ? -far : 0, from + (m.top + m.bottom) / 2 - (top + bottom) / 2));
    cancelAnimationFrame(running);
    const time = still || M.reduced() ? 0 : 260;
    if (!time) { box.scrollTop = to; return; }
    let began;
    const frame = (now) => {
      began ??= now;
      const k = Math.min(1, (now - began) / time);
      box.scrollTop = from + (to - from) * (1 - (1 - k) ** 3);
      if (k < 1) running = requestAnimationFrame(frame);
    };
    running = requestAnimationFrame(frame);
  };

  /** Marks what was found in the thread as it is drawn, and brings the current one to the middle when it changes. */
  F.mark = (el) => {
    if (!el) return;
    unmark(el);
    const f = words();
    const list = hits();
    if (!list.length) { M.state.sought = null; return; }
    const at = list[current(list)];
    for (const i of list) {
      const msg = bubbleOf(el, i);
      if (msg) wrap(msg, f, i === at);
    }
    const sought = `${M.state.chat}|${f}|${at}`;
    if (M.state.sought === sought) return;
    M.state.sought = sought;
    const still = M.quiet;
    // after whoever drew the thread has put it where it wants it
    requestAnimationFrame(() => {
      const msg = bubbleOf(thread(), at);
      if (msg) middle(msg, still);
    });
  };

  /* ---- commands ---------------------------------------------------------------- */
  const can = () => !!M.node('main') && !!M.state.chat;
  const openBar = () => {
    if (M.narrow) M.state.inspector = false; // it would lie over the messages
    M.state.column = 'chat';
    M.state.barFocus = true;
    if (typeof M.state.here !== 'string') Object.assign(M.state, { here: '', hit: 0, sought: null });
    M.paint();
    M.front('main');
  };
  M.command({ id: 'find-here', menu: 'edit', group: 3, label: 'mac.find.here', keys: 'Cmd+F', enabled: can, run: openBar });
  M.command({ id: 'find-next', menu: 'edit', group: 3, label: 'mac.find.next', keys: 'Cmd+G', enabled: () => can() && hits().length > 0, run: () => step(1) });
  M.command({ id: 'find-previous', menu: 'edit', group: 3, label: 'mac.find.previous', keys: 'Shift+Cmd+G', enabled: () => can() && hits().length > 0, run: () => step(-1) });
})();
