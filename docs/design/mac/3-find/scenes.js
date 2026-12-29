// The nine pictures of this package.
(() => {
  const M = window.Sakina.mac;
  const scene = (id, name, why, def) => M.scene(id, { by: 'find', name: `mac.find.scene.${name}`, why, ...def });
  // Beside them stands a chat with nothing unread: an unread one is marked read a moment after it opens,
  // and the list is drawn again in the middle of being measured.
  const beside = { chat: 'zarina' };
  // The popover is opened the way a person opens it, then words are typed into its field.
  const writeTo = (words) => () => {
    M.run('new-message');
    const field = M.shown()?.querySelector('input');
    if (!field || !words) return;
    field.value = words;
    field.dispatchEvent(new Event('input', { bubbles: true }));
  };

  scene('search', 'search', 'Typed on a Russian keyboard, «чо» finds the Tajik ҷ in names and messages.', { set: { ...beside, column: 'list', find: 'чо' } });
  scene('search-none', 'search_none', 'Nothing found: one title, one sentence and a way to someone new.', { set: { ...beside, column: 'list', find: 'самолёт' } });
  scene('find-in-chat', 'in_chat', 'Search inside one chat: the count, the two arrows and the marked words.', { set: { chat: 'oila', here: 'бобо', barFocus: true } });
  scene('person', 'person', 'Who this is, beside the chat.', { set: { chat: 'zarina', inspector: true } });
  scene('room', 'room', 'A group: its members and what can be done with it.', { set: { chat: 'oila', inspector: true } });
  scene('room-person', 'room_person', 'A member, reached from the group, with the way back.', { set: { chat: 'oila', inspector: true, who: 'madina' } });
  scene('new-message', 'new', 'Write to someone without leaving the chat you are in.', { set: beside, after: writeTo('') });
  scene('new-message-results', 'new_results', 'Somebody you know, and somebody you do not, by the exact @name.', { set: beside, after: writeTo('@farrukh') });
  scene('new-message-none', 'new_none', 'Nobody by that name: what to try instead.', { set: beside, after: writeTo('Раҷаб') });
})();
