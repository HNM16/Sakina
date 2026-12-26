// What employee B's settings pages share. From docs/design/reports/you-brief.md.
// No screen here. Everything is on Sakina.youB.
(() => {
  const S = window.Sakina;
  const B = (S.youB = {});

  /** A number of megabytes or gigabytes in the reader's words. */
  B.mb = (n) => S.t('you.mb', { n });
  /** A limit is '100' | '200' | '500' | '1024' | '2048' | '0' (none), in MB. */
  B.amount = (v) => (v === '0' ? S.t('you.no_limit') : Number(v) >= 1024 ? S.t('you.gb', { n: Number(v) / 1024 }) : B.mb(v));
  /** `?state=` is a picture of a moment; what the person chose wins over it. */
  B.pref = (name, fallback) => S.prefs[name] ?? fallback;

  const page = () => document.querySelector('#phone > .page:not(.leaving)');
  B.page = (id) => (page()?.dataset.screen === id ? page() : null);

  // A repaint goes back to the top. Keep the person where they were, and keep
  // the focus on what they pressed.
  const keeping = (change, focus) => {
    const y = page()?.querySelector(':scope > .body')?.scrollTop ?? 0;
    change();
    const body = page()?.querySelector(':scope > .body');
    if (body) body.scrollTop = y;
    if (focus) page()?.querySelector(focus)?.focus({ preventScroll: true });
  };
  B.repaint = (focus) => keeping(() => S.paint(), focus);
  B.close = (focus) => keeping(() => S.closeOverlay(), focus);

  /** A sheet that asks one thing: choosing applies and closes, choosing the same again closes too. */
  B.choose = (el, focus) => {
    let arrows = false; // arrow keys walk the answers; they must not shut the sheet
    let closing = false;
    el.addEventListener('keydown', (e) => {
      arrows = e.key.startsWith('Arrow');
      // the browser sends no click for Enter, or for Space on the answer already chosen
      if ((e.key === 'Enter' || e.key === ' ') && e.target.matches('input[type=radio]')) { e.preventDefault(); e.target.click(); }
    });
    el.addEventListener('pointerdown', () => { arrows = false; });
    el.addEventListener('click', (e) => {
      if (!e.target.matches('input[type=radio]') || arrows || closing) return;
      closing = true;
      setTimeout(() => B.close(focus)); // after `change` has stored the value
    });
  };

  /** The ids of the people who are blocked, as People keeps them. */
  B.blocked = () => Object.entries(S.prefs['people-blocked'] ?? {}).filter(([id, on]) => on && S.world.get(id)).map(([id]) => S.world.get(id));
})();
