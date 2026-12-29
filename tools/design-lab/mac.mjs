#!/usr/bin/env node
/**
 * The Mac design: puts it together, photographs it, and measures it.
 *
 *   node tools/design-lab/mac.mjs                      one file for the owner: docs/design/sakina-mac.html
 *   node tools/design-lab/mac.mjs list                 every scene, and who made it
 *   node tools/design-lab/mac.mjs check all            every scene, pictures and measurements
 *   node tools/design-lab/mac.mjs check message-menu,search --out .design-shots/mine
 *   node tools/design-lab/mac.mjs check all --grid     every colour set and every glass, night and day; the
 *                                                      three preferences; text 1.5; the languages (no pictures)
 *   node tools/design-lab/mac.mjs check all --use      real use: Tab through each scene, a ring of 3:1 at
 *                                                      every stop, every enabled menu item pressed once
 *   --shard 1/2 takes every second scene, so that two can run side by side
 *   options: --quick (no pictures)  --colors <set>  --glass clear|regular|tinted|solid
 *            --theme night|day  --lang ru|tg|en  --size 1280x800  --ts 1.5 (text size)
 *            --with <file.js> (one more script)
 *            --prefer motion|transparency|contrast   as if the Mac asked for less of it, or more contrast
 *
 * It fails on: script errors, words missing a language, text cut off or under 4.5:1 (on glass this is
 * measured on the picture, over a white and over a black screen), text under 11px, targets under
 * 20px, controls that do nothing, a command that is not in the menu bar or shares its keys with
 * another, and any colour written in docs/design/mac.
 *
 * Files are the directory listing of docs/design/mac: 0-base first, then each folder in order.
 * What the phone has is loaded from docs/design/app, never copied.
 */
import { createRequire } from "node:module";
import { existsSync, mkdirSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { execFileSync } from "node:child_process";
import { walk } from "./build.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const app = join(root, "docs/design/app"), mac = join(root, "docs/design/mac");
const args = process.argv.slice(2);
const opt = (name, or) => (args.includes(`--${name}`) ? args[args.indexOf(`--${name}`) + 1] : or);
const CSS = ["kit/fonts.css", "kit/tokens.css", "kit/palettes.css", "kit/kit.css"];
const JS = ["kit/runtime.js", "icons", "kit/kit.js", "data/world.js",
  "screens/conversations/0-shared.js", "screens/conversations/0-words.js", "screens/conversations/b-words.js",
  "screens/people/0-base.js", "screens/people/0-qr.js", "screens/people/0-words.js", "screens/people/b-words.js",
  "screens/you/a-0-words.js", "screens/you/b-0-words.js", "screens/arrival/a-words.js", "screens/arrival/b-words.js"];

const own = (ext) => walk(mac, ext).sort((a, b) => relative(mac, a).localeCompare(relative(mac, b), "en"));
const icons = (texts) => {
  const all = {};
  for (const f of walk(join(app, "icons"), ".svg")) all[f.split("/").pop().replace(".svg", "")] = readFileSync(f, "utf8").match(/<path[^>]*d="([^"]+)"/)?.[1] ?? "";
  const used = Object.entries(all).filter(([k]) => !texts || texts.includes(k.replace("-fill", "")));
  return `window.Sakina.icons=${JSON.stringify(Object.fromEntries(used))};`;
};

/** single: everything inside one file. Otherwise links, so an error names its file. */
export function page({ single = false, more = [] } = {}) {
  const css = [...CSS.map((f) => join(app, f)), ...own(".css")];
  const js = [...JS.map((f) => (f === "icons" ? f : join(app, f))), ...own(".js"), ...more];
  const text = single ? js.filter((f) => f !== "icons").map((f) => readFileSync(f, "utf8")).join("\n") : null;
  const style = (f) => (single
    ? `<style>${readFileSync(f, "utf8").replace(/url\('([^']+\.ttf)'\)/g, (_, u) => `url(data:font/ttf;base64,${readFileSync(join(dirname(f), u)).toString("base64")})`)}</style>`
    : `<link rel="stylesheet" href="${relative(mac, f)}">`);
  const script = (f) => (f === "icons" ? `<script>${icons(text)}</script>` : single
    ? `<script>${readFileSync(f, "utf8").replaceAll("</script>", "<\\/script>")}</script>`
    : `<script src="${relative(mac, f)}"></script>`);
  return readFileSync(join(mac, "index.html"), "utf8")
    .replace("<!--CSS-->", () => css.map(style).join("\n")).replace("<!--JS-->", () => js.map(script).join("\n"));
}

const measure = (scene) => {
  const host = document.getElementById("phone"), out = [];
  const name = (el) => (el.innerText || el.getAttribute("aria-label") || el.className || el.tagName).toString().trim().replace(/\s+/g, " ").slice(0, 48);
  const say = (kind, el, detail) => out.push({ kind, detail: `${detail} | ${name(el)}` });
  const shown = (el) => { const r = el.getBoundingClientRect(), cs = getComputedStyle(el); return r.width > 0 && r.height > 0 && cs.visibility !== "hidden" && +cs.opacity !== 0; };
  /** What of it can be seen: cut by everything it lies in. */
  const seen = (el) => { let { left, top, right, bottom } = el.getBoundingClientRect(); for (let n = el.parentElement; n && n !== host.parentElement; n = n.parentElement) { if (getComputedStyle(n).overflow === "visible") continue; const b = n.getBoundingClientRect(); left = Math.max(left, b.left); top = Math.max(top, b.top); right = Math.min(right, b.right); bottom = Math.min(bottom, b.bottom); } return right - left > 2 && bottom - top > 2 ? { left, top, right, bottom } : null; };
  const texts = [];
  /** Where the words of an element are. A date's box is as wide as the thread; its word is not. */
  const wordsOf = (el, box) => {
    const range = document.createRange(), all = [];
    for (const n of el.childNodes) if (n.nodeType === 3 && n.textContent.trim()) { range.selectNodeContents(n); all.push(...range.getClientRects()); }
    const r = { left: Math.max(box.left, Math.min(...all.map((b) => b.left))), top: Math.max(box.top, Math.min(...all.map((b) => b.top))), right: Math.min(box.right, Math.max(...all.map((b) => b.right))), bottom: Math.min(box.bottom, Math.max(...all.map((b) => b.bottom))) };
    return r.right - r.left > 2 && r.bottom - r.top > 2 ? r : null;
  };
  // What floats over the page (a menu, a popover, a tooltip, a notice) covers the words it lies on,
  // even partly: those are not there to be read, and half of them would be measured against the float.
  const floats = [...host.querySelectorAll(".mac-menu, .mac-popover, .kb-tip, .kb-notice")].map((n) => ({ n, r: n.getBoundingClientRect() }));
  // A window in front covers the words of the windows behind it in the same way.
  const windows = [...host.querySelectorAll(".mac-window")].map((n) => ({ n, z: +n.style.zIndex || 0, r: n.getBoundingClientRect() }));
  const meets = (a, r) => a.left < r.right && a.right > r.left && a.top < r.bottom && a.bottom > r.top;
  const under = (el, a) => floats.some(({ n, r }) => !n.contains(el) && meets(a, r)) || windows.some(({ n, z, r }) => !n.contains(el) && z > (windows.find((w) => w.n.contains(el))?.z ?? Infinity) && meets(a, r));
  // A message goes under the chat's bar and under its field. What is measured is the part of its words
  // that is still in the open: the rest is behind blurred glass, and nobody reads it there.
  const bar = host.querySelector(".mac-toolbar")?.getBoundingClientRect(), foot = host.querySelector(".mac-compose .mac-glass")?.getBoundingClientRect();
  const inTheOpen = (el, a) => {
    if (!a || !el.closest(".mac-thread")) return a;
    const r = { ...a, top: Math.max(a.top, bar?.bottom ?? 0), bottom: Math.min(a.bottom, foot?.top ?? Infinity) };
    return r.bottom - r.top > 2 ? r : null;
  };
  for (const el of host.querySelectorAll("*")) {
    if (el.closest("svg") && el.tagName !== "svg" || !shown(el) || el.closest("[aria-hidden=true], .mac-bench")) continue;
    const cs = getComputedStyle(el), r = el.getBoundingClientRect();
    if ([...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim())) {
      const ell = cs.textOverflow === "ellipsis" || cs.webkitLineClamp !== "none";
      if (!ell && cs.overflow !== "visible" && !["auto", "scroll"].includes(cs.overflowY) && (el.scrollWidth > el.clientWidth + 1 || el.scrollHeight > el.clientHeight + 2)) say("text cut off", el, `${el.scrollWidth}x${el.scrollHeight} in ${el.clientWidth}x${el.clientHeight}`);
      if (ell && el.scrollWidth > el.clientWidth + 1 && el.closest("button, h1, h2, [role=tab]") && !el.closest("[data-may-cut]")) say("label ellipsised", el, "a control or title may not be cut");
      if (parseFloat(cs.fontSize) < 11) say("tiny text", el, cs.fontSize);
      const whole = !el.closest("[disabled], [aria-disabled=true]") && seen(el);
      const box = whole && inTheOpen(el, wordsOf(el, whole));
      const top = box && document.elementFromPoint((box.left + box.right) / 2, (box.top + box.bottom) / 2);
      const covered = box && ((!el.contains(top) && !top?.contains(el)) || under(el, box));
      if (box && !covered) { el.dataset.measured = texts.length; texts.push({ ...box, color: cs.color, glass: !!el.closest(".mac-glass"), size: parseFloat(cs.fontSize), weight: +cs.fontWeight, name: name(el) }); }
    }
    if (el.matches("button, a, input, textarea, select, [role=button]")) {
      const h = (el.closest("label") ?? el).getBoundingClientRect(), more = getComputedStyle(el, "::before");
      const wide = Math.max(h.width, more.content !== "none" ? parseFloat(more.width) || 0 : 0), high = Math.max(h.height, more.content !== "none" ? parseFloat(more.height) || 0 : 0);
      if (wide < 20 || high < 20) say("small target", el, `${Math.round(wide)}x${Math.round(high)}`);
      if (el.matches("button, a") && !(el.innerText?.trim() || el.getAttribute("aria-label"))) say("no name for a screen reader", el, el.outerHTML.slice(0, 60));
      if (el.dataset.do && !window.Sakina.mac.commands.has(el.dataset.do)) say("dead control", el, `no command "${el.dataset.do}"`);
      if (el.matches("[data-go], [data-back], [data-close], [data-tab], [data-set]")) say("phone's plumbing", el, "use data-do or data-act");
    }
  }
  for (const el of host.querySelectorAll(".mac-window *")) { const r = el.getBoundingClientRect(), win = el.closest(".mac-window").getBoundingClientRect(); if (r.width && r.right > win.right + 2 && !el.closest("svg, [data-scroll-x], [aria-hidden=true]") && getComputedStyle(el).position !== "absolute" && seen(el) === null && el.matches("button, input")) say("outside its window", el, `${Math.round(r.right - win.right)}px`); }
  return { problems: out, texts };
};

/** Words against what is really behind them: the same picture without the words. Reads PNG in the page. */
const contrast = async (view, texts, only) => {
  await view.addStyleTag({ content: "#phone.mac *, #phone.mac *::before, #phone.mac *::after { transition: none !important; }" }).catch(() => {});
  const style = await view.addStyleTag({ content: "[data-measured], [data-measured] * { color: transparent !important; } [data-measured] .icon { visibility: hidden; }" });
  const png = (await view.screenshot()).toString("base64");
  await style.evaluate((n) => n.remove());
  return view.evaluate(async ({ png, texts, only }) => {
    const img = new Image(); img.src = `data:image/png;base64,${png}`; await img.decode();
    const c = document.createElement("canvas"); c.width = img.width; c.height = img.height;
    const g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(img, 0, 0);
    const k = img.width / innerWidth, f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), lum = (r, gr, b) => 0.2126 * f(r) + 0.7152 * f(gr) + 0.0722 * f(b);
    const probe = document.createElement("canvas").getContext("2d", { willReadFrequently: true });
    const rgba = (s) => { probe.clearRect(0, 0, 1, 1); probe.fillStyle = s; probe.fillRect(0, 0, 1, 1); return probe.getImageData(0, 0, 1, 1).data; };
    const bad = [];
    for (const x of texts) {
      if (only && !x.glass) continue;
      // the middle of it: a badge or a capsule has nothing of its own in the corners
      const dx = (x.right - x.left) * 0.15, dy = (x.bottom - x.top) * 0.22;
      const w = Math.max(1, Math.round((x.right - x.left - 2 * dx) * k)), h = Math.max(1, Math.round((x.bottom - x.top - 2 * dy) * k));
      const d = g.getImageData(Math.round((x.left + dx) * k), Math.round((x.top + dy) * k), w, h).data, all = [];
      for (let i = 0; i < d.length; i += 4 * 7) all.push([d[i], d[i + 1], d[i + 2]]);
      const [r, gr, b, a] = rgba(x.color), need = x.size >= 24 || (x.size >= 18.6 && x.weight >= 700) ? 3 : 4.5;
      const ratios = all.map((p) => { const m = a / 255, A = lum(...[r, gr, b].map((v, i) => v * m + p[i] * (1 - m))), B = lum(...p); return (Math.max(A, B) + 0.05) / (Math.min(A, B) + 0.05); }).sort((p, q) => p - q);
      const low = ratios[Math.floor(ratios.length * 0.05)]; // a twentieth may be an edge or a line
      if (low < need) bad.push({ kind: "contrast", detail: `${low.toFixed(2)}:1, needs ${need} | ${x.name}` });
    }
    return bad;
  }, { png, texts, only });
};

/** The registry as the menu bar and the keyboard see it: every command in the bar once, named in
 *  three languages, and no two on the same keys (on a Mac, or with Ctrl elsewhere). */
const registry = async () => {
  const S = window.Sakina, M = S.mac, out = [];
  if (!M.bar || !M.keyboard) return out;
  const pause = () => new Promise((r) => setTimeout(r, 5));
  const taken = [new Map(), new Map()];
  for (const c of M.commands.values()) {
    if (!M.bar.MENUS.includes(M.bar.menuOf(c))) out.push(["command not in the menu bar", `${c.id}: menu "${c.menu}"`]);
    const key = typeof c.label === "function" ? c.label() : c.label;
    for (const l of ["ru", "tg", "en"]) if (!S.allStrings[key]?.[l]) out.push(["words", `${c.id}: label "${key}" has no ${l}`]);
    if (c.keys) [true, false].forEach((mac, i) => {
      const k = JSON.stringify(M.keyboard.wants(c.keys, mac));
      if (taken[i].has(k)) out.push(["same shortcut twice", `${taken[i].get(k)} and ${c.id}: ${c.keys}${mac ? "" : " (not on a Mac)"}`]);
      else taken[i].set(k, c.id);
    });
  }
  let inBar = 0;
  for (const menu of M.bar.MENUS) {
    M.bar.show(menu); await pause();
    inBar += document.querySelectorAll(".mac-menu .mac-menu-item").length;
    M.shut(); await pause();
  }
  if (inBar !== M.commands.size) out.push(["command not in the menu bar", `${inBar} lines in the bar for ${M.commands.size} commands`]);
  for (const lang of ["ru", "tg", "en"]) {
    M.set({ lang });
    const names = document.querySelector(".kb-names")?.getBoundingClientRect(), time = document.querySelector(".kb-time")?.getBoundingClientRect();
    if (!names || !time || names.right > time.left) out.push(["menu bar does not fit", lang]);
  }
  return out;
};

const COLORS = ["", "firuza", "anor", "zardolu", "lojvard"];
const GLASS = ["regular", "clear", "tinted", "solid"];
const WISH = { motion: ["prefers-reduced-motion", "reduce"], transparency: ["prefers-reduced-transparency", "reduce"], contrast: ["prefers-contrast", "more"] };
const STILL = "#phone.mac *, #phone.mac *::before, #phone.mac *::after { transition: none !important; }";
// the lightest and the darkest thing that could pass under the bars of the chat, switched by a class
const UNDER = `#phone.under-light .mac-thread::after, #phone.under-dark .mac-thread::after { content: ''; position: absolute; inset: 0; z-index: 5; }
  #phone.under-light .mac-thread::after { background: var(--on-viewer); } #phone.under-dark .mac-thread::after { background: var(--viewer); }`;

const emulate = async (view, prefer) => {
  if (WISH[prefer]) await (await view.context().newCDPSession(view)).send("Emulation.setEmulatedMedia", { features: [{ name: WISH[prefer][0], value: WISH[prefer][1] }] });
};

/** Every colour set and glass without loading the page again (they are only variables), then the
 *  preferences, large text and the languages. */
async function grid({ browser, dev, ids, list, W, H, add }) {
  const colors = args.includes("--colors") ? [opt("colors")] : COLORS;
  const glasses = args.includes("--glass") ? [opt("glass")] : GLASS;
  const RN = { theme: "night", lang: "ru" }, TD = { theme: "day", lang: "tg" };
  const one = [["", "regular"]];
  const passes = [
    { name: "colours and glass", looks: [RN, TD], combos: colors.flatMap((c) => glasses.map((g) => [c, g])) },
    { name: "Reduce Motion", prefer: "motion", looks: [RN, TD], combos: one },
    { name: "Reduce Transparency", prefer: "transparency", looks: [RN, TD], combos: one },
    { name: "Increase Contrast", prefer: "contrast", looks: [RN, TD], combos: one },
    { name: "text 1.5", ts: 1.5, looks: [RN, TD, { theme: "night", lang: "en" }], combos: one },
    { name: "languages", looks: [{ theme: "night", lang: "en" }, { theme: "day", lang: "en" }, { theme: "day", lang: "ru" }, { theme: "night", lang: "tg" }], combos: one },
  ].filter((p) => !args.includes("--pass") || p.name.toLowerCase().includes(opt("pass").toLowerCase()));
  const found = new Map(), done = [];
  const note = (by, scene, kind, detail, combo) => {
    // «2.31:1, needs 4.5 | words»: one line for each words, with the lowest number and where it was
    const ratio = kind === "contrast" ? parseFloat(detail) : null;
    const what = kind === "contrast" ? detail.slice(detail.indexOf("|") + 2) : detail;
    const k = `${scene}|${kind}|${what}`;
    const p = found.get(k) ?? { by, scene, kind, what, low: null, need: kind === "contrast" ? detail.match(/needs ([\d.]+)/)[1] : null, where: new Set() };
    if (ratio !== null) p.low = p.low === null ? ratio : Math.min(p.low, ratio);
    p.where.add(combo);
    found.set(k, p);
  };
  for (const pass of passes) {
    const view = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
    await emulate(view, pass.prefer);
    let errs = [];
    view.on("pageerror", (e) => errs.push(e.message));
    view.on("console", (m) => m.type() === "error" && errs.push(m.text()));
    const t0 = Date.now();
    let pictures = 0;
    for (const id of ids) for (const look of pass.looks) {
      const by = list.find((s) => s.id === id).by ?? "?";
      errs = [];
      await view.goto(`file://${dev}?${Math.random()}#${id}?bare&lang=${look.lang}&theme=${look.theme}&ts=${pass.ts ?? 1}`);
      await view.evaluate(() => document.fonts.ready);
      await view.waitForTimeout(260);
      await view.addStyleTag({ content: STILL + UNDER });
      await view.evaluate(() => { for (const a of document.getAnimations()) if (a.effect.getComputedTiming().iterations !== Infinity) try { a.finish(); } catch {} });
      for (const [colour, glass] of pass.combos) {
        const combo = `${look.lang}/${look.theme} ${colour || "black"} ${glass}${pass.prefer || pass.ts ? ` ${pass.name}` : ""}`;
        const set = (desk) => view.evaluate(({ colour, glass, desk }) => {
          const host = document.getElementById("phone");
          Object.assign(host.dataset, { colors: colour, glass, desk });
          host.classList.toggle("under-light", desk === "light");
          host.classList.toggle("under-dark", desk === "dark");
        }, { colour, glass, desk });
        await set("lake");
        const m = await view.evaluate(measure);
        for (const p of m.problems) note(by, id, p.kind, p.detail, combo);
        for (const p of await contrast(view, m.texts, false)) note(by, id, p.kind, p.detail, combo);
        pictures++;
        // nothing passes through a solid pane, so there the desktop makes no difference
        if (glass === "solid" || pass.prefer === "transparency" || pass.prefer === "contrast" || !m.texts.some((x) => x.glass)) continue;
        for (const desk of ["light", "dark"]) {
          await set(desk);
          const under = await view.evaluate(measure);
          for (const p of await contrast(view, under.texts, true)) note(by, id, p.kind, p.detail, `${combo} over ${desk}`);
          pictures++;
        }
      }
      for (const e of errs) note(by, id, "script error", e, `${look.lang}/${look.theme} ${pass.name}`);
    }
    for (const m of await view.evaluate(() => [...window.Sakina.missing])) note("words", "-", "missing", m, pass.name);
    await view.close();
    done.push(`${pass.name}: ${ids.length} scenes x ${pass.looks.length} looks x ${pass.combos.length} = ${pictures} pictures measured, ${Math.round((Date.now() - t0) / 1000)} s`);
    console.log(done.at(-1));
  }
  const all = [...found.values()];
  for (const p of all) add(p.scene, p.kind, p.what);
  console.log(all.length ? `\n${all.length} problem(s), by package:` : "\nNo problems found.");
  for (const by of [...new Set(all.map((p) => p.by))].sort()) {
    const mine = all.filter((p) => p.by === by).sort((a, b) => (a.low ?? 99) - (b.low ?? 99));
    console.log(`\n${by}: ${mine.length}`);
    for (const p of mine.slice(0, 60)) console.log(`  [${p.kind}] ${p.scene}  ${p.low !== null ? `${p.low.toFixed(2)}:1, needs ${p.need} | ` : ""}${p.what}  (${p.where.size}x, e.g. ${[...p.where][0]})`);
  }
  if (opt("out")) {
    mkdirSync(resolve(root, opt("out")), { recursive: true });
    writeFileSync(join(resolve(root, opt("out")), `grid${opt("shard", "").replace("/", "of")}.json`), JSON.stringify({ done, problems: all.map((p) => ({ ...p, where: [...p.where] })) }, null, 1));
  }
}

/** Where the keys are, and what there is to see of it. */
const stopNow = () => {
  const a = document.activeElement;
  // one that Tab cannot stop on was only handed the keys back, by a menu that Tab has just closed
  if (!a || a === document.body || a === document.documentElement || a.tabIndex < 0) return null;
  const pane = a.closest(".kb-notice") ? "notice" : a.closest(".mac-bench") ? "bench" : a.closest(".mac-menubar") ? "menubar"
    : a.closest(".mac-over") ? "over" : a.closest(".mac-sheet-layer") ? "sheet" : a.closest('.mac-window[data-window="main"]') ? a.closest("[data-part]")?.dataset.part ?? "window"
      : a.closest(".mac-window")?.dataset.window ?? "page";
  const name = (a.getAttribute("aria-label") || a.innerText || a.name || a.className || a.tagName).toString().trim().replace(/\s+/g, " ").slice(0, 48);
  const r = a.getBoundingClientRect();
  // the element, and what it lies in if that is hardly bigger: a field wears its ring on its box
  const rects = [r];
  for (let n = a.parentElement, i = 0; n && i < 3; n = n.parentElement, i++) { const b = n.getBoundingClientRect(); if (b.width <= r.width + 160 && b.height <= r.height + 40) rects.push(b); }
  const seen = r.width > 0 && r.height > 0 && r.bottom > 0 && r.right > 0 && r.top < innerHeight && r.left < innerWidth && getComputedStyle(a).visibility === "visible";
  const sig = [a.tagName, a.className, name, a.dataset.do, a.dataset.act, a.dataset.id, a.dataset.list, a.closest("[data-msg]")?.dataset.msg, pane, a.getAttribute("aria-selected"), [...document.querySelectorAll(a.tagName)].indexOf(a)].join("~");
  return { pane, name, sig, seen, rects: rects.map((b) => ({ x: b.left, y: b.top, w: b.width, h: b.height })) };
};

/** A ring is there if, round the edge of the thing, enough pixels differ by 3:1 between having the
 *  keys and not having them: a quarter of what a line two pixels wide would give. */
const ringOf = async (view, stop, W, H) => {
  const x = Math.max(0, Math.floor(Math.min(...stop.rects.map((r) => r.x)) - 8)), y = Math.max(0, Math.floor(Math.min(...stop.rects.map((r) => r.y)) - 8));
  const clip = { x, y, width: Math.min(W, Math.ceil(Math.max(...stop.rects.map((r) => r.x + r.w)) + 8)) - x, height: Math.min(H, Math.ceil(Math.max(...stop.rects.map((r) => r.y + r.h)) + 8)) - y };
  if (clip.width <= 0 || clip.height <= 0) return false;
  const shot = async () => (await view.screenshot({ clip })).toString("base64");
  const on = await shot();
  await view.evaluate(() => { window.__held = document.activeElement; window.__held.blur(); });
  const off = await shot();
  await view.evaluate(() => window.__held.isConnected && window.__held.focus({ preventScroll: true }));
  return view.evaluate(async ({ on, off, rects, clip }) => {
    const read = async (png) => { const img = new Image(); img.src = `data:image/png;base64,${png}`; await img.decode(); const c = document.createElement("canvas"); c.width = img.width; c.height = img.height; const g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(img, 0, 0); return g.getImageData(0, 0, img.width, img.height); };
    const [a, b] = [await read(on), await read(off)];
    const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), lum = (d, i) => 0.2126 * f(d[i]) + 0.7152 * f(d[i + 1]) + 0.0722 * f(d[i + 2]);
    return rects.some((r) => {
      let n = 0;
      for (let py = 0; py < a.height; py++) for (let px = 0; px < a.width; px++) {
        const X = px + clip.x + 0.5, Y = py + clip.y + 0.5;
        const near = X > r.x - 5 && X < r.x + r.w + 5 && Y > r.y - 5 && Y < r.y + r.h + 5;
        if (!near || (X > r.x + 4 && X < r.x + r.w - 4 && Y > r.y + 4 && Y < r.y + r.h - 4)) continue;
        const i = (py * a.width + px) * 4, A = lum(a.data, i), B = lum(b.data, i);
        if ((Math.max(A, B) + 0.05) / (Math.min(A, B) + 0.05) >= 3) n++;
      }
      return n >= r.w + r.h;
    });
  }, { on, off, rects: stop.rects, clip });
};

const ORDER = ["lead", "sidebar", "toolbar", "thread", "composer", "inspector"];
async function use({ view, dev, ids, W, H, add, errors }) {
  const looks = [{ theme: "night", lang: "ru" }, { theme: "day", lang: "tg" }].map((c) => ({ ...c, ...(opt("theme") && { theme: opt("theme") }), ...(opt("lang") && { lang: opt("lang") }) }))
    .filter((c, i, all) => all.findIndex((x) => x.theme === c.theme && x.lang === c.lang) === i);
  const proven = new Set(), pressed = new Map(), never = new Set();
  let stops = 0, rings = 0;
  const load = async (id, c) => {
    await view.goto(`file://${dev}?${Math.random()}#${id}?lang=${c.lang}&theme=${c.theme}&colors=${opt("colors", "")}&glass=${opt("glass", "regular")}&ts=${opt("ts", "1")}`);
    await view.evaluate(() => document.fonts.ready);
    await view.waitForTimeout(260);
    await view.addStyleTag({ content: `${STILL} #phone.mac *, #phone.mac *::before, #phone.mac *::after { animation: none !important; caret-color: transparent !important; }` });
  };
  for (const c of looks) for (const id of ids) {
    const where = `${id} ${c.lang}/${c.theme}`;
    errors.length = 0;
    await load(id, c);
    const visited = new Set(), panes = [];
    let empty = 0;
    for (let i = 0; i < 160 && empty < 3; i++) {
      await view.keyboard.press("Tab");
      const s = await view.evaluate(stopNow);
      if (!s) { empty++; continue; }
      if (visited.has(s.sig)) break;
      visited.add(s.sig);
      stops++;
      panes.push(s.pane);
      if (!s.seen) { add(where, "keys on something unseen", `${s.pane} | ${s.name}`); continue; }
      const key = `${c.theme}~${s.sig}`;
      if (proven.has(key)) continue;
      rings++;
      if (await ringOf(view, s, W, H)) proven.add(key); else add(where, "no ring of 3:1", `${s.pane} | ${s.name}`);
    }
    if (!visited.size) add(where, "nothing to reach with Tab", "");
    // corner, sidebar, bar, messages, field, details: one way round, from the first of them
    const main = panes.filter((p) => ORDER.includes(p)).map((p) => ORDER.indexOf(p));
    const at = main.findIndex((p, i) => p < (main[i - 1] ?? main.at(-1))); // where the walk wrapped
    const round = [...main.slice(Math.max(0, at)), ...main.slice(0, Math.max(0, at))];
    if (round.some((p, i) => p < round[i - 1])) add(where, "Tab out of order", round.filter((p, i) => p !== round[i - 1]).map((p) => ORDER[p]).join(" > "));
    errors.forEach((e) => add(where, "script error", e));

    // every line of the menu bar that can be done here and has not been done yet
    await load(id, c);
    const lines = await view.evaluate(async () => {
      const M = window.Sakina.mac, out = [], pause = () => new Promise((r) => setTimeout(r, 5));
      for (const menu of M.bar?.MENUS ?? []) {
        M.bar.show(menu); await pause();
        const of = M.bar.of(menu);
        document.querySelectorAll(".mac-menu .mac-menu-item").forEach((b, n) => out.push({ menu, n, id: of[n]?.id, on: b.getAttribute("aria-disabled") !== "true" }));
        M.shut(); await pause();
      }
      return out;
    });
    for (const line of lines) {
      if (!line.on) { never.add(line.id); continue; }
      if (pressed.has(line.id)) continue;
      pressed.set(line.id, id);
      errors.length = 0;
      await load(id, c);
      try {
        await view.click(`.kb-name[data-menu="${line.menu}"]`, { timeout: 3000 });
        await view.waitForTimeout(40);
        await view.locator(".mac-menu .mac-menu-item").nth(line.n).click({ timeout: 3000 });
        await view.waitForTimeout(350);
      } catch (e) { add(where, "menu item cannot be pressed", `${line.id} | ${String(e.message).split("\n")[0]}`); }
      errors.forEach((e) => add(where, "script error", `menu item ${line.id}: ${e}`));
    }
  }
  console.log(`Tab: ${stops} stops in ${ids.length} scenes and ${looks.length} looks, ${rings} rings measured`);
  console.log(`menu bar: ${pressed.size} commands pressed: ${[...pressed.keys()].join(" ")}`);
  const off = [...never].filter((x) => !pressed.has(x));
  if (off.length) console.log(`never enabled in these scenes, so not pressed: ${off.join(" ")}`);
}

async function run(command) {
  const require = createRequire(import.meta.url);
  let chromium;
  for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) { try { ({ chromium } = require(p)); break; } catch {} }
  const more = args.flatMap((a, i) => (a === "--with" ? [resolve(args[i + 1])] : []));
  const dev = join(mac, `dev-${process.pid}.html`);
  writeFileSync(dev, page({ more }));
  process.on("exit", () => { try { unlinkSync(dev); } catch {} });
  for (const s of ["SIGINT", "SIGTERM"]) process.on(s, () => process.exit(1));

  const problems = [], add = (where, kind, detail) => problems.push({ where, kind, detail });
  const wanted = args[1] && !args[1].startsWith("--") ? args[1] : "all";
  const RAW = /#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b|\brgba?\(|\bhsla?\(|\bokl(?:ch|ab)\(/g;
  for (const f of [...own(".js"), ...own(".css")]) {
    const src = readFileSync(f, "utf8").replace(/\/\*[\s\S]*?\*\/|(^|\s)\/\/[^\n]*/g, " "), rel = relative(root, f);
    const raw = [...new Set([...src.matchAll(RAW)].map((m) => m[0]))];
    if (raw.length) add(rel, "raw colour", raw.slice(0, 6).join(" "));
    if (/(linear|radial|conic)-gradient/.test(src)) add(rel, "effect", "gradient; see DIRECTION.md, Never");
    if (f.endsWith(".js") && /backdrop-filter/.test(src)) add(rel, "effect", "glass comes from the class mac-glass");
  }

  const browser = await chromium.launch({ executablePath: existsSync("/opt/pw-browsers/chromium") ? "/opt/pw-browsers/chromium" : undefined });
  const [W, H] = opt("size", "1280x800").split("x").map(Number);
  const view = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  await emulate(view, opt("prefer"));
  let errs = [];
  view.on("pageerror", (e) => errs.push(`${e.message} (${e.stack?.match(/mac\/[^\s)]+/)?.[0] ?? "?"})`));
  view.on("console", (m) => m.type() === "error" && errs.push(m.text()));
  await view.goto(`file://${dev}?`);
  errs.forEach((e) => add("load", "script error", e));
  const list = await view.evaluate(() => [...window.Sakina.mac.scenes.values()].map(({ id, by, why }) => ({ id, by, why })));
  if (command === "list") { for (const s of list) console.log(`${s.id.padEnd(24)} ${(s.by ?? "").padEnd(14)} ${s.why ?? ""}`); await browser.close(); return; }
  let ids = wanted === "all" ? list.map((s) => s.id) : wanted.split(",");
  for (const id of ids) if (!list.some((s) => s.id === id)) add(id, "nothing found", "no scene has this id");
  const [part, of] = opt("shard", "1/1").split("/").map(Number);
  ids = ids.filter((id, i) => i % of === part - 1);
  for (const [kind, detail] of await view.evaluate(registry)) add("commands", kind, detail);
  if (args.includes("--grid") || args.includes("--use")) {
    const real = ids.filter((x) => list.some((s) => s.id === x)), errors = errs = [];
    if (args.includes("--grid")) await grid({ browser, dev, ids: real, list, W, H, add });
    else await use({ view, dev, ids: real, W, H, add, errors });
    await browser.close();
    if (!args.includes("--grid")) report(problems);
    else {
      for (const p of problems.filter((x) => ["commands", "load"].includes(x.where) || x.kind === "raw colour" || x.kind === "effect")) console.log(`  [${p.kind}] ${p.where}  ${p.detail}`);
      process.exitCode = problems.length ? 1 : 0;
    }
    return;
  }
  const quick = args.includes("--quick"), out = resolve(root, opt("out", `.design-shots/mac-${process.pid}`));
  if (!quick) mkdirSync(out, { recursive: true });
  const looks = [{ theme: "night", lang: "ru" }, { theme: "day", lang: "tg" }].map((c) => ({ ...c, ...(opt("theme") && { theme: opt("theme") }), ...(opt("lang") && { lang: opt("lang") }) }))
    .filter((c, i, all) => all.findIndex((x) => x.theme === c.theme && x.lang === c.lang) === i);
  const shots = { night: [], day: [] };
  const show = async (id, c, desk) => {
    // A page of its own every time: the sample people remember what was done to them.
    await view.goto(`file://${dev}?${Math.random()}#${id}?bare&lang=${c.lang}&theme=${c.theme}&colors=${opt("colors", "")}&glass=${opt("glass", "regular")}&desk=${desk}&ts=${opt("ts", "1")}`);
    await view.evaluate(() => document.fonts.ready);
    await view.waitForTimeout(260);
    await view.evaluate(() => { for (const a of document.getAnimations()) if (a.effect.getComputedTiming().iterations !== Infinity) try { a.finish(); } catch {} });
  };
  for (const id of ids.filter((x) => list.some((s) => s.id === x))) for (const c of looks) {
    errs = [];
    const where = `${id} ${c.lang}/${c.theme}`;
    await show(id, c, "lake");
    if (!quick) { const f = join(out, `${id}.${c.theme}.${c.lang}.png`); await view.screenshot({ path: f }); shots[c.theme].push(f); }
    const m = await view.evaluate(measure);
    for (const p of m.problems) add(where, p.kind, p.detail);
    for (const p of await contrast(view, m.texts, false)) add(where, p.kind, p.detail);
    for (const desk of ["light", "dark"]) {
      await show(id, c, desk);
      // and the lightest and the darkest thing that could pass under the bars of the chat
      await view.addStyleTag({ content: `#phone .mac-thread::after { content: ''; position: absolute; inset: 0; z-index: 5; background: ${desk === "light" ? "var(--on-viewer)" : "var(--viewer)"}; }` });
      const under = await view.evaluate(measure);
      for (const p of await contrast(view, under.texts, true)) add(`${where} over ${desk}`, p.kind, p.detail);
    }
    errs.forEach((e) => add(where, "script error", e));
  }
  for (const m of await view.evaluate(() => [...window.Sakina.missing])) add("words", "missing", m);
  await browser.close();
  if (!quick) for (const theme of ["night", "day"]) if (shots[theme].length > 1) try { execFileSync("montage", [...shots[theme].slice(0, 24), "-tile", "3x", "-geometry", "640x+10+10", "-background", "#8a8f98", join(out, `sheet-${theme}.png`)], { stdio: "pipe" }); } catch (e) { console.log("no contact sheet:", String(e.message).split("\n")[0]); }
  console.log(`${ids.length} scenes, ${looks.length} looks each, and over white and black${quick ? "" : `\npictures: ${relative(root, out)}`}`);
  report(problems);
}

function report(problems) {
  const seen = new Map();
  for (const p of problems) { const k = `${p.where.split(" ")[0]}|${p.kind}|${p.detail}`; seen.has(k) ? seen.get(k).n++ : seen.set(k, { ...p, n: 1 }); }
  console.log(seen.size ? `\n${seen.size} problem(s):` : "\nNo problems found.");
  for (const p of [...seen.values()].slice(0, 80)) console.log(`  [${p.kind}] ${p.where}  ${p.detail}${p.n > 1 ? `  (x${p.n})` : ""}`);
  process.exitCode = seen.size ? 1 : 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (args[0] === "check" || args[0] === "list") await run(args[0]);
  else {
    const target = join(root, "docs/design/sakina-mac.html"), html = page({ single: true });
    writeFileSync(target, html);
    console.log(`${relative(root, target)}  ${(html.length / 1024).toFixed(0)} KB`);
  }
}
