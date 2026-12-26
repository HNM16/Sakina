// you/profile: who you are, and every setting one tap away. Employee A.
(() => {
  const S = window.Sakina;

  S.screen('you/profile', {
    dept: 'you',
    title: 'Profile',
    tab: 'profile',
    states: ['default', 'unnamed', 'no-handle', 'offline'],
    why: 'Who you are, and every setting one tap away',
    render(c) {
      const { kit: k, t, esc, world } = c;
      const me = world.people.me;
      const Y = S.youA;
      // The picture of a nameless account gives way to a name the moment one is saved.
      const unnamed = !me.name || (c.state === 'unnamed' && !Y.saved);
      const handle = c.state === 'no-handle' && !Y.handled ? '' : me.handle;
      const editRef = unnamed ? 'you/edit?unnamed=1' : 'you/edit';
      // Without an @name nobody can find them, so that line is a link of its own. A link
      // cannot stand inside a link: the one to edit is then laid under it, over the whole block.
      const nudge = handle ? '' : `<a class="you-nudge t-sub" href="#you/username?none=1" data-go="you/username?none=1">${esc(t('you.profile.no_handle'))}</a>`;
      const meLink = (inner) => (handle
        ? `<a class="you-me" href="#${editRef}" data-go="${editRef}">${inner}</a>`
        : `<div class="you-me">${inner}<a class="you-cover" href="#${editRef}" data-go="${editRef}" aria-label="${esc(t('you.profile.edit'))}"></a></div>`);
      const line = (text) => (text ? `<span class="sub t-sub">${esc(text)}</span>` : '');

      const grey = me.photo ? k.avatar({ ...me, name: '' }, { size: 96 }) : `<span class="av gone" style="--av:96px" aria-hidden="true">${k.icon('person', { size: 48 })}</span>`;
      const who = unnamed
        ? meLink(`<div class="identity">${grey}<div class="names"><h1 class="t-title">${esc(t('you.profile.unnamed'))}</h1>${line(t('you.profile.unnamed_sub'))}${nudge}</div></div>`)
          + `<div class="you-pad">${k.button({ label: t('you.profile.add_name'), kind: 'filled', go: editRef })}</div>`
        : meLink(k.identity({ entity: me, sub: handle ? `@${handle}` : '', children: nudge + line(me.bio) }));

      const limit = S.prefs.limit ?? '200';
      const month = S.youB.month().used; // the same sum as you/data, calls included
      const spent = k.size(`${month} МБ`);
      const used = limit === '0' ? spent
        : Number(limit) >= 1024 ? `${spent} ${t('you.of', { limit: S.youB.amount(limit) })}` // two units, so both are named
          : t('you.used_of', { used: month, limit });
      const row = (leadIcon, key, extra) => k.row({ leadIcon, title: t(key), ...extra });
      const unsent = Y.unsent().n > 0;

      return k.page({
        header: k.header({ actions: [
          { icon: 'qr_code', label: t('you.profile.qr'), go: 'you/qr' },
          { icon: 'edit', label: t('you.profile.edit'), go: editRef },
        ] }) + (c.state === 'offline' ? k.banner() : ''),
        children: [
          who,
          row('data_usage', 'you.data', { meta: used, go: 'you/data' }),
          row('storage', 'you.storage', { meta: k.size(`${world.usage.onPhone} МБ`), go: 'you/storage' }),
          k.section({ children: [
            row('notifications', 'you.notifications', { meta: t((S.prefs.notify ?? true) ? 'you.on' : 'you.off'), go: 'you/notifications' }),
            row('lock', 'you.privacy', { go: 'you/privacy' }),
            row('devices', 'you.devices', { meta: String(world.devices.length), go: 'you/devices' }),
          ] }),
          k.section({ children: [
            row('text_fields', 'you.appearance', { go: 'you/appearance' }),
            row('language', 'you.language', { meta: Y.languages[c.lang], go: 'you/language' }),
            row('info', 'you.about', { go: 'you/about' }),
          ] }),
          k.section({ children: row('logout', 'you.sign_out', { danger: true, go: unsent ? 'you/sign-out?state=unsent' : 'you/sign-out' }) }),
        ],
      });
    },
  });
})();
