// people/room, and the two things that open over it: room-who and leave.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const SHOWN = 8; // members before «Show everyone»
  const WHAT = ['write', 'add', 'history', 'rename'];

  const members = (c, room) => {
    const P = S.people;
    const k = c.kit;
    const rank = (id) => (id === room.owner ? 0 : room.admins?.includes(id) ? 1 : 2);
    const list = [...room.members].sort((a, b) => rank(a) - rank(b) || W.get(a).name.localeCompare(W.get(b).name, 'tg'));
    const rows = list.map((id) => {
      const p = W.get(id);
      const me = id === 'me';
      const role = P.role(room, id);
      return k.row({
        lead: k.avatar(p),
        title: p.name,
        sub: me ? c.t('people.you') : S.peopleA.presence(k, p, c.state === 'offline'), wrap: true,
        trail: role === 'owner' || role === 'admin' ? `<span class="t-sub ink-2">${c.esc(c.t(`people.role.${role}`))}</span>` : '',
        go: me ? undefined : `people/person?id=${id}&room=${room.id}${c.state === 'owner' ? '&state=in-room' : ''}`,
      });
    });
    if (rows.length > SHOWN && !c.params.all) {
      rows.splice(SHOWN, rows.length, `<div class="people-rest" hidden>${rows.slice(SHOWN).join('')}</div>`, k.row({ title: c.t('people.room.everyone'), act: 'all' }));
    }
    return k.section({ title: P.count(list.length, 'members'), children: rows });
  };

  S.screen('people/room', {
    dept: 'people',
    title: 'Group or channel',
    states: ['owner', 'member', 'channel', 'own-channel', 'offline'],
    why: 'Who is in it, and how it is set.',
    needs: 'Three settings on a room: who writes, adds and renames. Last-seen time and the clock of each member. Mute, pin and archive kept on the account. A channel hides its subscribers from everyone but admins: the member list and the chat list both give them away today.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const room = P.room(c);
      const role = P.role(room);
      const runs = role === 'owner' || role === 'admin';
      const channel = room.kind === 'channel';
      // Everything here is kept on the server, so offline it can be read and not changed.
      const offline = c.state === 'offline';
      const may = (what) => runs || (!channel && !!role && P.rule(room, what) === 'all');
      const mayAdd = channel ? runs : may('add');
      const edit = channel ? runs : may('rename');
      const about = room.about ? `<p class="people-pad air t-body">${c.esc(room.about)}</p>` : '';
      const add = mayAdd ? `<div class="people-pad">${k.button({ label: c.t('people.room.add'), kind: 'filled', go: `people/add?room=${room.id}`, disabled: offline })}</div>` : '';
      const header = k.header({
        back: true,
        actions: [
          edit && !offline ? { icon: 'edit', label: c.t('people.room.edit'), go: `people/create-${channel ? 'channel' : 'group'}?state=edit&id=${room.id}` } : undefined,
          S.peopleA.more(c, room.id),
        ],
      }) + (offline ? k.banner() : '');
      const link = (query) => k.row({ title: c.t('people.room.link'), go: `people/invite?${query}` });
      const leave = (title, state, foot) => k.section({ children: k.row({ title, danger: true, go: `people/leave?id=${room.id}&state=${state}`, disabled: offline }), foot });

      if (channel) {
        return k.page({
          header,
          children: [
            k.identity({ entity: room, sub: [room.handle ? `@${room.handle}` : '', P.size(room)] }), about, add,
            k.section({ children: [link(`state=channel&id=${room.id}`), S.peopleA.muteRow(c, room.id)] }),
            // An owner has nobody to unsubscribe from: the channel is theirs to delete.
            role === 'owner' ? '' : k.section({ children: k.row({ title: c.t('people.report.do'), go: `people/report?id=${room.id}`, disabled: offline }) }),
            role === 'owner' ? leave(c.t('people.room.delete'), 'delete') : leave(c.t('people.room.unsubscribe'), 'channel'),
          ],
        });
      }

      const rules = WHAT.map((what) => k.row({
        title: c.t(`people.room.rule.${what}`),
        meta: c.t(what === 'history' ? `people.room.history.${P.rule(room, what)}` : `people.room.${P.rule(room, what)}`),
        // Who reads what the others wrote is the owner's to decide.
        go: (what === 'history' ? role === 'owner' : runs) && !offline ? `people/room-who?what=${what}&id=${room.id}&state=${what}` : undefined,
      }));
      return k.page({
        header,
        children: [
          k.identity({ entity: room, sub: P.size(room) }), about, add,
          k.section({ children: [mayAdd ? link(`id=${room.id}`) : '', S.peopleA.muteRow(c, room.id)] }),
          k.section({ children: rules }),
          members(c, room),
          role === 'owner' ? '' : k.section({ children: k.row({ title: c.t('people.report.do'), go: `people/report?id=${room.id}`, disabled: offline }) }),
          leave(c.t('people.room.leave'), role === 'owner' ? 'owner' : 'group'),
        ],
      });
    },
    mount(el, c) {
      S.peopleA.bindMute(el, S.people.room(c).id);
      S.peopleA.keepScroll(el, c);
      c.kit.on(el, {
        all(e, hit) {
          c.params.all = '1';
          el.querySelector('.people-rest').hidden = false;
          hit.remove();
        },
      });
    },
  });

  S.screen('people/room-who', {
    dept: 'people',
    title: 'Group rule',
    kind: 'sheet',
    over: 'people/room?state=owner',
    states: WHAT,
    why: 'One question about a group: everyone, or admins; and what new members see.',
    needs: 'Three settings on a room: who writes, adds and renames. What new members see is there: new_members_see_history.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const room = P.room(c);
      const what = c.params.what ?? (WHAT.includes(c.state) ? c.state : 'write');
      if (what === 'history') {
        const see = (value) => k.radioRow({
          name: P.ruleName(room, what),
          value,
          title: c.t(`people.room.history.${value}_long`),
          sub: c.t(`people.room.history.${value}_sub`),
          on: P.rule(room, what) === value,
        });
        return k.sheet({
          title: c.t('people.room.rule.history'),
          children: [see('new'), see('all'), `<p class="people-note t-sub">${c.esc(c.t('people.room.history.foot'))}</p>`],
        });
      }
      const option = (value) => k.radioRow({
        name: P.ruleName(room, what),
        value,
        title: c.t(`people.room.${value}_long`),
        sub: what === 'write' && value === 'admins' ? c.t('people.room.write_admins') : what === 'add' && value === 'all' ? c.t('people.room.add_all') : undefined,
        on: P.rule(room, what) === value,
      });
      return k.sheet({ title: c.t(`people.room.rule.${what}`), children: [option('all'), option('admins')] });
    },
    mount(el, c) {
      // Long enough to see the tick move. The row behind then shows the answer.
      // `click`, not `change`: pressing the answer that is already chosen closes it too.
      let arrows = false; // arrow keys walk the answers without shutting the sheet
      el.addEventListener('keydown', (e) => { arrows = e.key.startsWith('Arrow'); });
      el.addEventListener('pointerdown', () => { arrows = false; });
      el.addEventListener('click', (e) => {
        if (!e.target.matches('input[type=radio]') || arrows) return;
        setTimeout(() => { if (el.isConnected) c.closeOverlay(); }, 180);
      });
    },
  });

  /** group | channel | delete (your own channel) | owner (someone must take over) | alone (nobody to take over) */
  const leaving = (c, room) => {
    if (room.kind === 'channel') return room.owner === 'me' ? 'delete' : 'channel';
    if (c.state !== 'owner' && room.owner !== 'me') return 'group';
    return room.members.some((id) => id !== 'me') ? 'owner' : 'alone';
  };

  S.screen('people/leave', {
    dept: 'people',
    title: 'Leave',
    kind: 'dialog',
    over: 'people/room?state=owner',
    states: ['group', 'channel', 'owner', 'delete'],
    why: 'Leave, knowing what that means.',
    needs: 'Handing a group to someone else. Deleting a channel for everyone.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const room = P.room(c);
      const how = leaving(c, room);
      const name = room.name;
      const danger = (key) => k.button({ label: c.t(key), kind: 'danger', act: 'leave' });
      const cancel = k.button({ label: c.t('kit.cancel'), close: true });
      const say = (title, body, action, children) => k.dialog({ title, body, children, actions: [action, cancel] });

      if (how === 'channel') {
        return say(c.t('people.leave.channel_title', { name }),
          room.handle ? c.t('people.leave.channel_body', { link: P.link(room) }) : c.t('people.leave.closed_body'),
          danger('people.room.unsubscribe'));
      }
      if (how === 'delete') return say(c.t('people.leave.delete_title', { name }), c.t('people.leave.delete_body'), danger('people.room.delete'));
      if (how === 'owner') {
        const admin = (id) => !!room.admins?.includes(id);
        const heirs = room.members.filter((id) => id !== 'me').sort((a, b) => admin(b) - admin(a) || W.get(a).name.localeCompare(W.get(b).name, 'tg'));
        delete S.prefs['people-heir']; // the first is chosen each time it opens
        const pick = heirs.map((id, i) => k.radioRow({ name: 'people-heir', value: id, title: W.get(id).name, sub: admin(id) ? c.t('people.role.admin') : undefined, on: i === 0 }));
        return say(c.t('people.leave.owner_title', { name }), c.t('people.leave.owner_body'), danger('people.leave.owner_do'), `<div class="people-pick">${pick.join('')}</div>`);
      }
      return say(c.t('people.leave.group_title', { name }), c.t(how === 'alone' ? 'people.leave.alone_body' : 'people.leave.group_body'), danger('people.leave.do'));
    },
    mount(el, c) {
      c.kit.on(el, {
        leave() {
          const P = S.people;
          const room = P.room(c);
          const how = leaving(c, room);
          const real = W.get(room.id);
          if (how === 'owner') real.owner = el.querySelector('input[name=people-heir]:checked').value;
          if (real.admins) real.admins = real.admins.filter((id) => id !== 'me' && id !== real.owner);
          if (how === 'delete') P.remove(real); else P.exit(real);
          if (how === 'alone') delete W.messages[real.id];
          else if (how !== 'delete') S.conversationsB?.note(real.id, { system: 'left', who: 'me' });
          // No page of a room you have left may be found again in any tab.
          for (const [tab, stack] of Object.entries(S.state.stacks)) {
            const rest = stack?.filter((x) => x.params.id !== real.id);
            S.state.stacks[tab] = rest?.length > 1 ? rest : undefined;
          }
          S.state.stacks.chats = undefined;
          c.tab('chats');
          c.kit.snack({ text: c.t({ channel: 'people.leave.unsubscribed', delete: 'people.leave.deleted' }[how] ?? 'people.leave.left', { name: room.name }) });
        },
      });
    },
  });

  // In the gallery the dialog has to stand over the page it was opened from.
  const BEHIND = { group: 'state=member&id=oila', channel: 'state=channel', delete: 'state=own-channel' };
  Object.defineProperty(S.screens.get('people/leave'), 'over', { get: () => `people/room?${BEHIND[S.state.solo?.params.state ?? 'group'] ?? 'state=owner'}` });
})();
