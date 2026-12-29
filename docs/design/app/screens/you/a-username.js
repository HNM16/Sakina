// you/username: a name people can find you by. Employee A.
(() => {
  const S = window.Sakina;
  const me = () => S.world.people.me;
  const SHAPE = /^[a-z][a-z0-9_]{4,31}$/; // the server's rule
  const PICTURE = { checking: 'nekruz_khujand', free: 'nekruz_khujand', taken: 'nekruz', short: 'nek', offline: 'nekruz_khujand' };
  const taken = (v) => v === 'nekruz' || !!S.people?.byHandle?.(v);

  /** What the line under the field says about a finished value. */
  const line = (t, kind, v) => ({
    rule: { text: t('you.username.rule') },
    checking: { text: t('you.username.checking'), busy: true },
    free: { text: t('you.username.free', { name: v }), free: true },
    taken: { error: t('you.username.taken', { name: v, try: `${v}_khujand`.slice(0, 32) }) },
    short: { error: t('you.username.short') },
    letters: { error: t('you.username.letters') },
    start: { error: t('you.username.start') },
    empty: { text: t('you.username.empty') },
    offline: { text: t('you.username.offline') },
  })[kind];
  /** Save is on for a free name, and for giving the name up. */
  const can = (kind, v) => kind === 'free' || (kind === 'empty' && !!me().handle && v === '');
  const foot = (c, on) => c.kit.button({ label: c.t('you.save'), kind: 'filled', act: 'save', disabled: !on });

  S.screen('you/username', {
    dept: 'you',
    title: 'Username',
    states: ['default', 'checking', 'free', 'taken', 'short', 'offline'],
    why: 'A name people can find you by',
    needs: 'A check whether a username is free, and PATCH /me. The column exists',
    render(c) {
      const { kit: k, t, esc } = c;
      // `none` comes from the profile's picture of an account with no @name yet
      const value = PICTURE[c.state] ?? (c.params.none && !S.youA.handled ? '' : me().handle ?? '');
      const kind = c.state === 'default' ? (value ? 'rule' : 'empty') : c.state;
      const said = line(t, kind, value);
      return k.page({
        header: k.header({ back: true, title: t('you.username') }),
        children: [
          `<div class="you-form${said.free ? ' you-free' : ''}">${k.field({ name: 'username', prefix: '@', placeholder: t('you.username'), value, maxlength: 32, autocomplete: 'off', hint: said.text, error: said.error })}</div>`,
          `<p class="you-note t-sub">${esc(t('you.username.foot'))}</p>`,
        ],
        foot: `<div class="you-foot">${foot(c, c.state === 'free')}</div>`,
      });
    },
    mount(el, c) {
      const input = el.querySelector('input');
      const offline = c.state === 'offline';
      let kind = c.state === 'default' ? (input.value ? 'rule' : 'empty') : c.state;
      let timer = 0;
      input.autocapitalize = 'none';
      input.spellcheck = false;
      input.enterKeyHint = 'done';

      const show = (next) => {
        kind = next;
        const said = line(c.t, next, input.value);
        el.querySelector('.you-form').classList.toggle('you-free', !!said.free);
        S.arrival.note(el, said);
        el.querySelector('.you-foot').innerHTML = foot(c, can(next, input.value));
      };
      const later = (ms, next) => {
        timer = setTimeout(() => { if (el.isConnected) show(next()); }, ms);
      };
      const check = () => {
        const v = input.value;
        clearTimeout(timer);
        if (v === '') return show('empty');
        if (!/^[a-z0-9_]*$/.test(v)) return show('letters');
        if (!/^[a-z]/.test(v)) return show('start');
        if (v === me().handle) return show('rule'); // already yours
        if (v.length < 5) { show('rule'); return later(800, () => 'short'); }
        if (!SHAPE.test(v)) return show('letters');
        if (offline) return show('offline');
        show('checking');
        later(600, () => (taken(input.value) ? 'taken' : 'free'));
      };

      input.addEventListener('input', () => {
        const low = input.value.toLowerCase();
        if (low !== input.value) {
          const at = input.selectionStart;
          input.value = low;
          input.setSelectionRange(at, at);
        }
        check();
      });

      const save = () => {
        if (!can(kind, input.value)) return;
        clearTimeout(timer);
        const m = me();
        const old = m.handle;
        m.handle = input.value || null; // none, not an empty one: the link in you/qr is made from it
        S.youA.handled = true;
        c.back();
        c.kit.snack({
          text: m.handle ? c.t('you.username.saved', { name: m.handle }) : c.t('you.username.empty'),
          undo: () => { m.handle = old; S.paint('none'); },
        });
      };
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); save(); } });
      c.kit.on(el, { save });
    },
  });
})();
