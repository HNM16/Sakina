// Settings: one window 660 wide, as high as the pane that is open, six panes under a glass bar, one
// column. Every control works at once; only the name has a Save. The rows and words are the phone's (screens/you), with the
// Mac's own where the phone says «телефон». Then signing out, which starts here.
// The colour sets are the designers' tool and stay in the strip under the screen.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const P = S.people;
  const M = S.mac;
  const A = (M.aux = M.aux ?? {});

  const PANES = [
    ['profile', 'account_circle', 'kit.tab.profile'],
    ['look', 'palette', 'mac.win.look'],
    ['notifications', 'notifications', 'you.notifications'],
    ['privacy', 'lock', 'you.privacy'],
    ['data', 'data_usage', 'mac.win.data'],
    ['devices', 'devices', 'you.devices'],
  ];
  const paneName = (id) => t(PANES.find((p) => p[0] === id)[2]);
  const w = () => M.state.windows.settings;
  const node = () => M.node('settings');
  const me = () => W.people.me;
  const signedOut = () => !!M.node('sign-in');

  /* ---- theme and text size -------------------------------------------------- */
  const light = matchMedia('(prefers-color-scheme: light)');
  const system = () => (light.matches ? 'day' : 'night');
  // What the person chose, unless the screen has been changed from the strip since.
  const chosenTheme = () => {
    const kept = S.prefs.macTheme ?? (M.look.theme === system() ? 'mac' : M.look.theme);
    return (kept === 'mac' ? system() : kept) === M.look.theme ? kept : M.look.theme;
  };
  const setTheme = (v) => { S.prefs.macTheme = v; M.set({ theme: v === 'mac' ? system() : v }); };
  light.addEventListener('change', () => { if (S.prefs.macTheme === 'mac') M.set({ theme: system() }); });

  const STEPS = [0.85, 0.95, 1, 1.1, 1.2, 1.35, 1.5];
  const step = () => STEPS.reduce((best, v, i) => (Math.abs(v - +M.look.ts) < Math.abs(STEPS[best] - +M.look.ts) ? i : best), 0);
  const sizeTo = (i) => M.set({ ts: STEPS[Math.max(0, Math.min(STEPS.length - 1, i))] });

  /* ---- pieces ---------------------------------------------------------------- */
  const quiet = (text, more = '') => `<p class="mw-quiet t-sub"${more}>${esc(text)}</p>`;
  const group = (...rows) => `<div class="mw-group">${rows.join('')}</div>`;
  /** label left, control right */
  const line = (label, control, { tag = 'div', forId } = {}) => `<${tag} class="mw-row"><${forId ? `label for="${forId}"` : 'span'} class="mw-label t-body">${esc(label)}</${forId ? 'label' : 'span'}>${control}</${tag}>`;
  const select = (name, label, options, value) => line(label, `<span class="mw-select"><select class="t-body" id="mw-${name}" name="${name}">${options.map(([v, text]) => `<option value="${esc(v)}"${v === value ? ' selected' : ''}>${esc(text)}</option>`).join('')}</select>${K.icon('keyboard_arrow_down', { size: 16 })}</span>`, { forId: `mw-${name}` });
  const field = (name, label, value, more = '') => `<div class="field mw-input"><div class="field-box"><input class="t-body" type="text" id="mw-${name}" name="${name}" value="${esc(value)}" autocomplete="off" spellcheck="false"${more}></div></div>`;
  const push = (label, act, kind = 'plain', more = '') => `<button type="button" class="btn t-row ${kind}" data-mw="${act}"${more}><span>${esc(label)}</span></button>`;
  const sample = () => `<span class="mw-sample-tag t-label">${esc(t('kit.sample'))}</span>`;
  const mb = (n) => K.size(`${n} МБ`);

  /* ---- profile ---------------------------------------------------------------- */
  const draftName = () => S.prefs.macName ?? me().name;
  const dirty = () => draftName().trim() !== me().name;

  /** What is wrong with an @name, as the end of a you.username.* key; '' when it can be taken. */
  const handleFault = (v) => {
    if (!v) return 'empty';
    if (!/^[A-Za-z0-9_]+$/.test(v)) return 'letters';
    if (!/^[A-Za-z]/.test(v)) return 'start';
    if (v.length < 5) return 'short';
    const other = P.byHandle(v);
    return other && other.id !== 'me' ? 'taken' : '';
  };
  const handleWords = (v) => {
    const f = handleFault(v);
    if (f === 'taken') return t('you.username.taken', { name: v, try: `${v}_khujand` });
    if (f) return t(`you.username.${f}`);
    return t(me().handle === v ? 'you.username.foot' : 'you.username.free', { name: v });
  };
  const takeHandle = (v) => { if (!handleFault(v) || v === '') me().handle = v || null; };

  const profile = () => {
    const p = me();
    const handle = p.handle ?? '';
    return group(
      `<div class="mw-row mw-photo">${K.avatar({ ...p, name: draftName().trim() || p.name }, { size: 64 })}<div class="mw-buttons">${push(t(p.photo ? 'you.edit.another' : 'you.edit.pick'), 'pick')}${p.photo ? push(t('you.edit.remove'), 'unphoto') : ''}</div></div>`,
      `<input type="file" accept="image/*" hidden name="photo" aria-label="${esc(t('you.edit.pick'))}">`,
    ) + group(
      line(t('you.edit.name'), `<div class="mw-with">${field('name', '', draftName(), ' maxlength="64"')}${push(t('you.save'), 'save', dirty() ? 'filled' : 'plain', dirty() ? '' : ' disabled')}</div>`, { forId: 'mw-name' }),
      `<p class="field-error t-sub mw-name-error" role="alert">${w().nameError ? esc(t('you.edit.name_error')) : ''}</p>`,
      line(t('you.edit.about'), field('bio', '', p.bio ?? '', ' maxlength="120"'), { forId: 'mw-bio' }),
      quiet(t('you.edit.about_hint')),
    ) + group(
      line(t('you.username'), `<div class="mw-with"><span class="mw-at t-body" aria-hidden="true">@</span>${field('handle', '', handle, ' maxlength="32"')}</div>`, { forId: 'mw-handle' }),
      quiet(handleWords(handle), ' data-handle role="status"'),
    ) + group(
      line(t('you.edit.email'), `<span class="mw-value t-body" data-text>${esc(S.youA.email())}</span>`),
      quiet(t('you.edit.email_foot')),
    ) + group(`<div class="mw-row mw-end">${`<button type="button" class="btn danger t-row" data-do="sign-out"><span>${esc(t('you.sign_out'))}</span></button>`}</div>`);
  };

  /* ---- look ------------------------------------------------------------------- */
  const seg = (name, label, options, value) => line(label, `<div class="mw-seg" role="radiogroup" aria-label="${esc(label)}">${options.map(([v, text, lang]) => `<label class="t-body"${lang ? ` lang="${lang}"` : ''}><input type="radio" name="${name}" value="${v}" data-v="${v}"${v === value ? ' checked' : ''}><span>${esc(text)}</span></label>`).join('')}</div>`);

  const look = () => {
    const said = (time) => W.messages.ocha.find((m) => m.time === time);
    // his last night, hers this morning
    const bubbles = [said('20:33'), said('09:02')].filter(Boolean)
      .map((m) => K.bubble({ mine: m.from === 'me', text: m.text, time: m.time, state: m.state, swipe: false })).join('');
    const i = step();
    const size = (act, key, cls, off) => `<button type="button" class="mac-ib mw-letter ${cls}" data-mw="${act}" aria-label="${esc(t(key))}"${off ? ' disabled' : ''}>А</button>`;
    return { above: `<div class="mw-sample"><div class="mw-sample-in">${bubbles}</div></div>`, column: group(
      seg('mw-theme', t('you.theme'), [['mac', t('mac.win.theme_mac')], ['night', t('you.theme.night')], ['day', t('you.theme.day')]], chosenTheme()),
      seg('mw-lang', t('you.language'), ['ru', 'tg', 'en'].map((l) => [l, t(`arrival.language.${l}`), l]), M.look.lang),
      line(t('you.size'), `<div class="mw-size">${size('smaller', 'you.size.smaller', 'small', i <= 0)}<input type="range" class="mw-range" name="size" min="0" max="${STEPS.length - 1}" step="1" value="${i}" aria-label="${esc(t('you.size'))}" aria-valuetext="${esc(t('mac.win.step', { n: i + 1 }))}">${size('larger', 'you.size.larger', 'large', i >= STEPS.length - 1)}</div>`),
    ) };
  };

  /* ---- notifications ----------------------------------------------------------- */
  const notifications = () => {
    const on = S.prefs.notify ?? true;
    const sw = (name, key, value, sub) => K.switchRow({ name, title: t(`you.notify.${key}`), sub: sub ? t(`you.notify.${key}_sub`, { from: W.night.from, to: W.night.to }) : undefined, on: value, disabled: name !== 'notify' && !on });
    return group(sw('notify', 'show', true), on ? '' : quiet(t('you.notify.off_body')))
      + group(`<h2 class="mw-head t-row">${esc(t('you.notify.sound'))}</h2>`, sw('notify_personal', 'personal', true), sw('notify_groups', 'groups', true), sw('notify_channels', 'channels', false))
      + group(sw('notify_night', 'night', false, true), sw('notify_lock', 'lock', true, true));
  };

  /* ---- privacy ------------------------------------------------------------------ */
  const blocked = () => Object.entries(S.prefs['people-blocked'] ?? {}).filter(([id, on]) => on && W.get(id)).map(([id]) => W.get(id));
  const privacy = () => {
    const who = ['everyone', 'known', 'nobody'].map((v) => [v, t(`you.privacy.${v}`)]);
    const ask = (what) => select(`privacy_${what}`, t(`you.privacy.${what}`), who, S.prefs[`privacy_${what}`] ?? 'known') + quiet(t(`you.privacy.${what}_foot`));
    const sw = (name, key) => K.switchRow({ name, title: t(`you.privacy.${key}`), sub: t(`you.privacy.${key}_sub`), on: true });
    const list = blocked();
    return group(ask('seen')) + group(ask('groups')) + group(sw('receipts', 'receipts'), sw('clock', 'clock'))
      + group(
        list.length
          ? `<h2 class="mw-head t-row">${esc(t('you.blocked'))}</h2>${list.map((p) => `<div class="mw-row">${K.avatar(p, { size: 24 })}<span class="mw-label t-body">${esc(p.name)}</span>${push(t('people.person.unblock'), 'unblock', 'plain', ` data-id="${esc(p.id)}"`)}</div>`).join('')}`
          : line(t('you.blocked'), `<span class="mw-value t-body">${esc(t('you.none'))}</span>`),
        quiet(t('you.blocked.foot')),
      );
  };

  /* ---- data ------------------------------------------------------------------- */
  // The sample month, counted as the phone counts it (screens/you/b-data.js). Today is the 26th.
  const TODAY = 26, DAYS = 31;
  const month = () => {
    const u = W.usage;
    const videos = Math.round(u.photos * 0.4);
    const calls = Math.round(P.calls.reduce((n, x) => n + (x.min ?? 0), 0) * 0.6);
    return { photos: u.photos - videos, videos, voice: u.voice, files: u.files, calls, used: u.photos + u.voice + u.files + calls, price: { none: 0, voice: u.voice, photos: u.photos ? 61 : u.voice } };
  };
  const amount = (v) => (v === '0' ? t('you.no_limit') : Number(v) >= 1024 ? t('you.gb', { n: Number(v) / 1024 }) : t('you.mb', { n: v }));
  const sentence = (used, limit) => {
    const max = Number(limit), rate = used / TODAY;
    const again = t('you.date_1', { n: 1 });
    if (!max) return t('you.data.no_limit');
    if (used >= max) return t('you.data.over', { date: again });
    if (used >= max * 0.9) { const fits = (kb) => Math.floor(((max - used) * 1024) / kb / 10) * 10; return t('you.data.left', { date: again, left: max - used, photos: fits(240), voices: fits(86) }); }
    if (rate * DAYS > max) return t('you.data.runs_out', { date: t('you.date_12', { n: Math.floor(max / rate) }) });
    return t('you.data.enough', { date: again });
  };
  const data = () => {
    const m = month();
    const limit = S.prefs.limit ?? '200';
    const bill = (name, value) => `<div class="mw-row mw-bill"><span class="mw-label t-body">${esc(name)}</span><span class="mw-value t-body">${esc(value)}</span></div>`;
    const stored = W.usage.onPhone;
    return group(
      select('limit', t('you.limit'), ['100', '200', '500', '1024', '0'].map((v) => [v, amount(v)]), limit),
      select('auto', t('mac.win.auto'), ['none', 'voice', 'photos'].map((v) => [v, `${t(`you.auto.${v}`)}, ${mb(m.price[v])}`]), S.prefs.auto ?? 'voice'),
      quiet(t('you.limit.foot')),
    ) + group(
      `<div class="mw-row"><h2 class="mw-head mw-label t-row">${esc(t('mac.win.since', { date: t('you.date_12', { n: 1 }) }))}</h2>${sample()}</div>`,
      bill(t('you.photos'), mb(m.photos)), bill(t('kit.video'), mb(m.videos)), bill(t('you.voice'), mb(m.voice)),
      bill(t('you.calls'), mb(m.calls)), bill(t('you.files'), mb(m.files)), bill(t('you.data.text'), t('you.data.text_size')),
      bill(t('mac.win.total'), limit === '0' ? mb(m.used) : `${mb(m.used)} ${t('you.of', { limit: amount(limit) })}`),
      quiet(sentence(m.used, limit), ' role="status"'),
    ) + group(
      `<div class="mw-row mw-stored"><span class="mw-label t-body">${esc(t('mac.win.storage'))}</span>${sample()}<span class="mw-value t-body">${esc(mb(stored))}</span>${push(t('mac.win.free'), 'free', 'plain', stored ? '' : ' disabled')}</div>`,
      quiet(t('you.storage.foot')),
    );
  };

  /* ---- devices ------------------------------------------------------------------ */
  const city = (d) => t(`you.city.${d.city}`);
  const when = (d) => (d.last === 'online' ? t('kit.seen.online') : K.when(d.last));
  const device = (name, about, control = '') => `<div class="mw-row mw-device"><span class="mw-label"><span class="t-row">${esc(name)}</span><span class="mw-quiet t-sub">${esc(about)}</span></span>${control}</div>`;
  const devices = () => {
    const rest = W.devices;
    const off = M.state.offline ? ' disabled' : '';
    const mine = device('MacBook Air', `${t('mac.win.this_mac')}, macOS 27, ${city({ city: 'moscow' })}`);
    if (!rest.length) return group(mine, quiet(t('you.devices.only')), quiet(t('you.devices.foot')));
    return group(mine, ...rest.map((d) => device(d.name, `${d.platform}, ${city(d)}, ${when(d)}`, push(t('mac.win.end'), 'end', 'plain', ` data-id="${esc(d.id)}" aria-label="${esc(t('mac.win.end_of', { name: d.name }))}"${off}`))),
      M.state.offline ? quiet(t('you.device.offline_all')) : '', quiet(t('you.devices.foot')))
      + group(`<div class="mw-row mw-end">${push(t('you.devices.others'), 'end-all', 'danger', off)}</div>`, quiet(t('mac.win.others_foot')));
  };

  const BODY = { profile, look, notifications, privacy, data, devices };

  /* ---- the window ------------------------------------------------------------- */
  const render = () => {
    const pane = w()?.pane ?? 'profile';
    const body = BODY[pane]();
    const tabs = PANES.map(([id, icon, key]) => `<button type="button" role="tab" id="mw-tab-${id}" class="mw-tab" data-mw="pane" data-pane="${id}" aria-selected="${id === pane}" aria-controls="mw-panel" tabindex="${id === pane ? 0 : -1}">${K.icon(icon, { size: 20, fill: id === pane })}<span>${esc(t(key))}</span></button>`).join('');
    return `${M.lights('close')}<div class="mw-set-bar mac-glass mac-bar"><h1 class="mw-set-name t-row">${esc(paneName(pane))}</h1><div class="mw-tabs" role="tablist" aria-label="${esc(t('mac.win.settings'))}">${tabs}</div></div>`
      + `<div class="mw-scroll" id="mw-panel" role="tabpanel" aria-labelledby="mw-tab-${pane}" data-keep="set-${pane}">${typeof body === 'string' ? '' : body.above}<div class="mw-col">${typeof body === 'string' ? body : body.column}</div></div>`;
  };

  const redraw = () => M.redraw('settings');
  const focusOn = (sel) => node()?.querySelector(sel)?.focus({ preventScroll: true });

  const toPane = (pane) => {
    Object.assign(w(), { pane, nameError: false });
    S.prefs.macPane = pane;
    redraw();
    focusOn(`[role=tab][data-pane="${pane}"]`);
  };

  /** A sheet on this window; the thing is done once the sheet has gone. */
  const sure = (title, body, label, kind, run, then) => M.sheet('settings', {
    title, body, w: 380,
    actions: [{ label: t('kit.cancel'), kind: 'plain', focus: true }, { label, kind, run: () => { M.shut(); run(); redraw(); then?.(); return false; } }],
  });

  const endDevices = (list, title, label) => sure(title, t('you.device.lost'), label, 'danger', () => {
    for (const d of list) if (W.devices.includes(d)) W.devices.splice(W.devices.indexOf(d), 1);
  }, () => focusOn('[role=tab][data-pane=devices]'));

  const saveName = () => {
    const name = draftName().trim();
    w().nameError = !name;
    if (!name) { redraw(); focusOn('[name=name]'); return; }
    me().name = name;
    delete S.prefs.macName;
    if (M.node('main')) M.paint('sidebar');
    redraw();
    focusOn('[name=name]');
  };

  /* ---- the window's height ------------------------------------------------------ */
  // As high as the pane that is open, from 320 to 560 or what the desk allows, and only past that does
  // the pane scroll. The top, the left and the width stay, so the six buttons do not move under the
  // pointer; a window that would pass the foot of the desk goes up as far as it must, and no further.
  const LEAST = 320, MOST = 560;
  const sized = new WeakSet(); // windows that have their first height: from then on a change is seen
  let holding = false;         // the thumb of the text size is held: the window waits until it is let go

  const high = (n) => parseFloat(getComputedStyle(n).height) || 0;
  /** A sheet as high as it would be with nothing to squeeze it, and the 24 px round it; 0 with none. */
  const sheetNeeds = (win) => {
    const s = win.querySelector(':scope > .mac-sheet-layer > .mac-sheet');
    if (!s) return 0;
    s.style.maxHeight = 'none';
    const need = s.offsetHeight + 48;
    s.style.maxHeight = '';
    return need;
  };
  /** atOnce: the screen itself has changed. arrived: a sheet has just been put on the window. */
  const fit = ({ atOnce = false, arrived = false } = {}) => {
    const win = node(), scroll = win?.querySelector('.mw-scroll');
    if (!scroll || holding) return;
    const desk = M.root.querySelector('.mac-desk');
    // the bar, the column and, in Look, the two messages above it
    const pane = high(win.querySelector('.mw-set-bar')) + [...scroll.children].reduce((n, c) => n + high(c), 0);
    const sheet = sheetNeeds(win);
    const h = Math.min(Math.ceil(Math.max(LEAST, pane, sheet)), MOST, desk.clientHeight - 24 - 16);
    const now = parseFloat(win.style.height), top = parseFloat(win.style.top);
    const first = !sized.has(win);
    sized.add(win);
    const y = first || atOnce || h > now ? Math.max(24, Math.min(top, desk.clientHeight - 8 - h)) : top;
    win.toggleAttribute('data-scrolls', pane > h);
    if (!sheet) win.classList.remove('mw-for-sheet');
    if (h === now && y === top) return;
    if (arrived && sheet) win.classList.add('mw-for-sheet');
    win.classList.toggle('mw-sizing', !first && !atOnce);
    win.style.height = `${h}px`;
    win.style.top = `${y}px`;
  };

  // What changes without the pane being drawn again: the words under the @name, an error taken back.
  const content = new ResizeObserver(() => fit());
  // A sheet of any package may come to this window, and go.
  const sheets = new MutationObserver((records) => fit({ arrived: records.some((r) => [...r.addedNodes].some((n) => n.classList?.contains('mac-sheet-layer'))) }));
  const watch = (el) => {
    const win = el.closest('.mac-window');
    holding = false;
    content.disconnect();
    for (const part of el.querySelector('.mw-scroll').children) content.observe(part);
    if (!sized.has(win)) {
      sheets.disconnect();
      sheets.observe(win, { childList: true });
      const done = () => win.classList.remove('mw-sizing');
      win.addEventListener('transitionend', (e) => { if (e.target === win && e.propertyName === 'height') done(); });
      // carried by its bar, it follows the hand at once
      win.addEventListener('pointerdown', (e) => { if (e.target.closest('.mac-bar') && !e.target.closest('button')) done(); });
    }
    fit();
  };
  // after the frame has brought the windows back inside a smaller screen
  addEventListener('resize', () => requestAnimationFrame(() => fit({ atOnce: true })));

  const mount = (el) => {
    const s = w();
    if (!s) return;
    el.closest('.mac-window')?.setAttribute('aria-label', `${t('mac.win.settings')}: ${paneName(s.pane ?? 'profile')}`);

    el.addEventListener('click', (e) => {
      const hit = e.target.closest('[data-mw]');
      if (!hit || hit.disabled) return;
      const act = hit.dataset.mw;
      if (act === 'pane') toPane(hit.dataset.pane);
      else if (act === 'save') saveName();
      else if (act === 'pick') el.querySelector('[name=photo]').click();
      else if (act === 'unphoto') { me().photo = ''; M.paint(); focusOn('[data-mw=pick]'); }
      else if (act === 'smaller' || act === 'larger') {
        sizeTo(step() + (act === 'larger' ? 1 : -1));
        const same = node()?.querySelector(`[data-mw=${act}]`);
        (same && !same.disabled ? same : node()?.querySelector('[name=size]'))?.focus({ preventScroll: true });
      } else if (act === 'unblock') {
        delete S.prefs['people-blocked'][hit.dataset.id];
        M.paint();
        focusOn('[role=tab][data-pane=privacy]');
      } else if (act === 'free') {
        const size = mb(W.usage.onPhone);
        sure(t('mac.win.free_title', { size }), t('you.storage.foot'), t('you.storage.free', { size }), 'filled', () => { W.usage.onPhone = 0; }, () => focusOn('[role=tab][data-pane=data]'));
      } else if (act === 'end') {
        const d = W.devices.find((x) => x.id === hit.dataset.id);
        if (d) endDevices([d], d.name, t('you.device.end'));
      } else if (act === 'end-all') endDevices([...W.devices], t('you.device.all'), t('you.device.end_all'));
    });

    el.addEventListener('input', (e) => {
      const { name, value } = e.target;
      if (name === 'name') {
        S.prefs.macName = value;
        w().nameError = false;
        el.querySelector('.mw-name-error').textContent = '';
        const save = el.querySelector('[data-mw=save]');
        save.disabled = !dirty();
        save.classList.toggle('filled', dirty());
        save.classList.toggle('plain', !dirty());
      } else if (name === 'bio') me().bio = value;
      else if (name === 'handle') el.querySelector('[data-handle]').textContent = handleWords(value.trim());
      // the sample and the whole screen follow the thumb; it is drawn again, and the window takes its
      // new height, when the thumb lets go
      else if (name === 'size') { holding = true; M.root.style.setProperty('--ts', STEPS[+value]); }
    });
    const letGo = (e) => { if (e.target.name === 'size' && holding) { holding = false; fit(); } };
    el.addEventListener('pointerup', letGo);
    el.addEventListener('pointercancel', letGo);

    // no drawing again here: the press that took the keys away must still land
    el.addEventListener('change', (e) => {
      const { name, value, type, files } = e.target;
      if (name === 'handle') { takeHandle(value.trim()); el.querySelector('[data-handle]').textContent = handleWords(value.trim()); }
      else if (name === 'size') { holding = false; sizeTo(+value); }
      else if (name === 'mw-theme') setTheme(value);
      else if (name === 'mw-lang') M.set({ lang: value });
      else if (type === 'file' && files?.[0]) { me().photo = URL.createObjectURL(files[0]); M.paint(); focusOn('[data-mw=pick]'); }
      else if (e.target.tagName === 'SELECT') { S.prefs[name] = value; redraw(); focusOn(`[name="${name}"]`); }
    });

    el.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && e.target.name === 'name') { e.preventDefault(); if (dirty()) saveName(); return; }
      if (e.key === 'Enter' && e.target.name === 'handle') { e.preventDefault(); takeHandle(e.target.value.trim()); el.querySelector('[data-handle]').textContent = handleWords(e.target.value.trim()); return; }
      const tab = e.target.closest('[role=tab]');
      if (!tab || e.metaKey || e.ctrlKey || e.altKey) return;
      const i = PANES.findIndex((p) => p[0] === tab.dataset.pane);
      const to = e.key === 'ArrowRight' ? i + 1 : e.key === 'ArrowLeft' ? i - 1 : e.key === 'Home' ? 0 : e.key === 'End' ? PANES.length - 1 : null;
      if (to === null) return;
      e.preventDefault();
      toPane(PANES[(to + PANES.length) % PANES.length][0]);
    });

    watch(el);
  };

  M.window('settings', {
    title: 'mac.win.settings', w: 660, h: 560, lights: 'close', render, mount,
    close: () => { const h = node()?.querySelector('[name=handle]'); if (h) takeHandle(h.value.trim()); },
  });

  // A switch has been stored by the kit: what hangs on it follows.
  document.addEventListener('sakina:pref', (e) => { if (e.detail.name === 'notify' && node()) redraw(); });

  A.settings = (pane) => M.open('settings', { pane: pane ?? S.prefs.macPane ?? 'profile', nameError: false });

  /* ---- signing out ------------------------------------------------------------- */
  const leave = () => {
    M.shut(true);
    S.youA.dropUnsent();
    for (const id of ['call', 'about', 'settings', 'main']) M.close(id);
    A.signIn();
  };
  A.signOut = () => {
    if (!node()) A.settings('profile'); else M.front('settings');
    const { n, chats } = S.youA.unsent();
    const to = chats.map((id) => W.get(id)?.name ?? '').join(', ');
    const size = W.usage.onPhone;
    const extra = `<p class="mac-sheet-body t-body">${esc(t('you.out.back', { email: S.youA.email() }))}</p>`
      + (n ? `<p class="mw-unsent t-body">${esc(t('you.out.unsent_title', { n }))}. ${esc(t('you.out.unsent_body', { chat: to }))}</p>` : '');
    M.sheet('settings', {
      title: t('mac.win.out_title'),
      body: size ? t('you.out.body', { size: mb(size) }) : t('you.out.body_none'),
      html: extra,
      w: (n ? 500 : 380) + Math.max(0, +M.look.ts - 1) * 280, // with a third button, one row in Tajik
      actions: [
        { label: t('kit.cancel'), kind: 'plain', focus: true },
        ...(n ? [{ label: t('you.out.open'), kind: 'plain', run: () => { M.shut(); M.close('settings'); M.run('show-main'); M.openChat(chats[0]); return false; } }] : []),
        { label: t(n ? 'you.out.anyway' : 'you.out.do'), kind: 'danger', run: () => { leave(); return false; } },
      ],
    });
  };

  /* ---- commands ------------------------------------------------------------------ */
  M.command({
    id: 'settings', menu: 'sakina', group: 2, label: 'mac.win.settings_open', keys: 'Cmd+Comma',
    run: (target) => A.settings(target?.dataset?.pane),
    enabled: () => !signedOut(),
  });
  M.command({ id: 'sign-out', menu: 'sakina', group: 2, label: 'you.sign_out', run: () => A.signOut(), enabled: () => !signedOut() });
  const size = (id, label, keys, to, enabled) => M.command({ id, menu: 'view', group: 3, label, keys, run: () => sizeTo(to()), enabled });
  size('text-larger', 'you.size.larger', 'Cmd+Plus', () => step() + 1, () => step() < STEPS.length - 1);
  size('text-smaller', 'you.size.smaller', 'Cmd+Minus', () => step() - 1, () => step() > 0);
  size('text-normal', 'mac.win.text_normal', 'Cmd+0', () => STEPS.indexOf(1), () => +M.look.ts !== 1);
})();
