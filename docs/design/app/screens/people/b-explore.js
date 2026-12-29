// people/explore: channels worth reading, as a list. Employee B.
(() => {
  const S = window.Sakina;

  const DAYS = ['sun', 'sat', 'fri', 'thu', 'wed', 'tue', 'mon', 'yesterday'];
  // "10:30" is today and newer than any day word.
  const age = (v) => (/^\d+:\d+$/.test(v) ? 100 + Number(v.replace(':', '')) : DAYS.indexOf(v));
  const newest = (a, b) => age(b.last) - age(a.last);

  /** Every channel with a link: the open ones, and any you are already in. */
  const all = (W) => {
    const open = S.people.openChannels();
    const mine = Object.values(W.rooms)
      .filter((r) => r.kind === 'channel' && r.handle && !open.some((o) => o.id === r.id))
      .map((r) => ({ ...r, last: W.chats.find((x) => x.id === r.id)?.time ?? r.last }));
    return [...open, ...mine].sort(newest);
  };

  const channelRow = (c, room, sub, more = '') => c.kit.row({
    lead: c.kit.avatar(room),
    title: room.name,
    sub: sub ?? room.about ?? '',
    meta: c.kit.when(room.last),
    go: room.joined && sub ? `conversations/chat?id=${room.id}` : `people/channel?id=${room.id}${more}`,
  });

  const list = (c, q) => {
    const { kit: k, t, world: W } = c;
    const offline = c.state === 'offline';
    const P = S.people;
    if (!q.trim()) {
      const open = P.openChannels().filter((r) => !r.joined).sort(newest);
      return [
        open.length ? k.section({ title: t('people.explore.open'), children: open.map((r) => channelRow(c, r, undefined, offline ? '&state=offline' : '')) }) : '',
        k.section({ children: k.row({ lead: P.lead('campaign'), strong: false, title: t('people.explore.create'), go: 'people/create-channel', disabled: offline }) }),
      ].join('');
    }
    const name = P.bare(q);
    const found = all(W).filter((r) => P.matches(r.name, q) || P.matches(r.about, q) || (name && r.handle.startsWith(name)));
    if (!found.length) {
      return k.empty({
        title: t('people.explore.none_title', { q: q.trim() }),
        body: t('people.explore.none_body'),
        action: { label: t('people.explore.none_do'), go: `people/new-chat?q=${encodeURIComponent(q.trim())}` },
      });
    }
    return found.map((r) => channelRow(c, r, r.joined ? t('people.explore.joined') : undefined)).join('');
  };

  const typed = (c) => c.params.q ?? { results: 'гулистон', none: 'крипто' }[c.state] ?? '';

  S.screen('people/explore', {
    dept: 'people',
    title: 'Explore',
    tab: 'explore',
    states: ['default', 'results', 'none', 'offline', 'loading'],
    why: 'Find a channel worth reading, or start one.',
    needs: 'Search over open channels, the time of the last post, and reading an open channel before joining.',
    render(c) {
      const { kit: k, t } = c;
      const offline = c.state === 'offline';
      const loading = c.state === 'loading';
      const q = offline || loading ? '' : typed(c);
      const header = [
        k.header({ large: true, title: t('kit.tab.explore') }),
        offline ? k.banner({ text: t('people.explore.offline', { time: '12:58' }) }) : '',
        S.people.find({ label: t('people.explore.find'), hint: t('people.explore.find'), value: q, disabled: offline }),
      ];
      return k.page({ header, children: loading ? k.section({ title: t('people.explore.open'), children: k.skeleton({ rows: 5 }) }) : `<div class="people-list">${list(c, q)}</div>` });
    },
    mount(el, c) {
      el.querySelector('input[type=search]')?.addEventListener('input', (e) => {
        c.params.q = e.target.value;
        const box = el.querySelector('.people-list');
        if (box) box.innerHTML = list(c, e.target.value);
      });
    },
  });
})();
