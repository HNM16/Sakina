// people/invite: one link and its QR, for a room or for the app.
(() => {
  const S = window.Sakina;
  // The sample invitation; arrival puts a new person's own in world.invite.
  const SAMPLE = { code: 'NEKRUZ5K', left: 4 };
  const LETTERS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

  const roomOf = (c) => (c.state === 'app' ? undefined : S.people.room(c));

  S.screen('people/invite', {
    dept: 'people',
    title: 'Invite',
    states: ['default', 'channel', 'app'],
    why: 'Get someone in: they point a camera, or get a link.',
    needs: 'An invite link per room that can be replaced, a page behind the link, and one personal invitation with five uses instead of five with one.',
    render(c) {
      const P = S.people;
      const k = c.kit;
      const room = roomOf(c);
      const channel = room?.kind === 'channel';
      const runs = room && ['owner', 'admin'].includes(P.role(room));
      const note = !room ? 'app_note' : !channel ? 'group_note' : room.handle ? 'channel_note' : 'closed_note';
      // A public channel's link is its name, so there is nothing to replace.
      const replaceable = runs && (!channel || !room.handle);
      return k.page({
        header: k.header({ back: true, title: c.t(room ? 'people.room.link' : 'people.invite.title') }),
        children: [
          room ? k.row({ lead: k.avatar(room), title: room.name, sub: P.size(room) }) : '',
          `<div class="people-invite">
            ${k.qr(P.url(room), { size: 288, label: c.t('people.invite.qr', { link: P.link(room) }) })}
            <button type="button" class="people-linkline t-row" data-act="copy" aria-label="${c.esc(c.t('people.copy_link'))}"><span>${c.esc(P.link(room)).replace('/', '/<wbr>')}</span>${k.icon('content_copy', { size: 20 })}</button>
            <p class="t-body">${c.esc(c.t(`people.invite.${note}`))}</p>
            ${room ? '' : `<div class="people-code t-sub"><p>${c.esc(c.t('people.invite.code', { code: (c.world.invite ?? SAMPLE).code }))}</p><p>${c.esc(c.t('people.invite.left', { n: (c.world.invite ?? SAMPLE).left }))}</p></div>`}
          </div>`,
          // A section of its own: the gap keeps it apart from the centred block above.
          replaceable ? k.section({ children: k.row({ title: c.t('people.invite.replace'), sub: c.t('people.invite.replace_sub'), act: 'replace' }) }) : '',
        ],
        foot: P.foot(k.button({ label: c.t('people.invite.send'), kind: 'filled', act: 'send' })),
      });
    },
    mount(el, c) {
      const P = S.people;
      const room = roomOf(c);
      c.kit.on(el, {
        copy() { P.copy(P.url(room)); },
        send() { P.share(P.url(room)); },
        replace() {
          const key = `people-link-${room.id}`;
          const was = S.prefs[key];
          S.prefs[key] = `+${Array.from({ length: 8 }, () => LETTERS[Math.floor(Math.random() * LETTERS.length)]).join('')}`;
          c.rerender();
          c.kit.snack({
            text: c.t('people.invite.replaced'),
            undo: () => { if (was === undefined) delete S.prefs[key]; else S.prefs[key] = was; c.rerender(); },
          });
        },
      });
    },
  });
})();
