// iPhone: what CSS cannot tell about the foot. First the keyboard. Safari does not make the page smaller for it,
// only window.visualViewport: the phone takes that height and place, so the composer and the feet stand on the
// keys and the header stays in sight.
// Where the page itself got smaller (a web view that resizes), only the inset under the bottom pieces changes.
// No transition here: the keyboard moves by its own.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const TYPED = 'textarea, input:not([type]), input[type=text], input[type=search], input[type=email], input[type=tel], input[type=url], input[type=number], input[type=password]';
  const KEYS = 40;   // less than this is not a keyboard
  const RESIZED = 120; // the page itself lost this much while a field had the focus
  let tall = window.innerHeight;
  let wide = window.innerWidth;
  let shift = 0;
  let asked = 0;

  const field = () => {
    const at = document.activeElement;
    return at && host.contains(at) && at.matches(TYPED) && !at.disabled && !at.readOnly && !at.closest('.leaving, .away') ? at : null;
  };
  const chat = () => host.querySelector(':scope > .page:not(.leaving) > .body.chat');

  const follow = () => {
    asked = 0;
    const at = S.state.platform === 'ios' ? field() : null;
    if (window.innerWidth !== wide || !field()) { wide = window.innerWidth; tall = window.innerHeight; }
    // Nobody writes and nothing is to be undone: the viewport is not even asked, or the phone would be laid out for
    // the answer in the middle of a movement.
    if (!at && !host.dataset.keys && !host.style.height) return;
    const view = window.visualViewport;
    // Zoomed with two fingers the visual viewport is small too, and that is no keyboard.
    const plain = !!view && Math.abs((view.scale ?? 1) - 1) < 0.01;
    const covered = !!at && plain && (window.innerHeight - view.height > KEYS || view.offsetTop > 0);
    const resized = !!at && tall - window.innerHeight > RESIZED;
    // Whether anything is to be done at all, before the chat is asked where it stands: that lays the page out,
    // and most of the times this runs (every page that is painted) there is no keyboard and nothing to undo.
    if (!covered && !resized && !host.dataset.keys && !host.style.height) return;
    const body = chat();
    const end = !!body && body.scrollHeight - body.scrollTop - body.clientHeight < 8;
    let changed = false;

    if (covered || resized) {
      changed = host.dataset.keys !== 'up';
      host.dataset.keys = 'up';
    } else if (host.dataset.keys) {
      changed = true;
      delete host.dataset.keys;
    }

    if (covered) {
      const height = `${view.height}px`;
      const top = view.offsetTop - (host.getBoundingClientRect().top - shift);
      if (host.style.height !== height || Math.abs(top - shift) > 0.5) {
        changed = true;
        shift = top;
        host.style.height = height;
        host.style.transform = shift ? `translateY(${shift}px)` : '';
      }
    } else if (host.style.height) {
      changed = true;
      shift = 0;
      host.style.height = '';
      host.style.transform = '';
    }

    if (!changed) return;
    // The chat that was at its end stays there, and the field that is written in stays in sight.
    requestAnimationFrame(() => {
      if (end && body.isConnected) body.scrollTop = body.scrollHeight;
      const list = at?.closest('#phone > .page > .body:not(.chat)');
      if (!list || !host.dataset.keys) return;
      const pad = getComputedStyle(list);
      const box = list.getBoundingClientRect();
      const own = (at.closest('.field') ?? at).getBoundingClientRect();
      const under = own.bottom - (box.bottom - parseFloat(pad.paddingBottom) - 8);
      const over = box.top + parseFloat(pad.paddingTop) + 8 - own.top;
      if (under > 0) list.scrollTop += under;
      else if (over > 0) list.scrollTop -= over;
    });
  };
  // Once a frame, however many times the phone speaks.
  const ask = () => { if (!asked) asked = requestAnimationFrame(follow); };

  // 30-composer.css: what comes in over a chat grows in only where a finger or a wheel has been. Written once:
  // the same attribute written again at every touch would still have the phone styled again.
  const touched = (e) => {
    const page = S.state.platform === 'ios' ? e.target.closest?.('#phone > .page') : null;
    if (page && !page.hasAttribute('data-touched')) page.setAttribute('data-touched', '');
  };
  for (const type of ['pointerdown', 'wheel']) document.addEventListener(type, touched, { capture: true, passive: true });

  // 60-back.css: what a finger is on stops changing its tone by degrees once its page moves. A class and not a
  // data- word: the runtime knows a control again after a repaint by those.
  let under = null;
  document.addEventListener('pointerdown', (e) => {
    under?.classList.remove('ios-pressed');
    under = S.state.platform === 'ios' ? e.target.closest?.('#phone > .page :is(button, a, label.row)') : null;
    under?.classList.add('ios-pressed');
  }, { capture: true, passive: true });

  window.visualViewport?.addEventListener('resize', ask);
  window.visualViewport?.addEventListener('scroll', ask);
  window.addEventListener('resize', ask);
  for (const type of ['focusin', 'focusout', 'painted']) document.addEventListener(type, ask);
})();
