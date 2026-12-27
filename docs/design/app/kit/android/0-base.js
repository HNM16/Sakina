// What every Android file in this folder shares. Owned by the Android manager: use it, change nothing.
(() => {
  const S = window.Sakina;
  // --a-spring and --a-ease of 0-base.css, the same numbers
  const SPRING = 'cubic-bezier(.24, .142, .25, .998)';
  const EASE = 'cubic-bezier(.3, .48, .15, .995)';
  const phone = () => document.getElementById('phone');

  /** A slow phone, about 3 GB. `&slow=1` in the address shows it here. The browser only says 1, 2, 4 or 8,
   *  so 2 stands for it; in the app it is the system's own answer (ActivityManager), asked once at the start. */
  const slow = () => /[?&]slow=1\b/.test(location.hash) || (navigator.deviceMemory ?? 8) <= 2;

  S.android = {
    on: () => S.state.platform === 'android',
    slow,
    still: () => matchMedia('(prefers-reduced-motion: reduce)').matches,
    // for element.animate(): the same springs as 0-base.css
    fast: { duration: 150, easing: SPRING }, base: { duration: 210, easing: SPRING }, long: { duration: 320, easing: SPRING },
    fade: { duration: 130, easing: EASE }, fadeSlow: { duration: 190, easing: EASE },
  };

  const mark = () => phone().toggleAttribute('data-slow', S.android.on() && slow());
  document.addEventListener('painted', (e) => { if (!e.kept) mark(); });
  mark();
})();
