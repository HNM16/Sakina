// you/appearance: theme and text size, seen on two real messages. Employee A.
(() => {
  const S = window.Sakina;
  const STEPS = 5;
  const scale = (n) => 1 + (n - 1) * 0.125; // message text 16, 18, 20, 22, 24

  const light = matchMedia('(prefers-color-scheme: light)');
  const resolve = (choice) => (choice === 'phone' ? (light.matches ? 'day' : 'night') : choice);

  /** Change the theme and leave the person where they were. */
  const paintAs = (theme) => {
    const phone = document.getElementById('phone');
    const body = () => phone.querySelector(':scope > .page:not(.leaving) > .body');
    const at = body()?.scrollTop ?? 0;
    const focused = document.activeElement?.name === 'theme' ? document.activeElement.value : null;
    S.set({ theme });
    if (body()) body().scrollTop = at;
    if (focused) phone.querySelector(`input[name=theme][value="${focused}"]`)?.focus({ preventScroll: true });
  };
  document.addEventListener('sakina:pref', ({ detail }) => {
    if (detail.name === 'theme') paintAs(resolve(detail.value));
  });
  light.addEventListener('change', () => {
    if (S.prefs.theme === 'phone' && S.state.theme !== resolve('phone')) paintAs(resolve('phone'));
  });

  S.screen('you/appearance', {
    dept: 'you',
    title: 'Text and theme',
    states: ['default', 'largest'],
    why: 'Theme and text size, seen on two messages',
    render(c) {
      const { kit: k, t, esc, world } = c;
      if (S.prefs.theme !== 'phone') S.prefs.theme = c.theme;
      // `largest` is a picture; once the slider has been touched, the slider wins.
      const step = c.state === 'largest' && !S.youA.sized ? STEPS : Number(S.prefs.size ?? 1);
      const letter = (act, key, size, off) => `<button type="button" class="ib ${size}" style="--ts:1" data-act="${act}" aria-label="${esc(t(key))}"${off ? ' disabled' : ''}>А</button>`;
      // a new person has no chats: the two bubbles are still the sample ones
      const said = (time) => (S.arrival?.sample ?? world.messages.ocha).find((m) => m.time === time);
      const preview = [said('20:33'), said('09:02')] // his last night, hers this morning
        .map((m) => k.bubble({ mine: m.from === 'me', text: m.text, time: m.time, state: m.state, swipe: false }));
      return k.page({
        header: k.header({ back: true, title: t('you.appearance') }),
        children: [
          `<div class="you-size">${letter('smaller', 'you.size.smaller', 't-body', step <= 1)}<input type="range" class="you-range" min="1" max="${STEPS}" step="1" value="${step}" aria-label="${esc(t('you.size'))}" aria-valuetext="${esc(t('you.size.step', { n: step }))}">${letter('larger', 'you.size.larger', 't-large', step >= STEPS)}</div>`,
          `<div class="you-preview">${preview.join('')}</div>`,
          k.section({ title: t('you.theme'), children: ['phone', 'night', 'day'].map((v) => k.radioRow({ name: 'theme', value: v, title: t(`you.theme.${v}`), on: c.theme === v })) }),
        ],
      });
    },
    mount(el, c) {
      const range = el.querySelector('.you-range');
      const phone = document.getElementById('phone');
      // On the page, not on #phone, so that nothing seen after it grows too.
      if (c.state === 'largest' && !S.youA.sized) el.style.setProperty('--ts', scale(STEPS));

      const set = (n) => {
        const step = Math.max(1, Math.min(STEPS, n));
        S.youA.sized = true;
        S.prefs.size = step;
        el.style.removeProperty('--ts');
        phone.style.setProperty('--ts', scale(step));
        range.value = step;
        range.setAttribute('aria-valuetext', c.t('you.size.step', { n: step }));
        el.querySelector('[data-act=smaller]').disabled = step <= 1;
        el.querySelector('[data-act=larger]').disabled = step >= STEPS;
      };
      range.addEventListener('input', () => set(Number(range.value)));
      c.kit.on(el, {
        smaller() { set(Number(range.value) - 1); },
        larger() { set(Number(range.value) + 1); },
      });
    },
  });
})();
