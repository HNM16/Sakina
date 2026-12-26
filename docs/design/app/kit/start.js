// The first page of the bundled file: which phone it should look like, and whose
// account to open. It belongs to the bench, not to Sakina, so its words are not in
// Sakina.strings and nothing in the app knows it exists. build.mjs --bundle adds it.
(() => {
  const S = window.Sakina;
  if (location.hash.length > 1) return; // somebody asked for one screen
  const phone = document.getElementById('phone');
  if (/iPhone|iPad|iPod/.test(navigator.userAgent)) S.set({ platform: 'ios' });
  const el = document.createElement('section');
  el.className = 'bench-start';
  el.lang = 'en';
  el.setAttribute('aria-label', 'Sakina prototype');
  el.innerHTML = `
    <div>
      <h1 class="t-large" tabindex="-1">Sakina prototype</h1>
      <p class="t-body">This is the design, not the finished app. Nothing you type is sent anywhere. Reload the page to start again.</p>
      <h2 class="t-label" id="bench-look">Make it look like</h2>
      <div class="bench-look" role="group" aria-labelledby="bench-look">
        <button type="button" class="btn t-row" data-look="android">Android</button>
        <button type="button" class="btn t-row" data-look="ios">iPhone</button>
      </div>
    </div>
    <div class="bench-go">
      <button type="button" class="btn filled t-row" data-start="sample">Open with sample chats</button>
      <button type="button" class="btn plain t-row" data-start="new">Start as a new person</button>
      <p class="t-sub">A new person can type any email and any six digits.</p>
    </div>`;
  const draw = () => el.querySelectorAll('[data-look]').forEach((b) => {
    const on = b.dataset.look === S.state.platform;
    b.setAttribute('aria-pressed', on); b.classList.toggle('filled', on); b.classList.toggle('plain', !on);
  });
  // The app is already drawn underneath; until a choice is made it is out of reach.
  const behind = () => [...phone.children].filter((n) => n !== el);
  const reach = (on) => behind().forEach((n) => { n.inert = !on; });
  const again = () => { if (el.isConnected) reach(false); };
  document.addEventListener('painted', again);
  el.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.look) { S.set({ platform: b.dataset.look }); draw(); return; }
    document.removeEventListener('painted', again);
    el.remove(); reach(true);
    if (b.dataset.start === 'sample') S.arrival.land('chats', 'conversations/list');
  });
  document.getElementById('gallery').addEventListener('click', (e) => {
    if (!e.target.closest('[data-ref]')) { draw(); return; }
    document.removeEventListener('painted', again); el.remove(); reach(true);
  });
  phone.append(el); draw(); again();
})();
