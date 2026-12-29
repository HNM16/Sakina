// The pane beside the chat: a person, a group or a channel, and the lists of what was shared.
// M.state.who is the person shown, or null for the open chat itself. M.state.shared is {of, kind}
// while one of the lists is open.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const M = S.mac;
  const F = (M.find ??= {});
  const LINK = /(?:https?:\/\/|\bsakina\.tj\/)[^\s]+/i;
  const KINDS = { photos: ['mac.find.photos', (m) => !!m.photo], files: ['mac.find.files', (m) => !!m.file], links: ['mac.find.links', (m) => !m.file && LINK.test(m.text ?? '')] };

  const what = (state = M.state) => {
    const who = state.who && state.who !== state.chat ? state.who : null;
    const id = who ?? state.chat;
    const e = id ? W.get(id === 'me' ? 'saved' : id) : undefined;
    const from = who ? W.get(state.chat) : undefined;
    return { id: e?.id, e, who, room: from?.kind === 'group' ? from : undefined, shared: state.shared?.of === e?.id ? state.shared?.kind : undefined };
  };
  const found = (id, kind) => (W.messages[id] ?? []).map((m, i) => ({ m, i })).filter(({ m }) => m.from && !m.gone && KINDS[kind][1](m)).reverse();

  const blocked = (id) => !!S.prefs['people-blocked']?.[id];
  const setBlocked = (id, on) => {
    const next = { ...S.prefs['people-blocked'] };
    if (on) next[id] = true; else delete next[id];
    S.prefs['people-blocked'] = next;
  };
  const muted = (id) => { const row = S.conversations.chat(id); return row ? !!row.muted : !!S.prefs[`people-mute-${id}`]; };

  /* ---- pieces ------------------------------------------------------------- */
  const button = (label, attrs, kind = 'plain') => `<button type="button" class="btn t-row ${kind}" ${attrs}><span>${esc(label)}</span></button>`;
  const muteButton = (id) => button(t(muted(id) ? 'mac.find.unmute' : 'people.mute'), 'data-act="mute"');
  const head = (title) => `<h3 class="mac-find-h t-label ink-2">${esc(title)}</h3>`;
  const section = (rows, title) => (rows.filter(Boolean).length ? `<div class="mac-find-group">${title ? head(title) : ''}${rows.filter(Boolean).join('')}</div>` : '');
  const item = (title, act, { count, danger, more = '' } = {}) => `<button type="button" class="mac-find-item${danger ? ' danger' : ''}" data-act="${act}"${more}><span class="t-body">${esc(title)}</span>${count ? `<span class="t-num ink-2">${count}</span>` : ''}</button>`;
  const who = (e, name, lines, size = 88) => `<div class="mac-find-who">${K.avatar(e, { size })}<h2 class="t-title">${esc(name)}</h2>${lines.filter(Boolean).map((x) => `<p class="t-sub ink-2">${esc(x)}</p>`).join('')}</div>`;
  const about = (text) => (text ? `<p class="mac-find-about t-body">${esc(text)}</p>` : '');

  /** Only what is there is offered: no row leads to an empty list. */
  const media = (id) => section(Object.entries(KINDS).map(([kind, [key]]) => {
    const n = found(id, kind).length;
    return n ? item(t(key), 'shared', { count: n, more: ` data-kind="${kind}"` }) : '';
  }));

  /** What my role in a group allows me to do to one of its people. */
  const roleActs = (room, id) => {
    const P = S.people;
    const mine = P.role(room);
    const theirs = P.role(room, id);
    if (!theirs || theirs === 'owner' || id === 'me' || (mine !== 'owner' && mine !== 'admin')) return [];
    return [
      mine === 'owner' && { act: 'admin', label: t(theirs === 'admin' ? 'people.person.drop_admin' : 'people.person.make_admin') },
      { act: 'remove', label: t('people.person.remove'), danger: true },
    ].filter(Boolean);
  };

  /* ---- a person ------------------------------------------------------------ */
  const person = (c, v) => {
    const P = S.people;
    const p = v.e;
    const stranger = !!p.stranger;
    const off = blocked(p.id);
    const handle = p.handle ? `@${p.handle}` : '';
    // When somebody was here, and their clock, are not for strangers.
    const top = who(p, p.name, [handle, stranger || off ? '' : F.presence(p, c.state.offline, true)]);
    const block = section([item(t('people.person.block'), 'block', { danger: true })]);
    const shared = P.shared(p.id);
    const groups = section(shared.map((r) => `<button type="button" class="mac-find-row" data-act="group" data-id="${esc(r.id)}">${K.avatar(r, { size: 32 })}<span class="mac-find-text"><span class="t-body mac-find-name">${esc(r.name)}</span><span class="t-sub ink-2">${esc(P.count(r.members.length, 'members'))}</span></span></button>`), t('people.person.shared'));
    const inRoom = v.room ? section(roleActs(v.room, p.id).map((a) => item(a.label, a.act, { danger: a.danger })), t('people.person.in_room', { room: v.room.name })) : '';
    if (off) {
      return `${top}<p class="mac-find-about t-body">${esc(t('people.person.blocked_note'))}</p><div class="mac-find-pair">${button(t('people.person.unblock'), 'data-act="unblock"', 'filled')}</div>${inRoom}`;
    }
    const facts = stranger
      ? [P.namesake(p) ? `<p class="mac-find-about t-row">${esc(t('people.person.not_same', { name: P.namesake(p).name }))}</p>` : '', shared.length ? '' : about(t('people.person.no_shared'))].join('')
      : about(p.bio);
    // A button that cannot ring is not shown.
    const call = stranger || c.state.offline ? '' : button(t('people.person.call'), `data-do="call" data-id="${esc(p.id)}"`);
    const pair = stranger && !S.conversations.chat(p.id) ? '' : `<div class="mac-find-pair">${call}${muteButton(p.id)}</div>`;
    return `${top}${pair}${facts}${media(p.id)}${groups}${inRoom}${block}`;
  };

  /* ---- a group or a channel -------------------------------------------------- */
  const members = (c, room) => {
    const P = S.people;
    const rank = (id) => (id === 'me' ? 0 : id === room.owner ? 1 : room.admins?.includes(id) ? 2 : 3);
    const list = [...room.members].sort((a, b) => rank(a) - rank(b) || W.get(a).name.localeCompare(W.get(b).name, 'tg'));
    return section(list.map((id) => {
      const p = W.get(id);
      const me = id === 'me';
      const role = P.role(room, id);
      const sub = me ? t('people.you') : F.presence(p, c.state.offline);
      const inside = `${K.avatar(p, { size: 32 })}<span class="mac-find-text"><span class="t-body mac-find-name">${esc(p.name)}</span>${sub ? `<span class="t-sub ink-2">${esc(sub)}</span>` : ''}</span>${role === 'owner' || role === 'admin' ? `<span class="t-sub ink-2 mac-find-role">${esc(t(`people.role.${role}`))}</span>` : ''}`;
      // my own row goes nowhere, so it is not a button
      return me ? `<div class="mac-find-row">${inside}</div>` : `<button type="button" class="mac-find-row" data-act="member" data-id="${esc(id)}">${inside}</button>`;
    }), P.count(list.length, 'members'));
  };

  const room = (c, v) => {
    const P = S.people;
    const r = v.e;
    const channel = r.kind === 'channel';
    const inIt = channel ? r.joined : !!P.role(r);
    const top = who(r, r.name, [channel && r.handle ? `@${r.handle}` : '', P.size(r)]);
    const pair = `<div class="mac-find-pair">${inIt ? muteButton(r.id) : ''}${button(t('people.copy_link'), 'data-act="copy"')}</div>`;
    const leave = inIt ? section([item(t(channel ? (r.owner === 'me' ? 'people.room.delete' : 'people.room.unsubscribe') : 'people.room.leave'), 'leave', { danger: true })]) : '';
    // A channel tells nobody but its admins who reads it.
    const people = channel ? `<p class="mac-find-about t-sub ink-2">${esc(t('people.room.privacy'))}</p>` : members(c, r);
    return `${top}${about(r.about)}${pair}${people}${leave}`;
  };

  const saved = (v) => `${who(v.e, t('kit.saved'), [])}${media(v.id)}`;

  /* ---- what was shared ---------------------------------------------------- */
  // A square of what was sent. What is not on this computer yet looks as it does in the chat; the
  // download stays there, because a button cannot stand inside the button that goes to the message.
  const picture = (m) => {
    const o = { size: '240 КБ', w: 4, h: 3, ...m.photo };
    const key = o.key ?? o.id ?? `p|${o.art ?? ''}|${o.alt ?? ''}|${o.size}|${o.w}x${o.h}`; // the chat's own
    const html = K.photo({ art: o.art, alt: o.alt, video: o.video, seconds: o.seconds, size: o.size, w: 1, h: 1, key, state: o.state ?? (m.from === 'me' ? 'here' : 'away') });
    return html.replace(/^<button type="button"/, '<span').replace(/<\/button>$/, '</span>').replace(/ (data-act|aria-label|role)="[^"]*"/g, '');
  };

  const list = (c, v) => {
    const V = S.conversations;
    const rows = found(v.id, v.shared).map(({ m, i }) => {
      const when = V.when(c, v.id, i);
      if (v.shared === 'photos') {
        const name = m.photo.alt ?? t(m.photo.video ? 'kit.video' : 'kit.photo');
        return `<button type="button" class="mac-find-shot" data-act="jump" data-at="${i}" aria-label="${esc(`${name}, ${when}`)}">${picture(m)}<span class="t-num ink-2">${esc(when)}</span></button>`;
      }
      const file = v.shared === 'files';
      const title = file ? m.file.name : m.text.match(LINK)[0];
      const sub = [file && m.file.size ? K.size(m.file.size) : '', when].filter(Boolean).join(', ');
      return `<button type="button" class="mac-find-row" data-act="jump" data-at="${i}"><span class="mac-find-lead">${K.icon(file ? 'description' : 'link', { size: 18 })}</span><span class="mac-find-text"><span class="t-body mac-find-name">${esc(title)}</span><span class="t-sub ink-2">${esc(sub)}</span></span></button>`;
    });
    return v.shared === 'photos' ? `<div class="mac-find-shots">${rows.join('')}</div>` : rows.join('');
  };

  /* ---- the part ------------------------------------------------------------- */
  const places = new Map(); // where each view was left
  document.addEventListener('mac:scene', () => places.clear());

  const render = (c) => {
    const v = what(c.state);
    // A closed pane holds nothing. While it closes it is not drawn again, so it slides out whole.
    if (!v.e || !c.state.inspector) return '';
    const back = v.shared || v.who;
    const title = v.shared ? `<h2 class="t-row">${esc(t(KINDS[v.shared][0]))}</h2>` : '';
    const body = v.shared ? list(c, v) : v.e.kind === 'saved' ? saved(v) : v.e.kind === 'person' ? person(c, v) : room(c, v);
    return `<div class="mac-find-top mac-bar${back ? ' has-back' : ''}">${back ? M.button({ icon: 'chevron_left', label: t('kit.back'), act: 'mac-find-back' }) : ''}${title}</div>`
      + `<div class="mac-find-details" role="group" aria-label="${esc(t('mac.find.details'))}" data-view="${esc(`${v.id}|${v.shared ?? ''}`)}">${body}</div>`;
  };

  const to = (sel) => M.root.querySelector(`.mac-window[data-window="main"] [data-part="inspector"] ${sel}`)?.focus({ preventScroll: true });
  const draw = (focus) => { M.paint('inspector'); if (focus) to(focus); };

  const show = (id) => { Object.assign(M.state, { who: id, shared: null, inspector: true }); draw('[data-act="mac-find-back"]'); };
  const back = () => {
    const v = what();
    if (v.shared) { M.state.shared = null; draw(`[data-kind="${v.shared}"]`); }
    else if (v.who) { M.state.who = null; draw(`[data-act="member"][data-id="${v.who}"]`); }
  };
  const write = (id) => {
    if (M.narrow) M.state.inspector = false;
    M.openChat(id);
    F.write();
  };

  const copy = async (room) => {
    try { await navigator.clipboard.writeText(S.people.url(room)); } catch { /* the line still says what was meant */ }
    M.say(t('people.link_copied'));
  };

  const mute = (id) => {
    const on = !muted(id);
    if (S.conversations.chat(id)) S.conversations.setChat(id, { muted: on });
    else S.prefs[`people-mute-${id}`] = on;
    M.paint('sidebar', 'toolbar', 'inspector');
  };

  /** Changes who runs a group or who is in it, and can take it back. */
  const change = (roomId, patch, said) => {
    const real = W.get(roomId);
    const was = { admins: [...(real.admins ?? [])], members: [...real.members] };
    Object.assign(real, patch(was));
    M.paint();
    M.say(said, { undo: () => { Object.assign(real, was); M.paint(); } });
  };
  const roleDo = (act, roomId, id) => {
    const name = W.get(id).name;
    if (act === 'admin') {
      const is = !!W.get(roomId).admins?.includes(id);
      change(roomId, (was) => ({ admins: is ? was.admins.filter((x) => x !== id) : [...was.admins, id] }), t(is ? 'people.person.not_admin' : 'people.person.now_admin', { name }));
      to(`[data-act="admin"]`);
    } else {
      if (M.state.who === id) M.state.who = null;
      change(roomId, (was) => ({ admins: was.admins.filter((x) => x !== id), members: was.members.filter((x) => x !== id) }), t('people.person.removed', { name }));
      to('[data-act="member"]');
    }
  };

  // The sheet closes first and the keys go back where they were; then the change is made.
  const sure = (title, body, label, run, html = '') => M.sheet('main', {
    title,
    body,
    html,
    actions: [{ label: t('kit.cancel'), kind: 'plain', focus: true }, { label, kind: 'danger', run: (b) => { const sheet = b.closest('.mac-sheet'); setTimeout(() => run(sheet)); } }],
  });

  const block = (id) => sure(t('mac.find.block_title', { name: W.get(id).name }), t('mac.find.block_body'), t('people.person.block'), () => {
    setBlocked(id, true);
    M.paint();
    to('[data-act="unblock"]');
    M.say(t('people.person.blocked_snack'), { undo: () => { setBlocked(id, false); M.paint(); } });
  });
  const unblock = (id) => {
    setBlocked(id, false);
    M.paint();
    to('[data-act="block"]');
    M.say(t('people.person.unblocked_snack'));
  };

  const leave = (id) => {
    const P = S.people;
    const r = W.get(id);
    const name = r.name;
    const gone = (said, how) => {
      const real = W.get(id);
      if (real.admins) real.admins = real.admins.filter((x) => x !== 'me' && x !== real.owner);
      if (how === 'delete') P.remove(real); else P.exit(real);
      M.put({ chat: null, inspector: false, who: null, shared: null, here: null, column: 'list' });
      M.front('main');
      M.say(t(said, { name }));
    };
    if (r.kind === 'channel') {
      if (r.owner === 'me') sure(t('people.leave.delete_title', { name }), t('people.leave.delete_body'), t('people.room.delete'), () => gone('people.leave.deleted', 'delete'));
      else sure(t('people.leave.channel_title', { name }), r.handle ? t('people.leave.channel_body', { link: P.link(r) }) : t('people.leave.closed_body'), t('people.room.unsubscribe'), () => gone('people.leave.unsubscribed'));
      return;
    }
    const heirs = r.members.filter((x) => x !== 'me');
    if (r.owner === 'me' && heirs.length) {
      const pick = heirs.map((x, i) => `<label class="mac-find-heir"><input type="radio" name="mac-find-heir" value="${esc(x)}"${i ? '' : ' checked'}><span class="t-body">${esc(W.get(x).name)}</span></label>`).join('');
      sure(t('people.leave.owner_title', { name }), t('people.leave.owner_body'), t('people.leave.owner_do'), (sheet) => {
        W.get(id).owner = sheet.querySelector('input:checked').value;
        gone('people.leave.left');
      }, `<div class="mac-find-heirs" role="radiogroup">${pick}</div>`);
      return;
    }
    sure(t('people.leave.group_title', { name }), t(heirs.length ? 'people.leave.group_body' : 'people.leave.alone_body'), t('people.leave.do'), () => gone('people.leave.left'));
  };

  const mount = (el) => {
    const view = el.querySelector('.mac-find-details');
    if (!view) return;
    view.scrollTop = places.get(view.dataset.view) ?? 0;
    view.addEventListener('scroll', () => places.set(view.dataset.view, view.scrollTop), { passive: true });

    const role = (e, hit) => { const v = what(); if (v.room) roleDo(hit.dataset.act, v.room.id, v.id); };
    K.on(el, {
      'mac-find-back': () => back(),
      member: (e, hit) => show(hit.dataset.id),
      group: (e, hit) => write(hit.dataset.id),
      shared: (e, hit) => { M.state.shared = { of: what().id, kind: hit.dataset.kind }; draw('[data-act="mac-find-back"]'); },
      jump: (e, hit) => {
        const { id } = what();
        if (M.narrow) M.state.inspector = false; // in one column the pane lies over the message
        M.openChat(id, { at: Number(hit.dataset.at) });
        if (M.narrow) F.write();
      },
      mute: () => mute(what().id),
      copy: () => copy(what().e),
      block: () => block(what().id),
      unblock: () => unblock(what().id),
      leave: () => leave(what().id),
      admin: role,
      remove: role,
    });

    // What a thumb does by holding, the right button does (and Shift-F10 with it).
    el.addEventListener('contextmenu', (e) => {
      const row = e.target.closest('[data-act="member"]');
      const v = what();
      if (!row || v.e?.kind !== 'group') return;
      e.preventDefault();
      const id = row.dataset.id;
      const r = row.getBoundingClientRect();
      const acts = roleActs(v.e, id);
      M.menu(e.clientX || e.clientY ? { x: e.clientX, y: e.clientY } : { x: r.left + 48, y: r.bottom }, [
        { label: t('people.person.write'), run: () => write(id) },
        { label: t('mac.find.details'), run: () => show(id) },
        acts.length ? '-' : null,
        ...acts.map((a) => ({ label: a.label, danger: a.danger, run: () => roleDo(a.act, v.e.id, id) })),
      ], { name: W.get(id).name });
    });

    // Esc goes one step back: out of a list, from a member to the group, then the pane closes.
    el.addEventListener('keydown', (e) => {
      const cancel = e.key === 'Escape' || (e.key === '.' && (e.metaKey || e.ctrlKey));
      if (!cancel || e.defaultPrevented) return;
      const v = what();
      if (!v.shared && !v.who && !M.can('toggle-details')) return;
      e.preventDefault();
      e.stopPropagation();
      if (v.shared || v.who) { back(); return; }
      M.run('toggle-details');
      // to its button, or in the narrowest window, where it has none, to the picture and the name
      const bar = M.node('main')?.querySelector('.mac-toolbar');
      const button = bar?.querySelector('[data-do="toggle-details"]');
      (button?.offsetWidth ? button : bar?.querySelector('[data-act="details"]'))?.focus({ preventScroll: true });
    });
  };

  M.part('inspector', { render, mount });
})();
