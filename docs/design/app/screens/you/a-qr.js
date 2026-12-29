// you/qr: hold up the phone and be added. Employee A.
// For engineering: raise the screen brightness while this page is open.
(() => {
  const S = window.Sakina;

  S.screen('you/qr', {
    dept: 'you',
    title: 'My QR code',
    why: 'Hold up the phone and be added',
    needs: 'The link has to open the app. For a person without an @name, a personal token that can be replaced',
    render(c) {
      const { kit: k, t, esc, world } = c;
      const me = world.people.me;
      const url = S.people?.url?.(me);
      const code = k.qr && url ? k.qr(url, { size: 288, label: t('you.qr') }) : '<div class="you-qr-wait"></div>';
      return k.page({
        header: k.header({
          back: true,
          title: t('you.qr'),
          actions: S.screens.has('people/scan') ? [{ icon: 'qr_code_scanner', label: t('people.new.scan'), go: 'people/scan' }] : [],
        }),
        children: `<div class="you-qr">${code}<h2 class="t-title">${esc(me.name || t('you.profile.unnamed'))}</h2>${me.handle ? `<span class="t-sub">@${esc(me.handle)}</span>` : ''}<p class="t-body">${esc(t('you.qr.how'))}</p></div>`,
        foot: `<div class="you-foot">${k.button({ label: t('you.qr.share'), act: 'share' })}</div>`,
      });
    },
    mount(el, c) {
      c.kit.on(el, { share() { S.people?.share(S.people.url(c.world.people.me)); } });
    },
  });
})();
