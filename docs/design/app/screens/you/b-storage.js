// you/storage and its sheet. What is on the phone, and how to free it.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  const KINDS = [{ id: 'photos', mb: 107, on: true }, { id: 'videos', mb: 41, on: true, word: 'kit.video' }, { id: 'files', mb: 43, on: true }, { id: 'voice', mb: 21, on: false }];

  // What has really been freed on this visit. `busy` is the clearing under way.
  const done = { gone: null, freed: 0, busy: null, seen: false };

  const view = (state) => {
    const gone = done.gone ?? (state === 'cleared' ? { photos: true, videos: true, files: true } : {});
    const total = done.gone ? S.world.usage.onPhone : state === 'cleared' ? 21 : S.world.usage.onPhone;
    const freed = done.gone ? done.freed : state === 'cleared' ? 191 : 0;
    const kinds = total ? KINDS.filter((k) => !gone[k.id]) : []; // a new person has nothing to tick
    const ticked = kinds.filter((k) => S.prefs.free?.[k.id] ?? k.on);
    const sum = ticked.reduce((n, k) => n + k.mb, 0);
    const busy = done.busy ?? (state === 'clearing' && !done.gone ? { sum } : null);
    return { gone, total, freed, kinds, ticked, sum, busy };
  };

  const button = ({ sum, busy }) => {
    const { kit, t } = S;
    if (busy) return kit.button({ label: t('you.storage.freeing', { size: B.mb(busy.sum) }), kind: 'filled', busy: true });
    if (!sum) return kit.button({ label: t('you.storage.choose'), kind: 'filled', disabled: true });
    return kit.button({ label: t('you.storage.free', { size: B.mb(sum) }), kind: 'filled', act: 'free' });
  };

  // The button says how much, and follows every tick without redrawing the boxes.
  document.addEventListener('sakina:pref', (e) => {
    const el = e.detail.name === 'free' && B.page('you/storage');
    if (el) el.querySelector('.you-pad').innerHTML = button(view(el.dataset.state));
  });

  // «Освободилось» is news until it has been seen and the page left.
  document.addEventListener('painted', () => {
    if (B.page('you/storage')) done.seen = done.freed > 0 && !done.busy;
    else if (done.seen) { done.seen = false; done.freed = 0; }
  });

  const clear = (state) => {
    const v = view(state);
    if (v.busy || !v.sum) return;
    done.busy = { sum: v.sum };
    B.repaint('.btn.busy');
    // The work goes on if they leave the page.
    setTimeout(() => {
      done.busy = null;
      done.gone = { ...v.gone, ...Object.fromEntries(v.ticked.map((k) => [k.id, true])) };
      done.freed = v.sum;
      S.world.usage.onPhone = v.total - v.sum;
      if (B.page('you/profile')) B.repaint(); // its row says how much is stored
      if (!B.page('you/storage')) return;
      B.repaint();
      S.kit.light(B.page('you/storage').querySelector('.you-num')); // once: it has just become true
    }, 1400);
  };

  S.screen('you/storage', {
    dept: 'you',
    title: 'Phone storage',
    why: 'What Sakina keeps on the phone, and a button that says how much it will free.',
    states: ['default', 'clearing', 'cleared'],
    render(c) {
      const { kit, esc, t } = c;
      const v = view(c.state);
      const boxes = v.kinds.map((k) => kit.checkRow({ name: 'free', value: k.id, title: t(k.word ?? `you.${k.id}`), sub: B.mb(k.mb), on: k.on, disabled: !!v.busy })
        .replace('row-sub t-sub', 'row-sub t-body'));
      const keep = B.pref('keep', '500');
      return kit.page({
        header: kit.header({ back: true, title: t('you.storage') }),
        children: [
          `<div class="you-sum"><p class="t-large"><span class="you-num">${esc(B.mb(v.total))}</span></p><p class="t-body" role="status">${esc(v.freed && !v.busy ? t('you.storage.freed', { size: B.mb(v.freed) }) : t('you.storage.what'))}</p></div>`,
          v.kinds.length ? [
            `<div class="you-price" role="group" aria-labelledby="you-free-q"><h2 class="you-ask t-row" id="you-free-q">${esc(t('you.storage.ask'))}</h2>${kit.section({ children: boxes })}</div>`,
            `<div class="you-pad">${button(v)}</div>`,
          ].join('') : '',
          // with nothing on the phone and nothing just freed there is nothing to reassure about
          v.kinds.length || v.freed ? `<p class="you-note t-sub">${esc(t('you.storage.foot'))}</p>` : '',
          kit.section({
            children: kit.row({ title: t('you.keep'), meta: B.amount(keep), go: 'you/storage-limit' }),
            foot: esc(t('you.keep.foot')),
          }),
          '<div class="you-end"></div>',
        ],
      });
    },
    mount(el, c) {
      el.dataset.state = c.state;
      c.kit.on(el, { free() { clear(c.state); } });
    },
  });

  S.screen('you/storage-limit', {
    dept: 'you',
    title: 'Keep no more than',
    kind: 'sheet',
    over: 'you/storage',
    why: 'How much to keep on the phone.',
    render(c) {
      const { kit, t } = c;
      const now = B.pref('keep', '500');
      const radios = ['500', '1024', '2048', '0'].map((value) => kit.radioRow({ name: 'keep', value, title: B.amount(value), on: now === value }));
      return kit.sheet({ title: t('you.keep'), children: radios });
    },
    mount(el) { B.choose(el, '[data-go="you/storage-limit"]'); },
  });
})();
