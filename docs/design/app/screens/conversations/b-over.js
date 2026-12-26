// What opens over a chat: the menu of a message, deleting it, attach, and night. Employee B.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const K = S.kit;
  const V = S.conversations;
  const B = S.conversationsB;
  const esc = S.esc;
  const t = S.t;
  const C = { t, kit: K };

  const under = (chat, state) => ({ id: 'conversations/chat', params: state ? { id: chat, state } : { id: chat } });
  // Opened on its own, a sheet could not be closed. Once touched, the chat goes under it.
  const touchable = (el, entry) => {
    el.addEventListener('pointerdown', () => B.adopt(entry), true);
    el.addEventListener('keydown', () => B.adopt(entry), true);
  };
  const forget = (chat, n) => {
    const v = B.view(chat);
    if (v.reply === n) v.reply = null;
    if (v.editing === n) { v.editing = undefined; v.draft = v.before; }
  };
  const copyText = async (text) => {
    try { await navigator.clipboard.writeText(text); return true; } catch { /* a file:// page */ }
    const box = document.createElement('textarea');
    box.value = text;
    box.className = 'sr';
    box.setAttribute('aria-hidden', 'true');
    document.getElementById('phone').append(box);
    box.select();
    let ok = false;
    try { ok = document.execCommand('copy'); } catch { /* not allowed */ }
    box.remove();
    return ok;
  };

  /* ---- the message menu -------------------------------------------------- */
  const SAMPLE = { mine: 5, theirs: 2, failed: 9, waiting: 8 };
  const about = (c, samples) => {
    const chat = c.params.chat ?? 'oila';
    const n = Number(c.params.m ?? samples[c.state] ?? samples.mine);
    const m = W.messages[chat]?.[n] ?? { from: 'me', text: '', time: W.now };
    const own = m.from === 'me';
    const kind = !own ? 'theirs' : m.state === 'failed' ? 'failed' : m.state === 'sending' ? 'waiting' : 'mine';
    return { chat, n, m, own, kind, e: W.get(chat) };
  };

  const facts = (c, { chat, n, m, own, e }) => {
    let line = `${V.day(C, chat, n)}, ${m.time}`;
    if (own) {
      if (e.kind === 'saved' || !m.state) return line;
      if (m.later && m.state === 'sending') return `${line}. ${t('conversations.waits_morning', { there: V.morning(e).there })}`;
      if (m.offline && m.state === 'sending') return `${line}. ${t('conversations.waits_network')}`;
      return `${line}. ${t(m.state === 'failed' ? 'kit.not_sent' : `kit.tick.${m.state}`)}`;
    }
    const offset = W.people[m.from]?.offset;
    if (offset) line += `, ${t('kit.there', { time: V.shift(m.time, offset) })}`;
    return line;
  };

  S.screen('conversations/message-menu', {
    dept: 'conversations',
    title: 'Message menu',
    kind: 'sheet',
    over: 'conversations/chat?id=oila',
    states: ['mine', 'theirs', 'failed', 'waiting'],
    why: 'Reply, copy, forward, edit, delete.',
    needs: 'Forward, edit and delete on the server.',
    render(c) {
      const x = about(c, SAMPLE);
      const { m, kind, own, e } = x;
      const pre = V.preview(C, m);
      const said = pre.icon
        ? `<p class="kind t-body">${K.icon(pre.icon, { size: 20 })}<span class="two">${esc(pre.text)}</span></p>`
        : `<p class="t-body two">${esc(pre.text)}</p>`;
      const rows = [];
      const add = (icon, label, act, danger) => rows.push(K.row({ leadIcon: icon, title: label, act, danger }));
      // Nothing can be written in someone else's channel, to someone I blocked, or in a group that is closed to me.
      const channel = e.kind === 'channel' || V.blocked(x.chat) || !B.writable(x.chat);
      if (kind === 'failed' && !channel) add('refresh', t('kit.retry'), 'again');
      if (kind === 'waiting' && m.later) add('send', t('conversations.send_now'), 'now');
      if (!channel && (kind === 'mine' || kind === 'theirs')) add('reply', t('kit.reply'), 'answer');
      if (m.text) add('content_copy', t('conversations.copy'), 'copy');
      if (channel || kind === 'mine' || kind === 'theirs') add('forward', t('conversations.forward'), 'forward');
      if (!channel && own && m.text) add('edit', t('conversations.edit'), 'edit');
      if (e.kind !== 'channel') add('delete', t('conversations.delete'), 'delete', true);
      // Where strangers can write to me: a group, a channel, someone I do not know. As on their pages.
      if (kind === 'theirs' && (e.kind !== 'person' || e.stranger) && S.people.role(e) !== 'owner') rows.push(K.row({ leadIcon: 'flag', title: t('people.report.do'), go: `people/report?id=${x.chat}-${x.n}`, danger: true }));
      return K.sheet({
        title: own ? t('conversations.your_message') : V.name(C, m.from),
        children: [`<div class="conversations-said">${said}<p class="t-sub ink-2">${esc(facts(c, x))}</p></div>`, ...rows],
      });
    },
    mount(el, c) {
      const { chat, n, m, kind } = about(c, SAMPLE);
      const v = B.view(chat);
      touchable(el, under(chat));
      K.on(el, {
        again() { B.retry(chat, n); c.closeOverlay(); },
        now() {
          V.set(chat, n, { later: undefined });
          if (v.state !== 'offline') B.deliver(chat, n);
          c.closeOverlay();
        },
        answer() {
          v.editing = undefined;
          v.reply = n;
          v.focus = true;
          c.closeOverlay();
        },
        async copy() {
          const ok = await copyText(m.text);
          c.closeOverlay();
          if (ok) V.snack({ text: t('conversations.copied') });
        },
        forward() { c.go(`conversations/forward?chat=${chat}&m=${n}`); },
        edit() {
          if (v.editing === undefined) v.before = v.draft ?? V.chat(chat)?.draft ?? '';
          v.editing = n;
          v.edit = m.text;
          v.focus = true;
          c.closeOverlay();
        },
        delete() {
          if (kind === 'mine' || kind === 'theirs') { c.go(`conversations/delete-message?chat=${chat}&m=${n}`); return; }
          // Nobody has it yet, so it can come back.
          forget(chat, n);
          V.set(chat, n, { gone: true });
          c.closeOverlay();
          V.snack({
            text: t('conversations.message_deleted'),
            undo: () => {
              V.set(chat, n, { gone: false });
              const back = W.messages[chat][n];
              if (back.state === 'sending' && !back.later && !back.offline && v.state !== 'offline') B.deliver(chat, n);
            },
          });
        },
      });
    },
  });

  /* ---- delete a message -------------------------------------------------- */
  const GONE = { mine: 5, theirs: 2 };
  S.screen('conversations/delete-message', {
    dept: 'conversations',
    title: 'Delete a message',
    kind: 'dialog',
    over: 'conversations/chat?id=oila',
    states: ['mine', 'theirs'],
    why: 'For me, or for everyone.',
    needs: 'Delete for me and delete for everyone.',
    render(c) {
      const { own, e } = about(c, GONE);
      const both = own && e.kind !== 'saved';
      const actions = both
        ? [
          K.button({ label: t(e.kind === 'group' ? 'conversations.delete_all' : 'conversations.delete_both'), kind: 'danger', act: 'everyone' }),
          K.button({ label: t('conversations.delete_only_me'), act: 'only-me' }),
        ]
        : [K.button({ label: t('conversations.delete'), kind: 'danger', act: 'only-me' })];
      return K.dialog({
        title: t('conversations.delete_q'),
        body: t(own ? 'conversations.delete_mine_body' : 'conversations.delete_theirs_body'),
        actions: [...actions, K.button({ label: t('kit.cancel'), close: true })],
      });
    },
    mount(el, c) {
      const { chat, n } = about(c, GONE);
      touchable(el, under(chat));
      // With no server both look the same from this phone.
      const remove = () => {
        forget(chat, n);
        V.set(chat, n, { gone: true });
        c.closeOverlay();
      };
      K.on(el, { everyone: remove, 'only-me': remove });
    },
  });

  /* ---- attach ------------------------------------------------------------ */
  S.screen('conversations/attach', {
    dept: 'conversations',
    title: 'Attach',
    kind: 'sheet',
    over: 'conversations/chat?id=ocha',
    why: 'Photo, camera, video, file.',
    needs: 'Nothing.',
    render() {
      return K.sheet({
        title: t('kit.attach'),
        children: [
          K.row({ leadIcon: 'photo_library', title: t('conversations.photo_or_video'), act: 'photo' }),
          K.row({ leadIcon: 'photo_camera', title: t('conversations.camera'), act: 'photo' }),
          K.row({ leadIcon: 'description', title: t('kit.file'), act: 'file' }),
        ],
      });
    },
    mount(el, c) {
      const chat = c.params.chat ?? 'ocha';
      touchable(el, under(chat));
      // Acts and not links: a menu of things to do has no «further» arrow on iOS.
      K.on(el, {
        photo: () => c.go(`conversations/send-photo?chat=${chat}`),
        file: () => c.go(`conversations/send-photo?chat=${chat}&state=file`),
      });
    },
  });

  /* ---- the microphone is not allowed ------------------------------------- */
  S.screen('conversations/no-mic', {
    dept: 'conversations',
    title: 'No microphone',
    kind: 'sheet',
    over: 'conversations/chat?state=no-mic',
    why: 'Say why nothing records, and where to allow it.',
    needs: 'Asking the phone for the microphone on the first press, and opening its settings.',
    render() {
      return K.sheet({
        title: t('conversations.no_mic_title'),
        children: `<p class="conversations-said t-body">${esc(t('conversations.no_mic_body'))}</p>`,
        actions: K.button({ label: t('conversations.open_settings'), kind: 'filled', act: 'settings' }),
      });
    },
    mount(el, c) {
      const chat = c.params.chat ?? 'ocha';
      touchable(el, under(chat, 'no-mic'));
      // The phone's settings cannot be opened from here. Coming back from them the microphone is allowed,
      // and nothing records until it is pressed again.
      K.on(el, {
        settings() {
          B.view(chat).micAllowed = true;
          c.closeOverlay();
        },
      });
    },
  });

  /* ---- it is night there ------------------------------------------------- */
  const night = (c) => {
    const chat = c.params.chat ?? 'ocha';
    return { chat, now: c.params.now ?? B.evening.now, person: W.get(chat) };
  };
  S.screen('conversations/late', {
    dept: 'conversations',
    title: 'It is night there',
    kind: 'sheet',
    over: 'conversations/chat?state=evening',
    why: 'It is night where they are: now, or in the morning.',
    needs: 'The server keeps a message and sends it at a given time. The other person’s time zone.',
    render(c) {
      const { now, person } = night(c);
      return K.sheet({
        title: t('conversations.late_title', { time: V.shift(now, person.offset ?? 0) }),
        children: `<p class="conversations-said t-body">${esc(t('conversations.late_body', V.morning(person)))}</p>`,
        actions: [
          K.button({ label: t('conversations.late_morning'), kind: 'filled', act: 'morning' }),
          K.button({ label: t('conversations.send_now'), act: 'now' }),
        ],
      });
    },
    mount(el, c) {
      const { chat } = night(c);
      const v = B.view(chat);
      v.state ??= 'evening';
      touchable(el, under(chat, 'evening'));
      const choose = (when) => {
        // A voice message or a photo that was waiting for this answer; without one, the words in the field.
        const waiting = v.waiting;
        const text = (v.draft ?? B.evening.draft).trim();
        v.waiting = undefined;
        v.tonight = when;
        if (waiting) {
          if (waiting.voice) v.recDraft = undefined;
          B.send(chat, waiting);
        } else if (text) {
          v.draft = '';
          V.setChat(chat, { draft: undefined });
          B.send(chat, { text });
        }
        c.closeOverlay();
        // Asked over the page that sends a photo: that page has done its work.
        if (document.querySelector('#phone > .page:not(.leaving)')?.dataset.screen === 'conversations/send-photo') {
          v.caption = '';
          S.back();
        }
      };
      K.on(el, { morning: () => choose('morning'), now: () => choose('now') });
    },
  });
})();
