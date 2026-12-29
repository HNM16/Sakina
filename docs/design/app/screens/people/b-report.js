// people/report: one sheet for reporting a stranger, a channel or a message. Employee B.
// people/report?id=<person or channel>, or a message as its bubble names it, <chat>-<n>.
(() => {
  const S = window.Sakina;
  const REASONS = ['spam', 'fraud', 'abuse', 'sexual', 'child', 'other'];

  /** What is being reported: who or what, and for a message what it said. */
  const target = (c) => {
    const id = c.params.id ?? 'farrukh_s';
    const found = c.world.get(id);
    if (found) return { id, who: found };
    const [, chat, n] = /^(.+)-(\d+)$/.exec(id) ?? [];
    const m = c.world.messages[chat]?.[n];
    if (!m) return { id };
    return { id, who: c.world.get(m.from) ?? c.world.get(chat), said: S.conversations.preview(c, m).text };
  };
  const prefOf = (id) => `people-report-${id}`;

  S.screen('people/report', {
    dept: 'people',
    title: 'Report',
    kind: 'sheet',
    over: 'people/person?id=farrukh_s&state=stranger',
    states: ['default', 'chosen', 'offline'],
    why: 'Tell somebody about a person, a group, a channel or a message.',
    needs: 'The server takes reports (its name for the fifth reason is child_harm). A person who reads them every day.',
    render(c) {
      const { kit: k, t, esc } = c;
      const { id, who, said } = target(c);
      const name = prefOf(id);
      const chosen = S.prefs[name] ?? (c.state === 'chosen' ? 'fraud' : undefined);
      const offline = c.state === 'offline';
      const send = k.button({ label: t('kit.send'), kind: 'filled', act: 'send' });
      return k.sheet({
        title: t('people.report.do'),
        children: [
          who ? k.row({ lead: k.avatar(who), title: who.name, sub: said, strong: true }) : '',
          offline ? `<p class="people-pad people-report-off t-sub">${esc(t('people.report.offline'))}</p>` : '',
          `<div role="radiogroup" aria-label="${esc(t('people.report.do'))}">${REASONS.map((r) => k.radioRow({ name, value: r, title: t(`people.report.${r}`), on: chosen === r, disabled: offline })).join('')}</div>`,
        ],
        // Nothing to send until a reason is picked.
        actions: chosen && !offline ? send : send.replace('data-act="send"', 'data-act="send" disabled'),
      });
    },
    mount(el, c) {
      const name = prefOf(target(c).id);
      // In place, so that the arrow keys and the page behind stay where they are.
      el.addEventListener('change', (e) => {
        if (e.target.name === name) el.querySelector('[data-act=send]').disabled = false;
      });
      c.kit.on(el, {
        send() {
          delete S.prefs[name];
          c.closeOverlay();
          c.kit.snack({ text: c.t('people.report.sent') });
        },
      });
    },
  });
})();
