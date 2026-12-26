// arrival/address. One email address, typed right. Sakina.arrival comes from a-flow.js.
(() => {
  const foot = (c, busy) => c.kit.button(busy
    ? { label: c.t(busy), kind: 'filled', busy: true }
    : { label: c.t('arrival.address.submit'), kind: 'filled', act: 'send' });
  const hint = (c) => c.t(`arrival.address.hint.${c.platform === 'ios' ? 'ios' : 'android'}`);
  const BUSY = { sending: 'arrival.address.sending', offline: 'arrival.address.waiting' };

  /** The first thing wrong with it, as the end of a key; '' when it can go. */
  const fault = (v) => {
    if (!v) return 'empty';
    if (/[\u0400-\u04FF]/.test(v)) return 'letters';
    if (/^\+?[\d\s()-]{7,}$/.test(v)) return 'phone'; // every other messenger asks for one
    if (!/^[^@\s]+@[^@\s]+\.[^@\s.]+$/.test(v)) return 'format';
    if (/@mailinator\.com$/i.test(v)) return 'refused';
    return '';
  };

  Sakina.screen('arrival/address', {
    dept: 'arrival',
    title: 'Address',
    states: ['default', 'error', 'sending', 'offline'],
    why: 'Give an email address',
    render(c) {
      const k = c.kit;
      const value = { error: c.params.error === 'phone' ? '+992 900 00 00 00' : 'nekruz@gmail', sending: 'nekruz@example.com', offline: 'nekruz@example.com' }[c.state] ?? Sakina.arrival.email;
      return k.page({
        header: k.header({ back: true }) + (c.state === 'offline' ? k.banner({ text: c.t('arrival.address.offline') }) : ''),
        children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.address.title'))}</h1>${k.field({
          name: 'email',
          label: c.t('arrival.address.label'),
          placeholder: c.t('arrival.address.placeholder'),
          hint: hint(c),
          error: c.state === 'error' ? c.t(`arrival.address.error.${c.params.error ?? 'format'}`) : undefined,
          inputmode: 'email',
          autocomplete: 'email',
          value,
        })}</div>`,
        foot: `<div class="arrival-foot">${foot(c, BUSY[c.state])}</div>`,
      });
    },
    mount(el, c) {
      const A = Sakina.arrival;
      const input = el.querySelector('input');
      const offline = c.state === 'offline';
      let busy = BUSY[c.state]; // the key of what is happening, while something is
      const live = () => el.isConnected && !el.classList.contains('leaving');
      const show = (key) => { busy = key; el.querySelector('.arrival-foot').innerHTML = foot(c, key); };
      input.autocapitalize = 'none';
      input.spellcheck = false;
      input.enterKeyHint = 'send';
      input.readOnly = c.state === 'sending';
      input.focus({ preventScroll: true });

      const send = () => {
        if (busy) return;
        const email = input.value.trim();
        const wrong = fault(email);
        input.focus({ preventScroll: true }); // the keyboard stays up, also when the button was tapped
        if (wrong) { A.note(el, { error: c.t(`arrival.address.error.${wrong}`) }); return; }
        input.value = email;
        A.email = email;
        A.note(el, { text: hint(c) });
        if (offline) { show(BUSY.offline); return; }
        // A code less than a minute old is still the code: do not send another.
        if (A.sentTo.toLowerCase() === email.toLowerCase() && A.until > Date.now()) { c.go('arrival/code'); return; }
        input.readOnly = true;
        show(BUSY.sending);
        setTimeout(() => {
          if (!live()) return;
          A.sentTo = email;
          A.until = Date.now() + 60000;
          A.tries = 0; // wrong guesses belong to one code
          c.go('arrival/code');
        }, 900);
      };

      input.addEventListener('input', () => {
        if (input.readOnly) return;
        if (busy) show(); // typing cancels the wait for a connection
        if (el.querySelector('.field.error')) A.note(el, { text: hint(c) });
      });
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); send(); } });
      c.kit.on(el, { send });
    },
  });
})();
