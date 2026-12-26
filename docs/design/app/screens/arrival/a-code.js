// arrival/code. Six digits that send themselves. Sakina.arrival comes from a-flow.js;
// `tries` (wrong guesses at the current code) is kept there too.
(() => {
  const PRESET = { wrong: '000000', wait: '000000', expired: '482913', sending: '482913', offline: '482913' };
  // This code will never be right again: the field closes and the only way on is a new one.
  const DEAD = { wait: 'many', expired: 'expired' };

  /** When a new code may be asked for. In the gallery the clock starts at 0:47. */
  const deadline = (state) => {
    if (state === 'again' || state === 'expired') return 0;
    return Sakina.state.solo ? Date.now() + 47000 : Sakina.arrival.until;
  };

  /** One place, two contents: the clock while the minute runs, then the button. */
  const slot = (c, until, stuck) => {
    const left = Math.max(0, Math.ceil((until - Date.now()) / 1000));
    if (!left) return c.kit.button({ label: c.t('arrival.code.again'), kind: stuck ? 'filled' : 'plain', act: 'again' });
    const time = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
    return `<p class="${stuck ? 't-body ink' : 't-sub'}">${c.esc(c.t('arrival.code.wait', { time }))}</p>`;
  };

  // The server refuses this phone or account: there is nothing to type and no code to ask for.
  const banned = (c) => c.state === 'banned' || c.params.error === 'banned';

  // Five wrong guesses outlast a trip back to the address: the server refuses this code now.
  const stateOf = (c) => {
    if (c.params.error === 'expired') return 'expired';
    return c.state === 'default' && !Sakina.state.solo && Sakina.arrival.tries >= 5 ? 'wait' : c.state;
  };
  // Another code would not help against these two, so none is offered.
  const refused = (c) => ['device', 'network'].includes(c.params.error);

  Sakina.screen('arrival/code', {
    dept: 'arrival',
    title: 'Code',
    states: ['default', 'again', 'wrong', 'wait', 'expired', 'sending', 'offline', 'banned'],
    why: 'Enter six digits; sends itself',
    render(c) {
      const k = c.kit;
      if (banned(c)) {
        return k.page({
          header: k.header({ back: true }),
          children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.code.banned.title'))}</h1><p class="t-body">${c.esc(c.t('arrival.code.banned.body'))}</p></div>`,
        });
      }
      const state = stateOf(c);
      const address = Sakina.arrival.email || 'nekruz@example.com';
      const error = DEAD[state] ?? (state === 'wrong' ? c.params.error ?? 'wrong' : '');
      return k.page({
        // the header carries the title only while the keyboard is up (a.css): the large one then has no room
        header: k.header({ back: true, title: c.t('arrival.code.title') }) + (state === 'offline' ? k.banner({ text: c.t('arrival.code.offline') }) : ''),
        children: `<div class="arrival-step arrival-code"><h1 class="t-large">${c.esc(c.t('arrival.code.title'))}</h1>`
          + `<p class="t-body arrival-sent">${c.esc(c.t('arrival.code.sent'))}</p>`
          // a long address breaks before the @, where a typo is still easy to see
          + k.row({ title: address, strong: true, trail: k.iconButton({ icon: 'edit', label: c.t('arrival.code.change'), back: true }) })
            .replace(c.esc(address), c.esc(address).replace('@', '<wbr>@'))
          // R5. Its own paragraph, outside the field: the line under the field changes, this one never does.
          + `<p class="t-sub ink arrival-secret">${c.esc(c.t('arrival.code.secret'))}</p>`
          + k.field({
            kind: 'code',
            name: 'code',
            label: c.t('arrival.code.label'),
            value: PRESET[state] ?? '',
            hint: c.t('arrival.code.hint'),
            error: error ? c.t(`arrival.code.error.${error}`) : undefined,
            disabled: !!DEAD[state],
          })
          + `<div class="arrival-slot">${refused(c) ? '' : slot(c, deadline(state), !!DEAD[state])}</div></div>`,
      });
    },
    mount(el, c) {
      if (banned(c)) return;
      const A = Sakina.arrival;
      const state = stateOf(c);
      const input = el.querySelector('input');
      const box = el.querySelector('.arrival-slot');
      const offline = state === 'offline';
      const hint = c.t('arrival.code.hint');
      const live = () => el.isConnected && !el.classList.contains('leaving');
      let until = deadline(state);
      let stuck = !!DEAD[state];
      let run = 0; // a new code makes an answer about the old one worthless
      let shown = slot(c, until, stuck);

      const tick = () => {
        const html = slot(c, until, stuck);
        if (html !== shown) box.innerHTML = shown = html; // only on change, so focus stays put
      };
      const clock = setInterval(() => { if (!live() || refused(c)) clearInterval(clock); else tick(); }, 250);

      input.focus({ preventScroll: true });
      if (state === 'wrong') input.select();
      if (state === 'sending') {
        input.readOnly = true;
        A.note(el, { text: c.t('arrival.code.checking'), busy: true });
      }

      // The digits stay on the closed field, so it is clear which code is meant.
      const dead = (key) => {
        stuck = true;
        input.readOnly = false;
        input.disabled = true;
        A.note(el, { error: c.t(`arrival.code.error.${key}`) });
        tick();
      };

      const wrong = () => {
        A.tries = (A.tries ?? 0) + 1;
        if (A.tries >= 5) { dead('many'); return; }
        input.readOnly = false;
        A.note(el, { error: c.t('arrival.code.error.wrong') });
        input.select(); // the digits stay to be compared; the next one typed replaces them
      };

      const right = (code) => {
        const next = code === '222222' ? 'arrival/invite' : code === '111111' || A.known() ? 'arrival/restoring' : 'arrival/name';
        A.tries = 0;
        if (next === 'arrival/restoring') A.comeBack(c.world);
        else A.inviter = null; // whoever invited the last person on this phone did not invite this one
        if (matchMedia('(prefers-reduced-motion: reduce)').matches) { A.swap(c, next); return; }
        c.kit.light(el.querySelector('.field-box')); // the one light in Arrival: something became true
        setTimeout(() => { if (live()) A.swap(c, next); }, 320);
      };

      const check = (code) => {
        const mine = ++run;
        input.readOnly = true;
        A.note(el, { text: c.t('arrival.code.checking'), busy: true });
        setTimeout(() => {
          if (!live() || mine !== run) return;
          if (code === '000000') wrong();
          else if (code === '333333') { until = A.until = 0; dead('expired'); }
          else right(code);
        }, 700);
      };

      // Runs before the kit cleans the field, so the digits are counted here.
      input.addEventListener('input', () => {
        if (input.readOnly) return;
        const code = input.value.replace(/\D/g, '').slice(0, 6);
        if (el.querySelector('.field-error, .field-hint').textContent !== hint) A.note(el, { text: hint });
        if (code.length === 6 && !offline) check(code);
      });
      // while a code is being checked, a paste must not change what is on screen
      input.addEventListener('paste', (e) => { if (input.readOnly) { e.preventDefault(); e.stopPropagation(); } });

      c.kit.on(el, {
        again() {
          // without a connection nothing was sent, and we do not say it was
          if (offline) { A.note(el, { text: c.t('arrival.address.offline') }); return; }
          run++;
          stuck = false;
          A.tries = 0;
          until = A.until = Date.now() + 60000;
          input.disabled = false;
          input.readOnly = false;
          input.value = '';
          A.note(el, { text: c.t('arrival.code.resent') });
          input.focus({ preventScroll: true });
          tick();
        },
      });
    },
  });
})();
