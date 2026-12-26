// arrival/update. The server no longer speaks this app's language. Without this page
// an old build would only ever look like no network. Owned by Arrival B.
(() => {
  const S = window.Sakina;

  S.screen('arrival/update', {
    dept: 'arrival',
    title: 'Update needed',
    why: 'Say that this build is too old, that nothing is lost, and give the one way on.',
    needs: 'An answer of its own for an app that is too old, and a link to the new one.',
    states: ['default'],
    render(c) {
      return c.kit.page({
        header: c.kit.header({}),
        children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.update.title'))}</h1><p class="t-body">${c.esc(c.t('arrival.update.body'))}</p></div>`,
        foot: `<div class="arrival-foot">${c.kit.button({ label: c.t('arrival.update.do'), kind: 'filled', act: 'update' })}</div>`,
      });
    },
    mount(el, c) {
      // there is no new build to link to yet, and the button says so instead of pretending
      c.kit.on(el, { update() { c.kit.snack({ text: c.t('arrival.update.nolink') }); } });
    },
  });
})();
