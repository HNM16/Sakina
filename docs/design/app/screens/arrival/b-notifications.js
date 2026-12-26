// arrival/notifications. Asked when the answer is obviously yes: they have just written to someone.
// Owned by Arrival B.
(() => {
  const S = window.Sakina;
  const ID = 'arrival/notifications';

  // Their first message to a person has gone out. Ask then, and once; not in the middle of the next one.
  document.addEventListener('conversations:changed', (event) => {
    const { chat, id } = event.detail;
    const message = S.world.messages[chat]?.[id];
    if (!S.arrival.ask || S.world.get(chat)?.kind !== 'person' || message?.from !== 'me' || message.state !== 'sent') return;
    setTimeout(() => {
      const page = document.querySelector('#phone > .page:not(.leaving)');
      if (!S.arrival.ask || S.state.overlay || page?.dataset.chat !== chat || page.querySelector('textarea')?.value.trim()) return;
      S.arrival.ask = false;
      S.prefs.notify = false; // the system lets nothing through until they say yes
      S.go(`${ID}?id=${chat}`);
    }, 600);
  });

  S.screen(ID, {
    dept: 'arrival',
    title: 'Notifications',
    kind: 'sheet',
    // in the gallery: a talk that ends with his own question
    over: 'conversations/chat?id=umed',
    why: 'Ask to make a sound at the one moment the answer is obviously yes: they have just written to someone.',
    states: ['default'],
    needs: 'A push project from the owner, and an alert the server can send. Until then this sheet is not shown.',
    render(c) {
      const who = c.world.get(c.params.id ?? 'umed');
      return c.kit.sheet({
        // the first name only: it is a question, not a record
        title: c.t('arrival.notifications.title', { name: who.name.split(' ')[0] }),
        children: `<p class="arrival-said t-body">${c.esc(c.t('arrival.notifications.body'))}</p>`,
        actions: c.kit.button({ label: c.t('arrival.notifications.allow'), kind: 'filled', act: 'allow' })
          + c.kit.button({ label: c.t('arrival.notifications.later'), close: true }),
        close: false, // one question, two answers; «Не сейчас» is the way out
      });
    },
    mount(el, c) {
      c.kit.on(el, {
        allow() {
          S.prefs.notify = true; // the first switch in you/notifications
          c.closeOverlay(); // no snack: it would lie over the first message they ever sent
        },
      });
    },
  });
})();
