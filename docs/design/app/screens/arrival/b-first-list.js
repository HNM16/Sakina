// arrival/first-list. Get a new person to one other person. Owned by Arrival B.
// It is the Чаты of somebody with no chats yet: a-flow.js makes it the root of the
// tab until there is one, and then conversations/list takes over.
(() => {
  const S = window.Sakina;
  const ID = 'arrival/first-list';

  /** Whoever asked them here, drawn as a chat row: they are why this person came. */
  const inviterRow = (c, id) => {
    const who = c.world.get(id);
    return c.kit.row({
      lead: c.kit.avatar(who, { size: 52 }),
      title: who.name,
      sub: c.t('arrival.first.inviter'),
      meta: c.world.now,
      go: `conversations/chat?id=${id}&state=new`,
    });
  };

  S.screen(ID, {
    dept: 'arrival',
    title: 'First list',
    tab: 'chats',
    why: 'Get a new person to one other person. If this page fails, they never open the app again.',
    needs: 'Redeeming an invite must return who made it. The database knows.',
    states: ['default', 'invited', 'offline'],
    render(c) {
      const k = c.kit;
      const A = S.arrival;
      const offline = c.state === 'offline';
      const id = c.state === 'invited' ? A.inviter ?? 'zarina' : S.state.solo ? null : A.inviter;
      // The ways to one other person are on the page itself: it looks like the start of a list.
      const find = `<div class="arrival-find"><button type="button" class="t-body"${offline ? ' disabled' : ' data-act="find"'}>${k.icon('search')}<span>${c.esc(c.t('arrival.first.find'))}</span></button></div>`;
      // the same rows, with the same words, as on people/new-chat
      const action = (icon, key, go, disabled) => k.row({ lead: S.people.lead(icon), strong: false, title: c.t(key), go, disabled });
      return k.page({
        // the same header as conversations/list, so nothing jumps later
        header: k.header({ title: c.t('kit.tab.chats'), large: true }) + (offline ? k.banner({ text: c.t('arrival.first.offline') }) : ''),
        children: [
          find,
          id ? inviterRow(c, id) : '',
          action('qr_code_scanner', 'people.new.scan', 'people/scan', offline),
          action('person_add', 'people.new.invite', 'people/invite?state=app'),
          // with somebody already in the list, «start with…» would start over
          id ? '' : `<p class="arrival-hint t-body">${c.esc(c.t('arrival.first.body'))}</p>`,
        ],
      });
    },
    mount(el, c) {
      c.kit.on(el, {
        find() {
          c.go('people/new-chat?state=first');
          // still inside the tap, so the keyboard comes up with the field
          document.querySelector('#phone > .page:not(.leaving) input[name=find]')?.focus({ preventScroll: true });
        },
      });
      // In the gallery the sample chats are still there; this page belongs to someone who has none.
      for (const tab of document.querySelectorAll('#phone > .tabbar [data-tab]')) {
        tab.querySelector('.badge')?.remove();
        tab.removeAttribute('aria-label');
      }
    },
  });
})();
