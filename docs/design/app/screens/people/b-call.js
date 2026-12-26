// people/call and people/call-late: the call, and the question before a night one. Employee B.
(() => {
  const S = window.Sakina;

  const SAMPLE = 252; // 4:12, what the sample call has lasted
  const STATES = ['calling', 'incoming', 'talking', 'weak', 'lost', 'ended', 'no-answer'];
  const stateOf = (c) => (STATES.includes(c.state) ? c.state : 'calling');
  const person = (c, fallback) => c.world.people[c.params.id] ?? c.world.people[fallback];
  const seconds = (c) => Number(c.params.sec ?? SAMPLE);
  const clockOf = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  // 0,1 МБ for every 20 seconds begun: 18 MB an hour.
  const used = (c, s) => {
    const n = s ? (Math.ceil(s / 20) / 10).toFixed(1) : '0';
    return c.kit.size(`${c.lang === 'en' ? n : n.replace('.', ',')} МБ`);
  };
  const talk = (c, p) => [used(c, seconds(c)), c.kit.clock(p)].filter(Boolean).join(', ');

  const key = (c, { act, icon, label, look = '', pressed }) =>
    `<button type="button" class="people-key t-label ${look}" data-act="${act}"${pressed === undefined ? '' : ` aria-pressed="${pressed}"`}>${c.kit.icon(icon, { size: 28 })}<span>${c.esc(label)}</span></button>`;
  const keys = (...list) => `<div class="people-keys">${list.join('')}</div>`;

  const controls = (c, state) => {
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
    const quiet = c.params.mic === 'off';
    const loud = c.params.speaker === 'on';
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
    needs: 'Calls: docs/CALLS.md, relay first. Until then the Calls tab and every phone button are not shown.',
    render(c) {
      const { kit: k, t, esc } = c;
      const state = stateOf(c);
      const p = person(c, 'ocha');
      const talking = state === 'talking' || state === 'weak';
      const line = talking ? clockOf(seconds(c)) : t(`people.call.${state === 'no-answer' ? 'no_answer' : state}`);
      let small = k.clock(p);
      if (talking) small = talk(c, p);
      if (state === 'lost') small = t('people.call.again_soon');
      if (state === 'ended') small = `${clockOf(seconds(c))}, ${used(c, seconds(c))}`;
      const quiet = talking || state === 'calling' || state === 'lost' ? c.params.mic === 'off' : false;
      return k.page({
        header: state === 'weak' ? k.banner({ icon: 'network_check', text: t('people.call.weak') }) : '',
        children: `<div class="people-call">
          ${k.avatar(p, { size: 128 })}
          <h1 class="t-large">${esc(p.name)}</h1>
          <p class="people-call-line t-title${state === 'calling' || state === 'lost' ? ' waiting' : ''}"${talking ? '' : ' role="status"'}>${esc(line)}</p>
          <p class="people-call-small t-body">${esc(small)}</p>
          <p class="people-call-quiet t-body" role="status"${quiet ? '' : ' hidden'}>${esc(t('people.call.mic_off'))}</p>
        </div>`,
        foot: S.people.foot(...controls(c, state)),
      });
    },
    mount(el, c) {
      const k = c.kit;
      const state = stateOf(c);
      const p = person(c, 'ocha');
      const here = () => el.isConnected && !el.classList.contains('leaving');
      const to = (next, more = {}) => { Object.assign(c.params, { state: next, since: undefined }, more); c.rerender(); };
      const connect = () => {
        to('talking', { sec: 0, dir: state === 'incoming' ? 'in' : 'out' });
        k.light(document.querySelector('#phone .page:not(.leaving) .people-call > .av'));
      };
      /** Into the list of calls, once, and only for a call that is being left. */
      const log = () => {
        if (S.state.solo || c.params.logged || state === 'ended' || state === 'no-answer') return;
        c.params.logged = '1';
        S.people.logCall(p.id, c.params.dir ?? (state === 'incoming' ? 'in' : 'out'), ['calling', 'incoming'].includes(state) ? 0 : seconds(c));
      };
      // Leaving the call first, so Back from the chat does not ring again.
      const write = (more) => { log(); c.back(); c.go(`conversations/chat?id=${p.id}${more}`); };

      k.on(el, {
        // Nobody answered yet, so there is no conversation to say goodbye to.
        end() { log(); if (state === 'calling') c.back(); else to('ended'); },
        decline() { log(); c.back(); },
        answer: connect,
        write() { write(''); },
        record() { write('&state=recording'); },
        again() { to('calling', { sec: undefined, logged: undefined }); },
        speaker(e, b) {
          const on = b.getAttribute('aria-pressed') !== 'true';
          c.params.speaker = on ? 'on' : 'off';
          b.setAttribute('aria-pressed', on);
          b.classList.toggle('lit', on);
        },
        mic(e, b) {
          const on = b.getAttribute('aria-pressed') !== 'true';
          c.params.mic = on ? 'on' : 'off';
          b.setAttribute('aria-pressed', on);
          b.classList.toggle('lit', !on);
          b.querySelector('svg').outerHTML = k.icon(on ? 'mic' : 'mic_off', { size: 28 });
          el.querySelector('.people-call-quiet').hidden = on;
        },
      });

      if (S.state.solo) return; // nothing happens by itself in the gallery
      if (state === 'calling') setTimeout(() => { if (here() && stateOf(c) === 'calling') connect(); }, 2500);
      if (state === 'ended') setTimeout(() => { if (here()) c.back(); }, 2500);
      if (state === 'talking' || state === 'weak') {
        c.params.since ??= Date.now() - seconds(c) * 1000;
        const tick = setInterval(() => {
          if (!here()) { clearInterval(tick); return; }
          c.params.sec = Math.floor((Date.now() - c.params.since) / 1000);
          el.querySelector('.people-call-line').textContent = clockOf(c.params.sec);
          el.querySelector('.people-call-small').textContent = talk(c, p);
        }, 250);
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
          k.button({ label: t('people.call.record'), kind: 'filled', go: `conversations/chat?id=${p.id}&state=recording` }),
          k.button({ label: t('people.call.late_do'), go: `people/call?state=calling&id=${p.id}` }),
        ],
      });
    },
  });
})();
