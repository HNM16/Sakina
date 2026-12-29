// people/scan: read the code on someone else's phone. Employee B.
(() => {
  const S = window.Sakina;

  // There is no camera here, so what one would see is drawn: a phone held up with a Sakina
  // code, or, for the wrong code, one printed on paper.
  const seen = (c, other) => {
    const code = c.kit.qr(other ? 'https://example.com/menu' : `https://${S.people.host}/farrukh_s`, { size: 120 });
    return `<span class="people-scan-seen ${other ? 'paper' : 'phone'}" aria-hidden="true">${code}</span>`;
  };
  const corners = ['tl', 'tr', 'bl', 'br'].map((at) => `<i class="people-scan-corner ${at}" aria-hidden="true"></i>`).join('');

  const camera = (c) => {
    const k = c.kit;
    const t = c.t;
    const other = c.state === 'other';
    // The drawing says it is a sample, as sample photos do.
    return `<main class="people-scan" aria-label="${c.esc(t('people.new.scan'))}">
      <div class="people-scan-top">${k.iconButton({ icon: 'close', label: t('kit.close'), back: true })}</div>
      <div class="people-scan-middle">
        <div class="people-scan-window">${seen(c, other)}${corners}<span class="chip sample t-num">${c.esc(t('kit.sample'))}</span></div>
        <p class="t-body" role="status">${c.esc(t(other ? 'people.scan.other' : 'people.scan.text'))}</p>
      </div>
      <div class="people-scan-foot">${k.button({ label: t('people.scan.mine'), go: 'you/qr' })}</div>
    </main>`;
  };

  const denied = (c) => {
    const k = c.kit;
    const t = c.t;
    return k.page({
      header: k.header({ back: true, title: t('people.new.scan') }),
      children: k.empty({
        title: t('people.scan.denied_title'),
        body: t('people.scan.denied_body'),
        action: `<div class="people-scan-choices">${k.button({ label: t('people.scan.settings'), kind: 'filled', act: 'settings' })}${k.button({ label: t('people.scan.by_name'), go: 'people/new-chat' })}</div>`,
      }),
    });
  };

  S.screen('people/scan', {
    dept: 'people',
    title: 'Scan a QR code',
    kind: 'full',
    states: ['default', 'denied', 'other'],
    why: 'Two people in one room, connected in five seconds.',
    needs: 'Look up one person by exact @name. Names shared between people and channels. No search over strangers.',
    render: (c) => (c.state === 'denied' ? denied(c) : camera(c)),
    mount(el, c) {
      // The phone's own settings cannot be opened from here; coming back from them is the camera.
      c.kit.on(el, { settings() { c.params.state = 'default'; c.rerender(); } });
      if (S.state.solo || c.state !== 'default') return;
      // Stand-in for the camera: a code is read after a moment, once.
      const here = () => el.isConnected && !el.classList.contains('leaving');
      setTimeout(() => {
        if (!here()) return;
        c.kit.light(el.querySelector('.people-scan-window'));
        setTimeout(() => {
          if (!here()) return;
          c.back(); // so Back from the person does not land in the camera
          c.go('people/person?id=farrukh_s&state=stranger');
        }, 400);
      }, 1600);
    },
  });
})();
