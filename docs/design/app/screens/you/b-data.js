// you/data and its sheet. Will it last until the first of the month?
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  const TODAY = 26;
  // Calls are not written down twice: they are added up from the list on the Calls
  // tab, so the list and the month cannot differ.
  const CALL_MB = 0.6; // a minute, sent and received
  const callsMb = () => Math.round((S.people?.calls ?? []).reduce((n, x) => n + (x.min ?? 0), 0) * CALL_MB);
  // Two pictures of a heavy month, in MB without the calls. `price` is what loading by itself would have taken.
  const NEAR = { photos: 89, voice: 38, files: 27, price: { none: 0, voice: 38, photos: 214 } };
  const OVER = { photos: 101, voice: 42, files: 29, price: { none: 0, voice: 42, photos: 236 } };
  /** The month in MB: this person's own, or one of the two pictures. you/profile shows the same `used`. */
  B.month = (state) => {
    const { photos, voice, files } = S.world.usage; // a new person's are all zero
    const own = { photos, voice, files, price: { none: 0, voice, photos: photos ? 61 : voice } };
    const month = { near: NEAR, over: OVER }[state] ?? own;
    const calls = callsMb();
    // Video has its own line: a part of what the samples count as pictures.
    const videos = Math.round(month.photos * 0.4);
    return { ...month, photos: month.photos - videos, videos, calls, used: month.photos + month.voice + month.files + calls };
  };
  const PHOTO_KB = 240;
  const VOICE_KB = 86;

  const view = (state) => {
    const month = B.month(state);
    const { used } = month;
    const limit = B.pref('limit', state === 'unlimited' ? '0' : '200');
    return { month, used, limit, low: limit !== '0' && used >= Number(limit) * 0.9, over: limit !== '0' && used >= Number(limit) };
  };

  const sentence = ({ used, limit }) => {
    const max = Number(limit);
    const rate = used / TODAY;
    const jan = S.t('you.jan1');
    if (!max) return S.t('you.data.no_limit');
    if (used >= max) return S.t('you.data.over');
    if (used >= max * 0.9) {
      const fits = (kb) => Math.floor(((max - used) * 1024) / kb / 10) * 10;
      return S.t('you.data.left', { date: jan, left: max - used, photos: fits(PHOTO_KB), voices: fits(VOICE_KB) });
    }
    if (rate * 31 > max) return S.t('you.data.runs_out', { date: S.t('you.dec', { n: Math.floor(max / rate) }) });
    return S.t('you.data.enough', { date: jan });
  };

  document.addEventListener('sakina:pref', (e) => {
    if (e.detail.name === 'auto_near' && B.page('you/data')) B.repaint('input[name=auto_near]:checked');
  });

  S.screen('you/data', {
    dept: 'you',
    title: 'Mobile data',
    why: 'Will the plan last until the first? And what each automatic download would cost.',
    needs: 'The phone counts what it sends and receives. The calls line ships together with calls.',
    states: ['default', 'near', 'over', 'unlimited'],
    render(c) {
      const { kit, esc, t } = c;
      const v = view(c.state);
      const line = (name, value) => `<div><dt>${esc(name)}</dt><dd>${esc(value)}</dd></div>`;
      // When little is left the app has answered "Nothing" itself: a second answer,
      // so the usual one is still there when the month turns.
      const group = v.low ? 'auto_near' : 'auto';
      const chosen = B.pref(group, v.low ? 'none' : 'voice');
      // Once he has overruled the app, the line about what the app did is no longer true.
      const foot = v.low && chosen === 'none' ? t(v.over ? 'you.auto.foot_over' : 'you.auto.foot_near', { date: t('you.jan1') }) : t('you.auto.foot', { date: t('you.dec', { n: 1 }) });
      const radios = ['none', 'voice', 'photos'].map((value) => kit.radioRow({
        name: group, value, title: t(`you.auto.${value}`), sub: B.mb(v.month.price[value]), on: chosen === value,
      }).replace('row-sub t-sub', 'row-sub t-body')); // the price is what the page is for: 16
      return kit.page({
        header: kit.header({ back: true, title: t('you.data') }),
        children: [
          `<div class="you-sum"><p class="t-large">${esc(B.mb(v.used))}${v.limit === '0' ? '' : ` <span class="you-of">${esc(t('you.of', { limit: B.amount(v.limit) }))}</span>`}</p>`,
          `<p class="t-body">${esc(sentence(v))}</p><p class="t-sub">${esc(t('you.data.since', { date: t('you.dec', { n: 1 }) }))}</p></div>`,
          `<dl class="you-bill t-body">${line(t('you.photos'), B.mb(v.month.photos))}${line(t('kit.video'), B.mb(v.month.videos))}${line(t('you.voice'), B.mb(v.month.voice))}${line(t('you.calls'), B.mb(v.month.calls))}${line(t('you.files'), B.mb(v.month.files))}${line(t('you.data.text'), t('you.data.text_size'))}</dl>`,
          `<div class="you-price" role="radiogroup" aria-labelledby="you-auto"><h2 class="you-ask t-row" id="you-auto">${esc(t('you.auto'))}</h2>`,
          kit.section({ children: radios, foot: esc(foot) }),
          '</div>',
          kit.section({
            children: kit.row({ title: t('you.limit'), meta: v.limit === '0' ? t('you.none') : B.amount(v.limit), go: `you/data-limit?now=${v.limit}` }),
            foot: esc(t('you.limit.foot')),
          }),
          '<div class="you-end"></div>',
        ],
      });
    },
  });

  S.screen('you/data-limit', {
    dept: 'you',
    title: 'Monthly limit',
    kind: 'sheet',
    over: 'you/data',
    why: 'How much of the plan Sakina may use in a month.',
    render(c) {
      const { kit, esc, t } = c;
      const now = B.pref('limit', c.params.now ?? '200');
      const radios = ['100', '200', '500', '1024', '0'].map((value) => kit.radioRow({ name: 'limit', value, title: B.amount(value), on: now === value }));
      return kit.sheet({ title: t('you.limit'), children: [...radios, `<p class="you-note t-sub">${esc(t('you.limit.sheet_foot'))}</p>`] });
    },
    mount(el) { B.choose(el, '[data-go^="you/data-limit"]'); },
  });
})();
