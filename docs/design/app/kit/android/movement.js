// Android: the phone takes a finger away (its own Back from the edge, a second finger). The kit slides the page
// home; here it is home at once, so that the phone's movement and ours never run together.
(() => {
  const S = window.Sakina;
  const host = document.getElementById('phone');
  const moves = () => document.getAnimations().filter((a) => a.id === 'turn');

  // A page under a finger stands still: the dark is there and nothing runs by itself. Asked before the kit
  // hears of the lost finger (capture) and again after it (its listener was added first). A page that is
  // opening or leaving by itself is not under a finger, and is left to finish.
  let held = false;
  document.addEventListener('pointercancel', () => {
    held = S.android.on() && !!host.querySelector(':scope > .shade') && !moves().length;
  }, true);
  document.addEventListener('pointercancel', () => {
    if (held) for (const a of moves()) a.finish();
    held = false;
  });
})();
