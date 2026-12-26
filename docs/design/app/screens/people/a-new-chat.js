// people/new-chat: find someone and write to them.
(() => {
  const S = window.Sakina;
  const SAMPLE = { results: 'farrukh', none: 'Раҷаб' };
  const FULL = /^[a-z][a-z0-9_]{4,}$/; // an @name the server can be asked for
  const queryOf = (c) => c.params.q ?? SAMPLE[c.state] ?? '';

  const person = (c, p, sub, go) => c.kit.row({ lead: c.kit.avatar(p), title: p.name, sub, go, wrap: true });
  const chatOf = (id) => `conversations/chat?id=${id}`;

  /** Nothing typed: the three ways to reach someone new, then the people you know. */
  const idle = (c) => {
    const P = S.people;
    const k = c.kit;
    const offline = c.state === 'offline';
    const action = (icon, key, go, disabled) => k.row({ lead: P.lead(icon), strong: false, title: c.t(key), go, disabled });
    const actions = action('qr_code_scanner', 'people.new.scan', 'people/scan', offline)
      + action('group_add', 'people.new.group', 'people/add', offline)
      + action('person_add', 'people.new.invite', 'people/invite?state=app');
    if (c.state === 'first') return actions + k.section({ foot: c.esc(c.t('people.new.first')) });
    const recent = P.recent();
    const rooms = P.fromRooms();
    return actions
      + (recent.length ? k.section({ title: c.t('people.new.recent'), children: recent.map((p) => person(c, p, S.peopleA.presence(k, p), chatOf(p.id))) }) : '')
      + (rooms.length ? k.section({ title: c.t('people.new.rooms'), children: rooms.map((p) => person(c, p, P.shared(p.id).map((r) => r.name).join(', '), chatOf(p.id))) }) : '');
  };

  /** Nothing found: say why strangers are not here, and give the two ways round it. */
  const nothing = (c, q) => {
    const bare = S.people.bare(q);
    const asName = q.startsWith('@') || (/^[a-z0-9_]+$/.test(bare) && /[\d_]/.test(bare));
    return c.kit.empty({
      title: asName ? c.t('people.new.none_handle_title', { handle: bare }) : c.t('people.new.none_title', { q }),
      body: c.t(asName ? 'people.new.none_handle_body' : 'people.new.none_body'),
      action: `<div class="people-stack">${c.kit.button({ label: c.t('people.new.invite'), kind: 'filled', go: 'people/invite?state=app' })}${c.kit.button({ label: c.t('people.new.scan'), go: 'people/scan' })}</div>`,
    });
  };

  /** The server's one answer to a full @name. */
  const exact = (c, e) => {
    const P = S.people;
    if (e.id === 'me') return person(c, e, c.t('people.you'), 'you/profile');
    if (e.kind === 'channel') return person(c, e, P.size(e), e.joined ? chatOf(e.id) : `people/channel?id=${e.id}`);
    return person(c, e, c.t('people.new.stranger'), `people/person?id=${e.id}&state=stranger`);
  };

  const listOf = (c, typed, looking) => {
    const P = S.people;
    const k = c.kit;
    const q = typed.trim();
    if (!q) return idle(c);
    const bare = P.bare(q);
    if (bare.startsWith('+')) return k.row({ lead: P.lead('link'), strong: false, title: c.t('people.new.open_invite'), go: 'people/join?state=group' });

    const yours = P.known().filter((p) => P.matches(p.name, bare) || p.handle?.startsWith(bare));
    let out = yours.length
      ? k.section({
        title: c.t('people.new.yours'),
        children: yours.map((p) => person(c, p, [p.handle && `@${p.handle}`, ...P.shared(p.id).map((r) => r.name)].filter(Boolean).join(', '), chatOf(p.id))),
      })
      : '';
    if (FULL.test(bare) && !yours.some((p) => p.handle === bare)) {
      const title = c.t('people.new.exact', { handle: bare });
      if (c.state === 'offline') out += k.section({ foot: c.esc(c.t('people.new.offline_handle', { handle: bare })) });
      else if (looking) out += k.section({ title, children: k.row({ title: c.t('people.new.looking', { handle: bare }) }) });
      else {
        const hit = P.byHandle(bare);
        if (hit && !yours.some((p) => p.id === hit.id)) out += k.section({ title, children: exact(c, hit) });
      }
    }
    return out || nothing(c, q);
  };

  S.screen('people/new-chat', {
    dept: 'people',
    title: 'New message',
    states: ['default', 'results', 'none', 'offline', 'first'],
    why: 'Write to someone in under five seconds, whether they are in your chats, next to you, or known by an @name.',
    needs: 'Look up one person by exact @name. Last-seen time and the clock where they are. Names shared between people and channels. No search over strangers.',
    render(c) {
      const k = c.kit;
      return k.page({
        header: k.header({ back: true, title: c.t('people.new.title') })
          + (c.state === 'offline' ? k.banner({ text: c.t('people.new.offline') }) : '')
          + S.people.find({ label: c.t('people.new.find'), hint: c.t('people.new.hint'), value: queryOf(c) }),
        children: `<div class="people-list">${listOf(c, queryOf(c))}</div>`,
      });
    },
    mount(el, c) {
      const input = el.querySelector('input[name=find]');
      const list = el.querySelector('.people-list');
      let turn = 0;
      input.addEventListener('input', () => {
        const value = input.value;
        const mine = ++turn;
        c.params.q = value;
        const bare = S.people.bare(value);
        const asks = !S.state.solo && c.state !== 'offline' && FULL.test(bare);
        list.innerHTML = listOf(c, value, asks);
        // Stand-in for the server: the prototype has none.
        if (asks) setTimeout(() => { if (mine === turn && el.isConnected) list.innerHTML = listOf(c, value, false); }, 400);
      });
    },
  });
})();
