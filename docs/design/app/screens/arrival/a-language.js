// arrival/language. Three names, each in itself; one tap and you are through.
Sakina.screen('arrival/language', {
  dept: 'arrival',
  title: 'Language',
  states: ['default'],
  why: 'Pick a language, each named in itself',
  render(c) {
    const k = c.kit;
    // the names are the page, so they take the largest type; lang lets a screen reader say each one properly
    const rows = ['ru', 'tg', 'en'].map((l) => k.row({ title: c.t(`arrival.language.${l}`), act: l })
      .replace('class="row-title t-body"', `lang="${l}" class="row-title t-large"`));
    return k.page({
      children: `<div class="arrival-lang"><div class="arrival-top">${k.mark({ size: 120 })}<h1 class="t-body">${c.esc(c.t('arrival.app_name'))}</h1></div>`
        + `<div class="arrival-langs" role="group" aria-label="${c.esc(c.t('arrival.language.list'))}">${rows.join('')}</div></div>`,
    });
  },
  mount(el, c) {
    const pick = (lang) => () => { Sakina.set({ lang }); c.go('arrival/address'); };
    c.kit.on(el, { ru: pick('ru'), tg: pick('tg'), en: pick('en') });
  },
});
