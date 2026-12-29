// The chat's bar: who it is, when they were seen and what time it is there, and three buttons.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const C = (M.chat = M.chat ?? {});

  const subtitle = (c, id, e) => {
    if (e.kind === 'group') return [S.people.count(e.members.length, 'members')];
    if (e.kind === 'channel') return [S.people.count(e.subscribers ?? 1, 'subscribers')];
    if (e.kind === 'saved') return [t('conversations.only_you')];
    const closed = V.blocked(id);
    if (e.stranger || closed) return [e.handle && `@${e.handle}`];
    // Without a connection nobody knows who is there now. Their clock is still right.
    const seen = M.state.offline ? '' : K.seen(e);
    const clock = V.clock(c, e);
    // At night the hour there is the thing to read, so it comes first.
    const about = V.night(e, W.now) ? [clock, seen] : [seen, clock];
    return about.some(Boolean) ? about : [e.handle && `@${e.handle}`];
  };

  M.part('toolbar', {
    render(c) {
      const id = M.state.chat;
      const e = id && W.get(id);
      if (!e) return '';
      const name = V.name(c, id);
      const sub = subtitle(c, id, e).filter(Boolean).join(', ');
      const who = `<button type="button" class="m2-who" data-act="details">${K.avatar(e, { size: 32 })}<span class="m2-names"><span class="m2-name t-row" data-may-cut>${esc(name)}</span><span class="m2-sub t-sub ink-2" data-may-cut>${esc(sub)}</span></span></button>`;
      if (typeof M.state.here === 'string' && M.find?.bar) return `${who}<div class="m2-here">${M.find.bar(c)}</div>`;
      const call = e.kind === 'person' && !V.blocked(id) ? M.button({ icon: 'call', label: t('conversations.call'), do: 'call' }) : '';
      const find = M.button({ icon: 'search', label: t('mac.chat.find'), do: 'find-here' });
      const details = M.button({ icon: 'info', label: t('mac.chat.details'), do: 'toggle-details', on: !!M.state.inspector });
      return `${who}<div class="m2-tools">${call}${find}${details}</div>`;
    },
    mount(el, c) {
      // With no chat there is no bar, only a place to carry the window by.
      el.classList.toggle('m2-bare', !(M.state.chat && W.get(M.state.chat)));
      K.on(el, { details: () => M.put({ inspector: true, who: null }, 'toolbar', 'inspector') });
      const slot = el.querySelector(':scope > .m2-here');
      if (slot) M.find?.mountBar?.(el, c);
      C.under?.();
    },
  });
})();
