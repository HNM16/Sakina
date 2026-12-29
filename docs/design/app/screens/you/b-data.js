// you/data and its two sheets. Will it last until the count starts again?
// From docs/design/reports/you-brief.md and R23 of docs/decisions/2026-12-26-rnd-round-1.md.
// Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  // The count is kept by day: a day is a whole number, and a date is made of it only to be read.
  const DAY = 86400000;
  const day = (iso) => Date.parse(iso) / DAY;
  const iso = (n) => new Date(n * DAY).toISOString().slice(0, 10);
  const TODAY = day('2026-12-26'); // the sample world's today
  const SAMPLED = 26; // the days world.usage was added up over
  const date = (n) => {
    const d = new Date(n * DAY);
    return S.t(`you.date_${d.getUTCMonth() + 1}`, { n: d.getUTCDate() });
  };
  /**
   * From the first day counted to the day the count starts again. Until somebody says
   * when their bundle began it is the calendar month; after that, 30 days at a time.
   */
  const period = () => {
    if (!S.prefs.bundle) return { start: day('2026-12-01'), next: day('2027-01-01') };
    let start = day(S.prefs.bundle);
    start += Math.floor((TODAY - start) / 30) * 30;
    S.prefs.bundle = iso(start); // 30 days on, the row and its sheet show the new start
    return { start, next: start + 30 };
  };
  // The Calls tab writes a time for today, then 'yesterday', a weekday or 'day.month'.
  const WEEK = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];
  const dayOf = (time) => {
    if (time === 'yesterday') return TODAY - 1;
    if (WEEK.includes(time)) return TODAY - ((new Date(TODAY * DAY).getUTCDay() - WEEK.indexOf(time) + 7) % 7 || 7);
    const [d, m] = String(time).split('.').map(Number);
    return m ? Date.UTC(2026, m - 1, d) / DAY : TODAY;
  };
  // Calls are not written down twice: they are added up from the list on the Calls
  // tab, so the list and the month cannot differ.
  const CALL_MB = 0.6; // a minute, sent and received
  const callsMb = (since) => Math.round((S.open('calls') ? S.people?.calls ?? [] : []).reduce((n, x) => n + (dayOf(x.time) >= since ? x.min ?? 0 : 0), 0) * CALL_MB);
  // Two pictures of a heavy month, in MB without the calls. `price` is what loading by itself would have taken.
  const NEAR = { photos: 89, voice: 38, files: 27, price: { none: 0, voice: 38, photos: 214 } };
  const OVER = { photos: 101, voice: 42, files: 29, price: { none: 0, voice: 42, photos: 236 } };
  /**
   * What has been used in MB since the count started: this person's own, or one of the
   * two pictures. you/profile shows the same `used`.
   */
  B.month = (state) => {
    const picture = { near: NEAR, over: OVER }[state];
    const { start } = period();
    // The sample has totals and no days, so each day is given an equal share of them.
    const since = (mb) => Math.round((mb * (TODAY - start + 1)) / SAMPLED);
    const { photos, voice, files } = S.world.usage; // a new person's are all zero
    const own = () => ({ photos: since(photos), voice: since(voice), files: since(files), price: { none: 0, voice: since(voice), photos: since(photos ? 61 : voice) } });
    const month = picture ?? own();
    // a picture is of a heavy stretch whenever it began, so it keeps all the calls
    const calls = callsMb(picture ? -Infinity : start);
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
    const { start, next } = period();
    const rate = used / (TODAY - start + 1);
    const again = date(next);
    if (!max) return S.t('you.data.no_limit');
    if (used >= max) return S.t('you.data.over', { date: again });
    if (used >= max * 0.9) {
      const fits = (kb) => Math.floor(((max - used) * 1024) / kb / 10) * 10;
      return S.t('you.data.left', { date: again, left: max - used, photos: fits(PHOTO_KB), voices: fits(VOICE_KB) });
    }
    // the start is the first of the days the limit lasts
    if (rate * (next - start) > max) return S.t('you.data.runs_out', { date: date(start + Math.floor(max / rate) - 1) });
    return S.t('you.data.enough', { date: again });
  };

  document.addEventListener('sakina:pref', (e) => {
    if (e.detail.name === 'auto_near' && B.page('you/data')) B.repaint('input[name=auto_near]:checked');
  });

  S.screen('you/data', {
    dept: 'you',
    title: 'Mobile data',
    why: 'Will the limit last until the count starts again? And what each automatic download would cost.',
    needs: 'The phone counts what it sends and receives. The calls line ships together with calls.',
    states: ['default', 'near', 'over', 'unlimited'],
    render(c) {
      const { kit, esc, t } = c;
      const v = view(c.state);
      const { start, next } = period();
      const line = (name, value) => `<div><dt>${esc(name)}</dt><dd>${esc(value)}</dd></div>`;
      // When little is left the app has answered "Nothing" itself: a second answer,
      // so the usual one is still there when the count starts again.
      const group = v.low ? 'auto_near' : 'auto';
      const chosen = B.pref(group, v.low ? 'none' : 'voice');
      // Once he has overruled the app, the line about what the app did is no longer true.
      const foot = v.low && chosen === 'none' ? t(v.over ? 'you.auto.foot_over' : 'you.auto.foot_near', { date: date(next) }) : t('you.auto.foot', { date: date(start) });
      const radios = ['none', 'voice', 'photos'].map((value) => kit.radioRow({
        name: group, value, title: t(`you.auto.${value}`), sub: B.mb(v.month.price[value]), on: chosen === value,
      }).replace('row-sub t-sub', 'row-sub t-body')); // the price is what the page is for: 16
      return kit.page({
        header: kit.header({ back: true, title: t('you.data') }),
        children: [
          `<div class="you-sum"><p class="t-large">${esc(B.mb(v.used))}${v.limit === '0' ? '' : ` <span class="you-of">${esc(t('you.of', { limit: B.amount(v.limit) }))}</span>`}</p>`,
          `<p class="t-body">${esc(sentence(v))}</p><p class="t-sub">${esc(t('you.data.since', { date: date(start) }))}</p></div>`,
          `<dl class="you-bill t-body">${line(t('you.photos'), B.mb(v.month.photos))}${line(t('kit.video'), B.mb(v.month.videos))}${line(t('you.voice'), B.mb(v.month.voice))}${S.open('calls') ? line(t('you.calls'), B.mb(v.month.calls)) : ''}${line(t('you.files'), B.mb(v.month.files))}${line(t('you.data.text'), t('you.data.text_size'))}</dl>`,
          `<div class="you-price" role="radiogroup" aria-labelledby="you-auto"><h2 class="you-ask t-row" id="you-auto">${esc(t('you.auto'))}</h2>`,
          kit.section({ children: radios, foot: esc(foot) }),
          '</div>',
          kit.section({
            children: [
              kit.row({ title: t('you.limit'), meta: v.limit === '0' ? t('you.none') : B.amount(v.limit), go: `you/data-limit?now=${v.limit}` }),
              kit.row({ title: t('you.bundle'), meta: S.prefs.bundle ? date(start) : t('you.bundle.unset'), go: 'you/data-bundle' }),
            ],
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

  S.screen('you/data-bundle', {
    dept: 'you',
    title: 'Bundle start',
    kind: 'sheet',
    over: 'you/data',
    why: 'Which day the count starts from.',
    render(c) {
      const { kit, esc, t } = c;
      if (S.prefs.bundle) period(); // an old start is moved on before its day is looked for
      const name = (ago) => {
        if (ago > 1) return date(TODAY - ago);
        const word = t(ago ? 'kit.yesterday' : 'kit.today');
        return word[0].toUpperCase() + word.slice(1); // it stands at the head of a row
      };
      // the last 30 days and none ahead: a day further back has already started again
      const days = Array.from({ length: 30 }, (_, ago) => kit.radioRow({ name: 'bundle', value: iso(TODAY - ago), title: name(ago) }));
      return kit.sheet({ title: t('you.bundle.title'), children: [`<p class="you-note t-sub">${esc(t('you.bundle.foot'))}</p>`, ...days] });
    },
    mount(el) {
      B.choose(el, '[data-go="you/data-bundle"]');
      const row = el.querySelector('input:checked')?.closest('.row');
      const list = row?.closest('.sheet-body');
      if (!list) return;
      // a chosen day below the edge is brought to the middle; one already in sight leaves the sentence above it whole
      const top = row.offsetTop - list.offsetTop;
      if (top + row.offsetHeight > list.clientHeight) list.scrollTop = top - (list.clientHeight - row.offsetHeight) / 2;
    },
  });
})();
