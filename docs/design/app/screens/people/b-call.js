// people/call and people/call-late: the call, and the question before a night one. Employee B.
// A call goes on when its page is left: it is kept here, not on the page, and a thin
// bar on every other page shows it, counts, and leads back. Only the keys end it.
(() => {
  const S = window.Sakina;

  const SAMPLE = 252; // 4:12, what the sample call has lasted
  const RING = 2500; // the stand-in for somebody picking up
  const ENDED = 5000; // long enough to read what the call was and what it cost
  const STATES = ['calling', 'incoming', 'talking', 'weak', 'lost', 'ended', 'no-answer'];
  const GOING = ['calling', 'incoming', 'talking', 'weak', 'lost']; // a call that is not over
  const TIMED = ['talking', 'weak', 'lost']; // somebody has answered, so there is a clock
  const BACK = ['calling', 'talking', 'weak', 'lost']; // incoming is left by its own two keys
  const stateOf = (c) => (STATES.includes(c.state) ? c.state : 'calling');
  const person = (c, fallback) => c.world.people[c.params.id] ?? c.world.people[fallback];
  const clockOf = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  // 0,2 МБ for every 20 seconds begun: 0,6 МБ a minute, sent and received together.
  const used = (c, s) => {
    const n = s ? (Math.ceil(s / 20) / 5).toFixed(1) : '0';
    return c.kit.size(`${c.lang === 'en' ? n : n.replace('.', ',')} МБ`);
  };
  const talk = (c, p, s) => [used(c, s), c.kit.clock(p)].filter(Boolean).join(', ');

  /* ---- the call that is on ------------------------------------------------ */
  let live = null; // { id, state, dir, at, from, mic, speaker }
  let beating = 0;
  const lasted = (l) => (l.from ? Math.floor((Date.now() - l.from) / 1000) : 0);
  S.people.onCall = () => live?.id;
  const callPage = () => document.querySelector('#phone > .page:not(.leaving)[data-screen="people/call"]');
  /** The live call, if this page is showing it. A gallery picture shows only its own state. */
  const mine = (c) => (!S.state.solo && live && live.id === person(c, 'ocha').id && GOING.includes(stateOf(c)) ? live : null);
  const view = (c) => {
    const l = mine(c);
    return l
      ? { state: l.state, sec: lasted(l), mic: l.mic, speaker: l.speaker }
      : { state: stateOf(c), sec: Number(c.params.sec ?? SAMPLE), mic: c.params.mic, speaker: c.params.speaker };
  };

  const barWords = (l) => {
    const name = S.world.people[l.id].name;
    if (l.state === 'calling') return S.t('people.call.bar_calling', { name });
    if (l.state === 'incoming') return S.t('people.call.bar_incoming', { name });
    if (l.state === 'lost') return S.t('people.call.bar_lost', { name });
    return S.t('people.call.bar', { name, time: clockOf(lasted(l)) });
  };

  const answered = () => {
    Object.assign(live, { state: 'talking', from: Date.now() });
    S.conversationsB?.announce(S.t('conversations.call_started'));
    if (!callPage()) return; // somewhere else: only the bar changes, on the next beat
    S.paint();
    S.kit.light(callPage()?.querySelector('.people-call > .av'));
  };

  const beat = () => {
    if (!live) { clearInterval(beating); beating = 0; return; }
    if (live.state === 'calling' && Date.now() - live.at >= RING) answered();
    for (const n of document.querySelectorAll('#phone .people-callbar-words')) n.textContent = barWords(live);
    const page = callPage();
    const p = S.world.people[live.id];
    if (page?.dataset.call !== live.id || !['talking', 'weak'].includes(live.state)) return;
    page.querySelector('.people-call-line').textContent = clockOf(lasted(live));
    page.querySelector('.people-call-small').textContent = talk({ kit: S.kit, lang: S.state.lang }, p, lasted(live));
  };

  const start = (c, id, state) => {
    live = {
      id, state, dir: state === 'incoming' ? 'in' : 'out', at: Date.now(),
      from: TIMED.includes(state) ? Date.now() - Number(c.params.sec ?? SAMPLE) * 1000 : 0,
      mic: c.params.mic, speaker: c.params.speaker,
    };
    beating ||= setInterval(beat, 250);
  };

  /** The call stops and goes into the list of calls, once. Nothing but a key on the call itself gets here. */
  const over = () => {
    const l = live;
    if (!l) return;
    live = null;
    S.people.logCall(l.id, l.dir, TIMED.includes(l.state) ? lasted(l) : 0);
    document.querySelectorAll('#phone .people-callbar').forEach((n) => n.remove());
  };

  /* ---- the bar ------------------------------------------------------------ */
  // Above the tab bar where there is one, under the header everywhere else.
  const SHOWN = { id: 'ocha', state: 'talking', sample: true }; // for people/calls?state=on-call in the gallery
  const drawBar = (page, sample) => {
    page.querySelectorAll('.people-callbar, .people-callfoot').forEach((n) => n.remove());
    const l = sample ? { ...SHOWN, from: Date.now() - SAMPLE * 1000 } : S.state.solo ? null : live;
    if (!l || page.dataset.screen === 'people/call') return;
    const low = page.classList.contains('has-tabbar');
    const bar = document.createElement('button');
    bar.type = 'button';
    bar.className = 'people-callbar';
    bar.dataset.go = `people/call?state=${l.state}&id=${l.id}`;
    bar.innerHTML = `${S.kit.icon('call', { fill: true, size: 20 })}<span class="people-callbar-words">${S.esc(barWords(l))}</span>`;
    bar.setAttribute('aria-description', S.t('people.call.return'));
    page.classList.toggle('people-oncall', low);
    if (!low) {
      const top = [...page.children].filter((n) => n.matches('header.hd, .banner')).pop();
      if (top) top.after(bar); else page.prepend(bar);
      return;
    }
    let foot = page.querySelector(':scope > .foot');
    if (!foot) {
      foot = document.createElement('div');
      foot.className = 'foot people-callfoot';
      page.querySelector(':scope > main').after(foot);
    }
    foot.append(bar);
  };
  document.addEventListener('painted', (e) => {
    const page = document.querySelector('#phone > .page:not(.leaving)');
    if (S.state.tab === 'arrival') live = null; // signed out: there is no call to go back to
    if (page) drawBar(page, S.state.solo && e.detail?.id === 'people/calls' && e.detail.params.state === 'on-call');
  });
  // The page seen beneath a finger, or passing in the strip, has the bar too.
  document.addEventListener('pictured', (e) => drawBar(e.detail.el, false));

  /* ---- the page ----------------------------------------------------------- */
  const key = (c, { act, icon, label, look = '', pressed }) =>
    `<button type="button" class="people-key t-label ${look}" data-act="${act}"${pressed === undefined ? '' : ` aria-pressed="${pressed}"`}>${c.kit.icon(icon, { size: 28 })}<span>${c.esc(label)}</span></button>`;
  const keys = (...list) => `<div class="people-keys">${list.join('')}</div>`;

  const controls = (c, { state, mic, speaker }) => {
    const { kit: k, t } = c;
    const close = k.button({ label: t('kit.close'), back: true });
    if (state === 'ended') return [close];
    if (state === 'no-answer') {
      return [k.button({ label: t('people.call.record'), kind: 'filled', act: 'record' }), k.button({ label: t('people.call.again'), act: 'again' }), close];
    }
    if (state === 'incoming') {
      return [
        k.button({ label: t('people.call.write_back'), act: 'write' }),
        keys(
          key(c, { act: 'decline', icon: 'call_end', label: t('people.call.decline'), look: 'stop' }),
          key(c, { act: 'answer', icon: 'call', label: t('people.call.answer'), look: 'go' }),
        ),
      ];
    }
    // Lit means you changed something, as on every phone: a lit microphone would read as muted.
    const quiet = mic === 'off';
    const loud = speaker === 'on';
    return [
      state === 'weak' || state === 'lost' ? k.button({ label: t('people.call.weak_do'), act: 'record' }) : '',
      keys(
        key(c, { act: 'speaker', icon: 'volume_up', label: t('people.call.speaker'), look: loud ? 'lit' : '', pressed: loud }),
        key(c, { act: 'mic', icon: quiet ? 'mic_off' : 'mic', label: t('people.call.mic'), look: quiet ? 'lit' : '', pressed: !quiet }),
        key(c, { act: 'end', icon: 'call_end', label: t('people.call.end'), look: 'stop wide' }),
      ),
    ];
  };

  S.screen('people/call', {
    dept: 'people',
    title: 'Call',
    kind: 'full',
    states: STATES,
    why: 'Hear her, know whether she hears you, know what it costs.',
    needs: 'Calls: docs/CALLS.md, relay first. Until then the Calls tab and every phone button are not shown. In the build a call goes on while the rest of the app is used, and the megabytes are measured ones, sent plus received.',
    render(c) {
      const { kit: k, t, esc } = c;
      const v = view(c);
      const { state, sec } = v;
      const p = person(c, 'ocha');
      const talking = state === 'talking' || state === 'weak';
      const line = talking ? clockOf(sec) : t(`people.call.${state === 'no-answer' ? 'no_answer' : state}`);
      let small = k.clock(p);
      if (talking) small = talk(c, p, sec);
      if (state === 'lost') small = t('people.call.again_soon');
      if (state === 'ended') small = `${clockOf(sec)}, ${used(c, sec)}`;
      const quiet = talking || state === 'calling' || state === 'lost' ? v.mic === 'off' : false;
      const banner = state === 'weak' ? k.banner({ icon: 'network_check', text: t('people.call.weak') }) : '';
      return k.page({
        header: (BACK.includes(state) ? k.header({ back: true }) : '') + banner,
        children: `<div class="people-call">
          ${k.avatar(p, { size: 128 })}
          <h1 class="t-large">${esc(p.name)}</h1>
          <p class="people-call-line t-title${state === 'calling' || state === 'lost' ? ' waiting' : ''}"${talking ? '' : ' role="status"'}>${esc(line)}</p>
          <p class="people-call-small t-body">${esc(small)}</p>
          <p class="people-call-quiet t-body" role="status"${quiet ? '' : ' hidden'}>${esc(t('people.call.mic_off'))}</p>
        </div>`,
        foot: S.people.foot(...controls(c, v)),
      });
    },
    mount(el, c) {
      const k = c.kit;
      const state = view(c).state;
      const p = person(c, 'ocha');
      const here = () => el.isConnected && !el.classList.contains('leaving');
      const to = (next, more = {}) => { Object.assign(c.params, { state: next }, more); c.rerender(); };
      el.dataset.call = p.id;

      if (!S.state.solo && GOING.includes(stateOf(c))) {
        // A page that has had its call never starts a second one by being drawn again.
        if (!live && c.params.had) { to('ended'); return; }
        c.params.had = '1';
        if (!live) start(c, p.id, stateOf(c));
        else if (live.id !== p.id) {
          // One call at a time: a second one is not started, and the first is not dropped to make room.
          to(live.state, { id: live.id });
          k.snack({ text: c.t('people.call.busy') });
          return;
        }
      }

      // Leaving the call first, so Back from the chat does not ring again.
      const write = (recording) => {
        over();
        const chat = S.conversationsB?.view(p.id);
        if (recording && chat) chat.recDone = false;
        c.back();
        c.go(`conversations/chat?id=${p.id}${recording ? '&state=recording' : ''}`);
      };
      const press = (b, name, on) => {
        c.params[name] = on ? 'on' : 'off';
        if (mine(c)) live[name] = c.params[name];
        b.setAttribute('aria-pressed', on);
      };

      k.on(el, {
        end() {
          const { state: was, sec } = view(c);
          over();
          // Nobody answered yet, so there is no conversation to say goodbye to.
          if (was === 'calling') c.back(); else to('ended', { sec });
        },
        decline() { over(); c.back(); },
        answer() {
          if (mine(c)) answered();
          else {
            to('talking', { sec: 0 });
            k.light(callPage()?.querySelector('.people-call > .av'));
          }
        },
        write() { write(false); },
        record() { write(true); },
        again() { to('calling', { sec: undefined, had: undefined }); },
        speaker(e, b) {
          const on = b.getAttribute('aria-pressed') !== 'true';
          press(b, 'speaker', on);
          b.classList.toggle('lit', on);
        },
        mic(e, b) {
          const on = b.getAttribute('aria-pressed') !== 'true';
          press(b, 'mic', on);
          b.classList.toggle('lit', !on);
          b.querySelector('svg').outerHTML = k.icon(on ? 'mic' : 'mic_off', { size: 28 });
          el.querySelector('.people-call-quiet').hidden = on;
        },
      });

      // "Call ended" leaves by itself, but not from under a finger or the keyboard.
      if (state === 'ended' && !S.state.solo) {
        let down = false;
        let timer = 0;
        const arm = () => { clearTimeout(timer); timer = setTimeout(leave, ENDED); };
        const leave = () => {
          if (!here()) return;
          if (down || (el.contains(document.activeElement) && document.activeElement !== el)) arm(); else c.back();
        };
        el.addEventListener('pointerdown', () => { down = true; });
        for (const type of ['pointerup', 'pointercancel']) el.addEventListener(type, () => { down = false; arm(); });
        arm();
      }
    },
  });

  S.screen('people/call-late', {
    dept: 'people',
    title: 'It is night there',
    kind: 'sheet',
    over: 'people/calls',
    why: 'Do not wake grandfather.',
    needs: 'Calls: docs/CALLS.md, relay first. Until then the Calls tab and every phone button are not shown.',
    render(c) {
      const { kit: k, t, esc } = c;
      const p = person(c, 'bobo');
      // It is day in the sample world, so the gallery writes a night hour.
      const clock = S.state.solo ? t('kit.there', { time: '01:10' }).replaceAll(' ', '\u00a0') : k.clock(p);
      return k.sheet({
        title: t('people.call.late_title'),
        children: [
          k.row({ lead: k.avatar(p), title: p.name, sub: clock }),
          `<p class="people-pad t-body">${esc(t('people.call.late_body'))}</p>`,
        ],
        actions: [
          k.button({ label: t('people.call.record'), kind: 'filled', act: 'voice-instead' }),
          k.button({ label: t('people.call.late_do'), go: `people/call?state=calling&id=${p.id}` }),
        ],
      });
    },
    mount(el, c) {
      const p = person(c, 'bobo');
      c.kit.on(el, {
        'voice-instead'() {
          const chat = S.conversationsB?.view(p.id);
          // Record again, even if a voice message was recorded there before; and it waits
          // for their morning, because this sheet has already asked about the night.
          if (chat) Object.assign(chat, { recDone: false, tonight: 'morning' });
          c.go(`conversations/chat?id=${p.id}&state=recording`);
        },
      });
    },
  });
})();
