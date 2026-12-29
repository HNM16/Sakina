#!/usr/bin/env node
/**
 * Measures movement: what every movement of a person's first minute costs the phone's main thread.
 *
 *   node tools/design-lab/frames.mjs --platform ios          one look, processor slowed four times
 * One look takes about two and a half minutes at three runs. Where a command may take two, ask for halves:
 *   --only seen,open-chat,open-long,back-,tab-
 *   --only attach-,sheet-,menu-,photo-,send,scroll-,rest-,tabs-shrink,keyboard
 *   options: --slow <n>       how much slower the processor is (default 4)
 *            --only a,b       movements whose name contains one of these (names are in MOVEMENTS)
 *            --runs <n>       runs of everything, the middle one counts (default 3)
 *            --hold <ms>      how long the finger of a tap, or the thumb that rests, lies on the glass (default 80; a script's own tap is 0,
 *                             which no finger can do). What the page does meanwhile is told apart: «under the finger»
 *            --json <file>    everything measured, for comparing before and after
 *            --trace <dir>    the trace of every movement as well, for the Performance panel of a browser
 *                             (it also writes down why each thing was styled, so the numbers of such a run are too high)
 *            --root <dir>     another copy of the repository to measure with this same tool
 *            --budget         exit 1 when a movement breaks its limits (LIMITS, below)
 * Exit 2: a movement did not happen, or the page threw. Its numbers are then not to be trusted. Or something was
 * seen that nobody should see («seen»): quick is no use if a page is dark for a frame or shows what was true before.
 *
 * All times are thread time from a Chrome trace: the time the processor spent, not the time on the
 * clock, which counts other programs' work too. A «frame» here is one task on the page's main thread.
 *   first   the tasks from the touch that starts the movement to the first frame drawn after it. A tap starts
 *           it when the finger lifts, and a thumb that has rested when it moves. Counted from that moment itself: of
 *           a task that was running just then, what was left of it counts, because the finger waits for it.
 *           Where a thumb rests and then scrolls it is the longest of those tasks, all of it, and not their sum:
 *           the list goes with the thumb beside the main thread, and only a long task holds it back
 *   frame   the middle frame after that, while it moves
 *   worst   the longest task while it moves: until 20 ms after the last animation it started has ended. A word
 *           that breathes until a message is sent (НАФАС) is not a movement on its way somewhere.
 *           Scrolling and the keyboard have no such end: there it is until the measurement stops
 *   >8.3    how many of those do not fit a frame at 120 Hz; >16.7, not even one at 60 Hz
 *   after   the longest task once it has landed: tidying up, and what is made ready for the next movement
 * Before every movement the phone is left alone for 0.7 s, as a person leaves it, so that what it does when
 * nothing happens (runtime.js, a page made ready) is done.
 * The split is over the whole movement, each event's own time without what is inside it.
 *
 * What it cannot see: it is Chromium, not Safari; the screen here is 60 Hz and nothing is composited by
 * a graphics chip, so the compositor's and the glass's cost is not in these numbers; two short tasks in
 * one 8.3 ms frame count as two that fit; no keyboard is drawn, only its effect on the page is made; the
 * sample's pictures are drawings, not photographs that have to be decoded.
 */
import { createRequire } from "node:module";
import { existsSync, mkdirSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

// ---- the limits -----------------------------------------------------------
// Thread ms with the processor slowed four times, the same for both looks. `default` holds unless a movement
// has its own. The lead of the speed team sets them; nobody else changes one.
const LIMITS = {
  default:        { first: 50,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "open-chat":    { first: 55,   frame: 8.3, worst: 12,   over8: 2, over16: 0, after: 33 },
  "open-long":    { first: 65,   frame: 8.3, worst: 16.7, over8: 3, over16: 0, after: 33 },
  "back-button":  { first: 50,   frame: 8.3, worst: 16.7, over8: 2, over16: 0, after: 33 },
  "back-finger":  { first: 33,   frame: 8.3, worst: 16.7, over8: 8, over16: 0, after: 33 },
  "back-flick":   { first: 33,   frame: 8.3, worst: 16.7, over8: 2, over16: 0, after: 33 },
  "attach-close": { first: 45,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "sheet-open":   { first: 33,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "sheet-close":  { first: 33,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "photo-close":  { first: 50,   frame: 8.3, worst: 16.7, over8: 2, over16: 0, after: 33 },
  "send":         { first: 40,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "scroll-chat":  { first: 16.7, frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "scroll-list":  { first: 16.7, frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "tabs-shrink":  { first: 16.7, frame: 8.3, worst: 12,   over8: 2, over16: 0, after: 33 },
  // Not of the lead: what holds for a scroll, and for whatever has no limits of its own.
  "rest-list":    { first: 16.7, frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "rest-long":    { first: 16.7, frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
  "keyboard":     { first: 40,   frame: 8.3, worst: 12,   over8: 1, over16: 0, after: 33 },
};

const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) { try { ({ chromium } = require(p)); break; } catch {} }
if (!chromium) { console.error("frames: Playwright is not here (NODE_PATH=$(npm root -g))"); process.exit(2); }
const args = process.argv.slice(2);
const opt = (name, otherwise) => (args.includes(name) ? args[args.indexOf(name) + 1] : otherwise);
const root = resolve(opt("--root", join(dirname(fileURLToPath(import.meta.url)), "..", "..")));
const app = join(root, "docs/design/app");
const { build } = await import(pathToFileURL(join(root, "tools/design-lab/build.mjs")));
const slow = Number(opt("--slow", 4));
const runs = Number(opt("--runs", 3));
const hold = Number(opt("--hold", 80));
const only = opt("--only", "").split(",").filter(Boolean);
const platforms = args.includes("--platform") ? [opt("--platform")] : ["ios", "android"];
const jsonTo = opt("--json", "");
const traceTo = opt("--trace", "");
const budget = args.includes("--budget");
const asked = (m, platform) => (!m.only || m.only === platform) && (!only.length || only.some((o) => m.id.includes(o)));
if (!platforms.every((x) => x === "ios" || x === "android")) { console.error("frames: --platform ios or android"); process.exit(2); }

// The page is the current source, opened as the owner opens it: the first page of the bundled file
// (start.js), then a tap on a look and on «sample chats». Files are kept apart, so that a trace names them.
const page = `dev-frames-${process.pid}.html`;
const { html } = build({ out: page });
writeFileSync(join(app, page), html
  .replace(/<(script src|link rel="stylesheet" href)="screens\/systems\/[^>]+>(<\/script>)?\n?/g, "")
  .replace("</body>", '<script src="kit/start.js"></script>\n</body>'));
process.on("exit", () => { try { unlinkSync(join(app, page)); } catch {} });
for (const s of ["SIGINT", "SIGTERM"]) process.on(s, () => process.exit(130));

// ---- in the page ----------------------------------------------------------
/** Which style properties a script writes again and again while something moves. */
const watch = () => {
  // When the finger lifted, or first moved: by its own clock, and not when the page came round to hearing of it.
  const tell = (what, e) => console.timeStamp(`frames-${what} ${performance.now() - e.timeStamp}`);
  let from = null;
  addEventListener("touchstart", function framesWatch(e) { from = e.touches[0]; }, { capture: true, passive: true });
  addEventListener("touchmove", function framesWatch(e) { if (from && Math.hypot(e.touches[0].clientX - from.clientX, e.touches[0].clientY - from.clientY) > 1) { from = null; tell("moved", e); } }, { capture: true, passive: true });
  addEventListener("touchend", function framesWatch(e) { tell("lift", e); }, { capture: true, passive: true });
  const writes = (window.framesWrites = new Map());
  const read = (s) => new Map((s ?? "").split(";").map((d) => [d.slice(0, d.indexOf(":")).trim(), d.slice(d.indexOf(":") + 1).trim()]).filter(([k]) => k));
  new MutationObserver(function framesWatch(list) {
    if (!window.framesRecording) return;
    // Several records of one element in one go: each is compared with the next one's «before».
    for (let i = 0; i < list.length; i++) {
      const { target, oldValue } = list[i];
      const after = list.slice(i + 1).find((r) => r.target === target)?.oldValue ?? target.getAttribute("style");
      const was = read(oldValue);
      const is = read(after);
      for (const k of new Set([...was.keys(), ...is.keys()])) {
        if (was.get(k) === is.get(k)) continue;
        const name = `${target.id ? `#${target.id}` : target.tagName.toLowerCase()}${target.classList[0] ? `.${target.classList[0]}` : ""} ${k}`;
        writes.set(name, (writes.get(name) ?? 0) + 1);
      }
    }
  }).observe(document.getElementById("phone"), { subtree: true, attributes: true, attributeFilter: ["style"], attributeOldValue: true });
  // The dark on the page beneath appears in the very task in which a finger takes a page (runtime.js).
  new MutationObserver(function framesWatch(list) {
    if (window.framesDragging && list.some((r) => [...r.addedNodes].some((n) => n.classList?.contains("shade")))) console.timeStamp("frames-here");
  }).observe(document.getElementById("phone"), { childList: true });
};

/** A chat with many messages and photos, and a list long enough to scroll. Only for this measurement. */
const fill = () => {
  const W = window.Sakina.world;
  const art = ["non", "lola", "kuh", "choynak", "map"];
  const words = ["Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем", "Соати 7, бо вақти мо", "То 5 аз кор мебароям, мерасам", "Хуб", "Ба ҳама салом расонед. Ҳаво хунук, кор бисёр, вале ҳамааш нағз аст, хавотир нашавед", "Каски новые привезли?"];
  const who = ["zarina", "me", "farrukh", "me", "madina"];
  const more = [{ day: "yesterday" }];
  for (let i = 0; i < 150; i++) {
    const from = who[i % who.length];
    const m = { from, text: words[i % words.length], time: `${String(9 + (i % 12)).padStart(2, "0")}:${String((i * 7) % 60).padStart(2, "0")}` };
    if (i % 6 === 3) { m.photo = { art: art[i % art.length], size: "240 КБ", w: 4, h: 3, alt: "Акс" }; if (i % 12 === 3) m.text = null; }
    if (from === "me") m.state = "read";
    more.push(m);
  }
  const list = W.messages.oila;
  for (const m of list) if (m.reply !== undefined) m.reply += more.length;
  list.unshift(...more);
};
const longList = () => {
  const W = window.Sakina.world;
  for (let i = 0; i < 40; i++) {
    const id = `frames${i}`;
    W.rooms[id] = { id, kind: "group", name: `Бригада ${i + 2}`, members: ["me", "farrukh"], owner: "farrukh", admins: [] };
    W.chats.push({ id, last: { from: "farrukh", text: "Фардо соати 7" }, time: "12.12", unread: 0 });
  }
  window.Sakina.paint("none");
};

// ---- the movements --------------------------------------------------------
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const FRONT = "#phone > .page:not(.leaving)";
const front = (p) => p.evaluate((q) => document.querySelector(q)?.dataset.screen, FRONT);
const over = (p) => p.evaluate(() => document.querySelector("#phone > .overlay")?.dataset.screen ?? null);
/** Between movements: until nothing is on its way. An animation that a scroll drives never ends, and a page
 *  that waits beneath (.ready) is not leaving. A new page takes no taps for 330 ms (data-moving); here, where
 *  nothing is measured, that hold is lifted by hand rather than waited out. */
const settle = async (p) => {
  await sleep(40);
  await p.waitForFunction(() => document.getAnimations().every((a) => a.timeline !== document.timeline || a.playState !== "running" || a.effect.getComputedTiming().endTime === Infinity)
    && !document.querySelector("#phone > .page.leaving:not(.ready), #phone > .away"), null, { polling: 40, timeout: 8000 });
  await p.evaluate(() => new Promise((done) => { delete document.getElementById("phone").dataset.moving; requestAnimationFrame(() => requestAnimationFrame(done)); }));
};
/** Back to the start of the chat list, whatever was open. */
const home = async (p) => {
  if (await over(p)) { await p.evaluate(() => window.Sakina.closeOverlay()); await settle(p); }
  await p.evaluate(() => { window.Sakina.selectTab("chats"); });
  await settle(p);
  if ((await front(p)) !== "conversations/list") { await p.evaluate(() => window.Sakina.selectTab("chats")); await settle(p); }
};
const go = async (p, ref) => { await p.evaluate((ref) => window.Sakina.go(ref), ref); await settle(p); };
const tab = async (p, name) => { await p.evaluate((name) => window.Sakina.selectTab(name), name); await settle(p); };
const chat = async (p, id) => {
  if ((await front(p)) === "conversations/chat" && !(await over(p)) && (await p.evaluate((q) => document.querySelector(q).dataset.chat, FRONT)) === id) return;
  await home(p);
  await go(p, `conversations/chat?id=${id}`);
};
const privacy = async (p) => { await home(p); await tab(p, "profile"); await go(p, "you/privacy"); };
const row = (p, name) => p.locator(`${FRONT} .row`).filter({ hasText: name }).first();

/** A finger, as the phone reports it: on its own clock, however busy the page is. Each touch says when it was
 *  really sent, or this script's own lateness would be counted as the page's. */
const finger = async (cdp, points, every) => {
  const at = Date.now();
  const sent = [];
  const touch = (type, point) => sent.push(cdp.send("Input.dispatchTouchEvent", { type, touchPoints: point ? [point] : [], timestamp: Date.now() / 1000 }));
  for (const [i, point] of [...points, null].entries()) {
    const early = at + i * every - Date.now();
    if (early > 0) await sleep(early);
    touch(!point ? "touchEnd" : i ? "touchMove" : "touchStart", point);
  }
  await Promise.all(sent);
};
/** Back under a finger: a first few pixels that are not yet a drag, then `steps` of `step` px. */
const drag = (cdp, { step, steps, every }) => finger(cdp, [{ x: 60, y: 420 }, { x: 66, y: 420 }, ...Array.from({ length: steps }, (_, i) => ({ x: 72 + step * (i + 1), y: 420 }))], every);
/** A thumb going up the screen (dy < 0, the list reads on) or down it. */
const swipe = (cdp, dy, steps = 14) => {
  const from = dy < 0 ? 620 : 300;
  return finger(cdp, Array.from({ length: steps + 1 }, (_, i) => ({ x: 180, y: from + Math.round((dy * i) / steps) })), 16);
};
/** A thumb that lies still for a moment and then goes up. */
const rested = (p) => p.evaluate(() => console.timeStamp("frames-rested"));
const rest = async (p, cdp, y) => {
  await rested(p);
  await finger(cdp, [...Array(1 + Math.ceil(hold / 16)).fill({ x: 180, y }), ...Array.from({ length: 12 }, (_, i) => ({ x: 180, y: y - 22 * (i + 1) }))], 16);
};
/** A tap, as a finger does it: down, a moment, up. */
const tapper = (p, cdp) => async (where) => {
  let [x, y] = Array.isArray(where) ? where : [];
  if (x === undefined) {
    await where.scrollIntoViewIfNeeded();
    const box = await where.boundingBox();
    [x, y] = [box.x + box.width / 2, box.y + box.height / 2];
  }
  await finger(cdp, [{ x, y }], hold);
};
const scrollTop = (p) => p.evaluate((q) => document.querySelector(`${q} > .body`).scrollTop, FRONT);
// Counted from the end: older messages that are put in above make scrollTop larger while the finger goes up.
const below = (p) => p.evaluate((q) => { const b = document.querySelector(`${q} > .body`); return b.scrollHeight - b.scrollTop; }, FRONT);

/*
 * setup  gets there, unmeasured and at full speed
 * act    what the person does, measured; it calls mark() just before, when no tap does it
 * ms     how long after it the movement and its tidying up may take
 * whole  it has no end of its own: every task counts, to the end of the measurement
 * ok     whether it happened
 */
const MOVEMENTS = [
  { id: "tab-profile", name: "Chats to Profile", setup: home, act: ({ p, tap }) => tap(p.locator("#phone [data-tab=profile]")), ms: 600, ok: async (p) => (await front(p)) === "you/profile" },
  { id: "tab-chats", name: "Profile to Chats", setup: async (p) => { await home(p); await tab(p, "profile"); }, act: ({ p, tap }) => tap(p.locator("#phone [data-tab=chats]")), ms: 600, ok: async (p) => (await front(p)) === "conversations/list" },
  { id: "open-chat", name: "open a chat (sample)", setup: home, act: ({ p, tap }) => tap(row(p, "Оча")), ms: 700, ok: async (p) => (await front(p)) === "conversations/chat" },
  { id: "open-long", name: "open a long chat", setup: home, act: ({ p, tap }) => tap(row(p, "Оила")), ms: 1500, ok: (p) => p.evaluate((q) => document.querySelector(q)?.dataset.chat === "oila", FRONT) },
  { id: "back-button", name: "Back by button", setup: (p) => chat(p, "oila"), act: ({ p, tap }) => tap(p.locator(`${FRONT} > header [data-back]`)), ms: 900, ok: async (p) => (await front(p)) === "conversations/list" },
  { id: "back-finger", name: "Back by finger, slowly", setup: (p) => chat(p, "oila"), act: ({ cdp, dragging }) => dragging().then(() => drag(cdp, { step: 7, steps: 32, every: 25 })), ms: 500, ok: async (p) => (await front(p)) === "conversations/list" },
  { id: "back-flick", name: "Back by flick", setup: (p) => chat(p, "oila"), act: ({ cdp, dragging }) => dragging().then(() => drag(cdp, { step: 18, steps: 5, every: 14 })), ms: 700, ok: async (p) => (await front(p)) === "conversations/list" },
  { id: "attach-open", name: "open attach (iPhone: menu; Android: sheet)", setup: (p) => chat(p, "ocha"), act: ({ p, tap }) => tap(p.locator(`${FRONT} [data-act=attach]`)), ms: 600, ok: async (p) => (await over(p)) === "conversations/attach" },
  { id: "attach-close", name: "close attach", setup: async (p) => { await chat(p, "ocha"); if (!(await over(p))) await go(p, "conversations/attach?chat=ocha"); }, act: ({ p, tap }) => tap([24, 110]), ms: 500, ok: async (p) => (await over(p)) === null },
  { id: "sheet-open", name: "open a sheet (privacy choice)", setup: privacy, act: ({ p, tap }) => tap(p.locator(`${FRONT} [data-go^="you/privacy-choice?what=seen"]`)), ms: 600, ok: async (p) => (await over(p)) === "you/privacy-choice" },
  { id: "sheet-close", name: "close a sheet", setup: async (p) => { if ((await over(p)) !== "you/privacy-choice") { await privacy(p); await go(p, "you/privacy-choice?what=seen"); } }, act: ({ p, tap }) => tap([24, 110]), ms: 500, ok: async (p) => (await over(p)) === null },
  { id: "menu-open", name: "open a message menu", setup: (p) => chat(p, "ocha"), act: ({ p, tap }) => tap(p.locator(`${FRONT} .msg.theirs .bubble`).filter({ hasText: "мефиристодам" })), ms: 600, ok: async (p) => (await over(p)) === "conversations/message-menu" },
  { id: "menu-close", name: "close a message menu", setup: async (p) => { await chat(p, "ocha"); if (!(await over(p))) await go(p, "conversations/message-menu?chat=ocha&m=9"); }, act: ({ p, tap }) => tap([24, 80]), ms: 500, ok: async (p) => (await over(p)) === null },
  { id: "photo-open", name: "open a photo", setup: async (p) => { await chat(p, "ocha"); const away = p.locator(`${FRONT} .photo.away`); if (await away.count()) { await away.last().tap(); await sleep(1800); } }, act: ({ p, tap }) => tap(p.locator(`${FRONT} .msg .photo`).last()), ms: 700, ok: async (p) => (await front(p)) === "conversations/viewer" },
  { id: "photo-close", name: "close a photo", setup: async (p) => { if ((await front(p)) !== "conversations/viewer") { await chat(p, "ocha"); await go(p, "conversations/viewer?chat=ocha&m=8"); } }, act: ({ p, tap }) => tap(p.locator(`${FRONT} [data-back]`).first()), ms: 700, ok: async (p) => (await front(p)) === "conversations/chat" },
  { id: "send", name: "send a message", setup: async (p) => { await chat(p, "ocha"); await p.locator(`${FRONT} .composer textarea`).fill("Салом, оча"); await settle(p); }, act: ({ p, tap }) => tap(p.locator(`${FRONT} .composer .send`)), ms: 1400, ok: async (p) => (await p.locator(`${FRONT} .msg.mine`).filter({ hasText: "Салом, оча" }).count()) > 0 },
  { id: "scroll-chat", name: "scroll a long chat", whole: true, setup: (p) => chat(p, "oila"), act: async ({ p, cdp, mark, note }) => { note.from = await below(p); await mark(); await swipe(cdp, 300); }, ms: 700, ok: async (p, note) => (await below(p)) > note.from + 250 },
  { id: "scroll-list", name: "scroll the chat list (49 chats)", whole: true, long: true, setup: home, act: async ({ cdp, mark }) => { await mark(); await swipe(cdp, -320); }, ms: 700, ok: async (p) => (await scrollTop(p)) > 250 },
  { id: "tabs-shrink", name: "the tab bar gets small and back", whole: true, long: true, only: "ios", setup: async (p) => { await home(p); await p.evaluate((q) => { document.querySelector(`${q} > .body`).scrollTop = 0; }, FRONT); await sleep(300); },
    act: async ({ p, cdp, mark, note }) => { await mark(); await swipe(cdp, -130, 10); await sleep(700); note.small = await p.evaluate(() => document.getElementById("phone").dataset.tabs === "small"); await swipe(cdp, 70, 8); }, ms: 600,
    ok: async (p, note) => note.small && (await p.evaluate(() => document.getElementById("phone").dataset.tabs !== "small")) },
  // A thumb that lies still first, as before many a scroll: whatever is begun under it must not hold the list back.
  { id: "rest-list", name: "a thumb rests on a chat, then scrolls the list", whole: true, rests: true, setup: home,
    act: async ({ p, cdp, note }) => { const box = await row(p, "Оча").boundingBox(); note.from = await scrollTop(p); await rest(p, cdp, box.y + box.height / 2); }, ms: 800, ok: async (p, note) => (await front(p)) === "conversations/list" && (await scrollTop(p)) > note.from },
  { id: "rest-long", name: "the same on a long chat", whole: true, rests: true, setup: home,
    act: async ({ p, cdp, note }) => { const box = await row(p, "Оила").boundingBox(); note.from = await scrollTop(p); await rest(p, cdp, box.y + box.height / 2); }, ms: 800, ok: async (p, note) => (await front(p)) === "conversations/list" && (await scrollTop(p)) > note.from },
  { id: "sheet-pull", name: "pull a sheet down and let go", rests: true, setup: async (p) => { await privacy(p); await go(p, "you/privacy-choice?what=seen"); },
    act: async ({ p, cdp }) => {
      const box = await p.locator("#phone > .overlay .sheet-head h2").boundingBox();
      await rested(p);
      await finger(cdp, Array.from({ length: 16 }, (_, i) => ({ x: box.x + 10, y: Math.round(box.y + box.height / 2 + i * 10) })), 16);
    }, ms: 600, ok: async (p) => (await over(p)) === null },
  // Last: it leaves the phone with less room.
  { id: "keyboard", name: "the keyboard comes up in a chat", whole: true, setup: (p) => chat(p, "ocha"), ms: 500,
    act: async ({ p, mark, platform }) => {
      await p.locator(`${FRONT} .composer textarea`).tap();
      await sleep(100);
      if (platform !== "ios") await mark();
      if (platform === "ios") await p.evaluate(() => { // Safari keeps the page and shrinks what is seen of it
        console.timeStamp("frames-here");
        const view = window.visualViewport;
        const high = window.innerHeight - 336;
        Object.defineProperty(view, "height", { configurable: true, get: () => high });
        view.dispatchEvent(new Event("resize"));
      });
      else await p.setViewportSize({ width: 360, height: 780 - 336 }); // Android makes the page smaller
    },
    ok: async (p, note, platform) => p.evaluate((ios) => !!document.activeElement?.matches("textarea") && (ios ? document.getElementById("phone").dataset.keys === "up" : document.getElementById("phone").offsetHeight < 500), platform === "ios") },
];

// ---- what is seen ---------------------------------------------------------
/** Looked at right after every frame: the dark over a page that has arrived, and a page that only waits. */
const eyes = () => {
  const host = document.getElementById("phone");
  const seen = (window.framesSeen = new Set());
  const z = (n) => Number(getComputedStyle(n).zIndex) || 0;
  const above = (a, b) => (z(a) === z(b) ? !!(b.compareDocumentPosition(a) & Node.DOCUMENT_POSITION_FOLLOWING) : z(a) > z(b));
  const after = new MessageChannel();
  after.port1.onmessage = () => {
    const pages = [...host.querySelectorAll(":scope > .page")];
    const front = pages.find((n) => !n.classList.contains("leaving"));
    const shade = host.querySelector(":scope > .shade");
    if (shade && front && Math.abs(front.getBoundingClientRect().left) < 1 && above(shade, front) && Number(getComputedStyle(shade).opacity) > 0.05) seen.add("the dark lies over a page that has arrived"); // it is weaker than that before the last pixel
    for (const x of [4, host.clientWidth * 0.25, host.clientWidth * 0.9]) {
      const top = pages.filter((n) => { const r = n.getBoundingClientRect(); return r.left <= x && r.right > x; }).sort((a, b) => (above(a, b) ? -1 : 1))[0];
      if (top?.classList.contains("ready")) seen.add(`a page that only waits is in sight: ${top.dataset.screen}`);
    }
  };
  const next = () => { after.port2.postMessage(0); requestAnimationFrame(next); };
  next();
};
/** The faults that being quick has led to, each tried once, unmeasured and at full speed. */
async function sights(p, cdp, platform) {
  const tap = tapper(p, cdp);
  await p.evaluate(eyes);
  const wrong = [];
  const say = (ok, what) => { if (!ok) wrong.push(what); };
  await tap(row(p, "Оча"));
  await sleep(700);
  await drag(cdp, { step: 7, steps: 10, every: 25 }); // Back, let go early
  await sleep(700);
  say((await front(p)) === "conversations/chat", "Back that was let go early went back");
  // Something comes for a page that waits, and for one that is being made under the finger.
  const comes = (chat, text) => p.evaluate(([chat, text]) => {
    const S = window.Sakina;
    const n = S.world.messages[chat].push({ from: "zarina", text, time: S.world.now }) - 1;
    S.conversations.setChat(chat, { last: { from: "zarina", text } });
    document.dispatchEvent(new CustomEvent("conversations:changed", { detail: { chat, id: n } }));
  }, [chat, text]);
  const shows = (text) => p.evaluate(([q, text]) => document.querySelector(q).innerText.includes(text), [FRONT, text]);
  await comes("oila", "Нон омад");
  await p.evaluate(() => window.Sakina.back());
  await sleep(600);
  say(await shows("Нон омад"), "a list that waited shows what was true before");
  const at = await row(p, "Оила").boundingBox();
  const touch = (type, x, y) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: type === "touchEnd" ? [] : [{ x, y }] });
  await touch("touchStart", 120, at.y + 20);
  await sleep(20);
  await comes("oila", "Шир ҳам");
  await p.evaluate(() => window.Sakina.go("conversations/chat?id=oila"));
  await touch("touchEnd");
  await sleep(700);
  say(await shows("Шир ҳам"), "a chat that was begun under a finger lacks what came meanwhile");
  await home(p);
  // A finger that scrolls and then lies still: what comes by itself waits until it has gone.
  await touch("touchStart", 180, 600);
  for (let i = 1; i <= 8; i++) { await sleep(16); await touch("touchMove", 180, 600 - 20 * i); }
  await sleep(150);
  await p.evaluate(() => { window.framesCalm = false; window.Sakina.whenCalm(() => { window.framesCalm = true; }); });
  await sleep(250);
  say(!(await p.evaluate(() => window.framesCalm)), "a tick is drawn under a finger that scrolls");
  await touch("touchEnd");
  await sleep(400);
  say(await p.evaluate(() => window.framesCalm), "a tick is not drawn although the finger has gone");
  // Choosing chats has nothing beneath it.
  await home(p);
  await p.evaluate(() => window.Sakina.go("conversations/row-menu?id=oila"));
  await sleep(500);
  await tap(p.locator("#phone > .overlay [data-act=pick]"));
  await sleep(700);
  say(await p.evaluate((q) => !!document.querySelector(`${q} .conversations-pick`), FRONT), "choosing chats did not begin");
  await drag(cdp, { step: 7, steps: 30, every: 16 });
  await sleep(600);
  for (const x of [...wrong, ...(await p.evaluate(() => [...window.framesSeen]))]) broken.push(`${platform} seen: ${x}`);
}

// ---- the trace ------------------------------------------------------------
const KINDS = ["script", "html", "style", "layout", "paint", "layers", "other"];
const kindOf = (n) => {
  if (/^(FunctionCall|EvaluateScript|EventDispatch|TimerFire|FireAnimationFrame|RunMicrotasks|v8\.|V8\.|MinorGC|MajorGC|BlinkGC)/.test(n)) return "script";
  if (n === "ParseHTML") return "html";
  if (/^(UpdateLayoutTree|ParseAuthorStyleSheet|RecalculateStyles)/.test(n)) return "style";
  if (n === "Layout") return "layout";
  if (/^(Paint|PrePaint|PaintImage|Decode |ImageDecodeTask|Rasterize)/.test(n)) return "paint";
  if (/^(Layerize|UpdateLayer|UpdateLayerTree|Commit|CompositeLayers)$/.test(n)) return "layers";
  return null; // belongs to whatever it is inside
};
const zero = () => Object.fromEntries(KINDS.map((k) => [k, 0]));
const file = (url, line) => `${url ? url.split("/app/").pop() : ""}:${line}`;

/** One movement's events into the numbers. */
function read(events, writes, whole) {
  const stamp = (name) => events.find((e) => e.name === "TimeStamp" && e.args?.data?.message.split(" ")[0] === name);
  const when = (e) => e && e.ts - Number(e.args.data.message.split(" ")[1]) * 1000; // the page says how long it had not heard of it
  const here = stamp("frames-here");
  const go = stamp("frames-go");
  const taps = events.filter((e) => e.name === "EventDispatch" && e.args?.data?.type === "click");
  const rested = stamp("frames-rested"); // a thumb that has lain still: it starts with its first move
  const mainOf = here ?? go ?? rested ?? taps[0];
  if (!mainOf) return null;
  const main = events.filter((e) => e.ph === "X" && e.pid === mainOf.pid && e.tid === mainOf.tid).sort((a, b) => a.ts - b.ts || b.dur - a.dur);
  // Nesting: what is inside what, so that each event's own time is counted once.
  const open = [];
  const tasks = [];
  for (const e of main) {
    e.end = e.ts + (e.dur ?? 0);
    e.own = e.tdur ?? e.dur ?? 0;
    while (open.length && e.ts >= open.at(-1).end) open.pop();
    const up = open.at(-1);
    if (up) up.own -= e.tdur ?? e.dur ?? 0;
    e.kind = kindOf(e.name) ?? up?.kind ?? "other";
    e.task = up?.task ?? e;
    e.mine = up?.mine || e.args?.data?.functionName === "framesWatch"; // the measurer's own work
    if (!up) { e.split = zero(); e.cost = 0; e.commit = false; tasks.push(e); }
    open.push(e);
  }
  for (const e of main) {
    if (e.name === "Commit") e.task.commit = true;
    if (e.mine) continue;
    const ms = Math.max(0, e.own) / 1000;
    e.task.split[e.kind] += ms;
    e.task.cost += ms;
  }
  // The trigger: the task in which the page was taken or changed (frames-here), else the first thing the
  // page handles after the mark, else the tap.
  const moved = rested && stamp("frames-moved");
  const after = moved ? main.find((e) => e.ts <= moved.ts && e.end >= moved.ts)
    : here ? main.find((e) => e.ts <= here.ts && e.end >= here.ts)
    : go ? main.find((e) => e.ts > go.ts && ((e.name === "EventDispatch" && /^(pointerdown|touchstart|resize)$/.test(e.args.data.type)) || e.name === "Layout"))
      : taps[0];
  if (!after) return null;
  const start = moved ? when(moved) : here || go ? after.task.ts : when(stamp("frames-lift"));
  let from = tasks.indexOf(after.task);
  let to = from;
  while (to < tasks.length - 1 && !tasks[to].commit) to += 1;
  while (from > 0 && tasks[from - 1].end > start) from -= 1;
  const first = tasks.slice(from, to + 1);
  const clock = (tasks[to].end - start) / 1000;
  // What a finger had the page do before it lifted, or moved on.
  const down = here || go ? null : main.findLast((e) => e.name === "EventDispatch" && e.args.data.type === "pointerdown" && e.ts < after.ts);
  const under = down && down.task.ts < start ? tasks.slice(tasks.indexOf(down.task), from) : [];
  // The task that was running at that moment is cut in two.
  if (first[0].ts < start) {
    const left = (first[0].end - start) / (first[0].end - first[0].ts);
    const part = (k) => ({ ...first[0], cost: first[0].cost * k, split: Object.fromEntries(KINDS.map((x) => [x, first[0].split[x] * k])) });
    if (down) under.push(part(1 - left));
    first[0] = Object.assign(part(left), { task: first[0].task });
  }
  // It has landed when the last animation it started has ended: one that began within 0.4 s of the touch, or of
  // the finger's letting go. One that a scroll drives, or that never ends, does not say when.
  const spans = new Map();
  for (const e of events) {
    if (e.name !== "Animation" || (e.ph !== "b" && e.ph !== "e")) continue;
    const id = e.id2?.local ?? e.id;
    if (e.ph === "b") spans.set(`${id} ${e.args?.data?.id}`, { id, from: e.ts, to: null, breath: /^nafas/.test(e.args?.data?.displayName ?? "") });
    else for (const s of spans.values()) if (s.id === id && s.to === null) s.to = e.ts;
  }
  const letGo = events.reduce((a, e) => (e.name === "EventDispatch" && e.args?.data?.type === "touchend" ? Math.max(a, e.ts) : a), after.task.end);
  const ends = [...spans.values()].filter((s) => s.to && !s.breath && s.from >= after.task.ts - 5e4 && s.from < letGo + 4e5).map((s) => s.to);
  const landed = whole || !ends.length ? Infinity : Math.max(...ends) + 2e4;
  const moving = tasks.slice(to + 1).filter((t) => t.ts <= landed);
  const later = tasks.slice(to + 1).filter((t) => t.ts > landed);
  const sum = (list) => list.reduce((all, t) => { for (const k of KINDS) all[k] += t.split[k]; return all; }, zero());
  const worst = moving.reduce((a, t) => (t.cost > (a?.cost ?? -1) ? t : a), null);

  // What did the work, by name: the functions the browser called, and the big passes over the page.
  const inside = new Set([...tasks.slice(from, to + 1), ...moving, ...later]);
  const calls = new Map();
  for (const e of main) {
    if (!inside.has(e.task) || e.mine || e.name !== "FunctionCall") continue;
    const d = e.args.data;
    const name = `${d.functionName || "(anonymous)"} ${file(d.url, d.lineNumber)}`;
    calls.set(name, (calls.get(name) ?? 0) + (e.tdur ?? e.dur) / 1000);
  }
  const passes = main.filter((e) => inside.has(e.task) && !e.mine && /^(UpdateLayoutTree|Layout)$/.test(e.name))
    .sort((a, b) => (b.tdur ?? b.dur) - (a.tdur ?? a.dur)).slice(0, 3)
    .map((e) => ({ what: e.name === "Layout" ? "layout" : "style", ms: (e.tdur ?? e.dur) / 1000, elements: e.args?.elementCount ?? e.args?.beginData?.dirtyObjects ?? null, in: tasks.indexOf(e.task) <= to ? "first" : later.includes(e.task) ? "after" : "moving" }));

  // Animations the compositor could not take on alone.
  const animations = new Map();
  for (const e of events) {
    if (e.name !== "Animation") continue;
    const id = e.id2?.local ?? e.id;
    const a = animations.get(id) ?? animations.set(id, {}).get(id);
    Object.assign(a, e.args?.data);
  }
  const onMain = new Set();
  for (const a of animations.values()) {
    // 131072: «no visible change», which Chrome does not bother the compositor with.
    if (!a.unsupportedProperties?.length && (!a.compositeFailed || a.compositeFailed & 131072)) continue;
    const node = String(a.nodeName ?? "?").replace(/ class='([^']*)'.*/, (_, c) => `.${c.split(" ")[0]}`).replace(/ id='([^']*)'.*/, "#$1");
    const props = a.unsupportedProperties?.join(", ") || a.displayName || a.name || `reason ${a.compositeFailed}`;
    onMain.add(`animated: ${node} ${props}${a.displayName && a.displayName !== props ? ` (${a.displayName})` : ""}`);
  }
  for (const [name, n] of writes) if (n >= 3) onMain.add(`written by script ×${n}: ${name}`);

  const raster = events.filter((e) => e.name === "RasterTask" && e.ph === "X").reduce((a, e) => a + (e.tdur ?? e.dur) / 1000, 0);
  return {
    // A list goes with the thumb beside the main thread: it is held up by one long task, not by several short ones.
    first: moved && whole ? tasks.slice(from, to + 1).reduce((a, t) => Math.max(a, t.cost), 0) : first.reduce((a, t) => a + t.cost, 0),
    frame: middle(moving.filter((t) => t.commit).map((t) => t.cost)) ?? 0,
    worst: worst?.cost ?? 0,
    after: later.reduce((a, t) => Math.max(a, t.cost), 0),
    under: under.reduce((a, t) => a + t.cost, 0),
    piece: under.reduce((a, t) => Math.max(a, t.cost), 0),
    clock,
    over8: moving.filter((t) => t.cost > 8.3).length,
    over16: moving.filter((t) => t.cost > 16.7).length,
    frames: moving.filter((t) => t.commit).length,
    split: { all: sum([...first, ...moving, ...later]), first: sum(first), moving: sum(moving), worst: worst ? worst.split : zero() },
    paints: main.filter((e) => inside.has(e.task) && e.name === "Paint").length,
    raster,
    calls: [...calls].sort((a, b) => b[1] - a[1]).slice(0, 5).map(([what, ms]) => ({ what, ms })),
    passes,
    onMain: [...onMain],
  };
}

// ---- the runs -------------------------------------------------------------
const middle = (list) => [...list].sort((a, b) => a - b)[Math.floor((list.length - 1) / 2)];
const round = (n) => Math.round(n * 10) / 10;
const together = (list) => {
  const num = (f) => round(middle(list.map(f)));
  // The run whose first work and worst frame are in the middle stands for the names.
  const typical = [...list].sort((a, b) => a.first + a.worst - b.first - b.worst)[Math.floor((list.length - 1) / 2)];
  const split = Object.fromEntries(["all", "first", "moving", "worst"].map((w) => [w, Object.fromEntries(KINDS.map((k) => [k, num((r) => r.split[w][k])]))]));
  return {
    first: num((r) => r.first), under: num((r) => r.under), piece: num((r) => r.piece), clock: num((r) => r.clock), frame: num((r) => r.frame), worst: num((r) => r.worst), over8: num((r) => r.over8), over16: num((r) => r.over16), after: num((r) => r.after), frames: num((r) => r.frames), paints: num((r) => r.paints), raster: num((r) => r.raster),
    split,
    calls: typical.calls.map((c) => ({ what: c.what, ms: round(c.ms) })),
    passes: typical.passes.map((c) => ({ ...c, ms: round(c.ms) })),
    onMain: [...new Set(list.flatMap((r) => r.onMain))].filter((x) => list.filter((r) => r.onMain.some((y) => y.replace(/×\d+/, "") === x.replace(/×\d+/, ""))).length * 2 > list.length).filter((x, i, all) => all.findIndex((y) => y.replace(/×\d+/, "") === x.replace(/×\d+/, "")) === i),
    runs: list.map((r) => ({ first: round(r.first), frame: round(r.frame), worst: round(r.worst), over8: r.over8, over16: r.over16, after: round(r.after) })),
  };
};

const look = !only.length || only.includes("seen");
if (!look && !platforms.some((x) => MOVEMENTS.some((m) => asked(m, x)))) { console.error(`frames: no movement matches --only ${only}; they are seen ${MOVEMENTS.map((m) => m.id).join(" ")}`); process.exit(2); }
const browser = await chromium.launch(existsSync("/opt/pw-browsers/chromium") ? { executablePath: "/opt/pw-browsers/chromium" } : {});
const report = { date: new Date().toISOString(), slow, runs, hold, browser: `Chromium ${browser.version()}`, limits: LIMITS, platforms: {} };
const failures = [];
const broken = [];

/** The page as the owner has it: a look and the sample chats chosen, the list in front. */
async function enter(platform) {
  const context = await browser.newContext({ viewport: { width: platform === "ios" ? 393 : 360, height: 780 }, hasTouch: true, isMobile: true, colorScheme: "dark", deviceScaleFactor: 2 });
  const p = await context.newPage();
  p.on("pageerror", (e) => broken.push(`${platform}: script error: ${e.message}`));
  await p.goto(`file://${join(app, page)}`);
  // Without its fonts the text is set in another face, and none of the numbers is ours.
  const lost = await p.evaluate(() => document.fonts.ready.then(() => [...document.fonts].filter((f) => f.status === 'error').length));
  if (lost) throw new Error(`${lost} fonts could not be loaded: is apps/mobile/assets/fonts beside docs?`);
  await p.locator(`[data-look=${platform}]`).tap();
  await p.locator("[data-start=sample]").tap();
  await sleep(500);
  return { context, p, cdp: await context.newCDPSession(p) };
}

async function pass(platform, chosen, got) {
  const { context, p, cdp } = await enter(platform);
  // Once through, unmeasured, so that a movement costs the same whichever others were asked for (--only).
  await tab(p, "profile");
  await home(p);
  await chat(p, "ocha");
  await home(p);
  await p.evaluate(watch);
  await p.evaluate(fill);
  const less = (value) => cdp.send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-reduced-motion", value }] });
  let long = false;
  for (const m of chosen) {
    try {
      if (m.long && !long) { await home(p); await p.evaluate(longList); await settle(p); long = true; }
      await less("reduce"); // gets there without the waiting
      await m.setup(p);
      await less("no-preference");
      await settle(p);
      await sleep(700); // what it does when nothing happens is done
      const events = [];
      const collect = (e) => events.push(...e.value);
      cdp.on("Tracing.dataCollected", collect);
      await cdp.send("Emulation.setCPUThrottlingRate", { rate: slow });
      await p.evaluate(() => { window.framesWrites.clear(); window.framesRecording = true; });
      await cdp.send("Tracing.start", { transferMode: "ReportEvents", traceConfig: { includedCategories: ["devtools.timeline", "disabled-by-default-devtools.timeline", "blink.animations", "blink.console", "__metadata", ...(traceTo ? ["disabled-by-default-devtools.timeline.invalidationTracking"] : [])] } });
      const note = {};
      await m.act({ p, cdp, platform, note, tap: tapper(p, cdp), mark: () => p.evaluate(() => console.timeStamp("frames-go")), dragging: () => p.evaluate(() => { window.framesDragging = true; }) });
      await sleep(m.ms);
      const done = new Promise((r) => cdp.once("Tracing.tracingComplete", r));
      await cdp.send("Tracing.end");
      await done;
      cdp.off("Tracing.dataCollected", collect);
      const writes = await p.evaluate(() => { window.framesRecording = false; window.framesDragging = false; return [...window.framesWrites]; });
      await cdp.send("Emulation.setCPUThrottlingRate", { rate: 1 });
      if (!(await m.ok(p, note, platform))) { broken.push(`${platform} ${m.id}: did not happen`); continue; }
      if (traceTo) { mkdirSync(traceTo, { recursive: true }); writeFileSync(join(traceTo, `${platform}-${m.id}.json`), JSON.stringify({ traceEvents: events })); }
      const r = read(events, writes, m.whole);
      if (!r) { broken.push(`${platform} ${m.id}: nothing to measure in the trace`); continue; }
      (got[m.id] ??= []).push(r);
    } catch (e) {
      broken.push(`${platform} ${m.id}: ${e.message.split("\n")[0]}`);
      await cdp.send("Tracing.end").catch(() => {});
      cdp.removeAllListeners("Tracing.dataCollected");
      await cdp.send("Emulation.setCPUThrottlingRate", { rate: 1 }).catch(() => {});
    }
  }
  await context.close();
}

const pad = (v, n) => String(v).padStart(n);
const parts = (s) => `script ${s.script}${s.html ? `, html ${s.html}` : ""}, style ${s.style}, layout ${s.layout}, paint ${s.paint}, layers ${s.layers}, other ${s.other}`;
try {
  for (const platform of platforms) {
    const chosen = MOVEMENTS.filter((m) => asked(m, platform));
    const got = {};
    if (look) {
      const { context, p, cdp } = await enter(platform);
      const before = broken.length;
      await sights(p, cdp, platform).catch((e) => broken.push(`${platform} seen: ${e.message.split("\n")[0]}`));
      await context.close();
      console.log(`\n${platform}, what is seen while pages move: ${broken.length > before ? "not as it should be, see below" : "as it should be"}`);
    }
    for (let i = 0; i < runs && chosen.length; i++) {
      const began = Date.now();
      await pass(platform, chosen, got);
      process.stderr.write(`${platform}: run ${i + 1} of ${runs}, ${Math.round((Date.now() - began) / 1000)} s\n`);
    }
    const results = (report.platforms[platform] = {});
    if (!chosen.length) continue;
    console.log(`\n${platform}, processor ×${slow} slower, thread ms, middle of ${runs}, a tap of ${hold} ms\n${"movement".padEnd(14)} ${pad("first", 7)} ${pad("frame", 6)} ${pad("worst", 7)} ${pad(">8.3", 5)} ${pad(">16.7", 6)} ${pad("after", 6)}`);
    for (const m of chosen) {
      if (!got[m.id]) continue;
      const r = (results[m.id] = { name: m.name, ...together(got[m.id]) });
      const limit = LIMITS[m.id] ?? LIMITS.default;
      r.breaks = Object.keys(limit).filter((k) => r[k] > limit[k]).map((k) => `${k} ${r[k]} > ${limit[k]}`);
      if (r.breaks.length) failures.push(`${platform} ${m.id}: ${r.breaks.join(", ")}`);
      console.log(`${m.id.padEnd(14)} ${pad(r.first, 7)} ${pad(r.frame, 6)} ${pad(r.worst, 7)} ${pad(r.over8, 5)} ${pad(r.over16, 6)} ${pad(r.after, 6)}   ${m.name}`);
      console.log(`    first: ${parts(r.split.first)}`);
      console.log(`    moving: ${parts(r.split.moving)}; paints ${r.paints}`);
      console.log(`    from ${m.rests ? "the thumb's first move" : "the touch"} to that frame by the clock, which counts the waiting and other programs: ${r.clock} ms`);
      if (r.under >= 5) console.log(`    before that, under the finger: ${r.under} in all, ${r.piece} in one piece`);
      for (const x of r.onMain) console.log(`    main thread, ${x}`);
      if (r.passes.length) console.log(`    biggest passes: ${r.passes.map((x) => `${x.what} ${x.ms}${x.elements ? ` (${x.elements} ${x.what === "style" ? "elements" : "boxes"})` : ""} ${x.in}`).join("; ")}`);
      if (r.calls.length) console.log(`    longest calls: ${r.calls.slice(0, 3).map((x) => `${x.what} ${x.ms}`).join("; ")}`);
    }
  }
} finally {
  await browser.close();
}

if (jsonTo) {
  const to = resolve(jsonTo);
  mkdirSync(dirname(to), { recursive: true });
  writeFileSync(to, `${JSON.stringify({ ...report, broken }, null, 1)}\n`);
  console.log(`\n${relative(process.cwd(), to)}`);
}
if (broken.length) console.error(`\nnot measured, or wrong:\n  ${broken.join("\n  ")}`);
if (budget) {
  if (slow !== 4) console.error("\nthe limits are written for --slow 4");
  console.log(failures.length ? `\nover the limits (${failures.length}):\n  ${failures.join("\n  ")}` : "\nevery movement is within its limits");
}
process.exitCode = broken.length ? 2 : budget && failures.length ? 1 : 0;
