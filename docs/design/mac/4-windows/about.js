// About: the mark, the name, the version as the phone writes it and what the name means.
// Nothing legal: none has been written.
(() => {
  const S = window.Sakina;
  const { kit: K, t, esc } = S;
  const M = S.mac;
  const A = (M.aux = M.aux ?? {});
  const VERSION = '0.0.1'; // apps/mobile/pubspec.yaml, as screens/you/b-about.js has it

  // 300 by 300; larger letters ask for a larger window, not for a scroll bar.
  const box = () => { const more = Math.max(0, +M.look.ts - 1); return { w: Math.round(300 + more * 100), h: Math.round(300 + more * 80) }; };

  M.window('about', {
    title: 'you.about', w: 300, h: 300, lights: 'close',
    render: () => `${M.lights('close')}<div class="mw-about mac-bar">${K.mark({ size: 56 })}<h1 class="t-large">${esc(t('you.about.name'))}</h1><p class="mw-quiet t-sub">${esc(t('you.about.version', { v: VERSION }))}</p><p class="mw-meaning t-body">${esc(t('you.about.meaning'))}</p></div>`,
    mount: (el) => el.closest('.mac-window')?.setAttribute('aria-label', t('you.about')),
  });

  A.about = () => {
    const desk = M.root.querySelector('.mac-desk');
    const size = box();
    return M.open('about', M.node('about') ? {} : { at: { ...size, x: Math.round((desk.clientWidth - size.w) / 2), y: Math.round(24 + (desk.clientHeight - 24 - size.h) / 2) } });
  };
  document.addEventListener('sakina:set', () => {
    const n = M.node('about');
    if (n) M.place('about', { ...box(), x: n.offsetLeft, y: n.offsetTop });
  });

  M.command({ id: 'about', menu: 'sakina', group: 1, label: 'you.about', run: () => A.about() });
})();
