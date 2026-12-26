// Tooltips, for everything with data-tip: after the pointer has rested, at once when it moves on from
// one to the next, and also when the keyboard lands on it. The keys stand after the name.
(() => {
  const S = window.Sakina;
  const { t } = S;
  const M = S.mac;
  const T = (M.tips = {});
  const REST = 600, NEXT = 300;

  let tip = null; // the one on the screen
  let anchor = null; // what it is about, or is waiting to be about
  let timer = 0;
  let goneAt = -NEXT;

  const norm = (v) => String(v ?? '').trim().replace(/\s+/g, ' ').toLocaleLowerCase();
  const keysOf = (el) => el.dataset.keys ?? (M.commands.get(el.dataset.do)?.keys ? M.keys(M.commands.get(el.dataset.do).keys) : '');
  const cut = (el) => [el, ...el.querySelectorAll('*')].some((n) => n.scrollWidth > n.clientWidth + 1);
  /** A button whose words are on it, whole, needs nobody to say them again. */
  const needed = (el) => !!keysOf(el) || !norm(el.innerText).includes(norm(el.dataset.tip)) || cut(el);

  const hide = () => {
    clearTimeout(timer);
    if (!tip) return;
    anchor?.removeAttribute('aria-describedby');
    tip.remove();
    tip = null;
    goneAt = performance.now();
  };
  const drop = () => { hide(); anchor = null; };
  T.hide = drop;

  T.show = (el) => {
    hide();
    anchor = el;
    const over = M.root.querySelector('.mac-over');
    if (!el?.isConnected || !el.dataset.tip || !over || !needed(el) || getComputedStyle(el).visibility !== 'visible') return null;
    tip = M.make('<div class="kb-tip" id="kb-tip" role="tooltip"><span></span></div>');
    tip.firstElementChild.textContent = el.dataset.tip;
    const keys = keysOf(el);
    if (keys) { const k = M.make('<span class="kb-tip-keys"></span>'); k.textContent = keys; tip.append(' ', k); }
    over.append(tip);
    const d = over.getBoundingClientRect();
    const a = el.getBoundingClientRect();
    const wide = tip.offsetWidth, high = tip.offsetHeight;
    const below = a.bottom + 6 + high <= d.bottom - 4;
    tip.style.left = `${Math.round(Math.max(d.left + 4, Math.min(d.right - 4 - wide, a.left + a.width / 2 - wide / 2)) - d.left)}px`;
    tip.style.top = `${Math.round((below ? a.bottom + 6 : a.top - 6 - high) - d.top)}px`;
    // Read after the name only when it says more than the name.
    if (norm(el.dataset.tip) !== norm(el.getAttribute('aria-label')) && !norm(el.innerText).includes(norm(el.dataset.tip))) el.setAttribute('aria-describedby', 'kb-tip');
    return tip;
  };

  const wait = (el, ms) => {
    clearTimeout(timer);
    anchor = el;
    if (ms) timer = setTimeout(() => T.show(el), ms); else T.show(el);
  };
  const of = (n) => (n?.closest ? n.closest('#phone [data-tip]') : null);
  const open = (el) => el.getAttribute('aria-expanded') === 'true' || (el.matches('[data-menu]') && !!M.shown());

  document.addEventListener('pointerover', (e) => {
    if (e.pointerType === 'touch' || e.buttons) return;
    const el = of(e.target);
    if (!el || el === anchor || open(el)) return;
    const moving = !!tip || performance.now() - goneAt < NEXT;
    hide();
    wait(el, moving ? 0 : REST);
  });
  // «Rest»: a pointer still on its way starts the count again.
  document.addEventListener('pointermove', (e) => {
    if (tip || !anchor || of(e.target) !== anchor || anchor.dataset.kbPressed) return;
    wait(anchor, REST);
  });
  document.addEventListener('pointerout', (e) => {
    if (!anchor || of(e.target) !== anchor || anchor.contains(e.relatedTarget)) return;
    delete anchor.dataset.kbPressed;
    drop();
  });
  document.addEventListener('pointerdown', (e) => {
    const el = of(e.target);
    hide();
    goneAt = -NEXT;
    anchor = el;
    if (el) el.dataset.kbPressed = '1'; // and it stays away until the pointer has left
  }, true);
  document.addEventListener('focusin', (e) => {
    const el = of(e.target);
    if (!el) return;
    const keys = M.commands.get(el.dataset.do)?.keys;
    if (keys) el.setAttribute('aria-keyshortcuts', keys.replace('Cmd', 'Meta').replace('Ctrl', 'Control').replace(/Up|Down|Left|Right/, 'Arrow$&'));
    if (el.matches(':focus-visible')) { hide(); wait(el, REST); }
  });
  document.addEventListener('focusout', (e) => { if (anchor && of(e.target) === anchor) drop(); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' || e.key.length === 1) hide(); }, true);
  // Somebody scrolling, or the control moving from under it. The thread settling its own place does neither.
  addEventListener('wheel', hide, { capture: true, passive: true });
  addEventListener('scroll', (e) => { if (anchor && e.target.contains?.(anchor)) hide(); }, true);
  addEventListener('resize', drop);
  addEventListener('hashchange', drop);
  document.addEventListener('mac:painted', () => { if (anchor && !anchor.isConnected) drop(); });
  document.addEventListener('sakina:set', drop);
})();
