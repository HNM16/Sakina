// What the other windows show. The people, devices and numbers are the prototype's samples.
(() => {
  const S = window.Sakina;
  const M = S.mac;
  const A = (M.aux = M.aux ?? {});
  const scene = (id, key, why, def) => M.scene(id, { by: 'windows', name: `mac.win.s.${key}`, why, ...def });

  const signIn = (id, key, why, more, set) => scene(id, key, why, { main: false, set, after: () => A.signIn(more()) });
  const code = (more = {}) => ({ step: 'code', sent: 'nekruz@example.com', until: Date.now() + 47000, ...more });
  signIn('sign-in', 'sign_in', 'Before there is a chat: one address, one button.', () => ({}));
  signIn('sign-in-code', 'sign_in_code', 'Six figures that check themselves.', () => code());
  signIn('sign-in-wrong', 'sign_in_wrong', 'A wrong code is said under the field, and the figures wait to be typed over.', () => code({ code: '000000', codeFault: 'wrong' }));
  signIn('sign-in-offline', 'sign_in_offline', 'No network: one line, and the button waits.', () => ({ value: 'nekruz@example.com', waiting: true }), { offline: true });

  const call = (id, key, why, state, more = {}) => scene(id, key, why, { after: () => A.call('ocha', state, { hold: true, ...more }) });
  call('call-incoming', 'incoming', 'Somebody rings: a card at the side, and the keys stay in the chat.', 'incoming');
  call('call-calling', 'calling', 'A window of its own while it rings there.', 'calling');
  call('call', 'call', 'Talking: the time, the megabytes, their clock and three keys.', 'talking');
  call('call-weak', 'weak', 'Weak connection: said in words, with the way to a voice message.', 'weak');
  scene('call-night', 'night', 'It is night there: it asks before it rings.', { set: { chat: 'bobo' }, now: '21:20', after: () => A.ring('bobo') });

  // Nobody is chosen behind settings: the window is as high as its pane, so a post would lie now here,
  // now there, in the shadow of its foot, which the check reads as too faint.
  const settings = (id, key, pane, why, more) => scene(id, key, why, { set: { chat: null }, after: () => { A.settings(pane); more?.(); } });
  // Look is the shortest pane, and the list's own words would fall in that shadow: it stands clear of them.
  const aside = () => { const n = M.node('settings'); M.place('settings', { x: n.offsetLeft + 150, y: n.offsetTop, w: n.offsetWidth, h: n.offsetHeight }); };
  settings('settings', 'look', 'look', 'Theme, language and text size, seen on two real messages.', aside);
  settings('settings-profile', 'profile', 'profile', 'Who you are; only the name has a Save.');
  settings('settings-notifications', 'notifications', 'notifications', 'What may make a sound.');
  settings('settings-privacy', 'privacy', 'privacy', 'Who sees what.');
  settings('settings-data', 'data', 'data', 'What the month has cost, and what is stored on this Mac.');
  settings('settings-devices', 'devices', 'devices', 'Where you are signed in, this Mac first.');
  // Nobody chosen behind this one: with large letters a post would peek from under the dimmed window.
  scene('sign-out', 'sign_out', 'What goes and what stays; Cancel first, Sign out last.', { set: { chat: null }, after: () => A.signOut() });
  scene('about', 'about', 'The mark, the version and what the name means.', { after: () => A.about() });
})();
