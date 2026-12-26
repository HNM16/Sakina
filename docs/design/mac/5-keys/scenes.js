// What the keyboard package shows: the bar, the tooltip, the notice, the list of shortcuts, the ring.
(() => {
  const S = window.Sakina;
  const M = S.mac;
  const scene = (id, key, why, def = {}) => M.scene(id, { by: 'keys', name: `mac.keys.s.${key}`, why, ...def });
  const inBar = (sel) => M.root.querySelector(`.mac-window[data-window="main"] .mac-toolbar ${sel}`);
  const sister = { from: 'zarina', text: 'Бегоҳ занг мезанӣ? Бобо мепурсад' };

  scene('menu-bar', 'menu', 'The menu bar with File open: every command, with its keys.', { after: () => M.bar.show('file') });
  scene('menu-off', 'menu_off', 'No chat is chosen: the Message menu is there, and all of it is dimmed.', { set: { chat: null }, after: () => M.bar.show('message') });
  scene('tooltip', 'tooltip', 'The pointer has rested on a button: its name and its keys.', { after: () => M.tips.show(inBar('[data-do="toggle-details"]')) });
  scene('notice', 'notice', 'A message from somebody else while this chat is open.', { after: () => M.notice.arrive('zarina', sister, { stay: true }) });
  scene('notice-reply', 'notice_reply', 'Answered from the notice, without leaving the chat.', {
    after: () => {
      M.notice.arrive('zarina', sister, { stay: true });
      const field = M.notice.reply();
      if (field) field.value = 'Ҳа, соати 8';
    },
  });
  scene('shortcuts', 'shortcuts', 'All the shortcuts in one card, made from the commands themselves.', { after: () => M.run('shortcuts') });
  scene('keyboard', 'keyboard', 'The keys are on a button of the chat’s bar; the ring says where.', {
    after: () => {
      inBar('[data-do="find-here"]')?.focus({ preventScroll: true, focusVisible: true });
      M.tips.hide();
    },
  });
})();
