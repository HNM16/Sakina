// people/join: what an invite link opens. Employee B.
(() => {
  const S = window.Sakina;

  const roomOf = (c) => {
    const kind = c.state === 'channel' ? 'channel' : 'group';
    const r = c.world.get(c.params.id);
    return r?.kind === kind ? r : c.world.get(kind === 'channel' ? 'kitob' : 'tuy');
  };

  /** The link leads to a room you are in: say so, and the button opens it. */
  const isIn = (room) => !S.state.solo && (room.kind === 'channel' ? !!room.joined : room.members.includes('me'));
  const open = (c, room) => c.kit.button({ label: c.t('people.channel.open'), kind: 'filled', act: 'open' });

  const group = (c, room) => {
    const { kit: k, t, esc, world: W } = c;
    const P = S.people;
    const known = new Set(P.known().map((p) => p.id));
    // The owner is named above already. Nobody knows who sent the link: one link serves everyone.
    const names = room.members.filter((id) => id !== room.owner && id !== 'me' && known.has(id)).slice(0, 3).map((id) => W.get(id).name).join(', ');
    return k.sheet({
      title: t('people.join.group_title'),
      children: [
        k.identity({ entity: room, sub: [P.size(room), t('people.join.by', { name: W.get(room.owner).name })] }),
        `<div class="people-pad people-join">
          ${names ? `<p class="t-body">${esc(t('people.join.know', { names }))}</p>` : ''}
          <p class="t-sub ink-2">${esc(t(isIn(room) ? 'people.join.in_group' : 'people.join.see'))}</p>
        </div>`,
      ],
      actions: isIn(room) ? open(c, room) : k.button({ label: t('people.join.do'), kind: 'filled', act: 'join' }),
    });
  };

  const channel = (c, room) => {
    const { kit: k, t, esc } = c;
    return k.sheet({
      title: t('people.join.channel_title'),
      children: [
        k.identity({ entity: room, sub: [S.people.size(room), room.handle ? `@${room.handle}` : ''] }),
        `<div class="people-pad people-join">${room.about ? `<p class="t-body">${esc(room.about)}</p>` : ''}${isIn(room) ? `<p class="t-sub ink-2">${esc(t('people.join.in_channel'))}</p>` : ''}</div>`,
      ],
      actions: isIn(room) ? open(c, room) : [
        k.button({ label: t('people.channel.join'), kind: 'filled', act: 'join' }),
        k.button({ label: t('people.join.read'), go: `people/channel?id=${room.id}` }),
      ],
    });
  };

  const opening = (c) => c.kit.sheet({
    title: c.t('people.join.opening'),
    children: `<div class="people-join-wait">${c.kit.skeleton({ rows: 1, kind: 'person' })}</div>`,
  });

  const offline = (c) => c.kit.sheet({
    title: c.t('people.join.offline_title'),
    children: `<p class="people-pad people-join-gone t-body">${c.esc(c.t('people.join.offline_body'))}</p>`,
    actions: c.kit.button({ label: c.t('kit.retry'), kind: 'filled', act: 'again' }),
  });

  const expired = (c) => c.kit.sheet({
    title: c.t('people.join.expired_title'),
    children: `<p class="people-pad people-join-gone t-body">${c.esc(c.t('people.join.expired_body'))}</p>`,
    actions: c.kit.button({ label: c.t('kit.close'), close: true }),
  });

  S.screen('people/join', {
    dept: 'people',
    title: 'An invite link, opened',
    kind: 'sheet',
    over: 'conversations/list',
    states: ['group', 'channel', 'loading', 'offline', 'expired'],
    why: 'What it is and who is there, before going in.',
    needs: 'An invite link per room that can be replaced, a page behind the link, and one personal invitation with five uses instead of five with one.',
    render(c) {
      const other = { expired, offline, loading: opening }[c.state];
      if (other) return other(c);
      return c.state === 'channel' ? channel(c, roomOf(c)) : group(c, roomOf(c));
    },
    mount(el, c) {
      if (c.state === 'offline') {
        c.kit.on(el, { again() { S.go(`people/join?state=loading${c.params.id ? `&id=${c.params.id}` : ''}`); } });
        return;
      }
      if (c.state === 'loading') {
        // Stand-in for the server's answer.
        if (!S.state.solo) setTimeout(() => { if (el.isConnected) S.go(`people/join?state=${c.world.get(c.params.id)?.kind === 'channel' ? 'channel' : 'group'}${c.params.id ? `&id=${c.params.id}` : ''}`); }, 700);
        return;
      }
      if (c.state === 'expired') return;
      const id = roomOf(c).id;
      c.kit.on(el, {
        open() {
          // Already looking at it: the sheet only has to go.
          const top = (S.state.stacks[S.state.tab] ?? []).at(-1);
          if (top?.id === 'conversations/chat' && top.params.id === id) c.closeOverlay(); else c.go(`conversations/chat?id=${id}`);
        },
        join() {
          const before = c.world.rooms[id]?.members?.includes('me');
          S.people.enter(c.world.get(id));
          c.world.messages[id] ??= [{ day: 'today' }]; // a room you just joined opens empty
          if (!before) S.conversationsB?.note(id, { system: 'joined', who: 'me' });
          c.go(`conversations/chat?id=${id}`);
        },
      });
    },
  });
})();
