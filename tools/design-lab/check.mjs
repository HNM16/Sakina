#!/usr/bin/env node
/**
 * Photographs every screen and measures what a person would notice.
 *
 *   node tools/design-lab/check.mjs conversations            one department
 *   node tools/design-lab/check.mjs conversations/chat       one screen
 *   node tools/design-lab/check.mjs all --quick              measurements only, no pictures
 *   options: --out <dir>  --colors <palette>  --platform ios|android  --full (all languages x themes x widths)
 *            --prefer motion|transparency|contrast   as if the phone asked for less of it, or for more contrast
 *
 * Fails on: script errors, words missing a language, text cut off, sideways
 * overflow, text under 4.5:1 (3:1 when large), tap targets under 44px,
 * dead controls, an easing that Safari cannot give the screen's own rate, and any colour
 * written outside kit/tokens.css. The rules for the source hold for the screens and for
 * kit/ios and kit/android; blur is for kit/ios only.
 *
 * Glass: words and icons that something can pass under are measured on a picture, with
 * what passes painted white and then black. What passes is the page's .body, scrolled a
 * little and scrolled far; under a sheet or a menu it is the whole page, through the scrim;
 * and it is any element marked data-behind: a picture that words lie on, such as a photo,
 * a camera or the face behind a call. Its own ::before and ::after stay, being the veil over
 * it; a veil that is an element stands beside it, not in it. Glass over something not marked
 * is reported, not passed.
 */
import { createRequire } from "node:module";
import { existsSync, readFileSync, mkdirSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { execFileSync } from "node:child_process";
import { build, walk } from "./build.mjs";

const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) { try { ({ chromium } = require(p)); break; } catch {} }
const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const app = join(root, "docs/design/app");
const args = process.argv.slice(2);
const what = args.find((a) => !a.startsWith("--") && !["--out", "--colors", "--platform", "--prefer"].includes(args[args.indexOf(a) - 1])) ?? "all";
const quick = args.includes("--quick"), full = args.includes("--full");
const out = args.includes("--out") ? args[args.indexOf("--out") + 1] : join(root, ".design-shots", what.replace("/", "-"));

// One process id in the name, so departments working at once do not trip over
// each other's half-written dev page.
const dev = `dev-${process.pid}.html`;
build({ out: dev });
const { unlinkSync } = await import("node:fs");
process.on("exit", () => { try { unlinkSync(join(app, dev)); } catch {} });

const colors = args.includes("--colors") ? args[args.indexOf("--colors") + 1] : ""; // one of kit/palettes.css
const problems = [];
const add = (where, kind, detail) => problems.push({ where, kind, detail });

// --- source rules ----------------------------------------------------------
const RAW = /#[0-9a-fA-F]{3,8}\b(?![^<]*<\/title>)|\brgba?\(|\bhsla?\(|\bokl(?:ch|ab)\(/g;
const EFFECT = /backdrop-?filter|\bblur\(\s*[^)\s]|(linear|radial|conic)-gradient/i;
// A platform's folder is read whatever screen is checked, because it is loaded on every one. With
// --platform only that one: nobody can repair the other team's file.
const only = args.includes("--platform") ? args[args.indexOf("--platform") + 1] : "";
const folders = ["screens", "kit/ios", "kit/android"].filter((d) => existsSync(join(app, d)) && (d === "screens" || !only || d === `kit/${only}`));
for (const f of folders.flatMap((d) => [".js", ".css"].flatMap((ext) => walk(join(app, d), ext)))) {
  const rel = relative(app, f);
  if (what !== "all" && rel.startsWith("screens/") && !rel.startsWith(`screens/${what.split("/")[0]}/`)) continue;
  const src = readFileSync(f, "utf8").replace(/\/\*[\s\S]*?\*\/|(^|\s)\/\/[^\n]*/g, " ");
  const hits = [...src.matchAll(RAW)].map((m) => m[0]).filter((h) => !/^#[\w-]*$/.test(h) || /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(h));
  if (hits.length) add(rel, "raw colour", [...new Set(hits)].slice(0, 5).join(" "));
  if (EFFECT.test(src) && !rel.startsWith("kit/ios/")) add(rel, "effect", "blur or gradient; see DIRECTION.md");
  if (/\blinear\(\s*[\d.]/.test(src)) add(rel, "easing", "linear(…) with points: Safari runs it at 60 a second, on the main thread; use a cubic-bezier");
  const px = [...src.matchAll(/font-size:\s*([\d.]+)px/g)].map((m) => m[1]);
  if (px.length) add(rel, "raw type size", `${[...new Set(px)].join(", ")}px; use the type classes`);
}

// --- in the page: what both measurements use --------------------------------
const helpers = () => {
  const L = (window.lab = {});
  const pen = document.createElement("canvas").getContext("2d", { willReadFrequently: true });
  const known = new Map();
  /** Any colour a browser can write, as r, g, b, alpha. */
  L.rgba = (s) => { if (!known.has(s)) { pen.clearRect(0, 0, 1, 1); pen.fillStyle = s; pen.fillRect(0, 0, 1, 1); const [r, g, b, a] = pen.getImageData(0, 0, 1, 1).data; known.set(s, [r, g, b, a / 255]); } return known.get(s); };
  L.lum = (r, g, b) => { const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4); return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b); };
  L.ratio = (a, b) => (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
  L.name = (el) => { const all = el.closest("button, a, label, [aria-label]") ?? el; return (el.innerText || el.placeholder || `icon: ${all.getAttribute("aria-label") || all.innerText || all.getAttribute("class")}`).trim().replace(/\s+/g, " ").slice(0, 44); };
  L.need = (cs) => { const size = parseFloat(cs.fontSize); return size >= 24 || (size >= 18.6 && +cs.fontWeight >= 700) ? 3 : 4.5; };

  /* ---- glass ----
   * Two rounds, because two kinds of thing pass under words: what the bars, a menu or a sheet float over,
   * and pictures marked data-behind. A round is { under: what will be painted, words: what lies over it }. */
  const blurred = (el, which) => { const cs = getComputedStyle(el, which), f = cs.backdropFilter || cs.webkitBackdropFilter; return !!f && f !== "none" && cs.content !== "none"; };
  const opaque = (el) => { const cs = getComputedStyle(el); return +cs.opacity === 1 && L.rgba(cs.backgroundColor)[3] === 1; };
  /** The glass these words lie on, if it is glass and nothing solid is between. */
  const pane = (el) => { for (let n = el; n && n.id !== "phone"; n = n.parentElement) { if (opaque(n)) return null; if (blurred(n) || blurred(n, "::before") || blurred(n, "::after")) return n; } return null; };
  /** A solid tone between the words and what lies under them? Whatever holds both is behind both. */
  const solid = (el, under) => {
    const between = [];
    for (let n = el; n && !n.contains(under); n = n.parentElement) between.unshift(n);
    let through = 1;
    return between.some((n) => { const cs = getComputedStyle(n); through *= +cs.opacity; return through === 1 && L.rgba(cs.backgroundColor)[3] === 1; });
  };
  /** Does the pane lie over something, with no solid tone between? */
  const over = (g) => {
    const box = g.getBoundingClientRect();
    return [...g.closest("#phone > *").querySelectorAll("*")].some((n) => !g.contains(n) && !n.contains(g) && meet(n.getBoundingClientRect(), box)
      && (n.matches("img, video, canvas, svg") || L.rgba(getComputedStyle(n).backgroundColor)[3] > 0 || [...n.childNodes].some((x) => x.nodeType === 3 && x.textContent.trim())) && !solid(g, n));
  };
  /** What of it can be seen, cut by everything it lies in. */
  const seen = (el, r) => {
    let { left, top, right, bottom } = r;
    for (let n = el; n && n.id !== "stage"; n = n.parentElement) { if (n !== el && getComputedStyle(n).overflow === "visible") continue; const b = n.getBoundingClientRect(); left = Math.max(left, b.left); top = Math.max(top, b.top); right = Math.min(right, b.right); bottom = Math.min(bottom, b.bottom); }
    return right - left > 1 && bottom - top > 1 ? { left, top, right, bottom } : null;
  };
  const meet = (a, b) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom;
  L.rounds = () => {
    const host = document.getElementById("phone");
    const menu = host.querySelector(":scope > .menu-layer"), front = menu ?? host.querySelector(":scope > .overlay");
    const pages = [...host.querySelectorAll(":scope > .page, :scope > .tabbar")];
    const rounds = [
      front ? [...pages, menu && host.querySelector(":scope > .overlay")] : [host.querySelector(":scope > .page:not(.leaving) > .body")],
      [...host.querySelectorAll("[data-behind]")],
    ].map((under) => ({ under: under.filter(Boolean), words: [] }));
    const unknown = new Set();
    for (const el of host.querySelectorAll("*")) {
      if (front && el.closest(".page, .tabbar") || el.closest("[disabled], [aria-disabled=true], .leaving, .away")) continue;
      const icon = el.matches("svg.icon"), field = el.matches("textarea, input:not([type=checkbox], [type=radio], [type=range], [type=hidden], [type=file])");
      const own = [...el.childNodes].filter((n) => n.nodeType === 3 && n.textContent.trim());
      if (!own.length && !icon && !field || el.closest(icon ? "[aria-hidden=true]:not(svg)" : "[aria-hidden=true]")) continue;
      const cs = getComputedStyle(el);
      if (cs.visibility === "hidden" || cs.clipPath !== "none") continue;
      let boxes = [el.getBoundingClientRect()];
      if (own.length) { const range = document.createRange(); boxes = own.flatMap((n) => { range.selectNodeContents(n); return [...range.getClientRects()]; }); }
      boxes = boxes.map((r) => seen(el, r)).filter(Boolean);
      if (!boxes.length) continue;
      let faded = 1; for (let n = el; n && n !== host; n = n.parentElement) faded *= +getComputedStyle(n).opacity;
      if (faded < 0.05) continue;
      let known = false;
      for (const round of rounds) {
        const on = round.under.find((u) => !u.contains(el) && !el.contains(u) && boxes.some((r) => meet(r, u.getBoundingClientRect())) && !solid(el, u));
        if (on) known = !!round.words.push({ el, boxes, color: field && !el.value && el.placeholder ? getComputedStyle(el, "::placeholder").color : cs.color, faded, need: icon ? 3 : L.need(cs), name: L.name(el) });
      }
      // Glass over something nobody named cannot be measured, and must not look as if it had been.
      const g = known ? null : pane(el);
      if (g && !unknown.has(g) && over(g)) unknown.add(g);
    }
    return { rounds, unknown };
  };
  /** Paints what lies under a round in one tone and takes the words away, or puts all of it back. */
  L.paint = (at, tone) => {
    const host = document.getElementById("phone");
    if (at === null) { for (const u of host.querySelectorAll("[data-slab]")) { u.removeAttribute("data-slab"); u.style.removeProperty("background"); } host.removeAttribute("data-bare"); return; }
    for (const u of L.now.rounds[at].under) { u.setAttribute("data-slab", ""); u.style.setProperty("background", tone, "important"); }
    host.setAttribute("data-bare", "");
  };
  /** The page as a finger would have it: moved by so much, with more below than any sample has.
   *  Not under a sheet, where it stands still, nor under a menu, which would close. */
  L.scroll = (y) => { if (document.querySelector("#phone > :is(.overlay, .menu-layer)")) return; const body = document.querySelector("#phone > .page:not(.leaving) > .body"); if (body && ["auto", "scroll"].includes(getComputedStyle(body).overflowY)) body.scrollTop = y; };
  L.read = async (png, at) => {
    const img = new Image(); img.src = `data:image/png;base64,${png}`; await img.decode();
    const c = document.createElement("canvas"); c.width = img.width; c.height = img.height;
    const g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(img, 0, 0);
    const k = img.width / innerWidth;
    return L.now.rounds[at].words.map((w) => {
      const [r, gr, b, a] = L.rgba(w.color), m = a * w.faded, all = [], grounds = [];
      for (const box of w.boxes) {
        const x = Math.max(0, Math.round(box.left * k)), y = Math.max(0, Math.round(box.top * k));
        const wide = Math.min(img.width - x, Math.round((box.right - box.left) * k)), high = Math.min(img.height - y, Math.round((box.bottom - box.top) * k));
        if (wide < 1 || high < 1) continue;
        const d = g.getImageData(x, y, wide, high).data;
        for (let i = 0; i < d.length; i += 4 * 3) { const p = [d[i], d[i + 1], d[i + 2]], ground = L.lum(...p); grounds.push(ground); all.push(L.ratio(L.lum(...[r, gr, b].map((v, j) => v * m + p[j] * (1 - m))), ground)); }
      }
      if (!all.length) return null;
      all.sort((p, q) => p - q); grounds.sort((p, q) => p - q);
      return { ratio: all[Math.floor(all.length * 0.05)], ground: grounds[grounds.length >> 1], ink: L.lum(r, gr, b), need: w.need, name: w.name }; // a twentieth may be an edge or a line
    });
  };
};
/** Only in the tab that measures glass: nothing on its way, room to scroll, and how the words are taken off. */
const BARE = `#phone *, #phone *::before, #phone *::after { transition: none !important; animation: none !important; caret-color: transparent !important; }
#phone > .page > .body::after { content: '' !important; display: block !important; flex: none !important; height: 3000px !important; }
#phone[data-bare] * { -webkit-text-fill-color: transparent !important; text-decoration-color: transparent !important; }
#phone[data-bare] ::placeholder { opacity: 0 !important; }
#phone[data-bare] :is(svg.icon, .badge), [data-slab] *, [data-slab]:not([data-behind])::before, [data-slab]:not([data-behind])::after { visibility: hidden !important; }`;

const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium" });
const url = `file://${join(app, dev)}?bare`;
const prefer = args.includes("--prefer") ? args[args.indexOf("--prefer") + 1] : "";
const wish = { motion: ["prefers-reduced-motion", "reduce"], transparency: ["prefers-reduced-transparency", "reduce"], contrast: ["prefers-contrast", "more"] }[prefer];
if (prefer && !wish) throw new Error("--prefer motion, transparency or contrast");
const open = async (deviceScaleFactor) => {
  const tab = await browser.newPage({ viewport: { width: 360, height: 780 }, deviceScaleFactor });
  if (wish) await (await tab.context().newCDPSession(tab)).send("Emulation.setEmulatedMedia", { features: [{ name: wish[0], value: wish[1] }] });
  await tab.addInitScript(helpers);
  return tab;
};
const show = async (tab, s, st, c) => {
  await tab.setViewportSize({ width: c.w, height: c.w === 320 ? 568 : 780 });
  await tab.evaluate(({ id, st, c }) => { window.Sakina.state.stacks = {}; location.hash = `${id}?state=${st}&lang=${c.lang}&theme=${c.theme}&platform=${c.platform}${c.colors ? `&colors=${c.colors}` : ""}`; window.Sakina.boot(); }, { id: s.id, st, c });
  await tab.waitForTimeout(60);
  await tab.evaluate(() => document.fonts.ready);
};
const page = await open(1.5);
let errs = [];
page.on("pageerror", (e) => errs.push(e.message)); page.on("console", (m) => m.type() === "error" && errs.push(m.text()));
await page.goto(url);
if (errs.length) { errs.forEach((e) => add("load", "script error", e)); }
const list = (await page.evaluate(() => [...window.Sakina.screens.values()].map((s) => ({ id: s.id, dept: s.dept, states: s.states }))))
  .filter((s) => what === "all" || s.id === what || s.id.startsWith(`${what}/`) || s.dept === what);
if (!list.length) add(what, "nothing found", "no screen has this id or department");

const measure = () => {
  const host = document.getElementById("phone"), out = [];
  const say = (kind, el, detail) => out.push({ kind, detail: `${detail} | ${(el.innerText || el.getAttribute("aria-label") || el.className || el.tagName).toString().trim().slice(0, 44)}` });
  const { lum, rgba } = window.lab, { rounds, unknown } = window.lab.rounds(), floating = new Set(rounds.flatMap((r) => r.words.map((w) => w.el)));
  for (const el of unknown) say("glass not measured", el, "mark what passes under it data-behind, or make it solid");
  const ground = (el) => { const stack = []; for (let n = el; n; n = n.parentElement) { const c = rgba(getComputedStyle(n).backgroundColor); if (c[3] > 0) { stack.push(c); if (c[3] >= 1) break; } } let b = [255, 255, 255]; for (const c of stack.reverse()) b = b.map((v, i) => v * (1 - c[3]) + c[i] * c[3]); return b; };
  const W = host.clientWidth;
  if (host.scrollWidth > W + 1) say("sideways overflow", host, `${host.scrollWidth}px in ${W}px`);
  const scope = host.querySelector(":scope > .overlay") ?? host.querySelector(":scope > .page") ?? host;
  const areas = [scope, host.querySelector(".tabbar")].filter(Boolean);
  for (const area of areas) for (const el of area.querySelectorAll("*")) {
    const cs = getComputedStyle(el), r = el.getBoundingClientRect();
    if (!r.width || !r.height || cs.visibility === "hidden" || +cs.opacity === 0 || el.closest("svg") && el.tagName !== "svg") continue;
    if (el.tagName !== "svg" && r.right > W + 1 && !el.closest("[data-scroll-x]")) say("off the right edge", el, `${Math.round(r.right - W)}px`);
    const own = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
    if (own && !el.closest("[aria-hidden=true]")) {
      const ell = cs.textOverflow === "ellipsis" || cs.webkitLineClamp !== "none";
      if (!ell && cs.overflow !== "visible" && (el.scrollWidth > el.clientWidth + 1 || el.scrollHeight > el.clientHeight + 2)) say("text cut off", el, `${el.scrollWidth}x${el.scrollHeight} in ${el.clientWidth}x${el.clientHeight}`);
      if (ell && el.scrollWidth > el.clientWidth + 1 && el.closest("button,[role=button],.tabbar,h1")) say("label ellipsised", el, "a control or title may not be cut");
      if (!el.closest("[disabled],[aria-disabled=true]")) {
        const c = rgba(cs.color), g = ground(el), f = c.slice(0, 3).map((v, i) => v * c[3] + g[i] * (1 - c[3]));
        const a = lum(...f), b = lum(...g), ratio = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
        const size = parseFloat(cs.fontSize), need = size >= 24 || (size >= 18.6 && +cs.fontWeight >= 700) ? 3 : 4.5;
        if (ratio < need && !floating.has(el)) say("contrast", el, `${ratio.toFixed(2)}:1, needs ${need}`);
        if (size < 12) say("tiny text", el, `${size}px`);
      }
    }
    if (el.matches("button,a,input,textarea,select,[role=button],[role=switch],[role=radio],[data-go],[data-back],[data-close],[data-tab]")) {
      const hit = el.closest("label") ?? el, h = hit.getBoundingClientRect();
      if (!el.matches("input[type=hidden]") && (h.height < 44 || h.width < 44) && !el.closest("[data-inline]")) say("tap target", el, `${Math.round(h.width)}x${Math.round(h.height)}`);
      if (el.matches("button,a,[role=button]") && !(el.innerText?.trim() || el.getAttribute("aria-label"))) say("no name for a screen reader", el, el.outerHTML.slice(0, 60));
      if (el.matches("button,[role=button],[role=switch]") && !el.matches("[data-go],[data-back],[data-close],[data-tab],[data-set],[data-act],[disabled],[aria-disabled=true],[type=submit]")) say("dead control", el, "does nothing; wire it or remove it");
    }
  }
  return { problems: out, glass: floating.size > 0 };
};

mkdirSync(out, { recursive: true });
const everyone = full
  ? ["night", "day"].flatMap((theme) => ["ru", "tg", "en"].flatMap((lang) => [320, 360, 430].map((w) => ({ theme, lang, w, platform: w === 430 ? "ios" : "android" }))))
  : [{ theme: "night", lang: "ru", w: 360, platform: "android" }, { theme: "day", lang: "tg", w: 360, platform: "ios" }, { theme: "day", lang: "tg", w: 320, platform: "android" }];
// One platform alone, dark and light, on its usual phone and its narrowest.
const [usual, narrow] = only === "ios" ? [393, 375] : [360, 320];
const combos = only
  ? [{ theme: "night", lang: "ru", w: usual }, { theme: "day", lang: "tg", w: usual }, { theme: "day", lang: "tg", w: narrow }].map((c) => ({ ...c, platform: only }))
  : everyone;

// Words on glass are read in tabs of their own, beside the others: it takes scrolling and painting, and
// the pictures must not show either.
const glassy = [], onGlass = { n: 0, words: null, big: null };
let walking = true;
const readGlass = async () => {
  let tab = null;
  for (;;) {
    const job = glassy.shift();
    if (!job) { if (!walking) break; await new Promise((r) => setTimeout(r, 30)); continue; }
    if (!tab) { tab = await open(1); await tab.goto(url); await tab.addStyleTag({ content: BARE }); }
    const { s, st, c, where } = job;
    await show(tab, s, st, c);
    let before = "";
    for (const y of [12, 400]) { // a little: the bars as they stand. Far: as they are while somebody reads
      await tab.evaluate((y) => window.lab.scroll(y), y);
      await tab.waitForTimeout(40);
      const { now, many } = await tab.evaluate(() => { const { rounds } = (window.lab.now = window.lab.rounds()); return { many: rounds.map((r) => r.words.length), now: JSON.stringify([{ ...document.getElementById("phone").dataset }, rounds[0].words.map((w) => [w.name, w.color, w.faded, w.boxes])]) }; });
      if (now === before || (before && !many[0])) break;
      const rounds = before ? [0] : [0, 1]; // a marked picture does not scroll under its words
      before = now;
      for (const at of rounds.filter((at) => many[at])) {
        const said = [];
        for (const tone of ["white", "black"]) {
          await tab.evaluate(([at, tone]) => window.lab.paint(at, tone), [at, tone]);
          said.push(await tab.evaluate(([png, at]) => window.lab.read(png, at), [(await tab.screenshot()).toString("base64"), at]));
        }
        await tab.evaluate(() => window.lab.paint(null));
        said[0].forEach((light, i) => {
          const dark = said[1][i];
          if (!light || !dark) return;
          // Words darker than their glass over white and lighter than it over black: some tone between hides them.
          const lost = light.ground > light.ink && dark.ground < light.ink;
          const [low, tone] = lost ? [1, "a tone between white and black"] : light.ratio < dark.ratio ? [light.ratio, "white"] : [dark.ratio, "black"];
          onGlass.n += 1;
          const kind = light.need === 3 ? "big" : "words";
          if (!onGlass[kind] || low < onGlass[kind].low) onGlass[kind] = { low, tone, text: `${s.id}?${st} ${c.theme}, ${light.name}` };
          if (low < light.need) add(where, "contrast on glass", `${low.toFixed(2)}:1 over ${tone}, needs ${light.need} | ${light.name}`);
        });
      }
    }
  }
  await tab?.close();
};
const shots = { night: [], day: [] };
const lookAtAll = async () => { for (const s of list) for (const st of s.states) for (const c of combos.map((x) => ({ ...x, colors }))) {
  errs = [];
  await show(page, s, st, c);
  const where = `${s.id}?${st} ${c.lang}/${c.theme}/${c.w}`;
  errs.forEach((e) => add(where, "script error", e));
  const { problems: found, glass } = await page.evaluate(measure);
  for (const p of found) add(where, p.kind, p.detail);
  if (glass) glassy.push({ s, st, c, where });
  if (!quick && (full || c.w === usual)) {
    const f = join(out, `${s.id.replace("/", "-")}.${st}.${c.theme}.${c.lang}${full ? `.${c.w}` : ""}.png`);
    await page.screenshot({ path: f }); shots[c.theme].push(f);
  }
} };
await Promise.all([lookAtAll().finally(() => { walking = false; }), readGlass(), readGlass(), readGlass()]);
for (const m of await page.evaluate(() => [...window.Sakina.missing])) add("strings", "missing", m);
// Anything the screens link to has to exist.
const links = await page.evaluate(() => { const S = window.Sakina, bad = new Set(); for (const s of S.screens.values()) for (const st of s.states) { let h = ""; try { h = s.render({ t: S.t, esc: S.esc, lang: "ru", theme: "night", platform: "android", state: st, params: {}, world: S.world, kit: S.kit }); } catch (e) { bad.add(`${s.id}?${st} throws without params: ${e.message}`); } for (const m of String(h).matchAll(/data-go="([^"?]+)/g)) if (!S.screens.has(m[1])) bad.add(`${s.id} -> ${m[1]}`); } return [...bad]; });
await browser.close();

// Thirty pictures to a sheet: past that ImageMagick runs out of memory, and a
// person cannot see anything in it either. One sheet keeps the plain name.
const PER_SHEET = 30, sheets = [];
if (!quick) for (const theme of ["night", "day"]) for (let i = 0; i < shots[theme].length; i += PER_SHEET) {
  const name = `sheet-${theme}${shots[theme].length > PER_SHEET ? `-${String(i / PER_SHEET + 1).padStart(2, "0")}` : ""}.png`;
  try { execFileSync("montage", [...shots[theme].slice(i, i + PER_SHEET), "-tile", "6x", "-geometry", "300x+10+10", "-background", "#8a8f98", join(out, name)], { stdio: "pipe" }); sheets.push(name); }
  catch (e) { console.log(`no contact sheet ${name}:`, String(e.stderr || e.message).split("\n")[0]); }
}
const seen = new Map();
for (const p of problems) { const k = `${p.where.split(" ")[0]}|${p.kind}|${p.detail}`; seen.has(k) ? seen.get(k).n++ : seen.set(k, { ...p, n: 1 }); }
console.log(`\n${list.length} screens, ${list.reduce((n, s) => n + s.states.length, 0)} states, ${combos.length} combinations each`);
if (!quick) console.log(`pictures: ${relative(root, out)}  (start with ${sheets.length > 4 ? "sheet-night-*.png and sheet-day-*.png" : sheets.join(", ")})`);
if (onGlass.n) console.log(`on glass, over white and over black: ${onGlass.n} words and icons\n${[["words", 4.5], ["big", 3]].filter(([k]) => onGlass[k]).map(([k, need]) => `  lowest ${k === "big" ? "icon or big word" : "word"} ${onGlass[k].low.toFixed(2)}:1 (needs ${need}) over ${onGlass[k].tone}: ${onGlass[k].text}`).join("\n")}`);
if (links.length) console.log(`\nlinks to screens that do not exist yet (fine until every department is in):\n  ${links.join("\n  ")}`);
const uniq = [...seen.values()];
console.log(uniq.length ? `\n${uniq.length} problem(s):` : "\nNo problems found.");
for (const p of uniq.slice(0, 80)) console.log(`  [${p.kind}] ${p.where}  ${p.detail}${p.n > 1 ? `  (x${p.n})` : ""}`);
if (uniq.length > 80) console.log(`  … ${uniq.length - 80} more`);
process.exit(uniq.length ? 1 : 0);
