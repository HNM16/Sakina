// people/channel: read before joining. Employee B.
(() => {
  const S = window.Sakina;

  const roomOf = (c) => {
    const r = c.world.get(c.params.id);
    return r?.kind === 'channel' ? r : c.world.rooms.kitob;
  };
  // The gallery can show the joined state of a channel nobody has joined.
  const isIn = (c, room) => !!room.joined || (!!S.state.solo && c.state === 'joined');

  S.screen('people/channel', {
    dept: 'people',
    title: 'A channel',
    states: ['default', 'joined', 'loading', 'offline'],
    why: 'Read before joining.',
    needs: 'Search over open channels, the time of the last post, and reading an open channel before joining.',
    render(c) {
      const { kit: k, t, esc, world: W } = c;
      const P = S.people;
      const room = roomOf(c);
      const joined = isIn(c, room);
      // Joined channels are kept on the phone; one you are only looking at is not.
      const away = !joined && (c.state === 'loading' || c.state === 'offline') ? c.state : '';
      const posts = away ? [] : P.posts[room.id] ?? (W.messages[room.id] ?? []).filter((m) => m.text || m.photo);
      const chain = k.chains(posts);
      const about = [
        room.about ? `<p class="t-body">${esc(room.about)}</p>` : '',
        room.handle ? `<p class="t-sub ink-2">@${esc(room.handle)}</p>` : '',
      ].join('');
      return k.page({
        ground: 'chat',
        header: k.header({
          back: true,
          lead: k.avatar(room, { size: 40 }),
          title: room.name,
          subtitle: P.size(room),
          go: joined ? `people/room?state=channel&id=${room.id}` : undefined,
        }) + (away === 'offline' ? k.banner({ text: t('people.channel.offline') }) : ''),
        children: [
          `<div class="people-about">${about}</div>`,
          away === 'loading' ? k.skeleton({ rows: 2, kind: 'bubbles' }) : '',
          // `last` is a time when they wrote today, and a day word when they did not.
          posts.length ? k.dayLine(room.last && !room.last.includes(':') ? room.last : 'today') : '',
          ...posts.map((m, i) => k.bubble({ text: m.text, photo: m.photo, time: m.time, chain: chain[i], swipe: false })),
          // Nobody reports their own channel.
          away === 'loading' || P.role(room) === 'owner' ? '' : `<div class="people-report">${k.row({ title: t('people.report.do'), danger: true, go: `people/report?id=${room.id}`, disabled: away === 'offline' })}</div>`,
        ],
        foot: P.foot(joined
          ? k.button({ label: t('people.channel.open'), go: `conversations/chat?id=${room.id}` })
          : k.button({ label: t('people.channel.join'), kind: 'filled', act: 'join', disabled: away === 'offline' })),
      });
    },
    mount(el, c) {
      const P = S.people;
      const id = roomOf(c).id;
      c.kit.on(el, {
        join() {
          P.enter(c.world.get(id));
          c.rerender();
          c.kit.light(document.querySelector('#phone .page:not(.leaving) > .foot .btn'));
          c.kit.snack({
            text: c.t('people.channel.joined_snack'),
            undo() { P.exit(c.world.get(id)); c.params.state = 'default'; c.rerender(); },
          });
        },
      });
    },
  });
})();
