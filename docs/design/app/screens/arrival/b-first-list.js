// arrival/first-list. Get a new person to one other person. Owned by Arrival B.
(() => {
  const S = window.Sakina;
  const ID = 'arrival/first-list';

  // Whoever a new person writes to is in this list when they come back to it.
  document.addEventListener('conversations:changed', (event) => {
    const { started } = S.arrival;
    const { chat, id } = event.detail;
    if (started && S.world.messages[chat]?.[id]?.from === 'me' && !started.includes(chat)) started.unshift(chat);
    // a tick that lands while the list is in front shows at once
    if (started && !S.state.solo && document.querySelector(`#phone > .page:not(.leaving)[data-screen="${ID}"]`) && !S.state.overlay) S.paint('none');
  });

  const TICKS = { sending: ['schedule', 'kit.tick.sending'], sent: ['check', 'kit.tick.sent'], read: ['done_all', 'kit.tick.read'] };

  const chatRow = (c, id) => {
    const who = c.world.get(id);
    const last = (c.world.messages[id] ?? []).findLast((m) => m.from && !m.gone);
    const talked = last && (S.arrival.started ?? []).includes(id);
    const line = talked ? S.conversations.preview(c, last) : { text: c.t('arrival.first.inviter') };
    const tick = talked && last.from === 'me' && TICKS[last.state];
    const html = c.kit.row({
      lead: c.kit.avatar(who, { size: 52 }),
      title: who.name,
      sub: line.text,
      pre: line.icon ? { icon: line.icon } : undefined,
      meta: talked ? last.time : c.world.now,
      go: `conversations/chat?id=${id}${talked ? '' : '&state=new'}`,
    });
    // drawn as conversations/list draws it
    return tick ? html.replace('<span class="row-meta t-num">', `<span class="row-meta t-num conversations-when">${c.kit.icon(tick[0], { size: 16, label: c.t(tick[1]) })}`) : html;
  };

  S.screen(ID, {
    dept: 'arrival',
    title: 'First list',
    tab: 'chats',
    why: 'Get a new person to one other person. If this page fails, they never open the app again.',
    needs: 'Redeeming an invite must return who made it. The database knows.',
    states: ['default', 'invited', 'offline'],
    render(c) {
      const A = S.arrival;
      const offline = c.state === 'offline';
      const inviter = c.state === 'invited' ? A.inviter ?? 'zarina' : S.state.solo ? null : A.inviter;
      const ids = [...new Set([...(S.state.solo ? [] : A.started ?? []), inviter])].filter(Boolean);
      // state=first: nobody is in their list yet. state=app: the link to Sakina itself, not to a group.
      const actions = c.kit.button({ label: c.t('arrival.first.find'), kind: 'filled', go: `people/new-chat?state=${offline ? 'offline' : 'first'}` })
        + c.kit.button({ label: c.t('arrival.first.invite'), go: 'people/invite?state=app' });
      const empty = c.kit.empty({
        title: c.t(ids.length ? 'arrival.first.title.more' : 'arrival.first.title'),
        body: c.t('arrival.first.body'),
        action: `<div class="arrival-actions">${actions}</div>`,
      });
      return c.kit.page({
        // the same header as conversations/list, so nothing jumps later
        header: c.kit.header({ title: c.t('kit.tab.chats'), large: true }) + (offline ? c.kit.banner({ text: c.t('arrival.first.offline') }) : ''),
        children: ids.map((id) => chatRow(c, id)).join('') + empty,
      });
    },
    mount() {
      // The bar counts the sample chats, and a new person has none.
      const tab = document.querySelector('#phone > .tabbar [data-tab=chats]');
      tab?.querySelector('.badge')?.remove();
      tab?.removeAttribute('aria-label');
    },
  });
})();
