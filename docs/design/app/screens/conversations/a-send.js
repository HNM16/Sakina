// Passing a message on, and looking at a photo.
// Employee A. See docs/design/reports/conversations-brief.md, section 2.
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const W = S.world;
  const V = S.conversations;
  const PREF = 'conversations-forward';

  // ?chat=…&m=… ; without them (or if the message is gone) mother's bread.
  const pointed = (params) => {
    const chat = params.chat || 'ocha';
    const m = Number(params.m ?? 8);
    const message = W.messages[chat]?.[m];
    return message?.from && !message.gone ? { chat, m, message } : { chat: 'ocha', m: 8, message: W.messages.ocha[8] };
  };

  /* ---- forward ----------------------------------------------------------- */
  // Saved first, then the chats as listed. Not the archive, no one I blocked, no channel, and no group where only
  // admins write: what is sent there would be refused.
  const targets = () => ['saved', ...W.chats.filter((x) => x.id !== 'saved' && !x.archived && W.get(x.id) && W.get(x.id).kind !== 'channel' && S.conversationsB.writable(x.id)).map((x) => x.id)];
  const chosen = () => targets().filter((id) => S.prefs[PREF]?.[id]);

  const actions = () => {
    const to = chosen();
    if (!to.length) return K.button({ label: S.t('conversations.choose_whom'), kind: 'filled', disabled: true });
    const names = to.map((id) => V.name({ t: S.t }, id)).join(', ');
    return `<p class="t-sub ink-2 one">${S.esc(S.t('conversations.to_names', { names }))}</p>${K.button({ label: S.t('kit.send'), kind: 'filled', act: 'send' })}`;
  };

  // A tick changes what the foot of the sheet says.
  document.addEventListener('sakina:pref', (e) => {
    if (e.detail.name !== PREF) return;
    const box = document.querySelector('#phone > .overlay[data-screen="conversations/forward"] .sheet-actions');
    if (box) box.innerHTML = actions();
  });

  // The same content as a message of mine. Where it first came from stays on it.
  const copyOf = (x) => {
    const out = { state: 'sent' };
    if (x.text) out.text = x.text;
    if (x.photo) out.photo = { ...x.photo, state: 'here' };
    if (x.voice) out.voice = { ...x.voice };
    if (x.file) out.file = { ...x.file, state: 'here' };
    const source = x.fwd ?? (x.from !== 'me' ? x.from : undefined);
    if (source) out.fwd = source;
    return out;
  };

  S.screen('conversations/forward', {
    dept: 'conversations',
    title: 'Forward',
    kind: 'sheet',
    over: 'conversations/chat?id=ocha',
    states: ['default', 'chosen'],
    why: 'Send a message on to someone, and only to them.',
    needs: 'Forwarding, with the source kept.',
    render(c) {
      const { message } = pointed(c.params);
      S.prefs[PREF] = c.state === 'chosen' ? { zarina: true } : {};
      const quote = K.quote({ author: V.name(c, message.from), ...V.preview(c, message) });
      const search = K.field({ kind: 'search', placeholder: c.t('conversations.to_whom') });
      const rows = targets().map((id) => {
        const e = W.get(id);
        return K.checkRow({
          name: PREF,
          value: id,
          lead: K.avatar(e, { size: 40 }),
          title: V.name(c, id),
          // a private photo to a group goes to this many people
          sub: e.kind === 'group' ? S.people.count(e.members.length, 'members') : undefined,
        });
      });
      const none = `<p class="conversations-nochat t-sub ink-2" role="status" hidden>${c.esc(c.t('conversations.no_such_chat'))}</p>`;
      return K.sheet({
        title: c.t('conversations.forward'),
        children: `<div class="conversations-fwd-top">${quote}${search}</div><div class="conversations-fwd-list">${rows.join('')}</div>${none}`,
        actions: actions(),
      });
    },
    mount(el, c) {
      el.addEventListener('input', (e) => {
        if (e.target.type !== 'search') return;
        const q = V.fold(e.target.value.trim());
        let any = false;
        for (const row of el.querySelectorAll('.conversations-fwd-list > .row')) {
          const id = row.querySelector('input').value;
          const hit = !q || V.fold(`${V.name(c, id)} ${W.get(id).handle ?? ''}`).includes(q);
          row.hidden = !hit;
          any ||= hit;
        }
        el.querySelector('.conversations-nochat').hidden = any;
      });
      K.on(el, {
        send() {
          const to = chosen();
          if (!to.length) return;
          const { message } = pointed(c.params);
          const copy = copyOf(message);
          // last first, so the list ends up in the order they were shown
          for (const id of [...to].reverse()) V.say(id, { ...copy });
          if (S.state.solo) c.go('conversations/chat?id=ocha'); else c.closeOverlay();
          V.snack({ text: to.length === 1 ? c.t('conversations.sent_one', { name: V.name(c, to[0]) }) : c.t('conversations.sent_many', { n: to.length }) });
        },
      });
    },
  });

  /* ---- viewer ------------------------------------------------------------ */
  S.screen('conversations/viewer', {
    dept: 'conversations',
    title: 'Photo',
    kind: 'full',
    states: ['default', 'loading', 'failed'],
    why: 'One photo, large, and nothing else; saved or sent on.',
    needs: 'Forwarding, for one of the two buttons.',
    render(c) {
      const { chat, m, message } = pointed(c.params);
      const photo = message.photo ?? W.messages.ocha[8].photo;
      // Shown alone, `loading` is a still picture. Visited by a person, the tile is tapped for them in mount.
      const state = c.state === 'loading' ? (S.state.solo ? 'loading' : 'away') : c.state === 'failed' ? 'failed' : 'here';
      const picture = K.photo({ art: photo.art, size: photo.size, w: photo.w, h: photo.h, alt: photo.alt, key: `p|${chat}-${m}`, state, act: 'zoom' });
      const header = K.header({
        back: true,
        title: V.name(c, message.from),
        subtitle: `${V.day(c, chat, m)}, ${message.time}`,
        actions: [{ icon: c.params.zoom ? 'fullscreen_exit' : 'zoom_in', label: c.t(c.params.zoom ? 'conversations.zoom_out' : 'conversations.zoom_in'), act: 'zoom' }],
      });
      const failed = `<p class="conversations-caption conversations-lost t-body" role="status">${c.esc(c.t('conversations.photo_failed'))}</p>`;
      const caption = message.text ? `<p class="conversations-caption conversations-words t-body">${c.esc(message.text)}</p>` : '';
      const buttons = K.button({ label: c.t('conversations.save'), act: 'save' }) +
        K.button({ label: c.t('conversations.forward'), go: `conversations/forward?chat=${chat}&m=${m}` });
      return K.page({
        header,
        children: `<div class="conversations-stage${c.params.zoom ? ' zoomed' : ''}" data-scroll-x>${picture}</div>`,
        foot: `<div class="conversations-viewer-foot">${failed}${caption}<div class="conversations-two">${buttons}</div></div>`,
      });
    },
    mount(el, c) {
      const stage = el.querySelector('.conversations-stage');
      const centre = () => {
        stage.scrollLeft = (stage.scrollWidth - stage.clientWidth) / 2;
        stage.scrollTop = (stage.scrollHeight - stage.clientHeight) / 2;
      };
      const zoomButton = () => el.querySelector('.hd [data-act="zoom"]');
      // What is offered follows the photo: nothing to save or enlarge until it is here.
      const follow = () => {
        const here = !!stage.querySelector('.photo.here');
        const lost = !!stage.querySelector('.photo.failed');
        const hide = (node, yes) => node?.classList.toggle('conversations-unseen', yes);
        hide(el.querySelector('.conversations-two'), !here);
        hide(zoomButton(), !here);
        el.querySelector('.conversations-lost').hidden = !lost;
        const words = el.querySelector('.conversations-words');
        if (words) words.hidden = lost;
      };
      new MutationObserver(follow).observe(stage, { childList: true });
      follow();
      if (c.params.zoom) centre();
      if (c.state === 'loading' && !S.state.solo) stage.querySelector('.photo.away')?.click();

      K.on(el, {
        zoom() {
          if (!stage.querySelector('.photo.here')) return;
          const on = !c.params.zoom;
          c.params.zoom = on;
          stage.classList.toggle('zoomed', on);
          const button = zoomButton();
          const focused = button === document.activeElement;
          button.outerHTML = K.iconButton({ icon: on ? 'fullscreen_exit' : 'zoom_in', label: c.t(on ? 'conversations.zoom_out' : 'conversations.zoom_in'), act: 'zoom' });
          if (focused) zoomButton().focus({ preventScroll: true });
          if (on) centre();
        },
        save() { V.snack({ text: c.t('conversations.photo_saved') }); },
      });
    },
  });
})();
