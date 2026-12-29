// people/calls: who rang. A row opens the chat; only the phone button rings. Employee B.
(() => {
  const S = window.Sakina;

  const MARK = { out: ['call_made', 'ink-2'], none: ['call_made', 'ink-2'], in: ['call_received', 'ink-2'], missed: ['call_missed', 'loss'] };

  const words = (t, call) => {
    if (call.kind === 'missed') return call.n > 1 ? t('people.calls.missed_n', { n: call.n }) : t('people.calls.missed');
    return t(`people.calls.${call.kind}`, { min: call.min });
  };

  S.screen('people/calls', {
    dept: 'people',
    title: 'Calls',
    tab: 'calls',
    states: ['default', 'empty', 'offline', 'on-call'],
    why: 'See who rang, and ring nobody by brushing the list.',
    needs: 'Calls: docs/CALLS.md, relay first. Until then the Calls tab and every phone button are not shown.',
    render(c) {
      const { kit: k, t, world: W } = c;
      const P = S.people;
      const offline = c.state === 'offline';
      const header = k.header({ large: true, title: t('kit.tab.calls') }) + (offline ? k.banner({ text: t('people.calls.offline') }) : '');

      if (c.state === 'empty' || !P.calls.length) { // a new person has called nobody
        return k.page({
          header,
          children: k.empty({ title: t('people.calls.empty_title'), body: t('people.calls.empty_body'), action: { label: t('people.calls.empty_do'), kind: 'filled', go: 'people/new-chat' } }),
        });
      }

      const rows = P.calls.map((call) => {
        const p = W.people[call.id];
        const [icon, tone] = MARK[call.kind];
        return k.row({
          lead: k.avatar(p),
          title: p.name,
          pre: { icon, tone, label: '' }, // the words beside it already say it
          sub: words(t, call),
          meta: k.when(call.time),
          unread: call.kind === 'missed',
          go: `conversations/chat?id=${p.id}`,
          // A button that cannot ring is not shown.
          trail: offline ? '' : k.iconButton({ icon: 'call', tone: 'mountain', label: t('people.calls.ring', { name: p.name }), go: P.callRef(p) }),
        });
      });
      return k.page({ header, children: rows });
    },
  });
})();
