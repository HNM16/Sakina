// The notice of a new message: top right, under the menu bar. It is announced, and it never takes the
// keys: what is being written goes on. A press opens the chat at that message.
//
// MOTION: it comes from the right, 260 ms, and goes back there, 180. Nothing here runs for ever.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const N = (M.notice = {});
  const STAYS = 6000;

  let now = null; // { el, chat, n, timer, stay, replying }
  let waiting = null; // one that came while an answer was being written in the other
  let asked = null; // how the next one is to be shown; a scene asks it to stay

  const region = () => {
    const over = M.root.querySelector('.mac-over');
    let box = over?.querySelector(':scope > .kb-notices');
    if (over && !box) over.append((box = M.make('<div class="kb-notices" role="status"></div>')));
    return box;
  };
  // The small card of a call stands in the same corner, with Answer and Decline: a notice goes under it.
  const place = () => {
    const box = region();
    if (!box) return;
    const card = M.root.querySelector('.mac-window:not(.minimized) .mw-card');
    box.style.top = card ? `${Math.round(card.closest('.mac-window').getBoundingClientRect().bottom - box.parentElement.getBoundingClientRect().top + 8)}px` : '';
  };
  for (const type of ['mac:front', 'mac:closed']) document.addEventListener(type, () => { if (now) place(); });
  const inFront = (id) => {
    const win = M.node('main');
    return M.state.front === 'main' && !!win && !win.classList.contains('minimized') && M.state.chat === id && !(M.narrow && M.state.column === 'list');
  };
  /** The switches of the settings, a chat without sound, and the chat that is already being read. */
  N.quiet = (id) => S.prefs.notify === false
    || (S.prefs.notify_night === true && W.night.is(W.now))
    || !!V.chat(id)?.muted || !!S.prefs[`people-mute-${id}`] || V.blocked(id) || inFront(id);

  // Where the keys were before they came to the notice.
  let spot = null;
  document.addEventListener('focusin', (e) => { if (!e.target.closest?.('.kb-notice, .mac-over')) spot = e.target; });

  const gone = (card, at) => {
    if (!card) return;
    clearTimeout(card.timer);
    if (now === card) now = null;
    const had = card.el.contains(document.activeElement);
    if (had && spot?.isConnected) spot.focus({ preventScroll: true });
    if (at || M.reduced()) card.el.remove();
    else {
      card.el.classList.add('kb-leaving');
      card.el.inert = true;
      setTimeout(() => card.el.remove(), 200);
    }
    if (waiting && !now) { const [chat, n] = waiting; waiting = null; N.show(chat, n); }
  };
  N.close = (at = false) => gone(now, at);

  const later = (card) => {
    clearTimeout(card.timer);
    if (card.stay || card.replying || card.el.matches(':hover') || card.el.contains(document.activeElement)) return;
    card.timer = setTimeout(() => gone(card), STAYS);
  };

  const answerable = (id) => (M.chat?.can ? M.chat.can(id) : W.get(id)?.kind !== 'channel' && !V.blocked(id));

  const send = (card, input) => {
    const text = input.value.trim();
    if (!text) return;
    // Nothing is asked at night here: whoever has just written is awake.
    const n = V.say(card.chat, { text, offline: M.state.offline || undefined });
    if (!M.state.offline) M.chat?.deliver?.(card.chat, n);
    gone(card);
  };

  const reply = (card) => {
    card.replying = true;
    clearTimeout(card.timer);
    card.el.classList.add('replying');
    const form = card.el.querySelector('.kb-reply');
    form.hidden = false;
    form.querySelector('input').focus({ preventScroll: true });
  };
  N.reply = () => { if (now && answerable(now.chat)) reply(now); return now?.el.querySelector('.kb-reply input') ?? null; };

  /** Shows the notice of message `n` of a chat, unless there is a reason not to. */
  N.show = (chat, n, { stay = false } = {}) => {
    const e = W.get(chat), m = W.messages[chat]?.[n];
    const box = region();
    if (!box || !e || !m?.from || m.from === 'me' || N.quiet(chat)) return null;
    if (now?.replying) { waiting = [chat, n]; return null; }
    gone(now, true);
    const c = M.context();
    const name = V.name(c, chat);
    // «Message text on the lock screen» switched off: the name, and only that there is a message.
    const hidden = S.prefs.notify_lock === false;
    const what = hidden ? { text: t('mac.notice.new') } : V.preview(c, m);
    const who = !hidden && e.kind === 'group' ? `${V.name(c, m.from)}: ` : '';
    const el = M.make(`<div class="kb-notice mac-glass">
      <button type="button" class="kb-open">${K.avatar(e, { size: 40 })}<span class="kb-words"><span class="kb-title t-row" data-may-cut>${esc(name)}</span><span class="kb-text t-body">${what.icon ? K.icon(what.icon, { size: 14 }) : ''}${esc(who + what.text)}</span></span></button>
      <div class="kb-acts">${answerable(chat) ? `<button type="button" class="btn plain t-row" data-kb="reply"><span>${esc(t('kit.reply'))}</span></button>` : ''}<button type="button" class="mac-ib" data-kb="close" aria-label="${esc(t('kit.close'))}" data-tip="${esc(t('kit.close'))}">${K.icon('close', { size: 16 })}</button></div>
      <div class="kb-reply" hidden><input class="t-body" type="text" name="kb-reply" autocomplete="off" aria-label="${esc(t('kit.message'))}" placeholder="${esc(t('kit.message'))}"><button type="button" class="kb-send" data-kb="send" aria-label="${esc(t('kit.send'))}" data-tip="${esc(t('kit.send'))}">${K.icon('send', { size: 16, fill: true })}</button></div>
    </div>`);
    const card = { el, chat, n, stay, replying: false, timer: 0, state: M.state };
    const input = el.querySelector('input');
    el.addEventListener('click', (ev) => {
      const hit = ev.target.closest('button');
      if (!hit) return;
      if (hit.dataset.kb === 'reply') reply(card);
      else if (hit.dataset.kb === 'send') send(card, input);
      else if (hit.dataset.kb === 'close') gone(card);
      else { waiting = null; gone(card, true); M.openChat(chat, { at: n }); }
    });
    el.addEventListener('keydown', (ev) => {
      if (ev.isComposing) return;
      if (ev.key === 'Enter' && ev.target === input) send(card, input);
      else if (ev.key === 'Escape') gone(card);
      else return;
      ev.preventDefault();
      ev.stopPropagation();
    });
    el.addEventListener('pointerenter', () => clearTimeout(card.timer));
    el.addEventListener('pointerleave', () => later(card));
    el.addEventListener('focusin', () => clearTimeout(card.timer));
    el.addEventListener('focusout', (ev) => { if (!el.contains(ev.relatedTarget)) setTimeout(() => { if (now === card) later(card); }); });
    now = card;
    place();
    box.replaceChildren(el);
    later(card);
    return el;
  };

  /** A message from someone else: there is no server here, so this stands for its arrival. */
  N.arrive = (chat, message, how) => {
    const list = (W.messages[chat] ??= []);
    const m = { time: W.now, ...message };
    let n = list.findIndex((x) => x.from === m.from && x.text === m.text && x.time === m.time);
    if (n < 0) {
      if ([...list].reverse().find((x) => x.day)?.day !== 'today') list.push({ day: 'today' });
      n = list.push(m) - 1;
      let row = V.chat(chat);
      if (!row) W.chats.unshift((row = { id: chat, unread: 0 }));
      else W.chats.splice(0, W.chats.length, row, ...W.chats.filter((x) => x !== row));
      row.last = { from: m.from, text: m.text ?? undefined, voice: m.voice?.seconds, photo: !!m.photo || undefined, file: !!m.file || undefined };
      row.time = m.time;
      if (!inFront(chat)) row.unread = (row.unread ?? 0) + 1;
    }
    asked = how;
    document.dispatchEvent(new CustomEvent('conversations:changed', { detail: { chat, id: n, arrived: true } }));
    asked = null;
    return n;
  };
  document.addEventListener('conversations:changed', (e) => { if (e.detail.arrived) N.show(e.detail.chat, e.detail.id, asked ?? {}); });

  // Once its chat is in front, the notice has nothing left to say.
  const seen = () => { if (now && !now.replying && inFront(now.chat)) gone(now, true); };
  document.addEventListener('mac:painted', () => {
    region();
    // A scene starts from nothing (M.show makes a new state), and a notice of the last one goes with it.
    if (now && now.state !== M.state) { waiting = null; gone(now, true); }
    seen();
  });
  document.addEventListener('mac:front', seen);
})();
