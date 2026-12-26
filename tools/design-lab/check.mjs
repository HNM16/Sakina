#!/usr/bin/env node
/**
 * Photographs every screen and measures what a person would notice.
 *
 *   node tools/design-lab/check.mjs conversations            one department
 *   node tools/design-lab/check.mjs conversations/chat       one screen
 *   node tools/design-lab/check.mjs all --quick              measurements only, no pictures
 *   options: --out <dir>  --colors <palette>  --platform ios|android  --full (all languages x themes x widths)
 *
 * Fails on: script errors, words missing a language, text cut off, sideways
 * overflow, text under 4.5:1 (3:1 when large), tap targets under 44px,
 * dead controls, and any colour written outside kit/tokens.css.
 */
import { createRequire } from "node:module";
import { readFileSync, mkdirSync } from "node:fs";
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
const what = args.find((a) => !a.startsWith("--") && !["--out", "--colors", "--platform"].includes(args[args.indexOf(a) - 1])) ?? "all";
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
const RAW = /#[0-9a-fA-F]{3,8}\b(?![^<]*<\/title>)|\brgba?\(|\bhsla?\(|\boklch\(/g;
for (const f of [...walk(join(app, "screens"), ".js"), ...walk(join(app, "screens"), ".css")]) {
  const rel = relative(app, f);
  if (what !== "all" && !rel.startsWith(`screens/${what.split("/")[0]}/`)) continue;
  const src = readFileSync(f, "utf8").replace(/\/\*[\s\S]*?\*\/|(^|\s)\/\/[^\n]*/g, " ");
  const hits = [...src.matchAll(RAW)].map((m) => m[0]).filter((h) => !/^#[\w-]*$/.test(h) || /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(h));
  if (hits.length) add(rel, "raw colour", [...new Set(hits)].slice(0, 5).join(" "));
  if (/backdrop-filter|filter:\s*blur|(linear|radial|conic)-gradient/.test(src)) add(rel, "effect", "blur or gradient; see DIRECTION.md");
  const px = [...src.matchAll(/font-size:\s*([\d.]+)px/g)].map((m) => m[1]);
  if (px.length) add(rel, "raw type size", `${[...new Set(px)].join(", ")}px; use the type classes`);
}

const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium" });
const page = await browser.newPage({ viewport: { width: 360, height: 780 }, deviceScaleFactor: 1.5 });
let errs = [];
page.on("pageerror", (e) => errs.push(e.message)); page.on("console", (m) => m.type() === "error" && errs.push(m.text()));
const url = `file://${join(app, dev)}?bare`;
await page.goto(url);
if (errs.length) { errs.forEach((e) => add("load", "script error", e)); }
const list = (await page.evaluate(() => [...window.Sakina.screens.values()].map((s) => ({ id: s.id, dept: s.dept, states: s.states }))))
  .filter((s) => what === "all" || s.id === what || s.id.startsWith(`${what}/`) || s.dept === what);
if (!list.length) add(what, "nothing found", "no screen has this id or department");

const measure = () => {
  const host = document.getElementById("phone"), out = [];
  const say = (kind, el, detail) => out.push({ kind, detail: `${detail} | ${(el.innerText || el.getAttribute("aria-label") || el.className || el.tagName).toString().trim().slice(0, 44)}` });
  const lum = (r, g, b) => { const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4); return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b); };
  const rgba = (s) => { const m = s.match(/[\d.]+/g)?.map(Number) ?? [0, 0, 0, 0]; return s.startsWith("color(srgb") ? [m[0] * 255, m[1] * 255, m[2] * 255, m[3] ?? 1] : [m[0], m[1], m[2], m[3] ?? 1]; };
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
        if (ratio < need) say("contrast", el, `${ratio.toFixed(2)}:1, needs ${need}`);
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
  return out;
};

mkdirSync(out, { recursive: true });
const everyone = full
  ? ["night", "day"].flatMap((theme) => ["ru", "tg", "en"].flatMap((lang) => [320, 360, 430].map((w) => ({ theme, lang, w, platform: w === 430 ? "ios" : "android" }))))
  : [{ theme: "night", lang: "ru", w: 360, platform: "android" }, { theme: "day", lang: "tg", w: 360, platform: "ios" }, { theme: "day", lang: "tg", w: 320, platform: "android" }];
// One platform alone, dark and light, on its usual phone and its narrowest.
const only = args.includes("--platform") ? args[args.indexOf("--platform") + 1] : "";
const [usual, narrow] = only === "ios" ? [393, 375] : [360, 320];
const combos = only
  ? [{ theme: "night", lang: "ru", w: usual }, { theme: "day", lang: "tg", w: usual }, { theme: "day", lang: "tg", w: narrow }].map((c) => ({ ...c, platform: only }))
  : everyone;
const shots = { night: [], day: [] };
for (const s of list) for (const st of s.states) for (const c of combos.map((x) => ({ ...x, colors }))) {
  errs = [];
  await page.setViewportSize({ width: c.w, height: c.w === 320 ? 568 : 780 });
  await page.evaluate(({ id, st, c }) => { window.Sakina.state.stacks = {}; location.hash = `${id}?state=${st}&lang=${c.lang}&theme=${c.theme}&platform=${c.platform}${c.colors ? `&colors=${c.colors}` : ""}`; window.Sakina.boot(); }, { id: s.id, st, c });
  await page.waitForTimeout(60);
  await page.evaluate(() => document.fonts.ready);
  const where = `${s.id}?${st} ${c.lang}/${c.theme}/${c.w}`;
  errs.forEach((e) => add(where, "script error", e));
  for (const p of await page.evaluate(measure)) add(where, p.kind, p.detail);
  if (!quick && (full || c.w === usual)) {
    const f = join(out, `${s.id.replace("/", "-")}.${st}.${c.theme}.${c.lang}${full ? `.${c.w}` : ""}.png`);
    await page.screenshot({ path: f }); shots[c.theme].push(f);
  }
}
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
if (links.length) console.log(`\nlinks to screens that do not exist yet (fine until every department is in):\n  ${links.join("\n  ")}`);
const uniq = [...seen.values()];
console.log(uniq.length ? `\n${uniq.length} problem(s):` : "\nNo problems found.");
for (const p of uniq.slice(0, 80)) console.log(`  [${p.kind}] ${p.where}  ${p.detail}${p.n > 1 ? `  (x${p.n})` : ""}`);
if (uniq.length > 80) console.log(`  … ${uniq.length - 80} more`);
process.exit(uniq.length ? 1 : 0);
