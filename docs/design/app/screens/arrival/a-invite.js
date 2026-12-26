// arrival/invite. A friend's code, typed with whatever keyboard happens to be on.
(() => {
  // Cyrillic letters that look like Latin ones, and what was meant by them.
  const CYRILLIC = 'АВЕКМНРСТУХ';
  const LATIN = 'ABEKMHPCTYX';
  const tidy = (v) => v.replace(/[\s\p{Pd}]/gu, '').toUpperCase().replace(/[АВЕКМНРСТУХ]/g, (ch) => LATIN[CYRILLIC.indexOf(ch)]);
  const foreign = (v) => /[^ABCDEFGHJKMNPQRSTUVWXYZ23456789]/.test(v); // no O, I, L, 0, 1
  const BUSY = { sending: 'arrival.code.checking', offline: 'arrival.address.waiting' };
  const foot = (c, busy) => c.kit.button(busy
    ? { label: c.t(busy), kind: 'filled', busy: true }
    : { label: c.t('arrival.invite.submit'), kind: 'filled', act: 'join' });
  // gallery values that show each mistake; everything else is a well-formed code
  const SAMPLE = { short: 'KH7PQ', chars: 'KH7PQ2M0' };

  Sakina.screen('arrival/invite', {
    dept: 'arrival',
    title: 'Invite code',
    states: ['default', 'error', 'sending', 'offline'],
    why: 'A friend’s invite code, when the server asks for one',
    needs: 'The server must hold a proven address while it waits for the invite; today it spends the email code first.',
    render(c) {
      const k = c.kit;
      const bad = c.state === 'error' ? c.params.error ?? 'unknown' : '';
      const field = k.field({
        name: 'invite',
        label: c.t('arrival.invite.label'),
        hint: c.t('arrival.invite.hint'),
        error: bad ? c.t(`arrival.invite.error.${bad}`) : undefined,
        value: bad ? SAMPLE[bad] ?? 'KH7PQ2MX' : BUSY[c.state] ? 'KH7PQ2MX' : '',
        autocomplete: 'off',
      }).replace('<input class="t-body"', '<input class="t-code"'); // large, to be read back aloud
      return k.page({
        header: k.header({ back: true }) + (c.state === 'offline' ? k.banner({ text: c.t('arrival.code.offline') }) : ''),
        children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.invite.title'))}</h1><p class="t-body">${c.esc(c.t('arrival.invite.body'))}</p>${field}</div>`,
        foot: `<div class="arrival-foot">${foot(c, BUSY[c.state])}</div>`,
      });
    },
    mount(el, c) {
      const A = Sakina.arrival;
      const input = el.querySelector('input');
      const hint = c.t('arrival.invite.hint');
      const say = (key) => A.note(el, { error: c.t(`arrival.invite.error.${key}`) });
      const offline = c.state === 'offline';
      let busy = BUSY[c.state]; // the key of what is happening, while something is
      const show = (key) => { busy = key; el.querySelector('.arrival-foot').innerHTML = foot(c, key); };
      input.autocapitalize = 'characters';
      input.spellcheck = false;
      input.enterKeyHint = 'go';
      input.readOnly = c.state === 'sending';
      input.focus({ preventScroll: true });

      const join = () => {
        if (busy) return;
        const code = input.value = tidy(input.value);
        input.focus({ preventScroll: true });
        const wrong = !code ? 'empty' : foreign(code) ? 'chars' : code.length < 8 ? 'short' : code === 'AAAAAAAA' ? 'unknown' : '';
        if (wrong) { say(wrong); return; }
        A.note(el, { text: hint });
        if (offline) { show(BUSY.offline); return; }
        input.readOnly = true;
        show(BUSY.sending);
        setTimeout(() => {
          if (!el.isConnected || el.classList.contains('leaving')) return;
          A.inviter = 'zarina';
          A.swap(c, 'arrival/name');
        }, 700);
      };

      input.addEventListener('input', () => {
        if (input.readOnly) return;
        if (busy) show(); // typing cancels the wait for a connection
        const clean = tidy(input.value);
        if (clean !== input.value) {
          const caret = tidy(input.value.slice(0, input.selectionStart)).length; // stays where it was
          input.value = clean;
          input.setSelectionRange(caret, caret);
        }
        if (foreign(clean)) say('chars');
        else if (el.querySelector('.field.error')) A.note(el, { text: hint });
      });
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); join(); } });
      c.kit.on(el, { join });
    },
  });
})();
