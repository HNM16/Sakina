// you/language: three rows, each in its own language. Employee A.
(() => {
  const S = window.Sakina;

  S.screen('you/language', {
    dept: 'you',
    title: 'Language',
    why: 'Change language',
    render(c) {
      const k = c.kit;
      return k.page({
        header: k.header({ back: true, title: c.t('you.language') }),
        children: Object.entries(S.youA.languages).map(([code, name]) => k.radioRow({ name: 'lang', value: code, title: name, on: c.lang === code, set: `lang=${code}` })),
      });
    },
    mount(el) {
      // So a screen reader says each name in its own voice.
      el.querySelectorAll('input[name=lang]').forEach((input) => input.closest('label').querySelector('.row-title').setAttribute('lang', input.value));
    },
  });
})();
