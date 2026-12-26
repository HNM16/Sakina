// Android: what in the writing place moves only because a person did something. The chat draws its composer
// and its bubbles anew, so nothing here runs because an element appeared. Looks: writing.css.
(() => {
  const S = window.Sakina;
  const A = S.android;
  const phone = () => document.getElementById('phone');

  /* ---- the newest stays in sight --------------------------------------------
   * kit.js measures the field by making it one line for a moment, which lets the chat slide, and after a
   * message has been sent it then stays slid. A chat that was at its newest is put back there. */
  let end = null;
  document.addEventListener('input', (e) => {
    const body = A.on() && e.target.matches?.('.composer textarea') && e.target.closest('.page')?.querySelector(':scope > .body.chat');
    end = body && body.scrollHeight - body.scrollTop - body.clientHeight < 2 ? body : null;
  }, true);
  document.addEventListener('input', () => {
    if (end) end.scrollTop = end.scrollHeight;
    end = null;
  });

  /* ---- the mic let go -------------------------------------------------------
   * Slid away to cancel, the same button stays and writing.css takes it back. Let go to send, the chat has
   * drawn a new one by the time this hears of it, so the new one is shown on its way back. */
  let held = null; // { mic, foot, id }
  document.addEventListener('pointerdown', (e) => {
    // The path, not the target: the chat has just swapped the icon that was touched.
    const mic = e.composedPath().find((n) => n.matches?.('.composer [data-act=record].conversations-held'));
    if (A.on() && mic) held = { mic, foot: mic.closest('.composer').parentElement, id: e.pointerId };
  });
  const letGo = (e) => {
    if (e.pointerId !== held?.id) return;
    const { mic, foot } = held;
    held = null;
    const next = foot.querySelector('.composer [data-act=record]');
    if (A.still() || mic.isConnected || !next || next.hidden) return;
    next.animate([{ offset: 0, transform: 'scale(1.3334)', borderRadius: '50%', background: 'var(--accent)', color: 'var(--on-accent)' }], A.fast);
  };
  document.addEventListener('pointerup', letGo);
  document.addEventListener('pointercancel', letGo);

  /* ---- playing is on --------------------------------------------------------
   * kit.js puts a new voice message in the old one's place when it starts and stops, by a tap, at its end
   * or when it has come down. Only that exchange turns the corner: a chat drawn again replaces more. */
  const playing = (voice) => voice.dataset.o.includes('"state":"playing"');
  const voiceIn = (nodes) => [...nodes].find((n) => n.classList?.contains('voice'));
  new MutationObserver((changes) => {
    if (!A.on() || A.still() || A.slow()) return;
    for (const change of changes) {
      const was = voiceIn(change.removedNodes);
      const is = was && voiceIn(change.addedNodes);
      if (!is || playing(was) === playing(is)) continue;
      const button = is.querySelector('.ctl');
      const round = `${button.offsetWidth / 2}px`;
      const [from, to] = playing(is) ? ['12px', round] : [round, '12px'];
      button.animate([{ borderRadius: from }, { borderRadius: to }], A.fast);
    }
  }).observe(phone(), { childList: true, subtree: true });

  /* ---- jump to the newest ---------------------------------------------------
   * It rises in when scrolling brings it, and just goes when it goes. A chat opened or drawn again away from
   * the newest has it already. */
  document.addEventListener('scroll', (e) => {
    if (!A.on() || A.still() || !e.target.matches?.('.body.chat')) return;
    const button = e.target.parentElement.querySelector(':scope > .foot > .conversations-down');
    if (!button?.hidden) return;
    // This listener runs before the chat's own, which shows the button; the next frame is after both.
    requestAnimationFrame(() => {
      if (button.hidden) return;
      button.animate([{ offset: 0, transform: 'translateY(8px)' }], A.fast);
      button.animate([{ offset: 0, opacity: 0 }], A.fade);
    });
  }, true);

  /* ---- a row dragged left ---------------------------------------------------
   * kit.js moves the row and decides what letting go does. Here only its place is read: past a third of its
   * width the icon behind it grows. */
  let drag = null; // { row, id }
  document.addEventListener('pointerdown', (e) => {
    const row = e.target.closest?.('.swipe > .row');
    if (A.on() && row && e.isPrimary) drag = { row, id: e.pointerId };
  });
  document.addEventListener('pointermove', (e) => {
    if (e.pointerId !== drag?.id) return;
    const { row } = drag;
    const box = row.parentElement;
    const x = Number(/translateX\((-?[\d.]+)px\)/.exec(row.style.transform)?.[1] ?? 0);
    box.toggleAttribute('data-a-armed', box.classList.contains('moving') && -x > row.offsetWidth / 3);
  });
  const dropped = (e) => {
    if (e.pointerId !== drag?.id) return;
    drag.row.parentElement.removeAttribute('data-a-armed');
    drag = null;
  };
  document.addEventListener('pointerup', dropped);
  document.addEventListener('pointercancel', dropped);
})();
