// you/edit: name, about, picture. Employee A.
// What is typed is kept in Sakina.youA.edit until it is saved or the page is left,
// so a visit to you/username and back does not lose it.
(() => {
  const S = window.Sakina;
  const Y = () => S.youA;
  const me = () => S.world.people.me;

  /** What the page was opened with. */
  const saved = (c) => ({
    name: c.params.unnamed && !Y().saved ? '' : me().name,
    bio: me().bio ?? '',
    photo: me().photo ?? '',
  });
  const current = (c) => Y().edit?.now ?? saved(c);
  const change = (c, patch) => {
    Y().edit ??= { base: saved(c), now: saved(c) };
    Object.assign(Y().edit.now, patch);
  };
  const dirty = ({ base, now }) => now.name.trim() !== base.name || now.bio.trim() !== base.bio || now.photo !== base.photo;

  const save = (now) => {
    const m = me();
    const name = now.name.trim();
    if (name) { m.name = name; Y().saved = true; }
    m.bio = now.bio.trim();
    m.photo = now.photo;
  };

  const nameField = (c, value, { error, disabled } = {}) => c.kit.field({ name: 'name', label: c.t('you.edit.name'), value, maxlength: 64, autocomplete: 'name', error, disabled });
  const picture = (c, now, busy) => {
    const k = c.kit;
    const person = { ...me(), name: now.name.trim(), photo: now.photo };
    return `${k.avatar(person, { size: 96 })}<div class="you-picbtns">${k.button({ label: c.t(now.photo ? 'you.edit.another' : 'you.edit.pick'), act: 'pick', fit: true, disabled: busy })}${now.photo ? k.button({ label: c.t('you.edit.remove'), act: 'remove', fit: true, disabled: busy }) : ''}</div>`;
  };
  const foot = (c, busy) => c.kit.button(busy
    ? { label: c.t('you.edit.saving'), kind: 'filled', busy: true }
    : { label: c.t('you.save'), kind: 'filled', act: 'save' });

  // Leaving with changes unsaved: let them go, then offer to save after all.
  document.addEventListener('painted', () => {
    const draft = Y().edit;
    if (!draft || Y().open('you/edit')) return;
    Y().edit = null;
    if (!dirty(draft)) return;
    S.kit.snack({
      text: S.t('you.edit.unsaved'),
      action: S.t('you.save'),
      // A name cannot be emptied, so with nothing else to lose there is nothing to offer.
      undo: draft.now.name.trim() ? () => { save(draft.now); S.paint('none'); } : undefined,
    });
  });

  S.screen('you/edit', {
    dept: 'you',
    title: 'Name and photo',
    states: ['default', 'saving', 'failed'],
    why: 'Name, about, picture',
    needs: 'PATCH /me for the name and picture, a place to keep a picture that is not in a chat, and a place to keep "about"',
    render(c) {
      const { kit: k, t, esc } = c;
      const now = current(c);
      const busy = c.state === 'saving';
      const email = Y().email();
      return k.page({
        header: k.header({ back: true, title: t('you.edit') }),
        children: [
          `<div class="you-picrow">${picture(c, now, busy)}</div>`,
          `<input type="file" accept="image/*" hidden aria-label="${esc(t('you.edit.pick'))}">`,
          `<div class="you-form"><div class="you-name">${nameField(c, now.name, { disabled: busy })}</div>${k.field({ kind: 'area', name: 'bio', label: t('you.edit.about'), hint: t('you.edit.about_hint'), value: now.bio, maxlength: 120, disabled: busy })}</div>`,
          k.section({ foot: esc(t('you.edit.email_foot')), children: [
            k.row({ title: t('you.username'), meta: me().handle ? `@${me().handle}` : t('you.none'), go: 'you/username' }),
            k.row({ title: t('you.edit.email'), meta: email }),
          ] }),
          k.section({ children: k.row({ title: t('you.delete'), danger: true, go: 'you/delete-account' }) }),
          '<div class="you-end"></div>',
        ],
        foot: `<div class="you-foot">${c.state === 'failed' ? `<p class="field-error t-sub" role="alert">${esc(t('you.edit.failed'))}</p>` : ''}${foot(c, busy)}</div>`,
      });
    },
    mount(el, c) {
      let busy = c.state === 'saving';
      const file = el.querySelector('input[type=file]');
      const live = () => el.isConnected && !el.classList.contains('leaving');
      const redrawPicture = (focus) => {
        el.querySelector('.you-picrow').innerHTML = picture(c, current(c), busy);
        if (focus) el.querySelector('[data-act=pick]').focus({ preventScroll: true });
      };

      el.addEventListener('input', (e) => {
        const name = e.target.name;
        if (name !== 'name' && name !== 'bio') return;
        change(c, { [name]: e.target.value });
        if (name === 'name' && el.querySelector('.you-name .field.error')) {
          const at = e.target.selectionStart;
          el.querySelector('.you-name').innerHTML = nameField(c, e.target.value);
          const input = el.querySelector('.you-name input');
          input.focus({ preventScroll: true });
          input.setSelectionRange(at, at);
        }
      });
      file.addEventListener('change', () => {
        const chosen = file.files?.[0];
        if (!chosen) return;
        change(c, { photo: URL.createObjectURL(chosen) });
        file.value = '';
        redrawPicture(true);
      });

      c.kit.on(el, {
        pick() { file.click(); },
        remove() { change(c, { photo: '' }); redrawPicture(true); },
        save() {
          if (busy) return;
          const now = { ...current(c) };
          if (!now.name.trim()) {
            el.querySelector('.you-name').innerHTML = nameField(c, now.name, { error: c.t('you.edit.name_error') });
            el.querySelector('.you-name input').focus({ preventScroll: true });
            return;
          }
          busy = true;
          Y().edit = null; // it is being saved: going back now loses nothing
          el.querySelectorAll('input, textarea').forEach((n) => { n.disabled = true; });
          redrawPicture();
          el.querySelector('.you-foot').innerHTML = foot(c, true);
          setTimeout(() => {
            save(now);
            if (live()) c.back();
          }, 900);
        },
      });
    },
  });
})();
