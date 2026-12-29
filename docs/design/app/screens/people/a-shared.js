// What A's screens share: presence, the mute switch, and where you land after
// something new was made. No screen here.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const A = (S.peopleA = {});

  /** Offline nobody can say who is here now; their clock is still right. A list gives the time
   *  there only when it is night, and first: the same hour on every row tells nobody anything.
   *  A person's own page (`always`) gives it by day too. */
  A.presence = (k, p, offline, always) => {
    const night = S.conversations.night(p, W.now);
    const seen = offline ? '' : S.seen(p); // the rule of you/privacy: who I hide from is hidden from me
    const clock = always || night ? k.clock(p) : '';
    return (night ? [clock, seen] : [seen, clock]).filter(Boolean).join(', ');
  };

  const muteName = (id) => `people-mute-${id}`;
  const chatRow = (id) => W.chats.find((x) => x.id === id);
  /** The chat list is the truth where there is a row in it: it can be muted from there too. */
  A.muteRow = (c, id) => {
    const row = chatRow(id);
    if (row) delete S.prefs[muteName(id)];
    return c.kit.switchRow({ name: muteName(id), title: c.t('people.mute'), on: !!row?.muted });
  };
  A.bindMute = (el, id) => el.addEventListener('change', (e) => {
    const row = chatRow(id);
    if (e.target.name === muteName(id) && row) row.muted = e.target.checked;
  });

  /** What the chat list does by hold and swipe, for hands that cannot hold still: the same sheet,
   *  one tap from the header of the person's or room's page. Nothing where there is no chat yet. */
  A.more = (c, id) => (chatRow(id)
    ? { icon: c.platform === 'ios' ? 'more_horiz' : 'more_vert', label: c.t('people.more'), go: `conversations/row-menu?id=${id}` }
    : undefined);

  /** A new chat, with the chat list behind it: Back must not return to the form that made it. */
  A.openChat = (c, id) => {
    S.state.tab = 'chats';
    S.state.stacks.chats = undefined;
    c.go(`conversations/chat?id=${id}`);
  };

  /** A rerender starts at the top. Keep the place, also for coming Back. */
  A.keepScroll = (el, c) => {
    const body = el.querySelector('.body');
    if (!body) return;
    if (c.params.y) body.scrollTop = Number(c.params.y);
    body.addEventListener('scroll', () => { c.params.y = body.scrollTop; }, { passive: true });
  };
})();
