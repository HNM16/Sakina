// conversations/send-photo: who gets it, what it is, and what it costs. Employee B.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const K = S.kit;
  const V = S.conversations;
  const B = S.conversationsB;
  const t = S.t;
  const C = { t, kit: K };

  const ID = 'conversations/send-photo';
  const PREF = 'conversations-size';
  const SIZE = { normal: '240 КБ', full: '3,1 МБ' };
  // Sample content, the same file and photo the sample chats hold.
  const FILE = { name: 'рӯйхат_бозор.pdf', size: '180 КБ' };
  // The server takes files to 100 МБ.
  const BIG = { name: 'аксҳои_тӯй.zip', size: '140 МБ' };
  const PHOTO = { art: 'non', w: 4, h: 3, alt: 'Нони гарм аз танӯр' };

  const about = (c) => {
    const chat = c.params.chat ?? 'ocha';
    const big = c.state === 'too-big';
    return { chat, e: W.get(chat), file: c.state === 'file' || big, big };
  };
  const chosen = (file, big) => (big ? BIG.size : file ? FILE.size : SIZE[S.prefs[PREF] ?? 'normal']);
  const label = (file, big) => t('conversations.send_size', { size: K.size(chosen(file, big)) });
  // A file has nothing to look at: its name and its size stand where a photo would.
  const card = (f) => `<div class="conversations-paper file"><span class="ctl">${K.icon('description')}</span><span class="file-body"><span class="file-name t-body">${S.esc(f.name)}</span><span class="meta t-num">${S.esc(K.size(f.size))}</span></span></div>`;

  S.screen(ID, {
    dept: 'conversations',
    title: 'Send a photo',
    states: ['default', 'file', 'too-big'],
    why: 'See it, say something, know what it costs.',
    needs: 'The limits in docs/MEDIA.md checked on the phone before anything is sent: files 100 МБ, videos 64, photos 12, captions 1024 letters.',
    render(c) {
      const { chat, e, file, big } = about(c);
      const radio = (value, title, sub) => K.radioRow({ name: PREF, value, title: t(title, { size: K.size(SIZE[value]) }), sub: t(sub), on: value === 'normal' });
      return K.page({
        header: K.header({
          back: true,
          lead: K.avatar(e, { size: 40 }),
          title: V.name(C, chat),
          subtitle: e.kind === 'group' ? S.people.count(e.members.length, 'members') : t(file ? 'kit.file' : 'kit.photo'),
        }),
        children: file
          ? `<div class="conversations-shot">${card(big ? BIG : FILE)}${big ? `<p class="conversations-too t-body loss-ink" role="status">${c.esc(t('conversations.too_big', { size: K.size(BIG.size), limit: K.size('100 МБ') }))}</p>` : ''}</div>`
          : [
            `<div class="conversations-shot">${K.photo({ ...PHOTO, size: SIZE.normal, state: 'here' })}</div>`,
            K.section({
              foot: c.esc(t('conversations.size_foot')),
              children: [
                radio('normal', 'conversations.size_normal', 'conversations.size_normal_sub'),
                radio('full', 'conversations.size_full', 'conversations.size_full_sub'),
              ],
            }),
          ],
        foot: `<div class="conversations-send">${K.field({ name: 'caption', placeholder: t('conversations.caption'), value: B.view(chat).caption ?? '', maxlength: 1024, disabled: big })}${K.button({ label: label(file, big), kind: 'filled', act: 'send', disabled: big })}</div>`,
      });
    },
    mount(el, c) {
      const { chat, file, big } = about(c);
      const v = B.view(chat);
      el.dataset.file = file ? '1' : '';
      const adopt = () => B.adopt({ id: 'conversations/chat', params: { id: chat } }, S.state.solo);
      el.addEventListener('pointerdown', adopt, true);
      el.addEventListener('keydown', adopt, true);
      const input = el.querySelector('input[name=caption]');
      const send = () => {
        if (big) return;
        const reply = B.replyOf(chat);
        if (reply !== undefined) v.reply = reply;
        const text = input.value.trim() || null;
        const what = file ? { file: { ...FILE, state: 'here' } } : { photo: { ...PHOTO, size: chosen(false), state: 'here' } };
        // At night the question comes first, over this page, so closing it loses nothing.
        if (B.nightly(chat)) { B.ask(chat, { ...what, text }); return; }
        v.caption = '';
        input.value = '';
        B.send(chat, { ...what, text });
        c.back();
      };
      input.addEventListener('input', () => { v.caption = input.value; });
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); send(); } });
      K.on(el, { send });
    },
  });

  // The price on the button follows the choice at once.
  document.addEventListener('sakina:pref', (event) => {
    if (event.detail.name !== PREF) return;
    const page = document.querySelector(`#phone > .page:not(.leaving)[data-screen="${ID}"]`);
    const button = page?.querySelector('.conversations-send .btn > span');
    if (button) button.textContent = label(!!page.dataset.file);
  });
  // Every new photo starts at the small size.
  document.addEventListener('painted', (event) => { if (event.detail?.id !== ID) delete S.prefs[PREF]; });
})();
