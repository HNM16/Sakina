// A video: the sample one, and how conversations/viewer shows it. Employee B.
// The photo viewer is in a-send.js; a video is added around it, and a photo goes to it as before.
(() => {
  const S = window.Sakina;
  const W = S.world;
  const K = S.kit;
  const V = S.conversations;

  /* ---- the sample -------------------------------------------------------- */
  // His sister films their grandfather's morning tea. The still is one of the kit's drawings.
  const VIDEO = { video: true, art: 'choynak', seconds: 34, size: '8,2 МБ', w: 1, h: 1, alt: 'Чойник ва пиёла' };
  const chat = (W.messages.zarina ??= []);
  const SAMPLE = chat.push({ from: 'zarina', text: 'Бобо чой дам мекунад', time: '10:19', photo: VIDEO }) - 1;
  const row = W.chats.find((x) => x.id === 'zarina');
  if (row) Object.assign(row, { last: { from: 'zarina', photo: true, text: 'Бобо чой дам мекунад' }, time: '10:19' });

  /* ---- the viewer -------------------------------------------------------- */
  const mmss = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
  const def = S.screens.get('conversations/viewer');
  const photo = { render: def.render, mount: def.mount };
  const STATES = { video: 'here', playing: 'here', 'video-loading': 'loading', 'video-failed': 'failed' };

  // The message the address names, if it is a video; in the states drawn for a video, the sample.
  const pointed = (c) => {
    const m = W.messages[c.params.chat]?.[Number(c.params.m)];
    if (m?.photo?.video && !m.gone) return { chat: c.params.chat, m: Number(c.params.m), message: m };
    return c.state in STATES ? { chat: 'zarina', m: SAMPLE, message: chat[SAMPLE] } : null;
  };

  const player = (t, seconds, at, playing) => `<div class="conversations-player">${K.iconButton({ icon: playing ? 'pause' : 'play_arrow', fill: true, label: t(playing ? 'kit.pause' : 'conversations.watch'), act: 'video-play' })}<span class="track" aria-hidden="true"><i style="width:${Math.round((at / seconds) * 100)}%"></i></span><span class="t-sub t-num">${mmss(at)} / ${mmss(seconds)}</span></div>`;

  const render = (c) => {
    const x = pointed(c);
    const { video, art, seconds, size, w, h, alt } = x.message.photo;
    const state = STATES[c.state] ?? 'here';
    const playing = c.state === 'playing' || !!c.params.playing;
    const at = Number(c.params.sec ?? (c.state === 'playing' ? 12 : 0));
    const picture = K.photo({ video, art, seconds, size, w, h, alt, key: `p|${x.chat}-${x.m}`, state, act: 'video-play' });
    const words = state === 'failed'
      ? `<p class="conversations-caption conversations-lost t-body" role="status">${c.esc(c.t('conversations.video_failed'))}</p>`
      : x.message.text ? `<p class="conversations-caption t-body">${c.esc(x.message.text)}</p>` : '';
    const buttons = state === 'here'
      ? `${player(c.t, seconds, at, playing)}<div class="conversations-two">${K.button({ label: c.t('conversations.save'), act: 'save' })}${K.button({ label: c.t('conversations.forward'), go: `conversations/forward?chat=${x.chat}&m=${x.m}` })}</div>`
      : '';
    return K.page({
      header: K.header({ back: true, title: V.name(c, x.message.from), subtitle: `${V.day(c, x.chat, x.m)}, ${x.message.time}` }),
      children: `<div class="conversations-stage conversations-film${playing ? ' playing' : ''}">${picture}</div>`,
      foot: `<div class="conversations-viewer-foot">${words}${buttons}</div>`,
    });
  };

  // The still is a drawing, so playing moves the line and the clock and nothing else.
  const mount = (el, c) => {
    const x = pointed(c);
    const { seconds } = x.message.photo;
    let timer = 0;
    const show = () => {
      const bar = el.querySelector('.conversations-player');
      if (!bar) return;
      const playing = !!c.params.playing;
      const at = Number(c.params.sec ?? 0);
      el.querySelector('.conversations-film').classList.toggle('playing', playing);
      bar.querySelector('.track > i').style.width = `${(at / seconds) * 100}%`;
      bar.querySelector('.t-num').textContent = `${mmss(at)} / ${mmss(seconds)}`;
      const button = bar.querySelector('[data-act=video-play]');
      button.innerHTML = K.icon(playing ? 'pause' : 'play_arrow', { fill: true });
      button.setAttribute('aria-label', c.t(playing ? 'kit.pause' : 'conversations.watch'));
    };
    const run = () => {
      clearInterval(timer);
      const from = Date.now() - Number(c.params.sec ?? 0) * 1000;
      timer = setInterval(() => {
        if (!el.isConnected || !c.params.playing) { clearInterval(timer); return; }
        const at = (Date.now() - from) / 1000;
        if (at >= seconds) { c.params.playing = ''; c.params.sec = 0; clearInterval(timer); } else c.params.sec = at;
        show();
      }, 200);
    };
    if (c.params.playing) run();
    K.on(el, {
      'video-play'() {
        const stillPlaying = c.params.playing || (c.state === 'playing' && c.params.playing === undefined);
        c.params.playing = stillPlaying ? '' : '1';
        if (c.state === 'playing') c.params.sec ??= 12;
        show();
        if (c.params.playing) run();
      },
      save() { V.snack({ text: c.t('conversations.video_saved') }); },
    });
  };

  def.states = [...def.states, ...Object.keys(STATES)];
  def.render = (c) => (pointed(c) ? render(c) : photo.render(c));
  def.mount = (el, c) => (pointed(c) ? mount(el, c) : photo.mount(el, c));
  def.needs = 'Forwarding, for one of the two buttons. A still and the length kept with a video.';
})();
