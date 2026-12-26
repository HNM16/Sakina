// The chat's scenes. What is in a field or chosen there is the prototype's sample.
(() => {
  const S = window.Sakina;
  const { world: W } = S;
  const M = S.mac;
  const C = (M.chat = M.chat ?? {});

  const scene = (id, name, why, def) => M.scene(id, { by: 'chat', name: `mac.chat.s.${name}`, why, ...def });
  const field = (chat, patch) => { Object.assign(C.view(chat), patch); C.fill(); C.focusField(); };
  /** After the page's letters are in, so that what stands beside a bubble stands where it will. */
  const settled = (fn) => {
    const { state } = M;
    const run = () => { if (M.state === state) fn(); };
    if (document.fonts.status === 'loaded') run(); else document.fonts.ready.then(run);
  };
  const beside = (n) => {
    const r = M.node('main').querySelector(`.msg[data-msg="${M.state.chat}-${n}"] .bubble`).getBoundingClientRect();
    return { x: Math.round(r.left + Math.min(150, r.width / 2)), y: Math.round(r.top + r.height / 2) };
  };
  // A real picture and a real file, made on the spot, so that they go the way chosen ones do.
  // Made at once: a scene is whole when it is drawn, not a moment later.
  const samples = () => {
    const tone = (name) => getComputedStyle(M.root).getPropertyValue(name).trim();
    const c = document.createElement('canvas');
    c.width = 1600;
    c.height = 1200;
    const g = c.getContext('2d');
    const disc = (x, y, r, name) => { g.fillStyle = tone(name); g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
    g.fillStyle = tone('--pic-1');
    g.fillRect(0, 0, c.width, c.height);
    disc(700, 640, 460, '--pic-3');
    disc(700, 640, 300, '--pic-4');
    disc(700, 640, 60, '--pic-7');
    disc(1280, 320, 260, '--pic-5');
    const bytes = Uint8Array.from(atob(c.toDataURL('image/png').split(',')[1]), (ch) => ch.charCodeAt(0));
    return [
      new File([bytes], 'нон.png', { type: 'image/png' }),
      new File([new Uint8Array(180 * 1024)], 'рӯйхат_бозор.pdf', { type: 'application/pdf' }),
    ];
  };

  scene('chat', 'chat', 'A chat with a person, opened at what is new.', { set: { chat: 'ocha' } });
  scene('chat-group', 'group', 'A group: names, pictures, a quote, a message that did not go.', { set: { chat: 'oila' } });
  scene('writing', 'writing', 'Three lines in the field; Send has taken the place of the microphone.', {
    set: { chat: 'ocha' },
    after: () => field('ocha', { draft: 'Оча, салом. Ман имрӯз дер меоям.\nПулро пагоҳ мефиристам,\nба бобо ҳам гӯед.' }),
  });
  scene('message-menu', 'menu', 'The right button on a message: the phone’s order, at the pointer.', {
    set: { chat: 'oila' },
    after: () => settled(() => C.menu(9, beside(9))),
  });
  scene('reply', 'reply', 'An answer: the message stands above the words, in the same glass.', {
    set: { chat: 'oila' },
    after: () => field('oila', { reply: 2, draft: 'Мо ҳам меоем' }),
  });
  scene('edit', 'edit', 'My message back in the field to be changed.', {
    set: { chat: 'ocha' },
    after: () => C.edit(4),
  });
  scene('attach', 'attach', 'A chosen photo and a file, before they are sent.', {
    set: { chat: 'ocha' },
    after: () => C.choose(samples()),
  });
  scene('drop', 'drop', 'Files held over the chat.', { set: { chat: 'ocha' }, after: () => C.hang(true) });
  scene('recording', 'recording', 'A voice message being recorded.', { set: { chat: 'ocha' }, after: () => C.record(7) });
  scene('late', 'late', 'It is night where she is: now, or in the morning.', {
    set: { chat: 'ocha' },
    now: '21:20',
    after: () => {
      C.lastSeen('ocha', '1h');
      M.paint();
      field('ocha', { draft: 'Оча, пул фиристодам. Фардо занг мезанам' });
      C.send();
    },
  });
  scene('delete', 'delete', 'Delete: for me, or at both ends as well.', { set: { chat: 'oila' }, after: () => C.remove(5) });
  scene('forward', 'forward', 'To whom: several at once.', {
    set: { chat: 'ocha' },
    after: () => {
      C.forward(8);
      for (const id of ['oila', 'zarina']) M.node('main').querySelector(`.m2-pick input[value="${id}"]`)?.click();
    },
  });
  scene('chat-new', 'new', 'Nothing has been written yet.', { set: { chat: 'madina' } });
  scene('chat-none', 'none', 'No chat is chosen: no bar and no field.', { set: { chat: null } });
})();
