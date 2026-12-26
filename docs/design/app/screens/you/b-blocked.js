// you/blocked. To let someone back in: the button is on their own page.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  const SAMPLES = ['easy_money', 'daler'];

  // Not enumerable: world.get() finds them, and they turn up in nobody's lists.
  for (const person of [
    { id: 'easy_money', kind: 'person', name: 'Лёгкий заработок', handle: 'legko_dengi', stranger: true },
    { id: 'daler', kind: 'person', name: 'Далер', handle: null, stranger: true },
  ]) Object.defineProperty(S.world.people, person.id, { value: person, enumerable: false, configurable: true });
  S.prefs['people-blocked'] = { ...Object.fromEntries(SAMPLES.map((id) => [id, true])), ...S.prefs['people-blocked'] };

  const untouched = () => B.blocked().map((p) => p.id).sort().join() === [...SAMPLES].sort().join();

  S.screen('you/blocked', {
    dept: 'you',
    title: 'Blocked people',
    why: 'To let someone back in.',
    needs: 'A block list on the server',
    states: ['default', 'empty'],
    render(c) {
      const { kit, esc, t } = c;
      const people = c.state === 'empty' && untouched() ? [] : B.blocked();
      const rows = people.map((p) => kit.row({ lead: kit.avatar(p), title: p.name, sub: p.handle ? `@${p.handle}` : undefined, go: `people/person?id=${p.id}&state=blocked` }));
      return kit.page({
        header: kit.header({ back: true, title: t('you.blocked') }),
        children: people.length
          ? [...rows, `<p class="you-note t-sub">${esc(t('you.blocked.foot'))}</p>`, '<div class="you-end"></div>']
          : kit.empty({ title: t('you.blocked.empty_title'), body: t('you.blocked.empty_body') }),
      });
    },
  });
})();
