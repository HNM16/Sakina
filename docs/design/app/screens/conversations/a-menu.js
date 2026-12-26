// What can be done to a chat without opening it, and the one of those that asks first.
// Employee A. See docs/design/reports/conversations-brief.md, section 2.
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const W = S.world;
  const V = S.conversations;

  // A sheet shown on its own (the gallery) has no page to close back to, so it goes to the list.
  const done = (c) => (S.state.solo ? c.go('conversations/list') : c.closeOverlay());

  S.screen('conversations/row-menu', {
    dept: 'conversations',
    title: 'Chat menu',
    kind: 'sheet',
    over: 'conversations/list',
    why: 'Pin, mute or put a chat away without opening it.',
    needs: 'Pin and archive on the server, and a way to set mute: the column is there, the request is not.',
    render(c) {
      const id = c.params.id || 'ocha';
      const chat = V.chat(id);
      const e = W.get(id);
      const rows = [];
      const add = (icon, key, more) => rows.push(K.row({ leadIcon: icon, title: c.t(`conversations.${key}`), ...more }));
      if (chat) {
        // Pinning is about the list; an archived chat is not in it.
        if (!chat.archived) add(chat.pinned ? 'keep_off' : 'keep', chat.pinned ? 'unpin' : 'pin', { act: 'pin' });
        if (e.kind !== 'saved') add(chat.muted ? 'notifications' : 'notifications_off', chat.muted ? 'unmute' : 'mute', { act: 'mute' });
        if (chat.unread > 0) add('mark_chat_read', 'mark_read', { act: 'read' });
        // The swipe's own «Вернуть» says too little here: this sheet also opens from the person's page.
        if (chat.archived) rows.push(K.row({ leadIcon: 'unarchive', title: c.t('people.from_archive'), act: 'move' })); else add('archive', 'to_archive', { act: 'move' });
        // Choosing happens in the list; an archived chat is not in it.
        if (!chat.archived) add('select_all', 'pick_more', { act: 'pick' });
        if (e.kind === 'person') add('delete', 'delete_chat', { go: `conversations/delete-chat?id=${id}`, danger: true });
        else if (e.kind === 'group') add('logout', 'leave_group', { go: `people/leave?id=${id}&state=group`, danger: true });
        // A channel of my own cannot be left, only deleted for everyone, so the row says that.
        else if (e.kind === 'channel') rows.push(K.row({ leadIcon: e.owner === 'me' ? 'delete' : 'logout', title: c.t(e.owner === 'me' ? 'people.room.delete' : 'conversations.leave_channel'), go: `people/leave?id=${id}&state=channel`, danger: true }));
      }
      return K.sheet({ title: V.name(c, id), children: rows });
    },
    mount(el, c) {
      const id = c.params.id || 'ocha';
      const change = (patch) => { V.setChat(id, patch); done(c); };
      K.on(el, {
        pin() { change({ pinned: !V.chat(id).pinned }); },
        mute() { change({ muted: !V.chat(id).muted }); },
        read() { change({ unread: 0 }); },
        move() {
          const was = !!V.chat(id).archived;
          change({ archived: !was });
          V.snack({ text: c.t(was ? 'conversations.unarchived' : 'conversations.archived'), undo: () => V.setChat(id, { archived: was }) });
        },
        pick() {
          S.conversationsA.pick = id;
          // Choosing happens in the list, so from the page of a person or a room we go there.
          if (document.querySelector('#phone > .page:not(.leaving)')?.dataset.screen === 'conversations/list') { done(c); return; }
          S.state.stacks.chats = undefined;
          c.tab('chats');
        },
      });
    },
  });

  S.screen('conversations/delete-chat', {
    dept: 'conversations',
    title: 'Delete chat',
    kind: 'dialog',
    over: 'conversations/list',
    why: 'Say what is lost, where, and what the other person keeps.',
    needs: 'Deleting a chat for one side.',
    render(c) {
      const id = c.params.id || 'shahlo';
      return K.dialog({
        title: c.t('conversations.delete_chat_q'),
        body: c.t('conversations.delete_chat_body', { name: V.name(c, id) }),
        actions: [
          K.button({ label: c.t('conversations.delete_chat'), kind: 'danger', act: 'delete' }),
          K.button({ label: c.t('kit.cancel'), close: true }),
        ],
      });
    },
    mount(el, c) {
      const id = c.params.id || 'shahlo';
      K.on(el, {
        delete() {
          if (V.chat(id)) {
            W.messages[id] = [];
            V.setChat(id, { removed: true });
          }
          done(c);
          V.snack({ text: c.t('conversations.chat_deleted') });
        },
      });
    },
  });
})();
