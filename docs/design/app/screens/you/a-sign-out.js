// you/sign-out: leave this phone, knowing what is lost. Employee A.
(() => {
  const S = window.Sakina;

  S.screen('you/sign-out', {
    dept: 'you',
    title: 'Sign out',
    kind: 'dialog',
    over: 'you/profile',
    states: ['default', 'unsent'],
    why: 'Leave this phone, knowing what is deleted',
    render(c) {
      const { kit: k, t, esc, world } = c;
      const cancel = k.button({ label: t('kit.cancel'), close: true });
      const { n, chats } = S.youA.unsent();
      if (c.state === 'unsent' && n) {
        return k.dialog({
          title: t('you.out.unsent_title', { n }),
          body: t('you.out.unsent_body', { chat: chats.map((id) => world.get(id)?.name ?? '').join('», «') }),
          actions: [
            k.button({ label: t('you.out.open'), go: `conversations/chat?id=${chats[0]}` }),
            k.button({ label: t('you.out.anyway'), kind: 'danger', act: 'out' }),
            cancel,
          ],
        });
      }
      return k.dialog({
        title: t('you.out.title'),
        // with nothing stored there is nothing to pay for again
        body: world.usage.onPhone ? t('you.out.body', { size: k.size(`${world.usage.onPhone} МБ`) }) : t('you.out.body_none'),
        children: `<p class="dialog-body t-body">${esc(t('you.out.back', { email: S.arrival?.email || 'nekruz@example.com' }))}</p>`,
        actions: [k.button({ label: t('you.out.do'), kind: 'danger', act: 'out' }), cancel],
      });
    },
    mount(el, c) {
      // land() replaces every way back, so the profile cannot be returned to.
      c.kit.on(el, { out() { S.arrival.land('arrival', 'arrival/language', 'arrival/address'); } });
    },
  });
})();
