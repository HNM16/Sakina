// Our server is silent while the phone has a network (R14): the chat list in its own state.
// The list itself only knows 'offline', so it is drawn so, with the other sentence in the banner.
(() => {
  const S = window.Sakina;
  const K = S.kit;
  const list = S.screens.get('conversations/list');
  if (!list) return;
  const { render } = list;
  list.states.splice(list.states.indexOf('offline') + 1, 0, 'silent');
  list.render = (c) => {
    if (c.state !== 'silent') return render(c);
    const { banner } = K;
    K.banner = (o) => banner({ text: c.t('kit.server_since', { time: '12:58' }), ...o });
    try { return render({ ...c, state: 'offline' }); } finally { K.banner = banner; }
  };
})();
// The gallery beside the phone: every screen and state, listed.
(() => {
  const S = window.Sakina;
  if (/[?&]bare\b/.test(location.search)) document.body.classList.add('bare');
  const g = document.getElementById('gallery');
  const seg = (key, opts) => `<div class="row">${opts.map(([v, l]) => `<button data-k="${key}" data-v="${v}" aria-pressed="${S.state[key] === v}">${l}</button>`).join('')}</div>`;
  const draw = () => {
    const depts = {};
    for (const s of S.screens.values()) (depts[s.dept ?? 'other'] ??= []).push(s);
    g.innerHTML = seg('theme', [['night', 'Night'], ['day', 'Day']]) + seg('lang', [['ru', 'Русский'], ['tg', 'Тоҷикӣ'], ['en', 'English']]) + seg('platform', [['android', 'Android'], ['ios', 'iOS']]) + seg('colors', [['', 'Black'], ['firuza', 'Turquoise'], ['anor', 'Pomegranate'], ['zardolu', 'Apricot'], ['lojvard', 'Lapis']]) +
      Object.entries(depts).map(([d, list]) => `<h2>${d}</h2>` + list.map((s) => `<button class="scr" data-ref="${s.id}">${s.title ?? s.id}</button>` + (s.states.length > 1 ? `<div class="row">${s.states.map((x) => `<button data-ref="${s.id}?state=${x}">${x}</button>`).join('')}</div>` : '')).join('')).join('');
  };
  g.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.k === 'theme') S.prefs.theme = b.dataset.v; // a choice: the phone's theme no longer decides
    if (b.dataset.k) S.set({ [b.dataset.k]: b.dataset.v });
    if (b.dataset.ref) { S.state.solo = null; location.hash = b.dataset.ref; S.boot(); }
    draw();
  });
  S.boot(); draw();
  document.addEventListener('sakina:set', draw); // changed from inside the phone
  addEventListener('hashchange', S.boot);
})();
