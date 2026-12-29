#!/usr/bin/env node
// iPhone pictures and the one measurement check.mjs cannot make: words on glass, over white and over black.
//   node look.mjs <out dir> <screen?state=…> … [--theme night|day|both] [--lang ru|tg|en] [--colors set] [--w 393] [--h 852]
//        [--scroll px|-1] [--do "js run in the page"] [--frames 0,80,160] (stills of whatever --do started) [--media key=value,…] [--glass] [--top 59]
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, unlinkSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
const a = process.argv.slice(2);
const opt = (k, d) => { const i = a.indexOf(`--${k}`); if (i < 0) return d; const v = a[i + 1]; a.splice(i, 2); return v; };
const flag = (k) => { const i = a.indexOf(`--${k}`); if (i >= 0) a.splice(i, 1); return i >= 0; };
let root = resolve(opt('root', dirname(fileURLToPath(import.meta.url))));
while (!existsSync(join(root, 'tools/design-lab/build.mjs'))) { if (root === '/') throw new Error('run it inside the repository, or give --root'); root = dirname(root); }
const o = { theme: opt('theme', 'both'), lang: opt('lang', 'ru'), colors: opt('colors', ''), w: +opt('w', 393), h: +opt('h', 852), scroll: +opt('scroll', 0), act: opt('do', ''), frames: opt('frames', ''), media: opt('media', ''), top: opt('top', '') };
const glass = flag('glass'), out = a.shift(); mkdirSync(out, { recursive: true });
const { build } = await import(pathToFileURL(join(root, 'tools/design-lab/build.mjs')));
const require = createRequire(import.meta.url);
let chromium; for (const p of ['playwright', '/opt/node22/lib/node_modules/playwright']) { try { ({ chromium } = require(p)); break; } catch {} }
const app = join(root, 'docs/design/app'), dev = `dev-look-${process.pid}.html`;
build({ out: dev }); process.on('exit', () => { try { unlinkSync(join(app, dev)); } catch {} });
// Blur as a phone draws it. Without these the browser here draws glass in a simpler way that leaves the words
// under it sharp, and a picture shows a ghost of them that no phone would show.
const browser = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', env: { ...process.env, CHROMIUM_KEEP_GL_SWITCHES: '1' }, args: ['--override-use-software-gl-for-tests', '--use-gl=angle', '--use-angle=swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: o.w, height: o.h }, deviceScaleFactor: 2, hasTouch: true });
page.on('pageerror', (e) => console.log('script error:', e.message)); page.on('console', (m) => m.type() === 'error' && console.log('console:', m.text()));
if (o.media) await page.emulateMedia(Object.fromEntries(o.media.split(',').map((x) => x.split('=')).filter(([k]) => /^(reducedMotion|contrast)$/.test(k))));
if (o.media.includes('reducedTransparency')) { const s = await page.context().newCDPSession(page); await s.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-transparency', value: 'reduce' }] }); }
await page.goto(`file://${join(app, dev)}?bare`);
if (o.top) await page.addStyleTag({ content: `#phone { --inset-top: ${o.top}px !important; }` });
let bad = 0;
for (const ref of a) for (const theme of o.theme === 'both' ? ['night', 'day'] : [o.theme]) {
  const name = `${ref.replace(/[/?&=]/g, '-')}.${theme}${o.colors && `.${o.colors}`}${o.lang !== 'ru' ? `.${o.lang}` : ''}`;
  await page.evaluate(({ ref, theme, o }) => { Sakina.state.stacks = {}; location.hash = `${ref}${ref.includes('?') ? '&' : '?'}lang=${o.lang}&theme=${theme}&platform=ios&colors=${o.colors}`; Sakina.boot(); }, { ref, theme, o });
  await page.waitForTimeout(120); await page.evaluate(() => document.fonts.ready);
  if (o.scroll) { await page.evaluate((y) => { const b = document.querySelector('#phone > .page:not(.leaving) > .body'); if (b) b.scrollTop = y < 0 ? b.scrollHeight : y; }, o.scroll); await page.waitForTimeout(500); }
  if (o.act) await page.evaluate(o.act);
  if (o.frames) for (const ms of o.frames.split(',')) { // every running animation held at the same moment
    await page.evaluate((t) => document.getAnimations().filter((x) => x.timeline === document.timeline).forEach((x) => { x.pause(); x.currentTime = Number(t); }), ms); // one tied to a scroll has no time
    await page.screenshot({ path: join(out, `${name}.${String(ms).padStart(4, '0')}.png`) });
  } else { if (o.act) await page.waitForTimeout(600); await page.screenshot({ path: join(out, `${name}.png`) }); }
  if (!glass) continue;
  for (const slab of ['white', 'black']) {
    const words = await page.evaluate((slab) => {
      const phone = document.getElementById('phone'), over = phone.querySelector(':scope > .overlay'), pg = phone.querySelector(':scope > .page:not(.leaving)');
      document.getElementById('slab')?.remove(); document.getElementById('slab-css')?.remove();
      const s = document.createElement('div'); s.id = 'slab'; s.style.cssText = `position:absolute;inset:0;background:${slab};z-index:${over ? 24 : 2};pointer-events:none`;
      (over ? phone : pg).append(s);
      const css = document.createElement('style'); css.id = 'slab-css'; css.textContent = '#phone * { -webkit-text-fill-color: transparent !important; transition: none !important; animation: none !important } #phone :is(svg, img, .badge) { visibility: hidden !important } #phone ::placeholder { opacity: 0 !important } #phone > .page > .hd::before { opacity: 1 !important }'; document.head.append(css);
      const areas = over ? [over] : [...pg.querySelectorAll(':scope > :not(.body, #slab)'), phone.querySelector(':scope > .tabbar')].filter(Boolean);
      const list = [];
      for (const area of areas) for (const n of [area, ...area.querySelectorAll('*')]) {
        const r = n.getBoundingClientRect(), c = getComputedStyle(n);
        const own = [...n.childNodes].some((x) => x.nodeType === 3 && x.textContent.trim()) || n.matches('svg.icon, textarea, input:not([type=checkbox], [type=radio], [type=range])');
        if (!own || n.closest('.badge') || (n.closest('.mark-box') && !n.closest('.mark-box').querySelector('input')?.checked) || !r.width || r.bottom < 0 || r.top > innerHeight || +c.opacity === 0 || c.clipPath !== 'none' || n.closest('[aria-hidden=true]:not(svg), [disabled]') || n.closest('button, a')?.matches('[hidden]')) continue;
        const hold = n.matches('textarea, input') && !n.value ? getComputedStyle(n, '::placeholder').color : null;
        list.push({ x: r.x, y: r.y, w: r.width, h: r.height, color: hold ?? c.color, icon: n.matches('svg'), size: parseFloat(c.fontSize), weight: +c.fontWeight, text: (n.textContent.trim() || n.placeholder || n.closest('[aria-label]')?.getAttribute('aria-label') || 'icon').slice(0, 30) });
      }
      return list;
    }, slab);
    await page.waitForTimeout(80);
    const png = (await page.screenshot()).toString('base64');
    const said = await page.evaluate(async ({ png, words }) => {
      const img = new Image(); img.src = `data:image/png;base64,${png}`; await img.decode();
      const k = document.createElement('canvas'); k.width = img.width; k.height = img.height; const g = k.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0);
      const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), lum = (r, gg, b) => 0.2126 * f(r) + 0.7152 * f(gg) + 0.0722 * f(b);
      const cv = document.createElement('canvas'); cv.width = cv.height = 1; const cx = cv.getContext('2d', { willReadFrequently: true });
      const rgba = (s) => { const m = s.match(/[\d.]+/g).map(Number); return s.startsWith('color(srgb') ? [m[0] * 255, m[1] * 255, m[2] * 255, m[3] ?? 1] : [m[0], m[1], m[2], m[3] ?? 1]; };
      return words.map((w) => {
        const in_ = w.h > 30 ? 4 : 0, x = Math.max(0, w.x * 2), y = Math.max(0, (w.y + in_) * 2), d = g.getImageData(x, y, Math.max(1, w.w * 2), Math.max(1, (w.h - 2 * in_) * 2)).data, c = rgba(w.color), all = [];
        for (let i = 0; i < d.length; i += 64) { const p = [d[i], d[i + 1], d[i + 2]], t = c.slice(0, 3).map((v, j) => v * c[3] + p[j] * (1 - c[3])), A = lum(...t), B = lum(...p); all.push((Math.max(A, B) + 0.05) / (Math.min(A, B) + 0.05)); }
        all.sort((m, n) => m - n); return { ...w, ratio: all[Math.floor(all.length * 0.03)] };
      });
    }, { png, words });
    for (const w of said) { const need = w.icon || w.size >= 24 || (w.size >= 18.6 && w.weight >= 700) ? 3 : 4.5; if (w.ratio < need) { bad += 1; console.log(`  ${name} over ${slab}: ${w.ratio.toFixed(2)}:1, needs ${need} | ${w.text}`); } }
    if (process.env.SLAB) await page.screenshot({ path: join(out, `${name}.slab-${slab}.png`) });
    console.log(`${name} over ${slab}: ${said.length} words and icons, lowest ${Math.min(...said.map((w) => w.ratio)).toFixed(2)}:1`);
  }
  await page.evaluate(() => { document.getElementById('slab')?.remove(); document.getElementById('slab-css')?.remove(); });
}
await browser.close();
if (glass) console.log(bad ? `${bad} too faint` : 'All words on glass can be read.');
