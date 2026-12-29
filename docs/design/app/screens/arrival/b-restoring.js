// arrival/restoring. Their chats are coming back: shapes, then the list.
// From docs/design/reports/arrival-brief.md. Owned by Arrival B.
(() => {
  const S = window.Sakina;

  S.screen('arrival/restoring', {
    dept: 'arrival',
    title: 'Restoring',
    why: 'Show a returning person that their chats are on the way, and that it is not eating their megabytes.',
    needs: 'Nothing new for the list: the server sends all chats in one answer. Messages come when a chat is opened.',
    states: ['default', 'offline'],
    render(c) {
      const offline = c.state === 'offline';
      return c.kit.page({
        header: c.kit.header({}) + (offline ? c.kit.banner({ text: c.t('arrival.restoring.offline') }) : ''),
        children: `<div class="arrival-step arrival-back"><h1 class="t-large">${c.esc(c.t('arrival.restoring.title'))}</h1><p class="t-body">${c.esc(c.t('arrival.restoring.note'))}</p></div>`
          // one answer brings every chat, so there is nothing to count while it is on the way
          + c.kit.skeleton({ rows: 8 }),
      });
    },
    mount(el, c) {
      // without a connection nothing comes; opened on its own, it stands still to be looked at
      if (c.state === 'offline' || S.state.solo) return;
      setTimeout(() => {
        if (el.isConnected && !el.classList.contains('leaving')) S.arrival.land('chats', 'conversations/list');
      }, 1500);
    },
  });
})();
