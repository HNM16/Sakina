// The chat list and the archive: one row, drawn the same in both.
// Employee A. See docs/design/reports/conversations-brief.md, section 2.
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const W = S.world;
  const V = S.conversations;
  // What A's files share among themselves. `pick` is what the row menu asks the list to choose.
  const A = (S.conversationsA = { pick: null });

  const TICKS = { sending: ['schedule', 'kit.tick.sending'], sent: ['check', 'kit.tick.sent'], read: ['done_all', 'kit.tick.read'] };

  // The message a row repeats; the row's own summary for a chat whose messages are not here.
  const lastOf = (chat) => {
    const list = W.messages[chat.id] ?? [];
    for (let i = list.length - 1; i >= 0; i--) if (list[i].from && !list[i].gone) return list[i];
    const l = chat.last ?? {};
    return { from: l.from, text: l.text, state: l.state, voice: l.voice != null ? { seconds: l.voice } : undefined, photo: l.photo || undefined, file: l.file ? { name: '' } : undefined };
  };

  A.author = (c, from) => (from === 'me' ? c.t('conversations.you') : String(W.get(from)?.name ?? '').split(/[\s,]+/)[0]);

  const chatRow = (c, chat, { swipe, picked } = {}) => {
    const e = W.get(chat.id);
    const x = lastOf(chat);
    const mine = x.from === 'me';
    const failed = mine && x.state === 'failed';
    // A message that did not go comes first: beside «Черновик» its red mark would accuse the draft.
    // A recording that was walked away from is a draft too.
    const kept = failed ? undefined : V.recording(chat.id);
    const line = V.preview(c, kept ? { voice: { seconds: kept } } : x);
    const draft = failed ? '' : kept ? line.text : String(chat.draft ?? '').trim();
    const room = e.kind === 'group' || e.kind === 'channel';
    let html = K.row({
      lead: picked ? `<span class="av conversations-picked${room ? ' room' : ''}" style="--av:52px" aria-hidden="true">${K.icon('check')}</span>` : K.avatar(e),
      title: V.name(c, chat.id),
      meta: K.when(chat.time),
      pre: failed ? { icon: 'error', tone: 'loss' } : (kept || !draft) && line.icon ? { icon: line.icon } : undefined,
      who: draft ? c.t('conversations.draft') : e.kind === 'group' && x.from ? A.author(c, x.from) : undefined,
      sub: draft || line.text || '\u00a0',
      trail: K.badge(chat.unread, { muted: chat.muted }),
      unread: chat.unread > 0,
      muted: chat.muted,
      pinned: chat.pinned && !chat.archived, // the archive has no top to be pinned to
      go: `conversations/chat?id=${chat.id}`,
      swipe,
    });
    // a draft is not sent, so a tick beside it would be about something else
    const tick = mine && !draft && chat.id !== 'saved' && TICKS[x.state];
    if (tick) html = html.replace('<span class="row-meta t-num">', `<span class="row-meta t-num conversations-when">${K.icon(tick[0], { size: 16, label: c.t(tick[1]) })}`);
    return html;
  };

  const idOf = (row) => new URLSearchParams(row.dataset.go.split('?')[1]).get('id');

  // Closing a sheet or coming back draws the page again, so the place in it is kept with the page.
  const keepPlace = (el, c) => {
    const body = el.querySelector('.body');
    body.scrollTop = c.params.top ?? 0;
    body.addEventListener('scroll', () => { c.params.top = body.scrollTop; }, { passive: true });
  };

  // A change made while the list is in front (a swipe, an undo, a tick) shows at once.
  // Under a sheet or a dialog there is nothing to do: closing it draws the list again.
  document.addEventListener('conversations:changed', () => {
    const page = document.querySelector('#phone > .page:not(.leaving)');
    if (document.querySelector('#phone > .overlay')) return;
    if (['conversations/list', 'conversations/archive'].includes(page?.dataset.screen)) S.paint('none');
  });

  const archive = (c, ids) => {
    for (const id of ids) V.setChat(id, { archived: true });
    V.snack({ text: c.t('conversations.archived'), undo: () => ids.forEach((id) => V.setChat(id, { archived: false })) });
  };

  /* ---- list -------------------------------------------------------------- */
  const picking = (c) => c.params.picked ?? (c.state === 'selecting' ? new Set(['mahalla', 'umed']) : null);
  const endPicking = (c) => { delete c.params.picked; delete c.params.state; };

  S.screen('conversations/list', {
    dept: 'conversations',
    title: 'Chats',
    tab: 'chats',
    states: ['default', 'loading', 'empty', 'offline', 'swiped', 'selecting'],
    why: 'See who needs you, and answer them first.',
    needs: 'Pin and archive on the server; last message, unread count and read ticks kept current.',
    render(c) {
      if (A.pick) { c.params.picked = new Set([A.pick]); A.pick = null; }
      const picked = c.state === 'loading' ? null : picking(c);
      let header = K.header({
        title: c.t('kit.tab.chats'),
        large: true,
        actions: [
          { icon: 'search', label: c.t('kit.search'), go: 'conversations/search' },
          { icon: 'edit_square', only: 'ios', label: c.t('conversations.new_chat'), go: 'people/new-chat' },
        ],
      });
      const fab = K.fab({ label: c.t('conversations.new_chat'), go: 'people/new-chat' });
      if (c.state === 'loading') return K.page({ header, children: K.skeleton({ rows: 8 }), fab });

      if (picked) {
        // t-row, not t-title: beside three buttons «Интихобшуда:» splits in the middle at large text.
        header = `<header class="hd conversations-pick">${K.iconButton({ icon: 'close', label: c.t('kit.cancel'), act: 'pick-end' })}<div class="hd-title"><h1 class="t-row">${c.esc(c.t('conversations.picked', { n: picked.size }))}</h1></div><div class="hd-actions">${K.iconButton({ icon: 'mark_chat_read', label: c.t('conversations.mark_read'), act: 'pick-read' })}${K.iconButton({ icon: 'archive', label: c.t('conversations.to_archive'), act: 'pick-archive' })}</div></header>`;
      }
      if (c.state === 'offline') header += K.banner();

      const chats = c.state === 'empty' ? [] : W.chats.filter((x) => !x.archived && W.get(x.id));
      chats.sort((a, b) => !!b.pinned - !!a.pinned);
      const rows = chats.map((chat) => {
        if (picked) {
          const row = chatRow(c, chat, { picked: picked.has(chat.id) });
          return row.replace('<a class="', `<a role="checkbox" aria-checked="${picked.has(chat.id)}" data-pick="${c.esc(chat.id)}" class="`);
        }
        return chatRow(c, chat, {
          swipe: { icon: 'archive', label: c.t('conversations.to_archive'), act: 'archive', id: chat.id, open: c.state === 'swiped' && chat.id === 'mahalla' },
        });
      });
      // While choosing, the archive line stays but cannot be opened, so no row moves under the finger.
      const archived = W.chats.some((x) => x.archived);
      const line = archived
        ? `<div class="conversations-archive">${K.row({ leadIcon: 'archive', title: c.t('conversations.archive'), ...(picked ? { disabled: true } : { go: 'conversations/archive' }) })}</div>`
        : '';
      if (!chats.length) {
        const words = archived ? 'all_archived' : 'list_empty';
        // One button for one action: here it is in the middle, so the round one is not drawn.
        return K.page({ header, children: line + K.empty({ title: c.t(`conversations.${words}_title`), body: c.t(`conversations.${words}_body`), action: { label: c.t('conversations.new_chat'), kind: 'filled', go: 'people/new-chat' } }) });
      }
      return K.page({ header, children: line + rows.join(''), fab: picked ? '' : fab });
    },
    mount(el, c) {
      if (c.state === 'loading') {
        // Nothing has come yet, so nothing can be unread. The bar counts the sample chats.
        const tab = document.querySelector('#phone > .tabbar [data-tab=chats]');
        tab?.querySelector('.badge')?.remove();
        tab?.removeAttribute('aria-label');
        return;
      }
      const picked = picking(c);
      // The room the round button had stays, or the end of the list would jump.
      if (picked) el.querySelector('.body').classList.add('has-fab');
      keepPlace(el, c);

      const redraw = (focus) => {
        S.paint('none');
        if (focus) document.querySelector(`#phone > .page:not(.leaving) [data-pick="${focus}"]`)?.focus({ preventScroll: true });
      };
      const toggle = (id) => {
        const next = new Set(picked);
        if (!next.delete(id)) next.add(id);
        if (next.size) c.params.picked = next; else endPicking(c);
        redraw(id);
      };

      V.hold(el, '.row.chat', (row) => (picked ? toggle(idOf(row)) : c.go(`conversations/row-menu?id=${idOf(row)}`)));

      if (picked) {
        // Back and Escape end the choice before they leave the page (runtime.js sends 'leaving').
        el.addEventListener('leaving', (e) => { e.preventDefault(); endPicking(c); redraw(); });
        // Before the click reaches the link: a tap chooses, it does not open.
        el.addEventListener('click', (e) => {
          const row = e.target.closest('[data-pick]');
          if (!row) return;
          e.preventDefault();
          e.stopPropagation();
          toggle(row.dataset.pick);
        });
        el.addEventListener('keydown', (e) => {
          if (e.key === ' ' && e.target.matches('[data-pick]')) { e.preventDefault(); e.target.click(); }
        });
      }

      K.on(el, {
        archive(e, hit) { archive(c, [hit.dataset.id]); },
        'pick-end'() { endPicking(c); redraw(); },
        'pick-read'() {
          endPicking(c);
          for (const id of picked) V.setChat(id, { unread: 0 });
          redraw();
        },
        'pick-archive'() {
          endPicking(c);
          archive(c, [...picked]);
        },
      });
    },
  });

  /* ---- archive ----------------------------------------------------------- */
  S.screen('conversations/archive', {
    dept: 'conversations',
    title: 'Archive',
    states: ['default', 'empty'],
    why: 'Chats put aside, and the way to bring one back.',
    needs: 'Archive on the server.',
    render(c) {
      const header = K.header({ back: true, title: c.t('conversations.archive') });
      const chats = c.state === 'empty' ? [] : W.chats.filter((x) => x.archived && W.get(x.id));
      const children = chats.length
        ? K.section({
          children: chats.map((chat) => chatRow(c, chat, { swipe: { icon: 'unarchive', label: c.t('conversations.from_archive'), act: 'unarchive', id: chat.id } })),
          foot: c.esc(c.t('conversations.archive_foot')),
        })
        : K.empty({ title: c.t('conversations.archive_empty_title'), body: c.t('conversations.archive_empty_body'), action: { label: c.t('conversations.to_chats'), back: true } });
      return K.page({ header, children });
    },
    mount(el, c) {
      keepPlace(el, c);
      V.hold(el, '.row.chat', (row) => c.go(`conversations/row-menu?id=${idOf(row)}`));
      K.on(el, {
        unarchive(e, hit) {
          const id = hit.dataset.id;
          V.setChat(id, { archived: false });
          V.snack({ text: c.t('conversations.unarchived'), undo: () => V.setChat(id, { archived: true }) });
        },
      });
    },
  });
})();
