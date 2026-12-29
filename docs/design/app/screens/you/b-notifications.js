// you/notifications. Six switches: what may make a sound.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  const on = (state) => B.pref('notify', !['off', 'denied'].includes(state));

  // Turning the first switch off leaves nothing else to choose.
  document.addEventListener('sakina:pref', (e) => {
    if (e.detail.name === 'notify' && B.page('you/notifications')) B.repaint(e.detail.value ? 'input[name=notify]' : '.btn');
  });

  S.screen('you/notifications', {
    dept: 'you',
    title: 'Notifications',
    why: 'It should ring for his mother and not for the building site at four in the morning.',
    needs: 'A push project from the owner; the alert in the reader\'s language; mute respected on the server; code on both phones that reads the message and rewrites the alert before it is shown. Until then only the first switch is shown.',
    states: ['default', 'off', 'denied'],
    render(c) {
      const { kit, t } = c;
      const header = kit.header({ back: true, title: t('you.notifications') });
      // The phone's answer comes before ours. The settings of the phone cannot be opened from here:
      // coming back from them is this page with everything allowed.
      if (c.state === 'denied') {
        return kit.page({ header, children: kit.empty({ title: t('you.notify.denied_title'), body: t('you.notify.denied_body'), action: { label: t('you.notify.settings'), kind: 'filled', act: 'settings' } }) });
      }
      if (!on(c.state)) {
        return kit.page({ header, children: kit.empty({ title: t('you.notify.off_title'), body: t('you.notify.off_body'), action: { label: t('you.notify.turn_on'), kind: 'filled', act: 'turn_on' } }) });
      }
      const sw = (name, key, value, sub) => kit.switchRow({ name, title: t(`you.notify.${key}`), sub: sub ? t(`you.notify.${key}_sub`, { from: S.world.night.from, to: S.world.night.to }) : undefined, on: value });
      return kit.page({
        header,
        children: [
          sw('notify', 'show', true),
          kit.section({ title: t('you.notify.sound'), children: [sw('notify_personal', 'personal', true), sw('notify_groups', 'groups', true), sw('notify_channels', 'channels', false)] }),
          kit.section({ children: [sw('notify_night', 'night', false, true), sw('notify_lock', 'lock', true, true)] }),
          '<div class="you-end"></div>',
        ],
      });
    },
    mount(el, c) {
      c.kit.on(el, {
        settings() {
          c.params.state = 'default';
          S.prefs.notify = true;
          B.repaint('input[name=notify]');
        },
        turn_on() {
          S.prefs.notify = true;
          B.repaint('input[name=notify]');
        },
      });
    },
  });
})();
