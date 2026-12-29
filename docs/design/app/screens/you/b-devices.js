// you/devices and its sheet. Where you are signed in, and how to stop it.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const NEEDS = 'Ending one session or all others, a city from the network address, and the version of the phone\'s system (the server stores only android, ios or web)';
  const ALL = S.world.devices.length;
  const others = () => S.world.devices.filter((d) => !d.current);
  const city = (d) => S.t(`you.city.${d.city}`);

  S.screen('you/devices', {
    dept: 'you',
    title: 'Devices',
    why: 'Where you are signed in, and what to do about a device you do not know.',
    needs: NEEDS,
    states: ['default', 'one', 'offline'],
    render(c) {
      const { kit, esc, t } = c;
      const offline = c.state === 'offline';
      const ref = (id) => `you/device?id=${id}${offline ? '&state=offline' : ''}`;
      const here = c.world.devices.find((d) => d.current);
      const rest = c.state === 'one' && c.world.devices.length === ALL ? [] : others();
      const note = (key, size) => `<p class="you-note ${size}">${esc(t(key))}</p>`;
      const mine = kit.row({ title: here.name, sub: `${t('you.devices.this')}, ${here.platform}, ${city(here)}`, strong: true });
      return kit.page({
        header: kit.header({ back: true, title: t('you.devices') }) + (offline ? kit.banner() : ''),
        children: rest.length ? [
          mine,
          ...rest.map((d) => kit.row({ title: d.name, sub: `${d.platform}, ${city(d)}, ${kit.when(d.last)}`, strong: true, go: ref(d.id) })),
          note('you.devices.foot', 't-sub'),
          kit.section({ children: kit.row({ title: t('you.devices.others'), danger: true, go: ref('others') }), foot: esc(t('you.devices.others_foot')) }),
          '<div class="you-end"></div>',
        ] : [mine, note('you.devices.only', 't-body'), note('you.devices.foot', 't-sub')],
      });
    },
  });

  // Which of them the sheet is about. A device already signed out is not offered again.
  const target = (c) => {
    const id = c.params.id ?? (c.state === 'others' ? 'others' : 'd2');
    return id === 'others' ? { all: true, list: others() } : { all: false, list: others().filter((d) => d.id === id) };
  };

  S.screen('you/device', {
    dept: 'you',
    title: 'Sign out a device',
    kind: 'sheet',
    over: 'you/devices',
    why: 'Sign out somewhere else.',
    needs: NEEDS,
    states: ['one', 'others', 'offline'],
    render(c) {
      const { kit, esc, t } = c;
      const { all, list } = target(c);
      if (!list.length) return kit.sheet({ title: t('you.devices'), children: `<p class="you-note t-body">${esc(t('you.devices.only'))}</p>` });
      const [d] = list;
      return kit.sheet({
        title: all ? t('you.device.all') : d.name,
        children: [
          `<p class="you-note t-body">${esc(all ? list.map((x) => x.name).join(', ') : `${d.platform}, ${city(d)}, ${kit.when(d.last)}`)}</p>`,
          `<p class="you-note t-sub">${esc(t(c.state === 'offline' ? (all ? 'you.device.offline_all' : 'you.device.offline') : 'you.device.lost'))}</p>`,
        ],
        actions: kit.button({ label: t(all ? 'you.device.end_all' : 'you.device.end'), kind: 'danger', act: 'end', disabled: c.state === 'offline' }),
      });
    },
    mount(el, c) {
      let busy = false;
      c.kit.on(el, {
        end() {
          if (busy) return;
          busy = true;
          const { all, list } = target(c);
          el.querySelector('.sheet-actions').innerHTML = c.kit.button({ label: c.t(all ? 'you.device.end_all' : 'you.device.end'), kind: 'danger', busy: true });
          setTimeout(() => {
            for (const d of list) if (S.world.devices.includes(d)) S.world.devices.splice(S.world.devices.indexOf(d), 1);
            // The sheet may have been closed meanwhile. It is done all the same, and says so.
            if (el.isConnected) S.youB.close(); else if (S.youB.page('you/devices')) S.youB.repaint();
            if (!all && list.length) c.kit.snack({ text: c.t('you.device.done', { name: list[0].name }) });
          }, 700);
        },
      });
    },
  });
})();
