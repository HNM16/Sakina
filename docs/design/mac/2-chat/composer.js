// The field to write in: text, a reply or an edit above it, chosen files, a recording, and the
// question asked before anything wakes somebody. The field is one element per chat and is moved back
// into place after a repaint, so the caret, the undo of the text and a running clock all stay.
//
// Nothing here moves: Send stands in the microphone's place at once.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc, world: W } = S;
  const V = S.conversations;
  const M = S.mac;
  const C = (M.chat = M.chat ?? {});

  const LIMIT = 4096, WARN = 3900; // the server's limit, and where the count begins to show
  const MOST = 100 * 1024 * 1024;
  const letters = (text) => [...String(text)].length;
  const words = () => ({ t, kit: K });
  const mmss = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  const bytes = (n) => K.size(n < 1024 ? `${n} Б` : n < 1024 * 1024 ? `${Math.round(n / 1024)} КБ` : `${(n / 1048576).toFixed(1).replace('.', ',')} МБ`);

  let foot = null; // the field on the screen
  const here = () => (foot?.isConnected ? foot : null);
  C.focusField = () => {
    const area = here()?.querySelector('textarea');
    if (area && !area.closest('[hidden]')) area.focus({ preventScroll: true });
    else here()?.querySelector('[data-act=send-rec]')?.focus({ preventScroll: true });
  };

  /* ---- night -------------------------------------------------------------- */
  // Not about somebody who was here in the last half hour, and only until it has been answered once.
  const nightly = (id) => {
    const e = W.get(id), v = C.view(id);
    if (e.kind !== 'person' || v.asked) return false;
    const minutes = /^(\d+)m$/.exec(e.lastSeen ?? '');
    if (e.lastSeen === 'online' || (minutes && Number(minutes[1]) < 30)) return false;
    return V.night(e, W.now);
  };
  /** Sends what `go({later})` sends, asking first when it is night there. */
  const unlessAsleep = (id, go) => {
    const e = W.get(id), v = C.view(id);
    if (!nightly(id)) { go({ later: v.asked === 'morning' && V.night(e, W.now) }); return; }
    M.sheet('main', {
      title: t('conversations.late_title', { time: V.shift(W.now, e.offset) }),
      body: t('conversations.late_body', V.morning(e)),
      w: 540, // three Tajik buttons in one row; the same card as before a call at night
      mount: (sheet) => sheet.classList.add('m2-late'),
      actions: [
        { label: t('kit.cancel'), kind: 'plain' },
        { label: t('conversations.send_now'), kind: 'plain', run: () => { v.asked = 'now'; go({}); } },
        { label: t('conversations.late_morning'), kind: 'filled', focus: true, run: () => { v.asked = 'morning'; go({ later: true }); } },
      ],
    });
  };

  /* ---- reply and edit ------------------------------------------------------ */
  const caretEnd = () => { const a = here()?.querySelector('textarea'); a?.setSelectionRange(a.value.length, a.value.length); };
  C.cancelEdit = () => {
    const v = C.view(M.state.chat);
    if (v.editing === null) return;
    v.editing = null;
    v.draft = v.before;
    C.fill();
  };
  C.reply = (n) => {
    const id = M.state.chat;
    if (!C.can(id) || !C.message(id, n)) return;
    C.cancelEdit();
    C.view(id).reply = n;
    C.fill();
    C.focusField();
  };
  C.edit = (n) => {
    const id = M.state.chat, m = C.message(id, n), v = C.view(id);
    if (!C.can(id) || m?.from !== 'me' || !m.text) return;
    if (v.editing === null) v.before = v.draft;
    v.editing = n;
    v.edit = m.text;
    C.fill();
    C.focusField();
    caretEnd();
  };
  /** A message that is going takes its reply or its edit with it. */
  C.forget = (id, n) => {
    const v = C.view(id);
    if (v.reply === n) v.reply = null;
    if (v.editing === n) { v.editing = null; v.draft = v.before; }
  };

  /* ---- chosen files -------------------------------------------------------- */
  C.release = (files = []) => { for (const f of files) if (f.url && !f.sent) URL.revokeObjectURL(f.url); };
  const sendable = (v) => v.files.filter((f) => !f.tooBig);
  // Ordinary size: the same picture drawn smaller, here, and weighed. Nothing leaves the page.
  const shrink = (item, chat) => {
    const img = new Image();
    img.onload = () => {
      const k = Math.min(1, 1280 / Math.max(img.naturalWidth, img.naturalHeight));
      const c = document.createElement('canvas');
      c.width = Math.max(1, Math.round(img.naturalWidth * k));
      c.height = Math.max(1, Math.round(img.naturalHeight * k));
      c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
      item.w = img.naturalWidth;
      item.h = img.naturalHeight;
      c.toBlob((blob) => {
        item.small = blob && blob.size < item.file.size ? blob : item.file;
        // Only the figure changes: the row and its buttons stay where they are.
        const label = M.state.chat === chat && foot?.querySelector(`[data-act="size"][data-i="${C.view(chat).files.indexOf(item)}"][data-full="0"]`);
        if (label) label.textContent = t('conversations.size_normal', { size: bytes(item.small.size) });
      }, 'image/jpeg', 0.82);
    };
    img.onerror = () => { item.photo = false; URL.revokeObjectURL(item.url); item.url = null; if (M.state.chat === chat) C.fill(); };
    img.src = item.url;
  };
  C.choose = (files) => {
    const id = M.state.chat;
    if (!C.can(id) || !files?.length) return;
    const v = C.view(id);
    C.cancelEdit();
    for (const file of files) {
      const tooBig = file.size > MOST;
      const photo = !tooBig && /^image\/(jpeg|png|gif|webp|bmp|avif)$/.test(file.type);
      const item = { file, photo, tooBig, full: false, url: photo ? URL.createObjectURL(file) : null, w: 4, h: 3, small: null };
      v.files.push(item);
      if (photo) shrink(item, id);
    }
    C.fill();
    C.focusField();
  };
  const fileRow = (f, i) => {
    const thumb = f.url ? `<img src="${esc(f.url)}" alt="">` : K.icon('description', { size: 20 });
    let second;
    if (f.tooBig) second = `<span class="t-sub m2-loss">${esc(t('conversations.too_big', { size: bytes(f.file.size), limit: K.size('100 МБ') }))}</span>`;
    else if (f.photo) {
      const choice = (full, label) => `<button type="button" role="radio" class="t-sub" aria-checked="${f.full === full}" tabindex="${f.full === full ? 0 : -1}" data-act="size" data-i="${i}" data-full="${full ? 1 : 0}">${esc(label)}</button>`;
      second = `<span class="m2-choice" role="radiogroup" aria-label="${esc(t('mac.chat.photo_size'))}">${choice(false, t('conversations.size_normal', { size: f.small ? bytes(f.small.size) : '…' }))}${choice(true, t('conversations.size_full', { size: bytes(f.file.size) }))}</span>`;
    } else second = `<span class="t-sub ink-2">${esc(bytes(f.file.size))}</span>`;
    return `<div class="m2-file"><span class="m2-thumb">${thumb}</span><span class="m2-file-text"><span class="t-row m2-file-name" data-tip="${esc(f.file.name)}">${esc(f.file.name)}</span>${second}</span><button type="button" class="mac-ib small" data-act="drop-file" data-i="${i}" aria-label="${esc(t('mac.chat.remove', { name: f.file.name }))}">${K.icon('close', { size: 16 })}</button></div>`;
  };
  const payload = (f) => {
    const blob = f.full || !f.small ? f.file : f.small;
    const size = bytes(blob.size);
    if (!f.photo) return { file: { name: f.file.name, size, state: 'here' } };
    const url = blob === f.file ? f.url : URL.createObjectURL(blob);
    if (url === f.url) f.sent = true; else URL.revokeObjectURL(f.url);
    return { photo: { url, w: f.w, h: f.h, size, state: 'here', alt: f.file.name } };
  };

  /* ---- send ---------------------------------------------------------------- */
  C.send = () => {
    const id = M.state.chat;
    if (!C.can(id)) return;
    const v = C.view(id);
    if (v.rec) { sendRec(); return; }
    if (v.editing !== null) {
      const text = v.edit.trim(), n = v.editing, m = C.message(id, n);
      if (!text || letters(text) > LIMIT) return;
      C.cancelEdit();
      if (m && text !== m.text) V.set(id, n, { text, edited: true });
      return;
    }
    const text = v.draft.trim();
    if ((!text && !sendable(v).length) || letters(text) > LIMIT) return;
    unlessAsleep(id, (when) => {
      C.stand(id); // before the field is emptied: what it shrinks by is not a jump
      const files = sendable(v);
      const messages = files.length ? files.map((f, i) => ({ ...payload(f), text: i === 0 && text ? text : null })) : [{ text }];
      if (v.reply !== null && C.message(id, v.reply)) messages[0].reply = v.reply;
      v.draft = '';
      v.reply = null;
      v.files = v.files.filter((f) => f.tooBig);
      C.fill();
      for (const m of messages) C.say(id, m, when);
      C.focusField();
    });
  };

  /* ---- recording ------------------------------------------------------------
   * The prototype never asks for the microphone: the clock runs, and what is sent is marked a sample. */
  let ticking = 0;
  const seconds = (rec) => Math.max(0, Math.floor((Date.now() - rec.from) / 1000));
  const tick = () => {
    clearInterval(ticking);
    ticking = setInterval(() => {
      const rec = M.state.chat && here() ? C.view(M.state.chat).rec : null;
      const time = here()?.querySelector('.m2-time');
      if (!rec || !time) { clearInterval(ticking); return; }
      const now = mmss(seconds(rec));
      if (time.textContent !== now) time.textContent = now;
    }, 200);
  };
  C.record = (ago = 0) => {
    const id = M.state.chat;
    if (!C.can(id)) return;
    const v = C.view(id);
    if (v.rec || v.editing !== null) return;
    v.rec = { from: Date.now() - ago * 1000 };
    C.fill();
    C.focusField();
  };
  const cancelRec = () => { C.view(M.state.chat).rec = null; C.fill(); C.focusField(); };
  const sendRec = () => {
    const id = M.state.chat, v = C.view(id);
    if (!v.rec) return;
    const length = Math.max(1, seconds(v.rec));
    unlessAsleep(id, (when) => {
      const reply = v.reply !== null && C.message(id, v.reply) ? v.reply : undefined;
      C.stand(id);
      v.rec = null;
      v.reply = null;
      C.fill();
      C.say(id, { voice: { seconds: length, size: `${length * 2} КБ`, waveform: V.recorded, played: true }, sample: true, reply }, when);
      C.focusField();
    });
  };
  // 40 bars of the sample wave, drawn without a play button: nothing is there to hear yet.
  const wave = () => `<svg class="m2-wave" viewBox="0 0 158 20" preserveAspectRatio="none" aria-hidden="true">${Array.from({ length: 40 }, (_, i) => {
    const h = 3 + Math.round((V.recorded[Math.floor((i * V.recorded.length) / 40)] / 31) * 17);
    return `<rect x="${i * 4}" y="${(20 - h) / 2}" width="2" height="${h}" rx="1"/>`;
  }).join('')}</svg>`;

  /* ---- drawing it ----------------------------------------------------------- */
  const grow = (area) => {
    area.style.height = '';
    if (area.value) area.style.height = `${area.scrollHeight}px`;
  };
  /** How high the field stands, for the thread above it. */
  const measure = () => {
    const box = here()?.firstElementChild;
    if (box?.offsetHeight) C.talk()?.style.setProperty('--m2-foot', `${box.offsetHeight}px`);
  };
  /** Which of microphone and Send stands at the right, and the count of letters left. */
  const ends = () => {
    const id = M.state.chat, v = C.view(id);
    const text = v.editing !== null ? v.edit : v.draft;
    const n = letters(text);
    const full = v.editing !== null || text.trim() !== '' || sendable(v).length > 0;
    const end = foot.querySelector('.m2-end');
    end.classList.toggle('full', full);
    const send = end.querySelector('[data-act=send]');
    send.disabled = n > LIMIT || (v.editing !== null && !text.trim());
    const left = foot.querySelector('.m2-left');
    left.hidden = n < WARN;
    left.classList.toggle('m2-loss', n > LIMIT);
    left.textContent = n > LIMIT ? t('conversations.too_long', { n: n - LIMIT }) : t('conversations.letters_left', { n: LIMIT - n });
  };
  C.fill = () => {
    const id = M.state.chat;
    if (!foot || foot._chat !== id || !foot.querySelector('textarea')) return;
    const v = C.view(id);
    const area = foot.querySelector('textarea');
    const value = v.editing !== null ? v.edit : v.draft;
    if (area.value !== value) area.value = value;

    let quote = '';
    const n = v.editing !== null ? v.editing : v.reply;
    const m = n !== null ? C.message(id, n) : null;
    if (m) {
      const of = v.editing !== null ? { author: t('conversations.editing'), text: V.preview(words(), m).text } : { author: V.name(words(), m.from), ...V.preview(words(), m) };
      quote = `<div class="m2-quote">${K.quote(of)}<button type="button" class="mac-ib small" data-act="cancel-reply" aria-label="${esc(t('kit.cancel'))}">${K.icon('close', { size: 16 })}</button></div>`;
    }
    const rows = v.files.length ? `<div class="m2-files" role="group" aria-label="${esc(t('mac.chat.files'))}">${v.files.map(fileRow).join('')}</div>` : '';
    const above = foot.querySelector('.m2-above');
    if (above._sig !== quote + rows) {
      const held = above.contains(document.activeElement) ? document.activeElement.dataset : null;
      above._sig = quote + rows;
      above.innerHTML = quote + rows;
      if (held) (above.querySelector(`[data-act="${held.act}"][data-i="${held.i}"][data-full="${held.full}"]`) ?? area).focus({ preventScroll: true });
    }

    const rec = foot.querySelector('.m2-rec');
    foot.querySelector('.m2-row').hidden = !!v.rec;
    rec.hidden = !v.rec;
    if (v.rec) { rec.querySelector('.m2-time').textContent = mmss(seconds(v.rec)); tick(); }

    ends();
    grow(area);
    measure();
  };

  const build = (id) => {
    const capsule = '<div class="m2-capsule mac-glass">';
    if (!C.can(id)) {
      const e = W.get(id);
      const note = V.blocked(id)
        ? `<button type="button" class="btn plain t-row" data-act="unblock">${esc(t('conversations.unblock'))}</button>`
        : `<p class="m2-closed t-sub ink-2">${esc(t(e.kind === 'group' && !e.members.includes('me') ? 'conversations.removed_foot' : 'kit.readonly'))}</p>`;
      const el = M.make(`<div class="m2-foot">${capsule}${note}</div></div>`);
      K.on(el, { unblock: () => { delete S.prefs['people-blocked'][id]; M.paint(); } });
      return el;
    }
    const clip = M.button({ icon: 'attach_file', label: t('kit.attach'), do: 'attach' });
    const mic = M.button({ icon: 'mic', label: t('kit.record'), do: 'record' });
    const send = (act) => `<button type="button" class="m2-send" data-act="${act}" aria-label="${esc(t('kit.send'))}" data-tip="${esc(t('kit.send'))}">${K.icon('send', { size: 16, fill: true })}</button>`;
    const el = M.make(`<div class="m2-foot">${capsule}<div class="m2-above"></div><p class="m2-left t-sub ink-2" role="status" hidden></p>
      <div class="m2-row">${clip}<textarea class="m2-area t-body" rows="1" placeholder="${esc(t('kit.message'))}" aria-label="${esc(t('kit.message'))}"></textarea><span class="m2-end">${mic}${send('send')}</span></div>
      <div class="m2-rec" hidden><span class="m2-dot" role="img" aria-label="${esc(t('kit.record'))}"></span><span class="m2-time t-row" role="timer" aria-live="off"></span>${wave()}<span class="m2-tag t-num">${esc(t('kit.sample'))}</span><span class="m2-rec-acts"><button type="button" class="btn plain t-row" data-act="cancel-rec">${esc(t('kit.cancel'))}</button>${send('send-rec')}</span></div>
      <input type="file" class="m2-chooser" multiple hidden></div></div>`);
    const area = el.querySelector('textarea');
    const chooser = el.querySelector('.m2-chooser');
    el._choose = () => chooser.click();
    chooser.addEventListener('change', () => { C.choose([...chooser.files]); chooser.value = ''; });
    area.addEventListener('input', () => {
      const v = C.view(id);
      if (v.editing !== null) v.edit = area.value; else v.draft = area.value;
      grow(area);
      ends();
      measure();
    });
    area.addEventListener('keydown', (e) => {
      const v = C.view(id);
      if (e.isComposing) return;
      if (e.key === 'Enter') {
        if (e.shiftKey) return; // the field makes the line itself
        e.preventDefault();
        if (e.altKey) document.execCommand('insertText', false, '\n');
        else if (!e.repeat) C.send();
      } else if (e.key === 'ArrowUp' && !area.value && v.editing === null && !v.files.length && !e.metaKey && !e.altKey && !e.shiftKey) {
        const list = W.messages[id] ?? [];
        const n = list.findLastIndex((m) => m.from === 'me' && !m.gone && m.text);
        if (n >= 0) { e.preventDefault(); C.edit(n); }
      } else if (e.key === 'Escape' && (v.editing !== null || v.reply !== null)) {
        e.preventDefault();
        if (v.editing !== null) C.cancelEdit(); else { v.reply = null; C.fill(); }
      }
    });
    el.querySelector('.m2-above').addEventListener('keydown', (e) => {
      const radio = e.target.closest('[role=radio]');
      if (!radio || !/^Arrow/.test(e.key)) return;
      e.preventDefault();
      const other = [...radio.parentElement.children].find((b) => b !== radio);
      other.focus();
      other.click();
    });
    K.on(el, {
      send: () => C.send(),
      'send-rec': () => sendRec(),
      'cancel-rec': cancelRec,
      'cancel-reply': () => {
        const v = C.view(id);
        if (v.editing !== null) C.cancelEdit(); else { v.reply = null; C.fill(); }
        C.focusField();
      },
      size: (e, b) => { C.view(id).files[b.dataset.i].full = b.dataset.full === '1'; C.fill(); },
      'drop-file': (e, b) => { C.release(C.view(id).files.splice(Number(b.dataset.i), 1)); C.fill(); C.focusField(); },
    });
    return el;
  };
  /** The paperclip, and ⌘O. */
  C.attach = () => here()?._choose?.();

  M.part('composer', {
    render: () => '',
    mount(el) {
      const id = M.state.chat;
      if (!id || !W.get(id)) { foot = null; return; }
      const s = C.store();
      const key = `${id}|${S.state.lang}|${C.can(id)}`;
      if (foot?._key !== key || foot._store !== s) {
        foot = build(id);
        Object.assign(foot, { _key: key, _chat: id, _store: s });
        new ResizeObserver(() => { if (foot?.isConnected) { measure(); C.place(); } }).observe(foot.firstElementChild);
      }
      el.append(foot);
      C.fill();
      measure();
      C.place();
      // A chat with nothing in it is opened to be written in.
      const empty = !(W.messages[id] ?? []).some((m) => m.from && !m.gone);
      if (empty && [document.body, C.win()].includes(document.activeElement)) C.focusField();
    },
  });

  /* ---- files dragged onto the chat ------------------------------------------ */
  const watched = new WeakSet();
  C.hang = (on) => {
    const talk = C.talk();
    if (!talk) return;
    let layer = talk.querySelector(':scope > .m2-drop');
    if (!on) { layer?.remove(); return; }
    if (!layer) talk.append((layer = M.make('<div class="m2-drop"><p class="t-title" role="status"></p></div>')));
    layer.firstElementChild.textContent = t('mac.chat.drop');
  };
  const files = (e) => !!e.dataTransfer?.types.includes('Files');
  C.watch = () => {
    const talk = C.talk();
    if (!talk || watched.has(talk)) return;
    watched.add(talk);
    const take = (e) => {
      if (!files(e) || !C.can(M.state.chat) || M.shown()) return;
      e.preventDefault();
      e.dataTransfer.dropEffect = 'copy';
      C.hang(true);
    };
    talk.addEventListener('dragenter', take);
    talk.addEventListener('dragover', take);
    talk.addEventListener('dragleave', (e) => { if (!talk.contains(e.relatedTarget)) C.hang(false); });
    talk.addEventListener('drop', (e) => {
      if (!files(e)) return;
      e.preventDefault();
      C.hang(false);
      if (!M.shown()) C.choose([...e.dataTransfer.files]);
    });
  };
  // A file let go beside the chat must not make the browser leave the page to show it.
  for (const type of ['dragover', 'drop']) document.addEventListener(type, (e) => { if (files(e)) e.preventDefault(); });

  /* ---- keys that belong to the field from anywhere in the window ------------- */
  document.addEventListener('keydown', (e) => {
    const id = M.state.chat;
    if (e.defaultPrevented || !id || M.state.front !== 'main' || M.shown() || !here()) return;
    const v = C.view(id);
    if (v.rec && e.key === 'Escape') { e.preventDefault(); cancelRec(); return; }
    // A letter typed anywhere goes into the field.
    if (e.key.length !== 1 || e.key === ' ' || e.metaKey || e.ctrlKey || e.altKey || v.rec) return;
    if (e.target.closest?.('input, textarea, select, [contenteditable], .mac-menu, .mac-popover, .mac-sheet, .mac-menubar, .mac-bench')) return;
    C.focusField();
  });
})();
