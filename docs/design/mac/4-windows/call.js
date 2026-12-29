// A call, as a window of its own. Ringing in: a small glass card at the top right that leaves the
// keys where they are. Anything else: a solid window with three round keys. It floats over the
// others, so the chat can be read and written in while it goes on. The states, the megabytes, the
// line in the list of calls and the question before a night call are the phone's
// (people/b-call.js). No microphone is asked for: nobody is on the other end.
//
// MOTION: nafas   «Звоним» and «Связь пропала» breathe, as on the phone.
// MOTION: tob     one light across the picture when somebody answers, drawn by the kit.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const A = (M.aux = M.aux ?? {});

  const LIVE = ['calling', 'incoming', 'talking', 'weak', 'lost']; // a call that is not over
  const TIMED = ['talking', 'weak', 'lost']; // somebody has answered, so there is a clock
  const RING = 2500; // the stand-in for somebody picking up
  const ENDED = 2000;
  const SAMPLE = 252; // 4:12, what the sample call has lasted

  const call = () => M.state.windows.call;
  const node = () => M.node('call');
  const live = () => !!call() && LIVE.includes(call().state) && !!node();
  const isCard = (d) => d.state === 'incoming' || !!d.small;

  const seconds = (d) => (d.sec ?? (d.since ? Math.floor((Date.now() - d.since) / 1000) : 0));
  const clockOf = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  // 0,2 МБ for every 20 seconds begun: 0,6 МБ a minute, sent and received together.
  const used = (s) => {
    const n = s ? (Math.ceil(s / 20) / 5).toFixed(1) : '0';
    return K.size(`${S.state.lang === 'en' ? n : n.replace('.', ',')} МБ`);
  };

  /** What the window says under the name: the state or the running time, and the quieter line. */
  const words = (d) => {
    const p = W.people[d.id];
    const sec = seconds(d);
    const talking = d.state === 'talking' || d.state === 'weak';
    const line = talking ? clockOf(sec) : t(`people.call.${d.state === 'no-answer' ? 'no_answer' : d.state}`);
    let small = K.clock(p);
    if (talking) small = [used(sec), K.clock(p)].filter(Boolean).join(', ');
    if (d.state === 'lost') small = t('people.call.again_soon');
    if (d.state === 'ended') small = `${clockOf(sec)}, ${used(sec)}`;
    return { line, small, talking, waiting: d.state === 'calling' || d.state === 'lost' };
  };

  /* ---- drawing ------------------------------------------------------------ */
  const button = (act, label, kind) => `<button type="button" class="btn t-row ${kind}" data-mw="${act}"><span>${esc(label)}</span></button>`;

  const card = (d, p) => {
    const v = words(d);
    let acts = `${button('decline', t('people.call.decline'), 'mw-loss')}${button('answer', t('people.call.answer'), 'filled')}`;
    if (d.state !== 'incoming') acts = d.state === 'ended' ? '' : `${button('end', t('people.call.end'), 'mw-loss')}${button('open', t('people.call.return'), 'plain')}`;
    const about = d.state === 'incoming' ? [v.line, v.small] : [v.line, v.talking ? used(seconds(d)) : ''];
    return `<div class="mw-card mac-glass" role="group" aria-label="${esc(`${t('mac.win.call')}: ${p.name}`)}">`
      + `<div class="mw-card-who">${K.avatar(p, { size: 48 })}<div class="mw-card-names"><div class="mw-card-name t-row">${esc(p.name)}</div>`
      + `<div class="mw-card-sub t-sub" role="status"><span class="mw-line${v.waiting ? ' waiting' : ''}">${esc(about[0])}</span>${about[1] ? `<span>, </span><span class="mw-small">${esc(about[1])}</span>` : ''}</div></div></div>`
      + `${acts ? `<div class="mw-card-acts">${acts}</div>` : ''}</div>`;
  };

  const key = (act, icon, label, look = '', pressed) => `<button type="button" class="mw-key t-label ${look}" data-mw="${act}"${pressed === undefined ? '' : ` aria-pressed="${pressed}"`}><span class="mw-round">${K.icon(icon, { size: 22 })}</span><span class="mw-key-word">${esc(label)}</span></button>`;

  const controls = (d) => {
    if (d.state === 'ended') return '';
    if (d.state === 'no-answer') return `<div class="mw-acts">${button('record', t('people.call.record'), 'filled')}${button('again', t('people.call.again'), 'plain')}</div>`;
    const quiet = d.mic === 'off';
    const hushed = d.sound === 'off';
    const weak = d.state === 'weak' || d.state === 'lost'
      ? `<div class="mw-weak">${d.state === 'weak' ? `<p class="mw-weak-words t-sub" role="status">${K.icon('network_check', { size: 16 })}<span>${esc(t('people.call.weak'))}</span></p>` : ''}${button('record', t('people.call.weak_do'), 'plain')}</div>`
      : '';
    // Lit means you changed something, as on the phone: a lit microphone would read as muted.
    return `${weak}<div class="mw-keys">${key('mic', quiet ? 'mic_off' : 'mic', t('people.call.mic'), quiet ? 'lit' : '', !quiet)}${key('sound', hushed ? 'volume_off' : 'volume_up', t('mac.win.sound'), hushed ? 'lit' : '', !hushed)}${key('end', 'call_end', t('people.call.end'), 'stop')}</div>`;
  };

  const full = (d, p) => {
    const v = words(d);
    const quiet = d.mic === 'off' && (v.talking || v.waiting);
    return `${M.lights('all')}<div class="mw-drag mac-bar"></div><div class="mw-call">`
      + `<div class="mw-call-who mac-bar" data-keep="call">${K.avatar(p, { size: 120 })}<h1 class="mw-name t-title">${esc(p.name)}</h1>`
      + `<p class="mw-line t-body${v.waiting ? ' waiting' : ''}"${v.talking ? '' : ' role="status"'}>${esc(v.line)}</p>`
      + `<p class="mw-small t-body">${esc(v.small)}</p>`
      + `<p class="mw-muted t-sub" role="status"${quiet ? '' : ' hidden'}>${esc(t('people.call.mic_off'))}</p></div>`
      + `${controls(d)}</div>`;
  };

  const render = () => {
    const d = call();
    const p = d && W.people[d.id];
    if (!p) return '';
    return isCard(d) ? card(d, p) : full(d, p);
  };

  /* ---- where it stands ------------------------------------------------------ */
  const rect = (d) => {
    const desk = M.root.querySelector('.mac-desk');
    const more = Math.max(0, +M.look.ts - 1);
    const at = isCard(d)
      ? { w: 340 + more * 200, h: 116 + more * 36 }
      : { w: (d.big ? 400 : 320) + more * 80, h: (d.big ? 540 : 420) + more * 240 + (d.state === 'weak' || d.state === 'lost' ? 40 : 0) };
    return { w: Math.round(at.w), h: Math.round(at.h), x: Math.round(desk.clientWidth - at.w - 16), y: 40 };
  };
  /** A new size for what it has become. A window that was carried somewhere stays there. */
  const fit = () => {
    const d = call(), n = node();
    if (!d || !n) return;
    const at = rect(d);
    if (!isCard(d) && n.dataset.shape === 'full') {
      const desk = M.root.querySelector('.mac-desk');
      at.x = Math.max(0, Math.min(n.offsetLeft, desk.clientWidth - at.w));
      at.y = Math.max(24, Math.min(n.offsetTop, desk.clientHeight - at.h));
    }
    M.place('call', at);
  };
  /** Draws it again. Keys that were in it stay in it, also when the button under them has gone. */
  const redraw = () => {
    const n = node();
    if (!n) return;
    const had = n.contains(document.activeElement);
    fit();
    M.redraw('call');
    if (had && !n.contains(document.activeElement)) n.focus({ preventScroll: true });
  };

  const mount = (el) => {
    const d = call();
    const n = el.closest('.mac-window');
    if (!d || !n) return;
    n.dataset.shape = isCard(d) ? 'card' : 'full';
    n.setAttribute('aria-label', `${t('mac.win.call')}: ${W.people[d.id].name}`);
    if (isCard(d)) n.classList.remove('inactive');

    el.addEventListener('click', (e) => {
      const hit = e.target.closest('[data-mw]');
      if (!hit) return;
      const now = call();
      if (!now) return;
      const act = hit.dataset.mw;
      if (act === 'answer') answered();
      else if (act === 'decline') { log(now, 0); now.state = 'over'; M.close('call'); }
      else if (act === 'end') end();
      else if (act === 'open') show();
      else if (act === 'again') start(now.id, 'calling');
      else if (act === 'record') record();
      else if (act === 'mic') { now.mic = now.mic === 'off' ? 'on' : 'off'; M.redraw('call'); }
      else if (act === 'sound') { now.sound = now.sound === 'off' ? 'on' : 'off'; M.redraw('call'); }
    });
  };

  /* ---- what happens --------------------------------------------------------- */
  /** The call goes into the list of calls, once: whoever calls this changes the state at once. */
  const log = (d, s) => {
    S.people.logCall(d.id, d.dir, s);
    if (M.node('main')) M.paint('sidebar');
  };

  let beating = 0;
  const beat = () => {
    const d = call();
    if (!d || !node()) { clearInterval(beating); beating = 0; return; }
    if (d.state === 'calling' && !d.hold && Date.now() - d.began >= RING) answered();
    else if (d.state === 'ended' && Date.now() - d.endedAt >= ENDED) M.close('call');
    else if (TIMED.includes(d.state)) {
      const v = words(d);
      const put = (sel, text) => { const x = node().querySelector(sel); if (x && x.textContent !== text) x.textContent = text; };
      if (v.talking) {
        put('.mw-line', v.line);
        put('.mw-small', isCard(d) ? used(seconds(d)) : v.small);
      }
    }
  };

  const answered = () => {
    const d = call();
    Object.assign(d, { state: 'talking', since: Date.now() });
    redraw();
    K.light(node()?.querySelector('.mw-call-who > .av'));
  };

  const end = () => {
    const d = call();
    if (!d || !LIVE.includes(d.state)) return;
    // Nobody answered yet, so there is no conversation to say goodbye to.
    if (d.state === 'calling') { log(d, 0); d.state = 'over'; M.close('call'); return; }
    const s = seconds(d);
    log(d, s);
    Object.assign(d, { state: 'ended', sec: s, endedAt: Date.now() });
    redraw();
  };

  const record = () => {
    const d = call();
    const id = d.id;
    if (LIVE.includes(d.state)) log(d, TIMED.includes(d.state) ? seconds(d) : 0);
    d.state = 'over';
    M.close('call');
    voice(id);
  };

  const voice = (id) => {
    M.run('show-main');
    M.openChat(id);
    // the night was asked about just now: the message waits for their morning without asking again
    const view = M.chat?.view?.(id);
    if (view && V.night(W.people[id], W.now)) view.asked = 'morning';
    M.run('record');
  };

  const show = () => {
    const d = call();
    if (d.small) { d.small = false; redraw(); }
    M.front('call');
  };

  const start = (id, state, more = {}) => {
    const front = M.state.front;
    const keys = document.activeElement;
    const n = node();
    M.state.windows.call = {
      id, state, dir: state === 'incoming' ? 'in' : 'out', began: Date.now(),
      since: TIMED.includes(state) ? Date.now() - SAMPLE * 1000 : 0,
      mic: 'on', sound: 'on', small: false, big: false, ...more,
    };
    if (n) { redraw(); M.front('call'); } else M.open('call', { at: rect(call()) });
    // Somebody ringing never takes the keys from what is being written.
    if (state === 'incoming' && front !== 'call') {
      M.front(front);
      if (keys?.isConnected && keys !== document.body) keys.focus({ preventScroll: true });
    }
    beating ||= setInterval(beat, 250);
  };

  /* ---- ringing somebody ------------------------------------------------------ */
  const callable = (id) => {
    const p = W.people[id];
    return !!p && id !== 'me' && !p.stranger && !V.blocked(id);
  };
  // Not about somebody who was here in the last half hour (DIRECTION 13).
  const asleep = (p) => {
    const minutes = /^(\d+)m$/.exec(p.lastSeen ?? '');
    return V.night(p, W.now) && !(p.lastSeen === 'online' || (minutes && Number(minutes[1]) < 30));
  };

  const ask = (p) => {
    M.run('show-main');
    M.sheet('main', {
      title: t('people.call.late_title'),
      body: t('people.call.late_body'),
      w: 540,
      html: `<div class="mw-late">${K.avatar(p, { size: 32 })}<div><p class="t-row">${esc(p.name)}</p><p class="mw-quiet t-sub">${esc(K.clock(p))}</p></div></div>`,
      actions: [
        { label: t('kit.cancel'), kind: 'plain' },
        { label: t('people.call.late_do'), kind: 'plain', run: () => { M.shut(); start(p.id, 'calling'); return false; } },
        // the gentle answer, filled and last, as when a message is sent at night
        { label: t('people.call.record'), kind: 'filled', focus: true, run: () => { M.shut(); voice(p.id); return false; } },
      ],
    });
  };

  A.call = (id, state, more) => start(id, state, more);
  A.ring = (id) => {
    if (!callable(id) || M.state.offline) return;
    if (live()) {
      // One call at a time: a second one is not started, and the first is not dropped to make room.
      if (call().id !== id && M.node('main')) M.say(t('people.call.busy'));
      show();
      return;
    }
    if (asleep(W.people[id])) ask(W.people[id]); else start(id, 'calling');
  };

  M.window('call', {
    title: 'mac.win.call', w: 320, h: 420, lights: 'all', render, mount,
    // The red button hangs up, as closing a call does on a computer.
    close: (d) => {
      if (d && LIVE.includes(d.state)) { log(d, TIMED.includes(d.state) ? seconds(d) : 0); d.state = 'over'; }
    },
  });

  // A button says whom it rings; the menu and the keyboard mean the open chat.
  let aimed = null;
  M.root.addEventListener('click', (e) => {
    const hit = e.target.closest('[data-do="call"][data-id]');
    if (!hit) return;
    aimed = hit.dataset.id;
    setTimeout(() => { aimed = null; });
  }, true);
  M.command({
    id: 'call', menu: 'chat', group: 2, label: 'conversations.call',
    run: (target) => A.ring(target?.dataset?.id ?? M.state.chat),
    enabled: () => !M.state.offline && !M.node('sign-in') && callable(aimed ?? M.state.chat),
  });

  // Yellow makes it the small card, green makes it larger. Nothing here imitates the Dock.
  document.addEventListener('mac:light', (e) => {
    const d = call();
    if (e.detail.id !== 'call' || !d) return;
    if (e.detail.act === 'minimize') d.small = true; else d.big = !d.big;
    redraw();
    if (d.small) node()?.querySelector('[data-mw=open]')?.focus({ preventScroll: true });
  });

  // It stays above the other windows, and the card keeps its glass though it never has the keys.
  document.addEventListener('mac:front', () => {
    const n = node(), d = call();
    if (!n || !d) return;
    if (isCard(d)) n.classList.remove('inactive');
    const top = Math.max(0, ...[...M.root.querySelectorAll('.mac-window')].filter((x) => x !== n).map((x) => +x.style.zIndex || 0));
    n.style.zIndex = top + 1;
  });
  // When another window closes, the keys go to the chat and not to the call that floats over it.
  document.addEventListener('mac:closed', (e) => {
    if (e.detail !== 'call' && M.state.front === 'call' && M.node('main') && !M.node('main').classList.contains('minimized')) M.front('main');
  });

  // A press on the small card leaves the keys where they are.
  const onCard = (e) => !!e.target.closest?.('.mw-card');
  addEventListener('pointerdown', (e) => { if (onCard(e)) e.stopPropagation(); }, true);
  addEventListener('mousedown', (e) => { if (onCard(e)) e.preventDefault(); }, true);

  // A call that is over goes at once with Esc.
  document.addEventListener('keydown', (e) => {
    const d = call();
    if (e.key !== 'Escape' || e.defaultPrevented || M.shown() || !node() || !d || !['ended', 'no-answer'].includes(d.state)) return;
    e.preventDefault();
    M.close('call');
  });

  document.addEventListener('sakina:set', fit);
})();
