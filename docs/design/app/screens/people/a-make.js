// Making a room: people/add, people/create-group, people/create-channel.
(() => {
  const S = window.Sakina;
  const W = S.world;
  // Samples: what a tester finds already chosen or typed.
  const CHOSEN = ['ocha', 'zarina', 'madina'];
  const GROUP = 'Рӯзи зоди бобо';
  const CHANNEL = { name: 'Китобхонаи маҳалла', about: 'Китобҳо барои кӯдакон, ҳар ҷумъа' };
  const LINK = /^[a-z][a-z0-9_]{4,31}$/;
  const NAME_KEY = 'people-group-name'; // kept while you go back to choose more people
  const TICKS_NEW = 'people-ticks-new';

  const roomFor = (c, sample) => W.get(c.params.id && W.rooms[c.params.id] ? c.params.id : sample);

  /** Redraws the foot, and only when it would differ, so nothing flickers while typing. */
  const footer = (el) => {
    let last = '';
    return (html) => { if (html !== last) { last = html; el.querySelector('.foot').innerHTML = html; } };
  };
  // Leaving an edit unsaved: let them go, then offer to save after all. The same as on their own page (you/edit).
  let editing = null; // { el, commit }
  document.addEventListener('painted', () => {
    if (!editing || (editing.el.isConnected && !editing.el.closest('.leaving'))) return;
    const { el, commit } = editing;
    editing = null;
    // The button is live only when something changed and all of it can be kept.
    if (el.querySelector('.foot [data-act=save]')?.matches(':disabled, [aria-disabled=true]') !== false) return;
    S.kit.snack({ text: S.t('you.edit.unsaved'), action: S.t('people.save'), undo: () => { commit(); S.paint('none'); } });
  });

  /** Enter in a one-line field does what the button does. */
  const enter = (el) => el.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && e.target.matches('input[type=text]')) el.querySelector('.foot .btn:not(:disabled)')?.click();
  });

  /** The picture and the name side by side. The picture draws itself from the name. */
  const face = (c, entity, name) => (name.trim()
    ? c.kit.avatar({ ...entity, name: name.trim() }, { size: 52 })
    : `<span class="av room people-blank" style="--av:52px" aria-hidden="true">${c.kit.icon(entity.kind === 'channel' ? 'campaign' : 'group')}</span>`);
  const nameRow = (c, entity, value, hint) =>
    `<div class="people-name"><span class="people-face">${face(c, entity, value)}</span>${c.kit.field({ name: 'name', label: c.t('people.group.name'), value, placeholder: c.t(hint), maxlength: 64, autocomplete: 'off' })}</div>`;

  /* ---- add ---------------------------------------------------------------- */
  const addRoom = (c) => (c.params.room ? W.get(c.params.room) : c.state === 'refused' ? W.rooms.oila : c.state === 'to-group' ? W.rooms.brigada : undefined);
  // Who would not be added: the sample, or whoever refused a moment ago.
  const refusedBy = (c) => c.params.refused ?? (c.state === 'refused' ? 'shahlo' : undefined);
  // Not `people-add-…`: that is where the rule about adding lives.
  const ticksOf = (room) => (room ? `people-ticks-${room.id}` : TICKS_NEW);
  const inside = (room) => (room ? [...(room.members ?? []), ...(room.added ?? [])] : []);
  const choices = (room) => S.people.known().filter((p) => !inside(room).includes(p.id));
  const preset = (c, room, id) => (c.state === 'chosen' && !room && CHOSEN.includes(id)) || (c.state === 'to-group' && id === 'zarina');

  const addFoot = (c, ids) => {
    const room = addRoom(c);
    const no = refusedBy(c);
    if (no) {
      return S.people.foot(
        `<p class="t-body people-said" role="status">${c.esc(c.t('people.add.refused', { name: W.get(no).name }))}</p>`,
        c.kit.button({ label: c.t('people.invite.send'), kind: 'filled', act: 'send-link' }),
      );
    }
    const names = ids.map((id) => W.get(id).name).join(', ');
    const said = names || (room ? '' : c.t('people.add.later'));
    return S.people.foot(
      said ? `<p class="t-sub${names ? ' two' : ''}" aria-live="polite">${c.esc(said)}</p>` : '',
      // What the owner chose for the group, said before they are added.
      room?.kind === 'group' ? `<p class="t-sub">${c.esc(c.t(S.people.rule(room, 'history') === 'all' ? 'people.add.history' : 'people.add.history_new'))}</p>` : '',
      room
        ? c.kit.button({ label: c.t('people.add.do'), kind: 'filled', act: 'add', disabled: !ids.length })
        : c.kit.button({ label: c.t('people.add.next'), kind: 'filled', go: `people/create-group?who=${ids.join(',')}` }),
    );
  };

  S.screen('people/add', {
    dept: 'people',
    title: 'Choose people',
    states: ['default', 'chosen', 'to-group', 'refused'],
    why: 'Choose who is in the group.',
    needs: 'Who may only be invited, not added (Privacy, groups). Last-seen time and the clock where they are.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const room = addRoom(c);
      const ticks = S.prefs[ticksOf(room)] ?? {};
      const list = choices(room);
      const sub = (p) => P.shared(p.id).map((r) => r.name).join(', ') || S.peopleA.presence(k, p);
      const rows = list.map((p) => `<div data-p="${p.id}">${k.checkRow({ name: ticksOf(room), value: p.id, lead: k.avatar(p), title: p.name, sub: sub(p), on: preset(c, room, p.id) })}</div>`);
      // A channel never lists who is in it.
      const already = room?.kind === 'group'
        ? inside(room).filter((id) => id !== 'me').map((id) => W.get(id)).map((p) => `<div data-p="${p.id}">${k.row({ lead: k.avatar(p), title: p.name })}</div>`)
        : [];
      return k.page({
        header: k.header({ back: true, title: c.t('people.add.title'), subtitle: room?.name ?? '' }) + P.find({ label: c.t('people.new.find'), hint: c.t('people.new.hint') }),
        children: [
          `<div class="people-list">${rows.join('')}</div>`,
          '<p class="people-pad people-nobody t-body ink-2" aria-live="polite" hidden></p>',
          already.length ? `<div class="people-already">${k.section({ title: c.t('people.add.already'), children: already })}</div>` : '',
        ],
        foot: addFoot(c, list.filter((p) => ticks[p.id] ?? preset(c, room, p.id)).map((p) => p.id)),
      });
    },
    mount(el, c) {
      const k = c.kit;
      const P = S.people;
      const room = addRoom(c);
      const chosen = () => [...el.querySelectorAll('input.check:checked')].map((i) => i.value);
      const draw = footer(el);
      el.addEventListener('change', () => {
        c.params.refused = undefined; // choosing again takes the answer away
        if (c.params.state === 'refused') c.params.state = 'default';
        draw(addFoot(c, chosen()));
      });
      const input = el.querySelector('input[name=find]');
      input.addEventListener('input', () => {
        const q = P.bare(input.value);
        // Rows are hidden, not removed, so the ticks stay.
        for (const row of el.querySelectorAll('[data-p]')) {
          const p = W.get(row.dataset.p);
          row.hidden = !(P.matches(p.name, q) || p.handle?.startsWith(q));
        }
        const already = el.querySelector('.people-already');
        if (already) already.hidden = !already.querySelector('[data-p]:not([hidden])');
        const none = el.querySelector('.people-nobody');
        none.hidden = !!el.querySelector('[data-p]:not([hidden])');
        none.textContent = none.hidden ? '' : c.t('people.new.none_title', { q: input.value.trim() });
      });
      k.on(el, {
        // Her chat opens with the link already written; she presses Send there.
        'send-link'() {
          const no = refusedBy(c);
          const link = P.link(addRoom(c));
          S.conversationsB.view(no).draft = link;
          S.conversations.setChat(no, { draft: link });
          c.go(`conversations/chat?id=${no}`);
        },
        add() {
          const no = chosen().find(P.refuses);
          const ids = chosen().filter((id) => !P.refuses(id));
          const real = W.get(room.id);
          const was = { members: real.members, added: real.added, subscribers: real.subscribers };
          if (real.kind === 'channel') {
            real.added = [...(real.added ?? []), ...ids];
            real.subscribers = (real.subscribers ?? 0) + ids.length;
          } else real.members = [...real.members, ...ids];
          const unsaid = ids.length ? S.conversationsB?.note(real.id, { system: 'added', who: ids.length === 1 ? ids[0] : ids }) : undefined;
          delete S.prefs[ticksOf(room)];
          if (no) { c.params.refused = no; c.rerender(); } else c.back();
          if (!ids.length) return;
          k.snack({ text: c.t(real.kind === 'channel' ? 'people.add.done_channel' : 'people.add.done', { names: ids.map((id) => W.get(id).name).join(', ') }), undo: () => { Object.assign(real, was); unsaid?.(); c.rerender(); } });
        },
      });
    },
  });

  /* ---- create or edit a group --------------------------------------------- */
  const who = (c) => (c.params.who !== undefined ? c.params.who.split(',').filter((id) => W.get(id)) : ['filled', 'offline'].includes(c.state) ? CHOSEN : []);
  const draft = (c) => c.params.name ?? S.prefs[NAME_KEY] ?? (['filled', 'offline'].includes(c.state) ? GROUP : '');

  const groupFoot = (c, name, about) => {
    if (c.state === 'edit') {
      const room = roomFor(c, 'oila');
      const changed = name.trim() !== room.name || about.trim() !== (room.about ?? '');
      return S.people.foot(c.kit.button({ label: c.t('people.save'), kind: 'filled', act: 'save', disabled: !name.trim() || !changed }));
    }
    // While there is no name the button says what is missing, not a dead «Create».
    return S.people.foot(c.kit.button({ label: c.t(name.trim() ? 'people.group.create' : 'people.make.name_first'), kind: 'filled', act: 'create', disabled: !name.trim() || c.state === 'offline' }));
  };

  const chosenRows = (c) => {
    const P = S.people;
    const k = c.kit;
    const me = W.get('me');
    const rows = who(c).map((id) => {
      const p = W.get(id);
      return `<div data-p="${id}">${k.row({ lead: k.avatar(p), title: p.name, trail: k.iconButton({ icon: 'close', tone: 'mountain', label: c.t('people.group.drop', { name: p.name }), act: 'drop' }) })}</div>`;
    });
    return k.section({
      title: c.t('people.group.who'),
      children: [k.row({ lead: k.avatar(me), title: me.name, sub: c.t('people.you') }), ...rows, k.row({ lead: P.lead('add'), strong: false, title: c.t(rows.length ? 'people.group.more' : 'people.room.add'), act: 'more' })],
    });
  };

  S.screen('people/create-group', {
    dept: 'people',
    title: 'New group',
    states: ['default', 'filled', 'edit', 'offline'],
    why: 'One word and the group exists. Rename it later.',
    needs: 'A group may start with only its owner (today at least one other person is required).',
    render(c) {
      const k = c.kit;
      const edit = c.state === 'edit';
      const room = edit ? roomFor(c, 'oila') : undefined;
      const name = edit ? room.name : draft(c);
      const about = room?.about ?? '';
      const top = nameRow(c, edit ? room : { id: 'new-group', kind: 'group' }, name, 'people.group.name_hint');
      return k.page({
        header: k.header({ back: true, title: c.t(edit ? 'people.group.edit_title' : 'people.new.group') })
          + (c.state === 'offline' ? k.banner({ text: c.t('people.make.offline') }) : ''),
        children: [
          `<div class="people-form">${top}${edit ? k.field({ kind: 'area', name: 'about', label: c.t('people.group.about'), value: about, hint: c.t('people.group.about_hint'), maxlength: 200 }) : ''}</div>`,
          edit ? '' : chosenRows(c),
        ],
        foot: groupFoot(c, name, about),
      });
    },
    mount(el, c) {
      const edit = c.state === 'edit';
      const room = edit ? roomFor(c, 'oila') : undefined;
      const name = el.querySelector('input[name=name]');
      const about = el.querySelector('textarea[name=about]');
      const draw = footer(el);
      el.addEventListener('input', () => {
        if (!edit) { c.params.name = name.value; S.prefs[NAME_KEY] = name.value; }
        el.querySelector('.people-face').innerHTML = face(c, edit ? room : { id: 'new-group', kind: 'group' }, name.value);
        draw(groupFoot(c, name.value, about?.value ?? ''));
      });
      enter(el);
      c.kit.on(el, {
        drop(e, hit) {
          const row = hit.closest('[data-p]');
          const id = row.dataset.p;
          const next = row.nextElementSibling;
          row.remove();
          c.params.who = [...el.querySelectorAll('[data-p]')].map((x) => x.dataset.p).join(',');
          S.prefs[TICKS_NEW] = { ...S.prefs[TICKS_NEW], [id]: false };
          (next?.querySelector('[data-act=drop]') ?? next)?.focus({ preventScroll: true });
        },
        more() {
          const stack = S.state.stacks[S.state.tab] ?? [];
          if (!S.state.solo && stack.at(-2)?.id === 'people/add') c.back(); else c.go('people/add');
        },
        create() {
          const ids = [...el.querySelectorAll('[data-p]')].map((x) => x.dataset.p);
          // Whoever joins by invitation only is not added here either; the same page offers the link.
          const no = ids.find(S.people.refuses);
          const id = S.people.make({ kind: 'group', name: name.value.trim(), members: ids.filter((x) => !S.people.refuses(x)) });
          S.conversationsB?.note(id, { system: 'created' });
          delete S.prefs[TICKS_NEW];
          delete S.prefs[NAME_KEY];
          S.peopleA.openChat(c, id);
          if (no) c.go(`people/add?room=${id}&refused=${no}`);
        },
        save() { editing = null; commit(); c.back(); },
      });
      const commit = () => {
        const title = name.value.trim();
        const renamed = title !== W.get(room.id).name;
        Object.assign(W.get(room.id), { name: title, about: about.value.trim() || undefined });
        if (renamed) S.conversationsB?.note(room.id, { system: 'renamed', title });
      };
      if (edit) editing = { el, commit };
    },
  });

  /* ---- create or edit a channel ------------------------------------------- */
  const channelValues = (c) => {
    if (c.state === 'edit') {
      const room = roomFor(c, 'mahalla');
      return { room, name: room.name, about: room.about ?? '', link: room.handle ?? '' };
    }
    if (['filled', 'taken', 'checking', 'offline'].includes(c.state)) return { ...CHANNEL, link: c.state === 'taken' ? 'guliston_mahalla' : S.people.slug(CHANNEL.name) };
    return { name: '', about: '', link: '' };
  };
  /** The sentence under the link, and whether the button may be used. */
  const verdict = (c, link, room, asking) => {
    const say = (key, ok) => ({ ok, text: c.t(`people.channel.link_${key}`) });
    if (!link) return { ...say('hint', true), error: false };
    if (!LINK.test(link)) return { ...say('short', false), error: true };
    if (link === room?.handle) return { ...say('own', true), error: false };
    if (c.state === 'offline') return { ...say('offline', false), error: false };
    if (asking) return { ...say('checking', false), error: false };
    if (S.people.byHandle(link)) return { ...say('taken', false), error: true };
    return { ...say('free', true), error: false };
  };
  const channelFoot = (c, v, room, asking) => {
    const changed = !room || v.name.trim() !== room.name || v.about.trim() !== (room.about ?? '') || v.link !== (room.handle ?? '');
    const usable = !!v.name.trim() && verdict(c, v.link, room, asking).ok && changed && c.state !== 'offline';
    const label = room ? 'people.save' : v.name.trim() ? 'people.channel.create' : 'people.make.name_first';
    return S.people.foot(c.kit.button({ label: c.t(label), kind: 'filled', act: room ? 'save' : 'create', disabled: !usable }));
  };
  const channelFace = (room) => room ?? { id: 'new-channel', kind: 'channel' };

  S.screen('people/create-channel', {
    dept: 'people',
    title: 'New channel',
    states: ['default', 'filled', 'checking', 'taken', 'offline', 'edit'],
    why: 'Name a channel and get a link you can say aloud.',
    needs: 'An answer to: is this link free. People and channels share one set of names.',
    render(c) {
      const k = c.kit;
      const v = channelValues(c);
      const asking = c.state === 'checking';
      const note = verdict(c, v.link, v.room, asking);
      return k.page({
        header: k.header({ back: true, title: c.t(v.room ? 'people.channel.edit_title' : 'people.new.channel') })
          + (c.state === 'offline' ? k.banner({ text: c.t('people.make.offline') }) : ''),
        children: `<div class="people-form">${nameRow(c, channelFace(v.room), v.name, 'people.channel.name_hint')}${
          k.field({ kind: 'area', name: 'about', label: c.t('people.channel.about'), value: v.about, hint: c.t('people.channel.about_hint'), maxlength: 200 })}${
          k.field({ name: 'link', label: c.t('people.channel.link'), value: v.link, prefix: `${S.people.host}/`, [note.error ? 'error' : 'hint']: note.text, inputmode: 'url', autocomplete: 'off', maxlength: 32 })}</div>`,
        foot: channelFoot(c, v, v.room, asking),
      });
    },
    mount(el, c) {
      const P = S.people;
      const start = channelValues(c);
      const { room } = start;
      const input = (n) => el.querySelector(`[name=${n}]`);
      const link = input('link');
      const field = link.closest('.field');
      const note = field.querySelector('.field-hint, .field-error');
      note.setAttribute('aria-live', 'polite');
      // Until she touches the link, it follows the name: she may have no Latin keyboard.
      let touched = !!room || (!!start.link && start.link !== P.slug(start.name));
      const draw = footer(el);
      const read = () => ({ name: input('name').value, about: input('about').value, link: link.value });
      el.addEventListener('input', (e) => {
        if (e.target === link) {
          touched = true;
          const clean = link.value.toLowerCase().replace(/^(https?:\/\/)?sakina\.tj\//, '');
          if (clean !== link.value) {
            const at = link.selectionStart - (link.value.length - clean.length);
            link.value = clean;
            link.setSelectionRange(at, at);
          }
        } else if (e.target === input('name')) {
          el.querySelector('.people-face').innerHTML = face(c, channelFace(room), e.target.value);
          // Too short to be a link yet: leave it empty rather than show an error she did not type.
          if (!touched) { const made = P.slug(e.target.value); link.value = made.length >= 5 ? made : ''; }
        }
        tell();
      });
      // The server is asked once per link, a moment after the typing stops.
      let asked = start.link;
      let timer = 0;
      const tell = () => {
        const v = read();
        const wait = !S.state.solo && v.link !== asked && LINK.test(v.link) && v.link !== room?.handle && c.state !== 'offline';
        clearTimeout(timer);
        if (wait) timer = setTimeout(() => { asked = v.link; if (el.isConnected) tell(); }, 500);
        const said = verdict(c, v.link, room, wait);
        field.classList.toggle('error', said.error);
        note.className = `${said.error ? 'field-error' : 'field-hint'} t-sub`;
        if (note.textContent !== said.text) note.textContent = said.text;
        if (said.error) link.setAttribute('aria-invalid', 'true'); else link.removeAttribute('aria-invalid');
        draw(channelFoot(c, v, room, wait));
      };
      enter(el);
      const commit = () => {
        const v = read();
        Object.assign(W.get(room.id), { name: v.name.trim(), about: v.about.trim() || undefined, handle: v.link || undefined });
      };
      if (room) editing = { el, commit };
      c.kit.on(el, {
        create() {
          const v = read();
          S.peopleA.openChat(c, P.make({ kind: 'channel', name: v.name.trim(), about: v.about.trim() || undefined, handle: v.link || undefined }));
        },
        save() { editing = null; commit(); c.back(); },
      });
    },
  });
})();
