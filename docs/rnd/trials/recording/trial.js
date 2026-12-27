// The trial: one chat, two versions of the recording bar. The bench words are Russian; the phone is Russian or Tajik.
(() => {
  const w = (ru, tg) => ({ ru, tg });
  // Words the app has today (kit.js, 0-words.js), then three drafts this trial adds. Tajik drafts need the reviewer.
  const WORDS = {
    back: w('Назад', 'Бозгашт'), search: w('Поиск', 'Ҷустуҷӯ'), attach: w('Прикрепить', 'Замима кардан'),
    message: w('Сообщение', 'Паём'), send: w('Отправить', 'Фиристодан'), record: w('Записать голосовое', 'Паёми овозӣ сабт кардан'),
    cancel: w('Отмена', 'Бекор кардан'), undo: w('Отменить', 'Бекор кардан'), del: w('Удалить', 'Нест кардан'),
    play: w('Слушать', 'Гӯш кардан'), pause: w('Пауза', 'Таваққуф'), slide: w('Влево, чтобы отменить', 'Ба чап кашед, бекор мешавад'),
    today: w('Сегодня', 'Имрӯз'), yesterday: w('вчера', 'дирӯз'), online: w('в сети, там {time}', 'дар шабака, он ҷо {time}'),
    stop: w('Остановить запись', 'Сабтро боздоштан'), // draft, read aloud only
    deleted: w('Запись удалена', 'Сабт нест шуд'), // draft
  };
  const LOOKS = { a320: { platform: 'android', w: 320, h: 640, name: 'Android 320' }, a360: { platform: 'android', w: 360, h: 700, name: 'Android 360' }, i375: { platform: 'ios', w: 375, h: 700, name: 'iPhone 375' }, i393: { platform: 'ios', w: 393, h: 740, name: 'iPhone 393' } };
  const VERSIONS = { A: ['A. «Стоп» на месте «Отмена»', 'Выбросить запись: «Стоп», потом «Удалить».'], B: ['B. «Отмена», «Стоп», «Отправить»', 'Так, как написано в предложении.'] };

  const narrow = matchMedia('(max-width: 759px)');
  const apple = /iPhone|iPad|iPod/.test(navigator.userAgent);
  const S = {
    lang: 'ru', theme: matchMedia('(prefers-color-scheme: light)').matches ? 'day' : 'night',
    look: apple ? 'i375' : 'a320', ab: 'A',
    calm: matchMedia('(prefers-reduced-motion: reduce)').matches,
    source: Rec.canRecord() ? 'mic' : 'made', silent: false, refused: !Rec.canRecord(),
  };

  const t = (key, lang = S.lang) => WORDS[key][lang];
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const $ = (sel, root = document) => root.querySelector(sel);
  const icon = (name, size = 24) => `<svg class="icon" width="${size}" height="${size}" viewBox="0 -960 960 960" fill="currentColor" aria-hidden="true"><path d="${ICONS[name]}"/></svg>`;
  const mmss = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
  const two = (n) => String(n).padStart(2, '0');
  const clock = () => { const d = new Date(); return `${two(d.getHours())}:${two(d.getMinutes())}`; };

  /* ---- waves ------------------------------------------------------------- */
  const waves = new Map(); // id -> values 0..31
  const high = (v) => 3 + Math.round((Math.min(31, Math.max(0, v)) / 31) * 17);
  // kit.js draws 40 bars; here as many as there is room for, up to 40, so that the end is not cut off.
  const waveSvg = (values, bars) => `<svg width="${bars * 4 - 2}" height="20" viewBox="0 0 ${bars * 4 - 2} 20">${Array.from({ length: bars }, (_, i) => {
    const from = Math.floor((i * values.length) / bars);
    const h = high(Math.max(0, ...values.slice(from, Math.max(from + 1, Math.floor(((i + 1) * values.length) / bars)))));
    return `<rect x="${i * 4}" y="${(20 - h) / 2}" width="2" height="${h}" rx="1"/>`;
  }).join('')}</svg>`;
  const fitWaves = (root) => root.querySelectorAll('.track.wave').forEach((track) => {
    track.style.width = '';
    track.innerHTML = '';
    const bars = Math.max(1, Math.min(40, Math.floor((track.clientWidth + 2) / 4)));
    const svg = waveSvg(waves.get(track.dataset.wave) ?? [], bars);
    track.dataset.bars = bars;
    track.style.width = `${bars * 4 - 2}px`;
    track.innerHTML = `${svg}<i>${svg}</i>`;
  });

  /* ---- the chat ---------------------------------------------------------- */
  const loaf = (() => {
    const dots = (cx, cy, r, n, s) => Array.from({ length: n }, (_, i) => `<circle cx="${(cx + r * Math.cos(2 * Math.PI * i / n)).toFixed(1)}" cy="${(cy + r * Math.sin(2 * Math.PI * i / n)).toFixed(1)}" r="${s}"/>`).join('');
    return `<svg class="av-photo" viewBox="0 0 100 100" aria-hidden="true"><rect width="100" height="100" fill="var(--pic-1)"/><path d="M0 72 100 46V100H0Z" fill="var(--pic-2)"/><circle cx="50" cy="51.5" r="40" fill="var(--pic-7)"/><circle cx="50" cy="49.5" r="39.5" fill="var(--pic-5)"/><circle cx="49.4" cy="48.4" r="36" fill="var(--pic-3)"/><circle cx="50" cy="50" r="25.6" fill="var(--pic-5)"/><circle cx="50.6" cy="51" r="23.6" fill="var(--pic-4)"/><g fill="var(--pic-7)">${dots(50.6, 51, 0, 1, 2.6)}${dots(50.6, 51, 7.2, 6, 1.8)}${dots(50.6, 51, 16.4, 14, 1.8)}</g></svg>`;
  })();
  waves.set('ocha', '4 9 17 22 26 19 8 3 11 21 27 29 24 16 7 2 2 13 20 23 18 25 30 22 12 6 14 19 27 21 15 9 3 2 10 18 24 20 26 23 17 11 8 15 13 7 4 2'.split(' ').map(Number));
  const HISTORY = [
    { day: 'yesterday' },
    { text: 'Нонатро хӯрдӣ?', time: '20:14' },
    { mine: true, text: 'Ҳа оча, ош пухтем бо бачаҳо', time: '20:20', tick: 'done_all' },
    { voice: 'ocha', seconds: 42, time: '20:31' },
    { mine: true, text: 'Фардо занг мезанам, пас аз кор', time: '20:33', tick: 'done_all' },
    { day: 'today' },
    { text: 'Хайр писарам. Бобот пурсид, кай меоӣ', time: '09:02' },
    { text: 'Ба ту ҳам мефиристодам, агар мерасид', time: '12:41' },
  ];
  const stamp = (m) => `<span class="stamp t-num${m.tick === 'schedule' ? ' pending' : ''}">${m.time}${m.tick ? icon(m.tick, 16) : ''}</span>`;
  const voice = ({ id, seconds, after = '' }) => `<div class="voice" data-voice="${id}"><button type="button" class="ctl" data-act="play" aria-label="${esc(t('play'))}">${icon('play_arrow-fill')}</button><span class="voice-body"><span class="track wave" data-wave="${id}" aria-hidden="true"></span><span class="meta t-num"><span>${mmss(seconds)}</span>${after}</span></span></div>`;
  const bubble = (m, chain) => {
    if (m.day) return `<p class="day t-num">${t(m.day)}</p>`;
    const body = m.voice ? voice({ id: m.voice, seconds: m.seconds, after: stamp(m) })
      : `<span class="t-body text">${esc(m.text)}</span><span class="t-num" style="visibility:hidden;margin-left:8px;white-space:nowrap">00:00${m.tick ? ' ✓✓' : ''}</span>${stamp(m)}`;
    return `<div class="msg ${m.mine ? 'mine' : 'theirs'} ${chain}"><div class="msg-col"><div class="bubble ${m.mine ? 'mine' : 'theirs'}${m.voice ? ' audio' : ''}">${body}</div></div></div>`;
  };
  const thread = (list) => list.map((m, i) => bubble(m, i && !list[i - 1].day && !!list[i - 1].mine === !!m.mine ? 'last' : 'only')).join('');
  const header = (ios) => {
    const d = new Date(Date.now() + 5 * 3600e3);
    return `<header class="hd"><button type="button" class="ib" aria-label="${t('back')}">${icon(ios ? 'arrow_back_ios_new' : 'arrow_back')}</button><div class="hd-who"><span class="av ochre" style="--av:40px" aria-hidden="true">О${loaf}</span><span class="hd-names"><span class="t-row one">Оча</span><span class="t-sub hd-sub one">${t('online').replace('{time}', `${two(d.getUTCHours())}:${two(d.getUTCMinutes())}`)}</span></span></div><button type="button" class="ib" aria-label="${t('search')}">${icon('search')}</button></header>`;
  };

  /* ---- the composer in its five forms ------------------------------------ */
  const sendButton = () => `<button type="button" class="send" data-act="send" aria-label="${t('send')}">${icon('send-fill')}</button>`;
  const head = (seconds, cls) => `<div class="rec ${cls}" role="timer" aria-live="off" aria-label="${t('record')}"><span class="rec-mic">${icon('mic-fill')}</span><span class="t-row t-num clock">${mmss(seconds)}</span>${cls.includes('metered') ? '<span class="strip" aria-hidden="true"></span>' : ''}</div>`;
  const cancelButton = () => `<button type="button" class="textbtn t-row" data-act="cancel">${t('cancel')}</button>`;
  const stopButton = () => `<button type="button" class="ib ink" data-act="stop" aria-label="${t('stop')}">${icon('stop-fill')}</button>`;
  const FOOT = {
    idle(ios) {
      const clip = `<button type="button" class="ib ink-2" data-act="attach" aria-label="${t('attach')}">${icon('attach_file')}</button>`;
      const field = `<div class="field-box"><textarea class="t-body" rows="1" placeholder="${t('message')}" aria-label="${t('message')}"></textarea>${ios ? '' : clip}</div>`;
      return `<div class="composer-row">${ios ? clip : ''}${field}<button type="button" class="ib ink-2" data-act="record" aria-label="${t('record')}">${icon('mic')}</button></div>`;
    },
    held: (ios, o) => `<div class="composer-row">${head(o.seconds, 'conversations-rec metered')}<span class="conversations-slide t-sub ink-2"${o.lock ? ' style="visibility:hidden"' : ''}><span>${t('slide')}</span></span><button type="button" class="ib ink-2 conversations-held" data-act="record" aria-label="${t('record')}">${icon('mic-fill')}</button></div>`,
    today: (ios, o) => `<div class="composer-row">${head(o.seconds, '')}${cancelButton()}${sendButton()}</div>`,
    A: (ios, o) => `<div class="composer-row">${head(o.seconds, 'metered')}${stopButton()}${sendButton()}</div>`,
    B: (ios, o) => `<div class="composer-row">${head(o.seconds, 'metered')}${cancelButton()}${stopButton()}${sendButton()}</div>`,
    stopped: (ios, o) => `<div class="composer-row conversations-stopped">${voice({ id: o.id, seconds: o.seconds })}<button type="button" class="textbtn t-row" data-act="drop">${t('del')}</button>${sendButton()}</div>`,
  };
  const shell = (el, look, lang) => {
    el.className = `ph${S.calm ? ' calm' : ''}`;
    el.dataset.platform = look.platform;
    el.dataset.theme = S.theme;
    el.lang = lang;
    el.style.setProperty('--w', `${look.w}px`);
    el.style.setProperty('--h', `${look.h}px`);
    el.style.setProperty('--gutter', look.w < 344 ? '12px' : '16px');
  };

  /* ---- the strip --------------------------------------------------------- */
  const paintStrip = (strip, s) => {
    const n = Math.max(0, Math.floor((strip.clientWidth + 2) / 4));
    while (strip.children.length > n) strip.lastChild.remove();
    while (strip.children.length < n) {
      const bar = document.createElement('i');
      bar.style.right = `${strip.children.length * 4}px`;
      strip.append(bar);
    }
    // Less movement: nothing travels. The row is a level meter that steps four times a second.
    if (S.calm) {
      const step = Math.floor(s.values.length / 2.5);
      if (strip.dataset.step === `${step}|${n}`) return n;
      strip.dataset.step = `${step}|${n}`;
    }
    const lit = Math.round((s.level / 31) * n);
    for (let k = 0; k < n; k++) {
      let h;
      if (S.calm) h = n - 1 - k < lit ? high(s.level) : 3;
      else { const v = s.values[s.values.length - 1 - k]; h = v === undefined ? 0 : high(v); }
      strip.children[k].style.transform = `scaleY(${h / 20})`;
    }
    return n;
  };

  /* ---- playing ----------------------------------------------------------- */
  let playing = null;
  const stopPlaying = () => {
    if (!playing) return;
    const p = playing;
    playing = null;
    cancelAnimationFrame(p.raf);
    p.audio?.pause();
    draw(p, 0);
    button(p, false);
  };
  const button = (p, on) => {
    const b = $('.ctl', p.box);
    b.innerHTML = icon(on ? 'pause-fill' : 'play_arrow-fill');
    b.setAttribute('aria-label', t(on ? 'pause' : 'play'));
  };
  // calm: the played part grows a bar at a time, four times a second, instead of gliding
  const draw = (p, done) => {
    const i = $('.track > i', p.box);
    if (!i) return;
    if (S.calm) done = Math.floor(done * p.seconds * 4) / (p.seconds * 4 || 1);
    i.style.transform = `translateX(${(done - 1) * 100}%)`;
    i.firstElementChild.style.transform = `translateX(${(1 - done) * 100}%)`;
  };
  const play = (box, m) => {
    if (playing?.box === box) { stopPlaying(); return; }
    stopPlaying();
    const audio = m.url ? new Audio(m.url) : null;
    const total = (m.ms ?? m.seconds * 1000) / 1000;
    const from = performance.now();
    const p = (playing = { box, audio, seconds: total, raf: 0 });
    audio?.play().catch(() => {});
    button(p, true);
    const step = () => {
      if (playing !== p) return;
      if (!box.isConnected) { stopPlaying(); return; }
      const at = audio ? audio.currentTime : (performance.now() - from) / 1000;
      if (audio?.ended || at >= total) { stopPlaying(); return; }
      draw(p, at / total);
      p.raf = requestAnimationFrame(step);
    };
    p.raf = requestAnimationFrame(step);
  };

  /* ---- a phone that can be used ------------------------------------------ */
  let made = 0; // ids
  const phones = [];
  const makePhone = (version) => {
    const figure = document.createElement('figure');
    figure.innerHTML = `<figcaption><b>${VERSIONS[version][0]}</b><span>${VERSIONS[version][1]}</span></figcaption><div></div><p class="readout" role="status"></p>`;
    const el = $('figcaption + div', figure); // the numbers stand under the phone: nothing above it may move under a finger
    const live = $('.readout', figure);
    const P = { version, figure, el, mode: 'idle', s: null, draft: null, sent: [], lock: false, pointer: null };
    const look = () => (narrow.matches ? { ...LOOKS[S.look], w: document.documentElement.clientWidth } : LOOKS[S.look]);

    const paint = () => {
      const s = P.s;
      if (!s) return;
      const time = $('.clock', el);
      const now = mmss(s.elapsed() / 1000);
      if (time && time.textContent !== now) time.textContent = now;
      const strip = $('.strip', el);
      if (!strip) return;
      const n = paintStrip(strip, s);
      const words = `Сейчас на экране: место ${Math.round(strip.clientWidth)} px, полосок ${n}. ${s.real ? 'Уровень с микрофона.' : s.t0 ? 'Уровень выдуманный.' : ''}`;
      if (live.textContent !== words) live.textContent = words;
    };
    const foot = () => {
      const box = $('.composer', el);
      const ios = el.dataset.platform === 'ios';
      const seconds = P.s ? P.s.elapsed() / 1000 : 0;
      const kind = P.mode === 'hands' ? version : P.mode;
      box.innerHTML = FOOT[kind](ios, { seconds: P.mode === 'stopped' ? P.draft.seconds : seconds, lock: P.lock, id: P.draft?.id });
      fitWaves(box);
      if (P.mode === 'held' || P.mode === 'hands') paint();
      else live.textContent = '';
      placeSnack();
    };
    const bottom = () => { const b = $('.body', el); if (b) b.scrollTop = b.scrollHeight; };
    const whole = () => {
      stopPlaying();
      const l = look();
      shell(el, l, S.lang);
      const ios = l.platform === 'ios';
      el.innerHTML = `<div class="page">${header(ios)}<div class="body chat"><div class="thread">${thread([...HISTORY, ...P.sent])}</div></div><div class="foot"><div class="composer"></div></div></div>`;
      if (P.snack) el.append(P.snack);
      foot();
      fitWaves($('.thread', el));
      bottom();
      figure.style.setProperty('--w', `${l.w}px`);
    };
    const to = (mode) => { P.mode = mode; foot(); bottom(); };

    /* undo, the kit's own bar: 10 s, held while a finger or focus is on it */
    const placeSnack = () => {
      if (!P.snack?.isConnected) { el.style.removeProperty('--snack-room'); return; }
      const f = $('.foot', el);
      const room = P.snack.offsetHeight + 16;
      el.style.setProperty('--snack-room', `${room}px`);
      P.snack.style.bottom = `${f.offsetHeight - room + 8}px`;
      bottom();
    };
    const dropSnack = () => {
      clearTimeout(P.snackTimer);
      P.snack?.remove();
      P.snack = null;
      el.style.removeProperty('--snack-room');
    };
    const undoBar = (kept) => {
      dropSnack();
      const host = document.createElement('div');
      host.className = 'snack-host';
      host.innerHTML = `<div class="snack" role="status"><span class="snack-text t-body">${t('deleted')}</span><button type="button" class="t-row" data-act="undo">${t('undo')}</button></div>`;
      P.snack = host;
      P.kept = kept;
      el.append(host);
      const run = () => { clearTimeout(P.snackTimer); P.snackTimer = setTimeout(dropSnack, 10000); };
      host.addEventListener('pointerdown', () => clearTimeout(P.snackTimer));
      host.addEventListener('pointerup', run);
      host.addEventListener('pointercancel', run);
      host.addEventListener('focusin', () => clearTimeout(P.snackTimer));
      host.addEventListener('focusout', run);
      run();
      placeSnack();
    };

    const begin = (mode) => {
      // one microphone: the other phone's recording stops and waits
      phones.forEach((o) => { if (o !== P && o.s) o.toBar(); });
      dropSnack();
      stopPlaying();
      Rec.wake();
      const s = (P.s = Rec.start({
        want: () => S.source,
        silent: () => S.silent,
        refused: () => { S.source = 'made'; S.refused = true; bench(); },
      }));
      s.onvalue = () => { if (P.s === s) paint(); };
      s.ready.then(() => { if (P.s === s) { paint(); says(); } });
      P.lock = false;
      to(mode);
    };
    // ends the recording and gives it back; the composer is free at once
    const take = () => {
      const s = P.s;
      P.s = null;
      return s.stop().then((r) => { const id = `r${++made}`; waves.set(id, r.wave); return { ...r, id }; });
    };
    P.toBar = async () => {
      if (!P.s) return;
      const taken = take();
      P.draft = await taken;
      if (P.s) return; // a new one has started meanwhile
      to('stopped');
      $('.ctl', el)?.focus({ preventScroll: true });
    };
    const send = (r) => {
      const m = { mine: true, voice: r.id, seconds: r.seconds, ms: r.ms, url: r.url, time: clock(), tick: 'schedule' };
      P.sent.push(m);
      P.draft = null;
      P.mode = 'idle';
      whole();
      setTimeout(() => { m.tick = 'check'; const s = $(`[data-voice="${r.id}"] .stamp`, el); if (s) s.outerHTML = stamp(m); }, 700);
      $('#sent').textContent = r.real
        ? `Отправлено (никуда): ${mmss(r.seconds)}, файл ${Math.max(1, Math.round(r.bytes / 1024))} КБ, ${Math.round((r.bytes * 8) / r.ms)} кбит/с, ${r.type}.`
        : `Отправлено (никуда): ${mmss(r.seconds)}, без звука: уровень выдуманный.`;
    };
    const slideAway = () => {
      navigator.userActivation?.hasBeenActive && navigator.vibrate?.(10);
      const long = P.s.elapsed() > 3000;
      const taken = take();
      P.pointer = null;
      P.swallow = Date.now() + 600;
      to('idle');
      if (long) undoBar(taken);
    };

    el.addEventListener('pointerdown', (e) => {
      P.swallow = 0; // a new press: its click is its own
      if (e.target.closest('.composer .send')) { e.preventDefault(); return; }
      if (!e.target.closest('[data-act=record]') || !e.isPrimary || e.button !== 0 || P.s) return;
      e.preventDefault();
      el.setPointerCapture(e.pointerId);
      Object.assign(P, { pointer: e.pointerId, x: e.clientX, y: e.clientY, at: Date.now() });
      begin('held');
    });
    el.addEventListener('pointermove', (e) => {
      if (e.pointerId !== P.pointer || P.mode !== 'held' || P.lock) return;
      const dx = e.clientX - P.x;
      if (-dx >= Math.min(el.clientWidth * 0.35, 140)) { slideAway(); return; }
      const hint = $('.conversations-slide', el);
      if (P.y - e.clientY >= 64) { P.lock = true; hint.style.visibility = 'hidden'; paint(); }
      else hint.firstElementChild.style.transform = `translateX(${Math.min(0, dx) / 2}px)`;
    });
    const lift = (e) => {
      if (e.pointerId !== P.pointer) return;
      P.pointer = null;
      if (e.type === 'pointerup') P.swallow = Date.now() + 350;
      if (P.mode !== 'held') return;
      if (e.type !== 'pointerup' || P.lock || Date.now() - P.at < 700) { to('hands'); $('.send', el).focus({ preventScroll: true }); return; }
      to('idle');
      take().then(send);
    };
    el.addEventListener('pointerup', lift);
    el.addEventListener('pointercancel', lift);
    // a permission question can swallow the release: then it is hands-free, not stuck under no finger
    el.addEventListener('lostpointercapture', (e) => { if (e.target === el) lift(e); });
    el.addEventListener('contextmenu', (e) => { if (e.target.closest('.composer')) e.preventDefault(); });
    el.addEventListener('click', (e) => {
      // the button that appears under the finger is not tapped by the same press
      if (e.detail > 0 && Date.now() < (P.swallow ?? 0)) { P.swallow = 0; return; }
      const hit = e.target.closest('[data-act]');
      if (!hit) return;
      const act = hit.dataset.act;
      if (act === 'record' && e.detail === 0 && !P.s) { begin('hands'); $('.send', el).focus({ preventScroll: true }); }
      else if (act === 'stop') P.toBar();
      else if (act === 'cancel') { take(); to('idle'); }
      else if (act === 'drop') { stopPlaying(); P.draft = null; to('idle'); }
      else if (act === 'send') {
        if (P.mode === 'stopped') { stopPlaying(); send(P.draft); }
        else if (P.s && P.s.elapsed() >= 700) { to('idle'); take().then(send); }
      } else if (act === 'undo') {
        const kept = P.kept;
        dropSnack();
        kept.then((r) => { if (P.s) return; P.draft = r; to('stopped'); $('.ctl', el).focus({ preventScroll: true }); });
      } else if (act === 'play') {
        const box = hit.closest('.voice');
        const id = box.dataset.voice;
        play(box, P.draft?.id === id ? P.draft : P.sent.find((m) => m.voice === id) ?? { seconds: 42 });
      }
    });
    P.draw = whole;
    return P;
  };

  /* ---- the numbers ------------------------------------------------------- */
  // Measured here, in this browser, on hidden copies of each phone: not typed in.
  const measure = () => {
    const bench = $('#measure');
    const rows = [];
    waves.set('sample', []);
    const calm = S.calm;
    for (const look of Object.values(LOOKS)) {
      for (const lang of ['ru', 'tg']) {
        const el = document.createElement('div');
        bench.append(el);
        shell(el, look, lang);
        const ios = look.platform === 'ios';
        const keep = S.lang;
        S.lang = lang;
        el.innerHTML = `<div class="page">${header(ios)}<div class="body chat"></div><div class="foot"><div class="composer"></div></div></div>`;
        const box = $('.composer', el);
        const draw = (kind) => { box.innerHTML = FOOT[kind](ios, { seconds: 7, id: 'sample' }); };
        const rect = (sel) => $(sel, box).getBoundingClientRect();
        const lines = () => { const b = $('[data-act=cancel]', box); const r = document.createRange(); r.selectNodeContents(b); return r.getClientRects().length; };
        const strip = () => { const px = rect('.strip').width; return { px: Math.round(px), bars: Math.max(0, Math.floor((px + 2) / 4)) }; };
        const row = { look: look.name, lang };
        draw('today'); // as the proposal's skeptic counted it: from the clock to the button, without the clock's own 8 px edge
        row.today = Math.round(rect('[data-act=cancel]').left - rect('.clock').right - 8);
        draw('A'); row.A = strip();
        draw('B'); row.B = strip(); row.wraps = lines() > 1; row.spill = $('.composer-row', box).scrollWidth > $('.composer-row', box).clientWidth + 1;
        draw('held'); row.held = strip();
        draw('stopped'); fitWaves(box);
        const track = $('.track', box);
        row.wave = Number(track.dataset.bars);
        rows.push(row);
        S.lang = keep;
        el.remove();
      }
    }
    S.calm = calm;
    const cell = (x) => `<span class="${x.bars < 15 ? 'bad' : ''}">${x.px} px, ${x.bars}</span>`;
    $('#numbers').innerHTML = rows.map((r) => `<tr><th>${r.look}</th><td>${r.lang === 'ru' ? 'русский' : 'тоҷикӣ'}</td><td>${r.today} px</td><td>${cell(r.A)}</td><td>${cell(r.B)}${r.wraps ? ', «Отмена» в две строки' : ''}${r.spill ? ', ряд не помещается' : ''}</td><td>${cell(r.held)}</td><td>${r.wave} из 40</td></tr>`).join('');
    const first = rows.find((r) => r.look === 'Android 320' && r.lang === 'tg');
    $('#first').textContent = `Здесь, в этом браузере: ${first.A.bars} (${first.A.bars >= 15 ? 'не меньше 15, это не опровергло' : 'меньше 15: идея в этом виде неверна'}).`;
    window.trialNumbers = rows; // for whoever measures
  };

  /* ---- the bench --------------------------------------------------------- */
  const says = () => {
    $('#says').textContent = S.source === 'mic'
      ? 'Полоски идут от настоящего микрофона. Запись остаётся в этой вкладке и пропадает при перезагрузке.'
      : `${S.refused ? 'Браузер не дал микрофон. ' : ''}Уровень выдуманный: полоски не слышат вас, и слушать нечего.`;
  };
  const bench = () => {
    document.querySelectorAll('[data-set]').forEach((b) => {
      const [k, v] = b.dataset.set.split(':');
      b.setAttribute('aria-pressed', String(S[k]) === v);
    });
    $('#silent').checked = S.silent;
    $('#silent').disabled = S.source === 'mic';
    $('#calm').checked = S.calm;
    says();
  };
  const redraw = () => {
    phones.forEach((p) => { p.figure.classList.toggle('chosen', p.version === S.ab); p.draw(); });
    bench();
  };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-set]');
    if (!b) return;
    const [k, v] = b.dataset.set.split(':');
    // a phone that is put away must not go on recording
    if (k === 'ab') phones.forEach((p) => p.s && p.toBar());
    S[k] = v;
    if (k === 'source') { S.refused = false; if (v === 'mic' && !Rec.canRecord()) { S.source = 'made'; S.refused = true; } }
    redraw();
  });
  $('#silent').addEventListener('change', (e) => { S.silent = e.target.checked; });
  $('#calm').addEventListener('change', (e) => { S.calm = e.target.checked; redraw(); measure(); });
  $('#allow').addEventListener('click', async () => {
    try { const s = await Rec.stream(); s.getTracks().forEach((x) => x.stop()); S.source = 'mic'; S.refused = false; }
    catch { S.source = 'made'; S.refused = true; }
    bench();
  });

  for (const v of ['A', 'B']) { const p = makePhone(v); phones.push(p); $('#phones').append(p.figure); }
  // Weights load when first used; measuring before that would give the fallback font's widths.
  Promise.all([400, 500, 600].map((n) => document.fonts.load(`${n} 16px "IBM Plex Sans"`, 'Бекор қӯҳ'))).catch(() => []).then(() => {
    redraw();
    measure();
    $('#font').textContent = document.fonts.check('600 16px "IBM Plex Sans"') && [...document.fonts].some((f) => f.status === 'loaded') ? '' : 'Шрифт Sakina не загрузился: числа ниже посчитаны другим шрифтом и не годятся.';
    document.documentElement.dataset.ready = '';
  });
  let wide = innerWidth;
  addEventListener('resize', () => { if (innerWidth !== wide && !phones.some((p) => p.s)) { wide = innerWidth; redraw(); } });
})();
