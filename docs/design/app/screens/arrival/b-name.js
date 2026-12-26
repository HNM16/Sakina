// arrival/name. One word, and you watch it become your picture.
// From docs/design/reports/arrival-brief.md. Owned by Arrival B.
(() => {
  const S = window.Sakina;

  /** The picture and what can be done with it. Redrawn on its own, so the field keeps the keyboard. */
  const photoRow = (c, name, src, problem) => {
    if (src) {
      return c.kit.row({
        lead: `<span class="av arrival-pic" style="--av:72px"><img alt="" src="${c.esc(src)}"></span>`,
        title: c.t('arrival.name.photo.other'),
        sub: problem,
        act: 'photo',
        trail: c.kit.iconButton({ icon: 'close', label: c.t('arrival.name.photo.remove'), act: 'unphoto' }),
      });
    }
    return c.kit.row({
      lead: face(c, name),
      title: c.t('arrival.name.photo'),
      sub: problem ?? c.t('arrival.name.photo.later'),
      act: 'photo',
    });
  };
  const face = (c, name) => (name
    ? c.kit.avatar({ id: 'me', kind: 'person', name }, { size: 72 })
    : `<span class="av gone" style="--av:72px" aria-hidden="true">${c.kit.icon('photo_camera', { size: 28 })}</span>`);

  S.screen('arrival/name', {
    dept: 'arrival',
    title: 'Name',
    why: 'Say what people should call you. The first thing here that is about them, not about us.',
    needs: 'A way to save a name and a picture. Today the server uses the part of the email before the @, and shows it to everybody.',
    states: ['default', 'filled', 'sending', 'offline'],
    render(c) {
      const name = c.state === 'default' ? '' : 'Некруз';
      const field = c.kit.field({ name: 'name', label: c.t('arrival.name.label'), value: name, hint: c.t('arrival.name.hint'), autocomplete: 'name', maxlength: 64 });
      const button = c.state === 'sending'
        ? c.kit.button({ label: c.t('arrival.name.saving'), kind: 'filled', busy: true })
        : c.kit.button({ label: c.t('arrival.name.submit'), kind: 'filled', act: 'save' });
      return c.kit.page({
        header: c.kit.header({}) + (c.state === 'offline' ? c.kit.banner({ text: c.t('arrival.name.offline') }) : ''),
        children: `<div class="arrival-step"><h1 class="t-large">${c.esc(c.t('arrival.name.title'))}</h1>${photoRow(c, name)}${field}<input type="file" accept="image/*" hidden></div>`,
        foot: `<div class="arrival-foot">${button}</div>`,
      });
    },
    mount(el, c) {
      const input = el.querySelector('input[name=name]');
      const picker = el.querySelector('input[type=file]');
      const hint = c.t('arrival.name.hint');
      let src = '';
      input.autocapitalize = 'words';
      input.enterKeyHint = 'done';
      input.readOnly = c.state === 'sending';
      input.focus({ preventScroll: true });

      const redraw = (problem) => { el.querySelector('.arrival-step > .row').outerHTML = photoRow(c, input.value.trim(), src, problem); };

      input.addEventListener('input', () => {
        if (input.closest('.field').classList.contains('error')) S.arrival.note(el, { text: hint });
        // the picture only follows the letters while there is no real one
        if (!src) el.querySelector('.arrival-step > .row .row-lead').innerHTML = face(c, input.value.trim());
      });

      const drop = () => { if (src) URL.revokeObjectURL(src); src = ''; };
      picker.addEventListener('change', () => {
        const file = picker.files[0];
        if (!file) return;
        const url = URL.createObjectURL(file);
        picker.value = ''; // so the same picture can be chosen again after removing it
        const test = new Image();
        test.onload = () => { drop(); src = url; redraw(); };
        test.onerror = () => { URL.revokeObjectURL(url); redraw(c.t('arrival.name.error.photo')); };
        test.src = url;
      });

      const save = () => {
        if (input.readOnly) return;
        const name = input.value.trim();
        if (!name) { S.arrival.note(el, { error: c.t('arrival.name.error.empty') }); return; }
        input.readOnly = true;
        if (c.state !== 'offline') el.querySelector('.arrival-foot').innerHTML = c.kit.button({ label: c.t('arrival.name.saving'), kind: 'filled', busy: true });
        setTimeout(() => {
          if (!el.isConnected || el.classList.contains('leaving')) return;
          const me = c.world.people.me;
          me.name = name;
          me.photo = src; // the profile shows both
          S.arrival.begin(c.world);
          S.arrival.land('chats', `arrival/first-list?state=${c.state === 'offline' ? 'offline' : S.arrival.inviter ? 'invited' : 'default'}`);
        }, c.state === 'offline' ? 0 : 600); // without a connection the phone keeps it and nobody waits
      };
      input.addEventListener('keydown', (e) => {
        if (e.key !== 'Enter' || e.isComposing) return;
        e.preventDefault();
        save();
      });

      c.kit.on(el, {
        photo() { picker.click(); },
        unphoto() {
          drop();
          redraw();
          el.querySelector('.arrival-step > .row').focus({ preventScroll: true });
        },
        save,
      });
    },
  });
})();
