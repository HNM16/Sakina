// The popover for a new message: who to write to, on the button that asked for it.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const M = S.mac;
  const F = (M.find ??= {});
  const FULL = /^[a-z][a-z0-9_]{4,}$/; // an @name the server can be asked for

  const row = (e, sub) => {
    const name = e.id === 'me' ? t('kit.saved') : e.name;
    return `<button type="button" role="option" class="mac-find-row person" data-to="${esc(e.id)}">${K.avatar(e.id === 'me' ? W.get('saved') : e, { size: 32 })}<span class="mac-find-text"><span class="t-row mac-find-name">${esc(name)}</span>${sub ? `<span class="t-sub ink-2">${esc(sub)}</span>` : ''}</span></button>`;
  };
  // Their clock is said only when it is night there, and first.
  const under = (p, what) => [F.night(p) ? K.clock(p) : '', what].filter(Boolean).join(', ');
  const rooms = (p) => S.people.shared(p.id).map((r) => r.name).join(', ');
  const group = (title, rows) => (rows.length ? `<div role="group" aria-label="${esc(title)}"><h2 class="mac-find-h t-label ink-2" aria-hidden="true">${esc(title)}</h2>${rows.join('')}</div>` : '');
  const note = (text) => `<p class="mac-find-note t-sub ink-2">${esc(text)}</p>`;

  const listOf = (typed) => {
    const P = S.people;
    const q = typed.trim();
    const offline = M.state.offline ? note(t('people.new.offline')) : '';
    if (M.state.empty) return offline + note(t('people.new.first'));
    if (!q) {
      return offline
        + group(t('people.new.recent'), P.recent().slice(0, 5).map((p) => row(p, under(p, p.handle ? `@${p.handle}` : rooms(p)))))
        + group(t('people.new.rooms'), P.fromRooms().map((p) => row(p, under(p, rooms(p)))));
    }
    const bare = P.bare(q);
    const f = F.fold(bare);
    const yours = P.known().filter((p) => P.matches(p.name, bare) || F.fold(p.name).includes(f) || p.handle?.startsWith(bare));
    let out = group(t('people.new.yours'), yours.map((p) => row(p, under(p, p.handle ? `@${p.handle}` : rooms(p)))));
    if (FULL.test(bare) && !yours.some((p) => p.handle === bare)) {
      const title = t('people.new.exact', { handle: bare });
      if (M.state.offline) out += note(t('people.new.offline_handle', { handle: bare }));
      else {
        const hit = P.byHandle(bare);
        if (hit?.id === 'me') out += group(title, [row(hit, t('people.you'))]);
        else if (hit?.kind === 'person') out += group(title, [row(hit, t('people.new.stranger'))]);
        // a channel or group you are not in has no page on the Mac yet, so it is not offered
        else if (hit?.joined) out += group(title, [row(hit, P.size(hit))]);
      }
    }
    if (out) return offline + out;
    const asName = !P.byHandle(bare) && (q.startsWith('@') || (/^[a-z0-9_]+$/.test(bare) && /[\d_]/.test(bare)));
    return `${offline}<div class="mac-find-none" role="status"><h2 class="t-title">${esc(asName ? t('people.new.none_handle_title', { handle: bare }) : t('people.new.none_title', { q }))}</h2><p class="t-body ink-2">${esc(t(asName ? 'people.new.none_handle_body' : 'people.new.none_body'))}</p></div>`;
  };

  const copy = async () => {
    try { await navigator.clipboard.writeText(S.people.url()); } catch { /* the line still says what was meant */ }
    M.say(t('people.link_copied'));
  };

  const choose = (id) => {
    M.shut(true);
    M.state.find = null; // the list comes back, with this chat marked in it
    M.state.list = 'chats';
    if (M.narrow) M.state.inspector = false;
    M.openChat(id === 'me' ? 'saved' : id);
    F.write();
  };

  const mount = (typed) => (el) => {
    el.classList.add('mac-find-new');
    const input = el.querySelector('input');
    const box = el.querySelector('.mac-find-people');
    const options = () => [...el.querySelectorAll('.mac-find-row')];
    let at = 0;
    const show = (n, look) => {
      const all = options();
      at = (n + all.length) % all.length;
      all.forEach((b, i) => { b.classList.toggle('chosen', i === at); if (b.getAttribute('role') === 'option') b.setAttribute('aria-selected', i === at); });
      input.setAttribute('aria-activedescendant', all[at].id);
      if (look) all[at].scrollIntoView({ block: 'nearest' });
    };
    const draw = () => {
      box.innerHTML = listOf(input.value);
      options().forEach((b, i) => { b.id = `mac-find-to-${i}`; });
      box.scrollTop = 0;
      // with nobody found, Enter does nothing: it must not copy a link that was not asked for
      if (box.querySelector('.mac-find-row')) show(0);
      else { options().forEach((b) => b.classList.remove('chosen')); input.removeAttribute('aria-activedescendant'); at = -1; }
    };
    input.value = typed;
    input.addEventListener('input', draw);
    draw();
    el.addEventListener('pointermove', (e) => { const b = e.target.closest('.mac-find-row'); if (b) show(options().indexOf(b)); });
    el.addEventListener('focusin', (e) => { const b = e.target.closest('.mac-find-row'); if (b) show(options().indexOf(b)); });
    el.addEventListener('click', (e) => {
      const b = e.target.closest('.mac-find-row');
      if (!b) return;
      if (b.dataset.to) choose(b.dataset.to);
      else { M.shut(true); copy(); } // closed first: the keys go back to the button, and the line is seen
    });
    el.addEventListener('keydown', (e) => {
      if (e.isComposing) return;
      const onRow = e.target.closest('.mac-find-row');
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        e.preventDefault();
        show(at < 0 ? 0 : at + (e.key === 'ArrowDown' ? 1 : -1), true);
        if (onRow) options()[at].focus({ preventScroll: true });
      } else if (e.key === 'Enter' && e.target === input) {
        e.preventDefault();
        if (at >= 0) options()[at].click();
      } else if (e.key === 'Tab' && !e.shiftKey && !onRow?.nextElementSibling && e.target === el.querySelector('.mac-find-foot > button')) {
        e.preventDefault(); input.focus(); // the keys stay in the popover until it is closed
      } else if (e.key === 'Tab' && e.shiftKey && e.target === input) {
        e.preventDefault(); el.querySelector('.mac-find-foot > button').focus();
      }
    });
  };

  /** The button that asked for it, else the one in the window, else, with the sidebar away, its place. */
  const place = (asked) => {
    const win = M.node('main');
    const seen = (b) => b?.isConnected && win.contains(b) && b.getBoundingClientRect().width && getComputedStyle(b).visibility !== 'hidden';
    const button = [asked, ...win.querySelectorAll('[data-do="new-message"]')].find(seen);
    if (button) return button;
    const r = win.getBoundingClientRect();
    return { x: r.left + Math.min(140, r.width / 2), y: r.top + 48 };
  };

  F.newMessage = (typed = '', asked) => {
    if (!M.node('main')) M.open('main'); else M.front('main');
    const label = t('people.new.find');
    const hint = t('people.new.hint');
    const link = S.people.link();
    const el = M.popover(place(asked), {
      w: 320,
      name: t('people.new.title'),
      html: `<div class="mac-find-head"><div class="field search"><div class="field-box">${K.icon('search')}<input class="t-body" type="search" autofocus role="combobox" aria-expanded="true" aria-controls="mac-find-people" aria-autocomplete="list" aria-label="${esc(label)}" placeholder="${esc(hint)}" autocomplete="off" spellcheck="false"></div></div></div>`
        + `<div class="mac-find-people" id="mac-find-people" role="listbox" aria-label="${esc(t('people.new.title'))}"></div>`
        + `<div class="mac-find-foot"><button type="button" class="mac-find-row invite"><span class="mac-find-lead">${K.icon('link', { size: 18 })}</span><span class="mac-find-text"><span class="t-row mac-find-name">${esc(t('mac.find.invite'))}</span><span class="t-sub ink-2">${esc(link)}</span></span></button></div>`,
      mount: mount(typed),
    });
    el.dataset.find = 'new';
    return el;
  };

  // Pressing the button while its popover is open closes it, and does not open a second one.
  let wasOpen = false;
  document.addEventListener('pointerdown', (e) => {
    wasOpen = !!e.target.closest?.('[data-do="new-message"]') && M.shown()?.dataset.find === 'new';
  }, true);

  M.command({
    id: 'new-message', menu: 'file', group: 1, label: 'mac.find.new_message', keys: 'Cmd+N',
    run: (target, e) => {
      if (wasOpen && e?.type === 'click') { wasOpen = false; return; }
      F.newMessage('', target);
    },
  });
})();
