// What the frame shows. One press on each, and nothing is drawn that the page does not do.
(() => {
  const M = window.Sakina.mac;
  const scene = (id, key, why, def = {}) => M.scene(id, { by: 'frame', name: `mac.frame.scene.${key}`, why, ...def });
  const row = (id) => M.root.querySelector(`.mac-list [data-id="${id}"]`);

  scene('main', 'main', 'The list and the chat side by side.');
  scene('list-focus', 'list_focus', 'The list has the keyboard: the open chat wears the main colour.', { after: () => row(M.state.chat)?.focus({ preventScroll: true }) });
  scene('list-empty', 'list_empty', 'A new person: two lines and the one action.', { set: { empty: true, chat: null } });
  scene('offline', 'offline', 'No network: one line says how old the lists are.', { set: { offline: true } });
  scene('narrow', 'narrow', 'Under 640 wide there is one column: the list.', { set: { column: 'list' }, look: { w: 480 } });
  scene('narrow-chat', 'narrow_chat', 'One column with a chat open: Back stands where the sidebar button was.', { look: { w: 480 } });
  scene('row-menu', 'row_menu', 'What a thumb did by holding, the right button does.', { after: () => M.frame.rowMenu(row('ocha')) });
  scene('calls', 'calls', 'Who rang. A press opens the chat; only the button rings.', { set: { list: 'calls' } });
  scene('archive', 'archive', 'The chats put aside.', { set: { list: 'archive' } });
  scene('sidebar-hidden', 'sidebar_hidden', 'The chat alone; the button by the window’s three brings the list back.', { set: { sidebar: false } });
  scene('closed', 'closed', 'The window is closed; one button brings it back.', { after: () => M.close('main') });
})();
