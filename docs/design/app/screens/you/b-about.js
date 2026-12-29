// you/about. Four questions people really ask.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const VERSION = '0.0.1'; // apps/mobile/pubspec.yaml

  S.screen('you/about', {
    dept: 'you',
    title: 'About Sakina',
    why: 'Who makes this, which version, and where the messages are.',
    needs: 'Names, an address, the country of the servers and the legal text, from the owner',
    render(c) {
      const { kit, esc, t } = c;
      const qa = (key) => `<div class="you-qa"><h2 class="t-row">${esc(t(`you.about.${key}`))}</h2><p class="t-body">${esc(t(`you.about.${key}_a`))}</p></div>`;
      return kit.page({
        header: kit.header({ back: true, title: t('you.about') }),
        children: [
          `<div class="you-about">${kit.mark({ size: 64 })}<div><p class="t-large">${esc(t('you.about.name'))}</p><p class="t-sub">${esc(t('you.about.version', { v: VERSION }))}</p></div></div>`,
          `<p class="you-note t-body">${esc(t('you.about.meaning'))}</p>`,
          ...['who', 'where', 'read', 'rules'].map(qa),
          '<div class="you-end"></div>',
        ],
      });
    },
  });
})();
