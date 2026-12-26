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
  const PHOTO = { art: 'non', w: 4, h: 3, alt: 'Нони гарм аз танӯр' };

  const about = (c) => {
    const chat = c.params.chat ?? 'ocha';
    return { chat, e: W.get(chat), file: c.state === 'file' };
  };
  const chosen = (file) => (file ? FILE.size : SIZE[S.prefs[PREF] ?? 'normal']);
  const label = (file) => t('conversations.send_size', { size: K.size(chosen(file)) });

  S.screen(ID, {
    dept: 'conversations',
    title: 'Send a photo',
    states: ['default', 'file'],
    why: 'See it, say something, know what it costs.',
    needs: 'Nothing; the server’s limits are in docs/MEDIA.md.',
    render(c) {
      const { chat, e, file } = about(c);
      const radio = (value, title, sub) => K.radioRow({ name: PREF, value, title: t(title, { size: K.size(SIZE[value]) }), sub: t(sub), on: value === 'normal' });
      return K.page({
        header: K.header({
          back: true,
          lead: K.avatar(e, { size: 40 }),
          title: V.name(C, chat),
          subtitle: e.kind === 'group' ? t('conversations.members', { n: e.members.length }) : t(file ? 'kit.file' : 'kit.photo'),
        }),
        children: file
          ? `<div class="conversations-shot conversations-paper">${K.file({ ...FILE, state: 'here' })}</div>`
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
        foot: `<div class="conversations-send">${K.field({ name: 'caption', placeholder: t('conversations.caption'), value: B.view(chat).caption ?? '' })}${K.button({ label: label(file), kind: 'filled', act: 'send' })}</div>`,
      });
    },
    mount(el, c) {
      const { chat, file } = about(c);
      const v = B.view(chat);
      el.dataset.file = file ? '1' : '';
      const adopt = () => B.adopt({ id: 'conversations/chat', params: { id: chat } }, S.state.solo);
      el.addEventListener('pointerdown', adopt, true);
      el.addEventListener('keydown', adopt, true);
      const input = el.querySelector('input[name=caption]');
      const send = () => {
        const reply = B.replyOf(chat);
        if (reply !== undefined) v.reply = reply;
        const text = input.value.trim() || null;
        v.caption = '';
        input.value = '';
        const what = file ? { file: { ...FILE, state: 'here' } } : { photo: { ...PHOTO, size: chosen(false), state: 'here' } };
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
