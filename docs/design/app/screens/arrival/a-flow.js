// What the sign-in pages remember, and the moves they share. Owned by the manager of Arrival.
(() => {
  const S = window.Sakina;
  const parse = (ref) => { const [id, q = ''] = ref.split('?'); return { id, params: Object.fromEntries(new URLSearchParams(q)) }; };
  S.arrival = {
    email: '',      // as typed
    sentTo: '',     // the address the last code went to
    until: 0,       // when another code may be asked for, in ms
    inviter: null,  // id of the person whose invite was used
    started: null,  // chats a new person has written in so far; null for everybody else
    ask: false,     // true from signing in until arrival/notifications has asked its one question
    /** The prototype's stand-in for "this address already has an account". */
    known() { return this.email.trim().toLowerCase() === 'nekruz@example.com'; },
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
    /** The sample world already holds a talk with everyone. A new person has not said a word yet. */
    begin(world) {
      this.started = [];
      this.ask = true;
      const id = this.inviter;
      if (!id) return;
      const at = world.chats.findIndex((x) => x.id === id);
      this.kept ??= { id, at, chat: world.chats[at], messages: world.messages[id] };
      if (at >= 0) world.chats.splice(at, 1);
      world.messages[id] = [];
    },
    /** Someone who was here before: the sample world as it was. */
    comeBack(world) {
      this.started = null;
      this.inviter = null;
      this.ask = true;
      const { id, at, chat, messages } = this.kept ?? {};
      this.kept = null;
      if (!chat || world.chats.some((x) => x.id === id)) return;
      world.chats.splice(at, 0, chat);
      world.messages[id] = messages;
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

  // The keyboard arrives after the page does, and takes its height away.
  const keepShown = () => {
    const page = document.querySelector('#phone > .page:not(.leaving)[data-screen^="arrival/"]');
    if (page?.querySelector('.field')?.contains(document.activeElement)) S.arrival.keep(page);
  };
  addEventListener('resize', keepShown);
  document.addEventListener('focusin', keepShown);
})();
