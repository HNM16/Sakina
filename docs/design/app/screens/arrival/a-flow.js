// What the sign-in pages remember, and the moves they share. Owned by the manager of Arrival.
(() => {
  const S = window.Sakina;
  const parse = (ref) => { const [id, q = ''] = ref.split('?'); return { id, params: Object.fromEntries(new URLSearchParams(q)) }; };
  // Theme and text size belong to the phone. Every other choice belongs to the account.
  const OF_THE_PHONE = ['theme', 'size'];
  // A code has no O, I, L, 0 or 1. Made from the name, so the person knows it as theirs.
  const inviteFor = (name) => {
    const letters = S.people.latin(name).toUpperCase().replace(/[^ABCDEFGHJKMNPQRSTUVWXYZ23456789]/g, '').slice(0, 6);
    const code = `${letters}5KW7MR2X`.slice(0, 8);
    return { code, link: `+${code.slice(0, 6).toLowerCase()}${code.slice(6)}`, left: 5 };
  };

  const copy = (room) => ({ ...room, members: room.members?.slice(), admins: room.admins?.slice() });
  const snapshot = (world) => ({
    me: { ...world.people.me },
    chats: world.chats.map((x) => ({ ...x })),
    messages: { ...world.messages },
    // by name, not by looping: some rooms are there but hidden until joined
    rooms: Object.getOwnPropertyNames(world.rooms).map((id) => ({ id, room: world.rooms[id], shown: Object.prototype.propertyIsEnumerable.call(world.rooms, id), was: copy(world.rooms[id]) })),
    devices: world.devices.slice(),
    usage: { ...world.usage },
    calls: S.people.calls.slice(),
    prefs: { ...S.prefs },
  });

  /** Half-written things and other tabs' pages belong to whoever just left. */
  const forget = () => {
    for (const id of [...Object.keys(S.world.people), ...Object.getOwnPropertyNames(S.world.rooms)]) {
      const view = S.conversationsB?.view(id);
      for (const key of Object.keys(view ?? {})) delete view[key];
    }
    for (const tab of Object.keys(S.state.stacks)) if (tab !== S.state.tab) delete S.state.stacks[tab];
  };

  const restore = (world) => {
    const kept = S.arrival.kept;
    if (!kept) return;
    S.arrival.kept = null;
    S.arrival.sample = null;

    const me = world.people.me;
    for (const key of Object.keys(me)) delete me[key];
    Object.assign(me, kept.me);
    world.chats.splice(0, world.chats.length, ...kept.chats);
    for (const id of Object.keys(world.messages)) delete world.messages[id];
    Object.assign(world.messages, kept.messages);
    // rooms the new person made go; the others are as they were
    for (const id of Object.getOwnPropertyNames(world.rooms)) if (!kept.rooms.some((r) => r.id === id)) delete world.rooms[id];
    for (const { id, room, shown, was } of kept.rooms) {
      for (const key of Object.keys(room)) if (!(key in was)) delete room[key];
      Object.assign(room, was);
      Object.defineProperty(world.rooms, id, { value: room, enumerable: shown, configurable: true });
    }
    world.devices.splice(0, world.devices.length, ...kept.devices);
    Object.assign(world.usage, kept.usage);
    S.people.calls.splice(0, S.people.calls.length, ...kept.calls);
    const phone = OF_THE_PHONE.filter((key) => S.prefs[key] !== undefined).map((key) => [key, S.prefs[key]]);
    for (const key of Object.keys(S.prefs)) delete S.prefs[key];
    Object.assign(S.prefs, kept.prefs, Object.fromEntries(phone));
    delete world.invite;
    forget();
  };

  S.arrival = {
    email: '',      // as typed
    sentTo: '',     // the address the last code went to
    until: 0,       // when another code may be asked for, in ms
    inviter: null,  // id of the person whose invite was used
    started: null,  // [] for a new person, null for everybody else
    kept: null,     // the sample world, put aside while the person is new
    ask: false,     // true from signing in until arrival/notifications has asked its one question
    deleted: '',    // the address whose account was deleted here: signing in with it again starts from nothing
    /** The prototype's stand-in for "this address already has an account". */
    known() {
      const email = this.email.trim().toLowerCase();
      return email === 'nekruz@example.com' && email !== this.deleted;
    },
    /** Go forward, and take the page we are leaving out of the way back. */
    swap(c, ref) {
      const stack = S.state.stacks[S.state.tab];
      if (stack?.length > 1) stack.pop();
      c.go(ref);
    },
    /** Leave sign-in, or enter it: the stack under `tab` becomes exactly these pages. */
    land(tab, ...refs) {
      S.state.stacks.arrival = undefined;
      S.state.stacks[tab] = refs.map(parse);
      S.state.tab = null; // otherwise selectTab clears what was just set
      S.selectTab(tab);
    },
    /**
     * Someone new. Everything in the sample world is Некруз's, so it is put aside and
     * they get a Sakina of their own with nothing in it: no talks, calls, groups,
     * link, megabytes or other devices. comeBack() brings all of it back.
     */
    begin(world, { name = '', photo = '' } = {}) {
      restore(world); // whoever was new on this phone before is forgotten
      const kept = (this.kept = snapshot(world));
      this.started = []; // an empty list says: this person is new (kit.tabbar asks)
      this.ask = true;
      /** For the two sample bubbles of you/appearance, which are not anybody's chat. */
      this.sample = kept.messages.ocha;

      const me = world.people.me;
      for (const key of ['handle', 'bio', 'phone', 'photo']) delete me[key];
      me.name = name;
      if (photo) me.photo = photo;

      world.chats.length = 0;
      for (const id of Object.keys(world.messages)) {
        // what a channel posted is public; every other talk was his
        if (world.rooms[id]?.kind === 'channel') world.messages[id] = world.messages[id].filter((m) => m.unread === undefined);
        else delete world.messages[id];
      }
      if (this.inviter) world.messages[this.inviter] = [];
      for (const id of Object.getOwnPropertyNames(world.rooms)) {
        const room = world.rooms[id];
        if (room.members?.includes('me')) room.members = room.members.filter((x) => x !== 'me');
        if (room.admins?.includes('me')) room.admins = room.admins.filter((x) => x !== 'me');
        if (room.owner === 'me') room.owner = null;
        if (room.joined) { room.joined = false; if (room.subscribers) room.subscribers -= 1; }
      }

      world.devices.splice(0, world.devices.length, ...world.devices.filter((d) => d.current));
      for (const key of Object.keys(world.usage)) if (key !== 'limit') world.usage[key] = 0;
      S.people.calls.length = 0;
      for (const key of Object.keys(S.prefs)) if (!OF_THE_PHONE.includes(key)) delete S.prefs[key];
      world.invite = inviteFor(name);
      forget();
    },
    /** Someone who was here before: the sample world as it was. */
    comeBack(world) {
      this.started = null;
      this.deleted = '';
      this.inviter = null;
      this.ask = true;
      restore(world);
    },
    /** With the keyboard up a small phone has 300px left. The field and the line under it stay in sight. */
    keep(el) {
      const body = el.querySelector('.body');
      const field = el.querySelector('.field');
      if (!body || !field) return;
      const under = field.getBoundingClientRect().bottom + 8 - body.getBoundingClientRect().bottom;
      if (under > 0) body.scrollTop += under;
    },
    /** Change the line under the field without redrawing the field: the keyboard stays up. */
    note(el, { error = '', text = '', busy = false }) {
      const field = el.querySelector('.field');
      const line = field.querySelector('.field-error, .field-hint');
      field.classList.toggle('error', !!error);
      line.className = `${error ? 'field-error' : 'field-hint'} t-sub${busy ? ' pending' : ''}`;
      line.setAttribute('role', error ? 'alert' : 'status');
      line.textContent = error || text;
      const input = field.querySelector('input');
      if (error) { input.setAttribute('aria-invalid', 'true'); input.focus({ preventScroll: true }); } else input.removeAttribute('aria-invalid');
      this.keep(el);
    },
  };

  // A new person's Чаты is arrival/first-list until there is a chat to list.
  Object.defineProperty(S.TAB_ROOTS, 'chats', {
    enumerable: true,
    configurable: true,
    get: () => (S.arrival.started && !S.world.chats.length ? 'arrival/first-list' : 'conversations/list'),
  });

  /** Once there is a chat, the first list under the person's feet becomes the real one. */
  const settle = () => {
    const A = S.arrival;
    const stack = S.state.stacks.chats;
    if (!A.started || !S.world.chats.length || stack?.[0].id !== 'arrival/first-list') return;
    stack[0] = { id: 'conversations/list', params: {} };
    // Whoever invited them stays in the list, also when the first chat is with someone else.
    if (A.inviter && !S.world.chats.some((x) => x.id === A.inviter)) {
      S.world.chats.push({ id: A.inviter, last: { from: null, get text() { return S.t('arrival.first.inviter'); } }, time: S.world.now, unread: 0 });
    }
    // if it is in front right now, draw what is really there
    if (S.state.tab === 'chats' && stack.length === 1 && !S.state.solo && !S.state.overlay) queueMicrotask(() => S.paint('none'));
  };
  document.addEventListener('conversations:changed', settle);
  document.addEventListener('painted', settle);

  // The gallery beside the phone shows the sample world, so a walk as a new person ends there.
  const sampleAgain = () => {
    if (!S.arrival.kept) return;
    S.arrival.comeBack(S.world);
    for (const tab of Object.keys(S.state.stacks)) delete S.state.stacks[tab];
  };
  addEventListener('hashchange', sampleAgain);
  document.addEventListener('click', (e) => { if (e.target.closest?.('#gallery [data-ref]')) sampleAgain(); }, true);

  // The keyboard arrives after the page does, and takes its height away.
  const keepShown = () => {
    const page = document.querySelector('#phone > .page:not(.leaving)[data-screen^="arrival/"]');
    if (page?.querySelector('.field')?.contains(document.activeElement)) S.arrival.keep(page);
  };
  addEventListener('resize', keepShown);
  document.addEventListener('focusin', keepShown);
})();
