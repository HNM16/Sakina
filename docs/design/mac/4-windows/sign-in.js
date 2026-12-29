// Signing in: a small window of its own, before there is a main one. The address, then the code
// that checks itself. The words are the phone's (arrival.*). Nothing is sent and nothing is kept:
// what is typed lives in this window and goes when it closes. 000000 is the wrong code and
// 333333 an old one, as on the phone; any other six figures are right.
//
// MOTION: tob     one light over the field when the code is right, drawn by the kit.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc } = S;
  const M = S.mac;
  const A = (M.aux = M.aux ?? {});

  const w = () => M.state.windows['sign-in'];
  const here = () => M.node('sign-in');

  /** The first thing wrong with an address, as the end of a key; '' when it can go. */
  const fault = (v) => {
    if (!v) return 'empty';
    if (/[\u0400-\u04FF]/.test(v)) return 'letters';
    if (/^\+?[\d\s()-]{7,}$/.test(v)) return 'phone'; // every other messenger asks for one
    if (!/^[^@\s]+@[^@\s]+\.[^@\s.]+$/.test(v)) return 'format';
    if (/@mailinator\.com$/i.test(v)) return 'refused';
    return '';
  };

  /* ---- the line under the field: its place is kept, so nothing below it moves ---- */
  const addressNote = (s) => {
    if (s.fault) return `<span class="field-error t-sub" role="alert">${esc(t(`arrival.address.error.${s.fault}`))}</span>`;
    if (M.state.offline) return `<span class="mw-offline t-sub" role="status">${K.icon('wifi_off', { size: 16 })}<span>${esc(t('arrival.address.offline'))}</span></span>`;
    return '';
  };
  const DEAD = { expired: 1, many: 1 };
  const codeNote = (s) => {
    if (s.codeFault) return `<span class="field-error t-sub" role="alert">${esc(t(`arrival.code.error.${s.codeFault}`))}</span>`;
    if (s.checking) return `<span class="mw-quiet t-sub" role="status">${esc(t('arrival.code.checking'))}</span>`;
    if (M.state.offline) return `<span class="mw-offline t-sub" role="status">${K.icon('wifi_off', { size: 16 })}<span>${esc(t('arrival.code.offline'))}</span></span>`;
    return `<span class="mw-quiet t-sub" role="status">${esc(t(s.resent ? 'arrival.code.resent' : 'arrival.code.hint'))}</span>`;
  };

  const button = (s) => {
    const key = s.sending ? 'arrival.address.sending' : s.waiting && M.state.offline ? 'arrival.address.waiting' : '';
    return key
      ? `<button type="button" class="btn big filled busy t-row" data-mw="send" aria-busy="true" aria-disabled="true"><span>${esc(t(key))}</span></button>`
      : `<button type="button" class="btn big filled t-row" data-mw="send"><span>${esc(t('arrival.address.submit'))}</span></button>`;
  };

  /** One place, two contents: the clock while the minute runs, then the button. */
  const slot = (s) => {
    const left = Math.max(0, Math.ceil(((s.until ?? 0) - Date.now()) / 1000));
    if (!left) return `<button type="button" class="btn plain t-row" data-mw="again"><span>${esc(t('arrival.code.again'))}</span></button>`;
    const time = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
    return `<p class="mw-quiet mw-clock t-sub">${esc(t('arrival.code.wait', { time }))}</p>`;
  };

  const languages = () => `<div class="mw-langs" role="group" aria-label="${esc(t('you.language'))}">${['ru', 'tg', 'en']
    .map((l) => `<button type="button" class="t-row" lang="${l}" data-mw="lang" data-lang="${l}" aria-pressed="${M.look.lang === l}">${esc(t(`arrival.language.${l}`))}</button>`).join('')}</div>`;

  const addressStep = (s) => `<h1 class="t-large">${esc(t('arrival.address.title'))}</h1>`
    + `<p class="mw-sentence t-body">${esc(t('mac.win.address_hint'))}</p>`
    + `<div class="field mw-field${s.fault ? ' error' : ''}"><div class="field-box"><input class="t-body" type="text" inputmode="email" name="email" autocomplete="off" autocapitalize="none" spellcheck="false" autofocus aria-label="${esc(t('arrival.address.label'))}" aria-describedby="mw-note" placeholder="${esc(t('arrival.address.placeholder'))}" value="${esc(s.value ?? '')}"${s.sending ? ' readonly' : ''}></div></div>`
    + `<div class="mw-note" id="mw-note">${addressNote(s)}</div>`
    + `<div class="mw-go">${button(s)}</div>`;

  const codeStep = (s) => `<h1 class="t-large">${esc(t('arrival.code.title'))}</h1>`
    + `<p class="mw-sentence t-body">${esc(t('arrival.code.sent'))} <strong class="mw-address">${esc(s.sent).replace('@', '<wbr>@')}</strong></p>`
    + `<div class="field mw-field${s.codeFault ? ' error' : ''}"><div class="field-box"><input class="t-code" type="text" data-code name="code" inputmode="numeric" autocomplete="one-time-code" maxlength="6" autofocus aria-label="${esc(t('arrival.code.label'))}" aria-describedby="mw-note" value="${esc(s.code ?? '')}"${s.checking ? ' readonly' : ''}${DEAD[s.codeFault] ? ' disabled' : ''}></div></div>`
    + `<div class="mw-note" id="mw-note">${codeNote(s)}</div>`
    + `<div class="mw-slot">${slot(s)}</div>`
    + `<button type="button" class="mw-link t-row" data-mw="change">${esc(t('arrival.code.change'))}</button>`
    + `<p class="mw-secret mw-quiet t-sub">${esc(t('arrival.code.secret'))}</p>`;

  const render = () => {
    const s = w() ?? {};
    return `${M.lights('close')}<div class="mw-drag mac-bar"></div><div class="mw-signin">`
      + `<div class="mw-in" data-keep="sign-in-${s.step ?? 'address'}">${K.mark({ size: 56 })}${s.step === 'code' ? codeStep(s) : addressStep(s)}</div>`
      + `${languages()}</div>`;
  };

  /* ---- what happens ---------------------------------------------------- */
  const redraw = (focus) => {
    if (focus) w().focus = focus;
    M.redraw('sign-in');
  };

  const send = () => {
    const s = w();
    if (s.sending) return;
    const el = here();
    const input = el.querySelector('input[name=email]');
    const email = input.value.trim();
    s.value = email;
    s.fault = fault(email);
    if (s.fault) { paintAddress(); input.focus({ preventScroll: true }); return; }
    if (M.state.offline) { s.waiting = true; paintAddress(); return; }
    s.sending = true;
    const mine = (s.run = (s.run ?? 0) + 1);
    paintAddress();
    setTimeout(() => {
      const now = w();
      if (!now || now.run !== mine || !here()) return;
      Object.assign(now, { sending: false, step: 'code', sent: email, until: Date.now() + 60000, code: '', codeFault: '', checking: false, resent: false, tries: 0 });
      redraw('code');
    }, 900);
  };

  /** The line, the field's ring and the button, without drawing the field again: the caret stays. */
  const paintAddress = () => {
    const s = w(), el = here();
    if (!s || !el || s.step === 'code') return;
    el.querySelector('.mw-note').innerHTML = addressNote(s);
    el.querySelector('.mw-field').classList.toggle('error', !!s.fault);
    const input = el.querySelector('input[name=email]');
    input.readOnly = !!s.sending;
    input.toggleAttribute('aria-invalid', !!s.fault);
    // Only when it says something else: a press or a Tab that took the keys from the field is on its
    // way to this button, and a new button would lose it.
    const go = el.querySelector('.mw-go');
    const next = M.make(button(s));
    if (go.firstElementChild.outerHTML === next.outerHTML) return;
    const had = go.contains(document.activeElement);
    go.replaceChildren(next);
    if (had) next.focus({ preventScroll: true });
  };

  const paintCode = () => {
    const s = w(), el = here();
    if (!s || !el || s.step !== 'code') return;
    el.querySelector('.mw-note').innerHTML = codeNote(s);
    el.querySelector('.mw-field').classList.toggle('error', !!s.codeFault);
    const input = el.querySelector('input[name=code]');
    input.readOnly = !!s.checking;
    input.disabled = !!DEAD[s.codeFault];
    input.toggleAttribute('aria-invalid', !!s.codeFault);
  };

  const done = () => {
    M.close('sign-in');
    M.open('main');
    // whoever signs in goes straight on to writing
    M.node('main')?.querySelector('.mac-compose textarea')?.focus({ preventScroll: true });
  };

  const check = (code) => {
    const s = w();
    s.checking = true;
    s.codeFault = '';
    const mine = (s.run = (s.run ?? 0) + 1);
    paintCode();
    setTimeout(() => {
      const now = w(), el = here();
      if (!now || now.run !== mine || !el) return;
      now.checking = false;
      const input = el.querySelector('input[name=code]');
      if (code === '333333') { now.codeFault = 'expired'; now.until = 0; paintCode(); el.querySelector('.mw-slot').innerHTML = slot(now); el.querySelector('[data-mw=again]')?.focus(); return; }
      if (code === '000000') {
        now.tries = (now.tries ?? 0) + 1;
        now.codeFault = now.tries >= 5 ? 'many' : 'wrong';
        if (now.codeFault === 'many') now.until = 0;
        paintCode();
        if (now.codeFault === 'many') { el.querySelector('.mw-slot').innerHTML = slot(now); el.querySelector('[data-mw=again]')?.focus(); return; }
        input.focus({ preventScroll: true });
        input.select(); // the figures stay to be compared; the next one typed replaces them
        return;
      }
      if (M.reduced()) { done(); return; }
      paintCode();
      input.readOnly = true;
      K.light(el.querySelector('.mw-field .field-box')); // the one light: something became true
      setTimeout(() => { if (w()?.run === mine && here()) done(); }, 320);
    }, 700);
  };

  let clock = 0;
  const tick = () => {
    const s = w(), el = here();
    if (!s || !el) { clearInterval(clock); clock = 0; return; }
    const box = el.querySelector('.mw-slot');
    if (!box) return;
    const html = slot(s);
    // only the words change while it counts, so focus stays put
    const line = box.querySelector('.mw-clock');
    if (line && html.includes('mw-clock')) { const to = M.make(html).textContent; if (line.textContent !== to) line.textContent = to; return; }
    if (!!line !== html.includes('mw-clock')) box.innerHTML = html;
  };

  const mount = (el) => {
    const s = w();
    if (!s) return;
    el.closest('.mac-window')?.setAttribute('aria-label', t('mac.win.sign_in'));
    el.addEventListener('click', (e) => {
      const hit = e.target.closest('[data-mw]');
      if (!hit) return;
      const act = hit.dataset.mw;
      if (act === 'send') send();
      else if (act === 'lang') M.set({ lang: hit.dataset.lang });
      else if (act === 'change') { Object.assign(w(), { step: 'address', value: w().sent, fault: '', sending: false, waiting: false, run: (w().run ?? 0) + 1 }); redraw('email'); }
      else if (act === 'again') {
        // without a connection nothing was sent, and we do not say it was
        if (M.state.offline) return;
        Object.assign(w(), { code: '', codeFault: '', checking: false, tries: 0, resent: true, until: Date.now() + 60000, run: (w().run ?? 0) + 1 });
        redraw('code');
      }
    });

    const email = el.querySelector('input[name=email]');
    if (email) {
      email.addEventListener('input', () => {
        const now = w();
        now.value = email.value;
        if (now.fault || now.waiting) { now.fault = ''; now.waiting = false; paintAddress(); }
      });
      email.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); send(); } });
      // checked on leaving the field; an empty one is not scolded for being left
      email.addEventListener('blur', () => {
        const now = w();
        if (!email.isConnected || !now || now.sending || !email.value.trim()) return;
        now.fault = fault(email.value.trim());
        if (now.fault) paintAddress();
      });
    }

    const code = el.querySelector('input[name=code]');
    if (code) {
      // Runs before the kit cleans the field, so the figures are counted here.
      code.addEventListener('input', () => {
        const now = w();
        if (now.checking) return;
        now.code = code.value.replace(/\D/g, '').slice(0, 6);
        if (now.codeFault) { now.codeFault = ''; paintCode(); }
        if (now.code.length === 6 && !M.state.offline) check(now.code);
      });
      code.addEventListener('paste', (e) => { if (code.readOnly) { e.preventDefault(); e.stopPropagation(); } });
      code.addEventListener('keydown', (e) => { if (e.key === 'Enter' && code.value.length === 6 && !w().checking && !M.state.offline) { e.preventDefault(); check(code.value); } });
    }

    if (s.step === 'code') clock ||= setInterval(tick, 250);
    const want = s.focus ?? (s.codeFault === 'wrong' ? 'code' : '');
    if (!want) return;
    delete s.focus;
    queueMicrotask(() => {
      const field = here()?.querySelector(`input[name=${want}]`);
      field?.focus({ preventScroll: true });
      if (field && s.codeFault === 'wrong') field.select();
    });
  };

  M.window('sign-in', { title: 'mac.win.sign_in', w: 440, h: 560, lights: 'close', render, mount });

  // 440 by 560; larger letters ask for a larger window, so that nothing hides under the languages.
  const box = () => {
    const desk = M.root.querySelector('.mac-desk');
    const more = Math.max(0, +M.look.ts - 1);
    const size = { w: Math.round(440 + more * 80), h: Math.round(Math.min(560 + more * 300, desk.clientHeight - 40)) };
    return { ...size, x: Math.round((desk.clientWidth - size.w) / 2), y: Math.round(24 + (desk.clientHeight - 24 - size.h) / 2) };
  };
  document.addEventListener('sakina:set', () => {
    const n = here();
    if (n) M.place('sign-in', { ...box(), x: n.offsetLeft, y: Math.min(n.offsetTop, box().y) });
  });

  A.signIn = (more = {}) => {
    M.state.windows['sign-in'] = { step: 'address', value: '', ...more };
    return M.open('sign-in', { at: box() });
  };
})();
