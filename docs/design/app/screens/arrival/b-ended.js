// arrival/ended. What happened, that nothing is lost, and what to do if it was not you.
// From docs/design/reports/arrival-brief.md. Owned by Arrival B.
(() => {
  const S = window.Sakina;

  S.screen('arrival/ended', {
    dept: 'arrival',
    title: 'Signed out',
    why: 'Say what happened, that nothing is lost, and what to do if it was not you. In that order.',
    needs: 'When the server refuses a phone it must say why, from which device and when. Today it says only no. The app must also keep unsent messages until the same person signs in again. Today they are deleted.',
    states: ['default', 'idle'],
    render(c) {
      const idle = c.state === 'idle';
      const reason = idle ? c.t('arrival.ended.idle') : c.t('arrival.ended.device', { time: '21:40', device: c.world.devices[1].name });
      const notYou = idle ? '' : `<p class="t-body">${c.esc(c.t('arrival.ended.not_you'))}</p>`;
      return c.kit.page({
        header: c.kit.header({}),
        children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.ended.title'))}</h1><p class="t-body ink">${c.esc(reason)}</p><p class="t-body">${c.esc(c.t('arrival.ended.kept'))}</p>${notYou}</div>`,
        foot: `<div class="arrival-foot">${c.kit.button({ label: c.t('arrival.ended.again'), kind: 'filled', act: 'again' })}</div>`,
      });
    },
    mount(el, c) {
      c.kit.on(el, {
        again() {
          S.arrival.email = 'nekruz@example.com'; // the phone remembers whose it was
          S.arrival.land('arrival', 'arrival/language', 'arrival/address');
        },
      });
    },
  });
})();
