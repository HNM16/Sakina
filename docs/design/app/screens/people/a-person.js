// people/person: who this is, and what can be done about them.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const SAMPLE = { stranger: 'farrukh_s', blocked: 'farrukh_s', 'in-room': 'farrukh' };

  const personOf = (c) => W.get(c.params.id ?? SAMPLE[c.state] ?? 'zarina');
  const roomOf = (c) => (c.params.room || c.state === 'in-room' ? S.people.room(c) : undefined);
  const blockedList = () => S.prefs['people-blocked'] ?? {};
  const setBlocked = (id, on) => {
    const next = { ...blockedList() };
    if (on) next[id] = true; else delete next[id];
    S.prefs['people-blocked'] = next;
  };

  /** What you may do to them in the group you came from. */
  const inRoom = (c, p, room) => {
    const P = S.people;
    const mine = room && P.role(room);
    const theirs = room && P.role(room, p.id);
    if (!theirs || (mine !== 'owner' && mine !== 'admin')) return '';
    const rows = [];
    if (mine === 'owner' && theirs !== 'owner') rows.push(c.kit.row({ title: c.t(theirs === 'admin' ? 'people.person.drop_admin' : 'people.person.make_admin'), act: 'admin' }));
    if (theirs !== 'owner') rows.push(c.kit.row({ title: c.t('people.person.remove'), danger: true, act: 'remove' }));
    return rows.length ? c.kit.section({ title: c.t('people.person.in_room', { room: room.name }), children: rows }) : '';
  };

  /** The newest three photos of the chat with them, then its files. */
  const media = (c, p) => {
    const k = c.kit;
    const all = (W.messages[p.id] ?? []).map((m, i) => ({ m, i })).filter(({ m }) => !m.gone && (m.photo || m.file)).reverse();
    if (!all.length) return '';
    const photos = all.filter(({ m }) => m.photo).slice(0, 3).map(({ m, i }) => k.photo({
      ...m.photo, w: 1, h: 1, state: m.photo.state ?? (m.from === 'me' ? 'here' : 'away'), go: `conversations/viewer?chat=${p.id}&m=${i}`,
    })).join('');
    const files = all.filter(({ m }) => m.file).map(({ m }) => `<div class="people-pad">${k.file({ ...m.file })}</div>`);
    return k.section({ title: c.t('people.person.media'), children: [photos ? `<div class="people-media">${photos}</div>` : '', ...files] });
  };

  S.screen('people/person', {
    dept: 'people',
    title: 'Person',
    states: ['default', 'stranger', 'blocked', 'in-room', 'offline'],
    why: 'Learn who this is before answering.',
    needs: 'Block and unblock. Last-seen time, the clock where they are, and who may see both. Mute, pin and archive kept on the account.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const p = personOf(c);
      const blocked = c.state === 'blocked' || !!blockedList()[p.id];
      const stranger = c.state === 'stranger' || !!p.stranger;
      const offline = c.state === 'offline';
      // Where someone is, and when they are awake, is not for strangers.
      const handle = p.handle ? `@${p.handle}` : '';
      const who = k.identity({ entity: p, sub: stranger || blocked ? [handle] : [handle, S.peopleA.presence(k, p, offline, true)] });
      // Pin, archive, delete the chat: what the chat list does by hold and swipe.
      const header = k.header({ back: true, actions: [S.peopleA.more(c, p.id)] }) + (offline ? k.banner() : '');
      const admin = inRoom(c, p, roomOf(c));
      const hasChat = !!S.conversations.chat(p.id);

      // A stranger, or somebody blocked, can also be reported.
      const report = k.row({ title: c.t('people.report.do'), danger: true, go: `people/report?id=${p.id}`, disabled: offline });

      if (blocked) {
        return k.page({
          header,
          children: [who, `<p class="people-pad air t-body">${c.esc(c.t('people.person.blocked_note'))}</p>`,
            `<div class="people-pad">${k.button({ label: c.t('people.person.unblock'), kind: 'filled', act: 'unblock' })}</div>`, admin,
            k.section({ children: report })],
        });
      }

      const chat = `conversations/chat?id=${p.id}`;
      const write = k.button({ label: c.t('people.person.write'), kind: 'filled', go: chat });
      const shared = P.shared(p.id);
      const sharedRows = shared.map((r) => k.row({ lead: k.avatar(r), title: r.name, sub: P.count(r.members.length, 'members'), go: `conversations/chat?id=${r.id}` }));
      const copy = p.handle ? k.row({ title: c.t('people.copy_link'), sub: P.link(p), act: 'copy' }) : '';
      // What cuts them off stands together, last.
      const block = k.section({ children: [stranger ? report : '', k.row({ title: c.t('people.person.block'), act: 'block', danger: true, disabled: offline })] });

      const children = stranger
        ? [who,
          // What we can tell about them stands together, before the button. The warning is the heavier line.
          `<div class="people-pad people-facts">${P.namesake(p) ? `<p class="t-row">${c.esc(c.t('people.person.not_same', { name: P.namesake(p).name }))}</p>` : ''}${shared.length ? '' : `<p class="t-body ink-2">${c.esc(c.t('people.person.no_shared'))}</p>`}</div>`,
          `<div class="people-pad">${write}</div>`,
          shared.length ? k.section({ title: c.t('people.person.shared'), children: sharedRows }) : '',
          copy || hasChat ? k.section({ children: [hasChat ? S.peopleA.muteRow(c, p.id) : '', copy] }) : '',
          block]
        : [who,
          p.bio ? `<p class="people-pad air t-body">${c.esc(p.bio)}</p>` : '',
          // A button that cannot ring is not shown.
          `<div class="people-pair">${write}${offline ? '' : k.button({ label: c.t('people.person.call'), go: P.callRef(p) })}</div>`,
          admin,
          media(c, p),
          shared.length ? k.section({ title: c.t('people.person.shared'), children: sharedRows }) : '',
          // These are the longest chats people have, and search inside one starts here.
          k.section({ children: [hasChat ? k.row({ title: c.t('conversations.search_here'), go: `conversations/search?chat=${p.id}` }) : '', S.peopleA.muteRow(c, p.id), copy] }),
          block];
      return k.page({ header, children });
    },
    mount(el, c) {
      const k = c.kit;
      const p = personOf(c);
      const room = roomOf(c);
      S.peopleA.bindMute(el, p.id);
      S.peopleA.keepScroll(el, c);
      /** Change the group, and hand back how to take it back. */
      const change = (patch) => {
        const real = W.get(room.id);
        const was = { owner: real.owner, admins: [...(real.admins ?? [])], members: [...real.members] };
        Object.assign(real, { owner: room.owner }, patch);
        return () => { Object.assign(real, was); c.rerender(); };
      };
      k.on(el, {
        copy() { S.people.copy(S.people.url(p)); },
        block() {
          setBlocked(p.id, true);
          c.rerender();
          k.snack({ text: c.t('people.person.blocked_snack'), undo: () => { setBlocked(p.id, false); c.rerender(); } });
        },
        unblock() {
          setBlocked(p.id, false);
          if (c.params.state === 'blocked') c.params.state = p.stranger ? 'stranger' : 'default';
          c.rerender();
          k.snack({ text: c.t('people.person.unblocked_snack') });
        },
        admin() {
          const was = room.admins.includes(p.id);
          const undo = change({ admins: was ? room.admins.filter((x) => x !== p.id) : [...room.admins, p.id] });
          c.rerender();
          k.snack({ text: c.t(was ? 'people.person.not_admin' : 'people.person.now_admin', { name: p.name }), undo });
        },
        remove() {
          const undo = change({ admins: room.admins.filter((x) => x !== p.id), members: room.members.filter((x) => x !== p.id) });
          c.back();
          k.snack({ text: c.t('people.person.removed', { name: p.name }), undo });
        },
      });
    },
  });
})();
