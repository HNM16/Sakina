// arrival/restoring. The names come back one at a time.
// From docs/design/reports/arrival-brief.md. Owned by Arrival B.
(() => {
  const S = window.Sakina;

  const chatRow = (c, chat) => {
    const who = c.world.get(chat.id);
    return c.kit.row({ lead: c.kit.avatar(who), title: who.kind === 'saved' ? c.t('kit.saved') : who.name });
  };
  const count = (c, n) => c.t('arrival.restoring.count', { n, total: c.world.chats.length });

  S.screen('arrival/restoring', {
    dept: 'arrival',
    title: 'Restoring',
    why: 'Show a returning person that their people are still here, and that it is not eating their megabytes.',
    needs: 'The number of chats in the first sync reply. Only the list is waited for; old messages come when a chat is opened.',
    states: ['default', 'offline'],
    render(c) {
      const offline = c.state === 'offline';
      const chats = c.world.chats;
      // opened on its own from the gallery, it stands still so it can be looked at
      const n = offline || S.state.solo ? 4 : 0;
      const rows = chats.slice(0, n).map((chat) => chatRow(c, chat));
      const rest = c.kit.skeleton({ rows: chats.length - n, kind: 'person' });
      return c.kit.page({
        header: c.kit.header({}) + (offline ? c.kit.banner({ text: c.t('arrival.restoring.offline') }) : ''),
        children: `<div class="arrival-step arrival-back"><h1 class="t-large">${c.esc(c.t('arrival.restoring.title'))}</h1><p class="t-body">${c.esc(c.t('arrival.restoring.note'))}</p></div>${c.kit.section({ title: count(c, n), children: [...rows, rest] })}`,
        foot: offline ? `<div class="arrival-foot">${c.kit.button({ label: c.t('arrival.restoring.open'), kind: 'filled', act: 'open' })}</div>` : '',
      });
    },
    mount(el, c) {
      c.kit.on(el, { open() { S.arrival.land('chats', 'conversations/list?state=offline'); } });
      if (c.state === 'offline' || S.state.solo) return;

      const alive = () => el.isConnected && !el.classList.contains('leaving');
      const chats = c.world.chats;
      let n = 0;
      const next = () => {
        if (!alive()) return;
        const rest = el.querySelector('.skeleton');
        rest.insertAdjacentHTML('beforebegin', chatRow(c, chats[n]));
        rest.querySelector('.sk-row').remove();
        n += 1;
        el.querySelector('.group-title').textContent = count(c, n);
        if (n < chats.length) { setTimeout(next, 300); return; }
        rest.remove();
        setTimeout(() => { if (alive()) S.arrival.land('chats', 'conversations/list'); }, 400);
      };
      setTimeout(next, 300);
    },
  });
})();
