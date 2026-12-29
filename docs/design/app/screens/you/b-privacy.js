// you/privacy and its sheet. Four questions, each with its present answer.
// From docs/design/reports/you-brief.md. Owned by You and settings B.
(() => {
  const S = window.Sakina;
  const B = S.youB;
  const NEEDS = 'Server rules for online time, read receipts, groups and local time';
  const answer = (what) => B.pref(`privacy_${what}`, 'known');

  /* Who I may see. What I hide from others is hidden from me too, so the answer
   * to "who can see when I am online" also decides whose time I am shown.
   * People and Conversations ask here. A person I chat with is someone there is
   * a chat with; a group in common is not enough. */
  const talked = (id) => S.world.chats.some((c) => c.id === id) || !!S.world.messages[id]?.some((m) => m.from && !m.gone);
  /** The person's last time here ('online', '5m', ...), or undefined when it is not for me to see. */
  S.lastSeen = (person) => {
    const who = answer('seen');
    return who === 'everyone' || (who === 'known' && talked(person?.id)) ? person?.lastSeen : undefined;
  };
  /** The same in words, as kit.seen writes them; '' when it is not shown. */
  S.seen = (person) => S.kit.seen({ lastSeen: S.lastSeen(person) });

  S.screen('you/privacy', {
    dept: 'you',
    title: 'Privacy',
    why: 'Who sees what. The foreman need not know when he was online.',
    needs: NEEDS,
    render(c) {
      const { kit, t } = c;
      const ask = (what) => kit.row({ title: t(`you.privacy.${what}`), sub: t(`you.privacy.${answer(what)}`), go: `you/privacy-choice?what=${what}` });
      const count = B.blocked().length;
      return kit.page({
        header: kit.header({ back: true, title: t('you.privacy') }),
        children: [
          ask('seen'),
          ask('groups'),
          kit.switchRow({ name: 'receipts', title: t('you.privacy.receipts'), sub: t('you.privacy.receipts_sub'), on: true }),
          kit.switchRow({ name: 'clock', title: t('you.privacy.clock'), sub: t('you.privacy.clock_sub'), on: true }),
          kit.section({ children: kit.row({ title: t('you.blocked'), meta: count ? String(count) : t('you.none'), go: 'you/blocked' }) }),
          '<div class="you-end"></div>',
        ],
      });
    },
  });

  const question = (c) => ((c.params.what ?? c.state) === 'groups' ? 'groups' : 'seen');

  S.screen('you/privacy-choice', {
    dept: 'you',
    title: 'Everyone, people I chat with, or nobody',
    kind: 'sheet',
    over: 'you/privacy',
    why: 'One privacy question and its three answers.',
    needs: NEEDS,
    states: ['seen', 'groups'],
    render(c) {
      const { kit, esc, t } = c;
      const what = question(c);
      const radios = ['everyone', 'known', 'nobody'].map((value) => kit.radioRow({ name: `privacy_${what}`, value, title: t(`you.privacy.${value}`), on: answer(what) === value }));
      return kit.sheet({ title: t(`you.privacy.${what}`), children: [...radios, `<p class="you-note t-sub">${esc(t(`you.privacy.${what}_foot`))}</p>`] });
    },
    mount(el, c) { B.choose(el, `[data-go="you/privacy-choice?what=${question(c)}"]`); },
  });
})();
