// What A's screens share: presence, the mute switch, and where you land after
// something new was made. No screen here.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const A = (S.peopleA = {});

  /** Offline nobody can say who is here now; their clock is still right. */
  A.presence = (k, p, offline) => [offline ? '' : k.seen(p), k.clock(p)].filter(Boolean).join(', ');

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
