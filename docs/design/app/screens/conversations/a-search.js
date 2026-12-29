// Search: a person, a chat, a word. It reads only what is on the phone.
// Employee A. See docs/design/reports/conversations-brief.md, section 2.
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const W = S.world;
  const V = S.conversations;
  const SAMPLE = { results: 'бобо', none: 'самолёт', here: 'бобо', 'none-here': 'самолёт' };
  // Smaller is newer. The sample world names days, not dates.
  const RECENT = { today: 0, yesterday: 1, mon: 2, sun: 3, sat: 4, fri: 5, thu: 6, wed: 7, tue: 8 };

  // What was typed is kept with the page, so coming back from a chat finds it again.
  const queryOf = (c) => c.params.q ?? SAMPLE[c.state] ?? '';
  // One chat only: from its header, or the sample states of it.
  const chatOf = (c) => c.params.chat ?? (['here', 'none-here'].includes(c.state) ? 'oila' : undefined);

  // How many letters of a line this phone shows, at this text size.
  const room = () => {
    const phone = document.getElementById('phone');
    const size = Number(getComputedStyle(phone).getPropertyValue('--ts')) || 1;
    return Math.floor((phone.clientWidth - 96) / (8.6 * size));
  };

  const oneLine = (c, id) => K.row({ lead: K.avatar(W.get(id), { size: 40 }), title: V.name(c, id), go: `conversations/chat?id=${id}` });

  const dayOf = (list, i) => {
    let day = 'today';
    for (let n = i; n >= 0; n--) if (list[n].day) { day = list[n].day; break; }
    if (day in RECENT) return RECENT[day];
    const [d, m] = day.split('.').map(Number);
    return 2000 - (m * 100 + d);
  };

  const findMessages = (c, chats, f) => {
    const found = [];
    for (const chat of chats) {
      const list = W.messages[chat] ?? [];
      list.forEach((m, i) => {
        if (!m.from || m.gone) return;
        const line = String(m.text || m.file?.name || '').replace(/\s+/g, ' ');
        const at = V.fold(line).indexOf(f);
        if (at >= 0) found.push({ chat, i, m, line, at, day: dayOf(list, i) });
      });
    }
    return found.sort((a, b) => a.day - b.day || b.m.time.localeCompare(a.m.time));
  };

  const messageRow = (c, { chat, i, m, line, at }, length) => {
    const e = W.get(chat);
    const preview = V.preview(c, m);
    // Inside one chat every row would repeat its name, so there the row says who wrote it.
    const inside = chat === chatOf(c);
    const who = !inside && e.kind === 'group' ? S.conversationsA.author(c, m.from) : undefined;
    // The found word is always in sight: a line that is too long begins a word or two before it.
    const free = room() - (who ? who.length + 2 : 0) - (preview.icon ? 2 : 0);
    const early = Math.max(0, at - Math.max(0, Math.min(12, Math.floor((free - length) / 3))));
    const from = at + length + 1 <= free ? 0 : line.slice(early, at).includes(' ') ? line.indexOf(' ', early) + 1 : at;
    // two marks no one can type, swapped for the tags once the row has escaped the words
    const sub = `${from ? '…' : ''}${line.slice(from, at)}\u0001${line.slice(at, at + length)}\u0002${line.slice(at + length)}`;
    return K.row({
      lead: K.avatar(inside && e.kind !== 'saved' ? W.get(m.from) : e),
      title: V.name(c, inside && e.kind !== 'saved' ? m.from : chat),
      who,
      pre: preview.icon ? { icon: preview.icon } : undefined,
      sub,
      meta: V.when(c, chat, i),
      go: `conversations/chat?id=${chat}&at=${i}`,
    }).replace('\u0001', '<span class="conversations-hit">').replace('\u0002', '</span>');
  };

  const results = (c, query) => {
    const inChat = chatOf(c);
    const f = V.fold(query.trim());
    if (!f) {
      if (inChat) return '';
      const recent = W.chats.filter((x) => !x.archived && W.get(x.id)).slice(0, 5);
      // no chats yet, no title over nothing
      return recent.length ? K.section({ title: c.t('conversations.recent'), children: recent.map((x) => oneLine(c, x.id)) }) : '';
    }
    // chats first, in the order of the list, then people there is no chat with yet
    const everyone = [...new Set([...W.chats.map((x) => x.id), ...S.people.known().map((p) => p.id)])].filter((id) => id !== 'me' && W.get(id));
    const handle = f.replace(/^@/, '');
    const people = inChat ? [] : everyone.filter((id) => V.fold(V.name(c, id)).includes(f) || (handle && V.fold(W.get(id).handle ?? '').includes(handle)));
    const messages = findMessages(c, inChat ? [inChat] : W.chats.map((x) => x.id).filter((id) => W.get(id)), f);
    if (inChat && !messages.length) {
      return K.empty({
        title: c.t('conversations.none_title', { q: query.trim() }),
        body: c.t('conversations.none_here_body'),
        action: { label: c.t('conversations.search_all'), kind: 'filled', go: `conversations/search?q=${encodeURIComponent(query.trim())}` },
      });
    }
    if (!people.length && !messages.length) {
      return K.empty({
        title: c.t('conversations.none_title', { q: query.trim() }),
        body: c.t('conversations.none_body'),
        // The words go with them, so a name is not typed twice.
        action: { label: c.t('conversations.find_person'), kind: 'filled', go: `people/new-chat?q=${encodeURIComponent(query.trim())}` },
      });
    }
    return (people.length ? K.section({ title: c.t('conversations.people_chats'), children: people.map((id) => oneLine(c, id)) }) : '') +
      (messages.length ? K.section({ title: c.t('conversations.messages'), children: messages.map((x) => messageRow(c, x, f.length)) }) : '');
  };

  S.screen('conversations/search', {
    dept: 'conversations',
    title: 'Search',
    states: ['default', 'results', 'none', 'here', 'none-here'],
    why: 'Find a person, a chat or a word, with or without a network.',
    needs: 'Nothing: it reads what is stored on the phone, so it also works offline.',
    render(c) {
      const query = queryOf(c);
      const back = K.iconButton({ icon: c.platform === 'ios' ? 'arrow_back_ios_new' : 'arrow_back', label: c.t('kit.back'), back: true });
      const field = K.field({ kind: 'search', value: query, placeholder: c.t(chatOf(c) ? 'conversations.search_here' : 'kit.search') });
      return K.page({ header: `<header class="hd">${back}<div class="conversations-find">${field}</div></header>`, children: `<div class="conversations-results">${results(c, query)}</div>` });
    },
    mount(el, c) {
      const body = el.querySelector('.body');
      const input = el.querySelector('input');
      const arriving = c.params.q === undefined;
      body.scrollTop = c.params.top ?? 0;
      body.addEventListener('scroll', () => { c.params.top = body.scrollTop; }, { passive: true });
      // Only the results are drawn again while typing, or the field would lose the keyboard.
      input.addEventListener('input', () => {
        c.params.q = input.value;
        el.querySelector('.conversations-results').innerHTML = results(c, input.value);
        body.scrollTop = 0;
      });
      if (arriving && !S.state.solo) {
        c.params.q = input.value;
        input.focus({ preventScroll: true });
      }
    },
  });
})();
