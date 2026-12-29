#!/usr/bin/env node
/**
 * Is the design system still the only source of the design?
 *
 *   node tools/design-check.mjs
 *
 * `docs/BRAND.md` and `apps/mobile/lib/src/theme.dart` are the source of truth
 * for colour, and `layout.dart` for spacing. That is only true for as long as
 * nothing else names a colour. The failure is quiet and it is permanent: a hex
 * value typed into a widget keeps working, looks right on the day, and then
 * stops tracking the theme forever. The accent moves, the app moves, and one
 * button does not — and nobody finds out from the code, they find out from a
 * screenshot months later.
 *
 * It is the exact failure mode this project is most exposed to. A model asked
 * to "make the badge blue" will very reasonably write `Color(0xFF32BBC8)` in
 * the badge, because that is a correct answer to the question it was asked and
 * a wrong answer to the question the codebase is asking.
 *
 * ## The rules
 *
 *   - Colour literals — `Color(0x…)`, `Color.fromARGB`, `Colors.<name>` — live
 *     in `theme.dart` and nowhere else.
 *   - A widget gets colour from `SakinaPalette.of(context)` or from
 *     `Theme.of(context).colorScheme`, both of which the theme controls.
 *   - The themes hold the colours of the approved design: every colour and
 *     shadow token of `docs/design/app/kit/tokens.css`, night and day, with the
 *     value written there.
 *   - The pairs listed below can be told apart: 4.5:1 where one of them is
 *     words, 3:1 where it is an icon or an edge that carries meaning.
 *
 * ## The deliberate exceptions
 *
 *   - `Colors.transparent` and `Colors.black`/`white` used *with an opacity*
 *     for a scrim or a shadow are not brand colour; they are the absence of
 *     colour, and routing them through the palette would say something untrue
 *     about them. Named here rather than waved through, so the list stays
 *     short and visible.
 */
import { readdirSync, readFileSync, statSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join, relative } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const lib = join(here, "..", "apps/mobile/lib");

let failures = 0;
function check(label, ok, detail = "") {
  if (!ok) failures += 1;
  console.log(`  ${ok ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

function dartFiles(dir) {
  const out = [];
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) out.push(...dartFiles(full));
    else if (entry.endsWith(".dart")) out.push(full);
  }
  return out;
}

/**
 * Where the design is allowed to be defined.
 *
 * `src/ui/themes/` was added deliberately, which is the process BOUNDARIES.md
 * describes for crossing a boundary rather than working around it. A theme's
 * whole job is to decide colours; forcing every new one to add its palette to
 * theme.dart and its wiring somewhere else would split each theme across two
 * files, and a theme you cannot read in one place is a theme somebody gets
 * half-right.
 *
 * The rule that still holds, and is the one that matters: no colour anywhere
 * a *widget* can see it.
 */
const OWNER_FILES = new Set(["src/theme.dart", "src/layout.dart"]);
const OWNER_DIRS = ["src/ui/themes/"];
const owns = (short) =>
  OWNER_FILES.has(short) || OWNER_DIRS.some((dir) => short.startsWith(dir));

/** Shadows and scrims: absence of colour, not brand colour. */
const ALLOWED = [
  /Colors\.transparent/,
  /Colors\.(black|white)(\d*)?\.withOpacity/,
  /Colors\.(black|white)(12|26|38|45|54|70|87)\b/,
];

// Captures any trailing `.withOpacity(` so the allowances below can be tested
// against what the code actually says. Matching the bare literal and then
// asking whether it was followed by an opacity is a question the match cannot
// answer, which is how the scrim in message_actions.dart got flagged.
// The lookbehind matters: without it `Colors\.` also matches the tail of
// a class of our own whose name ends in `Colors`, so every legitimate reference
// to it gets reported as a leak. It does not show while such a class is only
// read inside theme.dart; once themes are in their own files it flags all of
// them.
// `fromRGBO` was missing and is one word from `fromARGB`; `HSLColor` and
// `HSVColor` are the other two ways to say a colour out loud in Flutter. Found
// by writing a file that broke every rule and watching this pass it.
const LITERAL =
  /(?:Color\(0x[0-9a-fA-F]{8}\)|Color\.from(?:ARGB|RGBO)\(|HS[LV]Color\.from[A-Z]\w*\(|(?<![A-Za-z])Colors\.[a-zA-Z0-9]+)(?:\.withOpacity\()?/g;

console.log("\nSakina design system\n");

const offenders = [];
let scanned = 0;

for (const file of dartFiles(lib)) {
  const short = relative(lib, file);
  if (owns(short)) continue;
  scanned += 1;

  const code = readFileSync(file, "utf8")
    .replace(/\/\/[^\n]*/g, "")
    .replace(/\/\*[\s\S]*?\*\//g, "");

  for (const match of code.match(LITERAL) ?? []) {
    if (ALLOWED.some((allowed) => allowed.test(match))) continue;
    offenders.push(`${short}: ${match}`);
  }
}

check(
  "colour is defined in the theme and nowhere else",
  offenders.length === 0,
  offenders.length
    ? `${offenders.slice(0, 6).join("; ")}${offenders.length > 6 ? ` (+${offenders.length - 6})` : ""}`
    : `${scanned} files clean`,
);

// --- the typeface ---------------------------------------------------------
// `fontFamily` named a face the app never shipped, so Flutter asked the
// platform for it and rendered in whatever came back — a different typeface on
// every Android skin. It is a silent failure: the app looks fine to whoever is
// holding it, and wrong to everybody else.
const pubspec = readFileSync(join(lib, "..", "pubspec.yaml"), "utf8");
const declared = (readFileSync(join(lib, "src/theme.dart"), "utf8")
  .match(/static const fontFamily = '([^']+)'/) ?? [])[1];

check(
  "the typeface the theme names is actually bundled",
  Boolean(declared) && new RegExp(`family:\\s*${declared}\\b`).test(pubspec),
  declared
    ? `${declared} — declared in theme.dart and ${
        new RegExp(`family:\\s*${declared}\\b`).test(pubspec) ? "shipped" : "NOT in pubspec"
      }`
    : "theme.dart names no fontFamily",
);

// Every weight the app asks for has to exist as a real file. Flutter will
// happily synthesise a missing one by smearing the nearest, which looks like a
// rendering fault rather than a design.
const usedWeights = new Set(["400"]);
for (const file of dartFiles(lib)) {
  for (const [, w] of readFileSync(file, "utf8").matchAll(/FontWeight\.w(\d00)/g)) {
    usedWeights.add(w);
  }
}
const shipped = new Set([...pubspec.matchAll(/weight:\s*(\d+)/g)].map((m) => m[1]));
const unshipped = [...usedWeights].filter((w) => !shipped.has(w));
check(
  "every weight the app asks for is shipped, not synthesised",
  unshipped.length === 0,
  unshipped.length
    ? `missing ${unshipped.join(", ")} — Flutter would smear the nearest`
    : `${[...shipped].sort().join(", ")}`,
);

// The palette has to actually be reachable, or the rule above just pushes
// people to Theme.of(context) for everything and the palette rots.
const theme = readFileSync(join(lib, "src/theme.dart"), "utf8");
check(
  "SakinaPalette is exposed on the context",
  /static SakinaPalette of\(BuildContext/.test(theme),
  "SakinaPalette.of(context)",
);

// --- the approved design ---------------------------------------------------
// tokens.css is what was approved on the phone. The themes copy it by hand, so
// the two are compared value by value.
const css = readFileSync(
  join(here, "..", "docs/design/app/kit/tokens.css"),
  "utf8",
).replace(/\/\*[\s\S]*?\*\//g, "");

function tokens(selector) {
  const start = css.indexOf(`\n${selector} {`);
  if (start < 0) return {};
  const body = css.slice(start, css.indexOf("\n}", start));
  return Object.fromEntries(
    [...body.matchAll(/--([a-z0-9-]+):\s*([^;]+);/g)].map((m) => [m[1], m[2].trim()]),
  );
}

const camel = (name) => name.replace(/-([a-z0-9])/g, (_, c) => c.toUpperCase());
const hex2 = (n) => Math.round(n).toString(16).padStart(2, "0").toUpperCase();

/** A CSS colour as the eight digits of a Dart `Color`, or null if it is none. */
function argb(value) {
  const hex = value.match(/^#([0-9a-fA-F]{6})$/);
  if (hex) return `FF${hex[1].toUpperCase()}`;
  const rgba = value.match(/^rgba\(\s*(\d+),\s*(\d+),\s*(\d+),\s*([\d.]+)\s*\)$/);
  if (!rgba) return null;
  const [, r, g, b, a] = rgba.map(Number);
  return hex2(a * 255) + hex2(r) + hex2(g) + hex2(b);
}

/** `0 6px 20px rgba(...)` as "x y blur colour". */
function cssShadow(value) {
  const m = value.match(/^(-?\d+)(?:px)?\s+(-?\d+)px\s+(\d+)px\s+(rgba\([^)]*\))$/);
  return m ? `${m[1]} ${m[2]} ${m[3]} ${argb(m[4])}` : null;
}

/** What a theme file holds, in the same names and the same form. */
function themeValues(file) {
  const source = readFileSync(join(lib, file), "utf8").replace(/\/\/[^\n]*/g, "");
  const values = {};
  for (const [, name, value] of source.matchAll(
    /^\s*(\w+): Color\(0x([0-9a-fA-F]{8})\),/gm,
  )) {
    values[name] = value.toUpperCase();
  }
  for (const [, name, ground, ink] of source.matchAll(
    /SakinaGlaze\(\s*'(\w+)',\s*Color\(0x([0-9a-fA-F]{8})\),\s*Color\(0x([0-9a-fA-F]{8})\)/g,
  )) {
    values[camel(`glaze-${name}`)] = ground.toUpperCase();
    values[camel(`glaze-${name}-ink`)] = ink.toUpperCase();
  }
  for (const [, name, body] of source.matchAll(/(shadow\w+):\s*\[([\s\S]*?)\]/g)) {
    const m = body.match(
      /Color\(0x([0-9a-fA-F]{8})\),\s*offset:\s*Offset\((-?\d+),\s*(-?\d+)\),\s*blurRadius:\s*(\d+)/,
    );
    if (m) values[name] = `${m[2]} ${m[3]} ${m[4]} ${m[1].toUpperCase()}`;
  }
  return values;
}

// The drawn pictures are the same in every theme and stand in theme.dart.
const pictures = Object.fromEntries(
  [...theme.matchAll(/static const Color (\w+) = Color\(0x([0-9a-fA-F]{8})\);/g)].map(
    (m) => [m[1], m[2].toUpperCase()],
  ),
);

const shared = tokens("#phone");
const palettes = {};

for (const name of ["night", "day"]) {
  const file = `src/ui/themes/${name}_theme.dart`;
  const held = themeValues(file);
  palettes[name] = held;

  const wanted = { ...shared, ...tokens(`#phone[data-theme=${name}]`) };
  const wrong = [];
  let compared = 0;
  for (const [token, value] of Object.entries(wanted)) {
    const want = token.startsWith("shadow-") ? cssShadow(value) : argb(value);
    // Sizes, corners and times are not colour.
    if (want === null) {
      if (/#[0-9a-fA-F]{3}|rgba?\(/.test(value)) {
        wrong.push(`--${token}: ${value} is written in a way this cannot read`);
      }
      continue;
    }
    compared += 1;
    const field = camel(token);
    const have = token.startsWith("pic-") ? pictures[field] : held[field];
    if (have === undefined) wrong.push(`--${token} is missing (${field})`);
    else if (have !== want) wrong.push(`--${token} is ${want} in the design, ${have} in Dart`);
  }

  check(
    `the ${name} theme holds every colour of the approved design`,
    compared > 40 && wrong.length === 0,
    wrong.length ? wrong.join("; ") : `${compared} tokens`,
  );
}

// --- what can be told apart ------------------------------------------------
const WORDS = 4.5;
const MARKS = 3;

const each = (inks, grounds, least) =>
  inks.flatMap((ink) => grounds.map((ground) => [ink, ground, least]));

const PAIRS = [
  ...each(["ink", "ink2", "accentInk", "lossInk"],
    ["ground", "bar", "raised", "chat", "paper", "menu"], WORDS),
  ...each(["ink", "ink2"], ["field"], WORDS),
  ...each(["ink"], ["fieldBar", "theirs", "theirsIn", "btn", "btnPressed", "pressed"], WORDS),
  ...each(["ink", "lossInk"], ["menuPressed"], WORDS),
  ...each(["lossInk"], ["btn"], WORDS),
  ...each(["mineInk", "mineInk2"], ["mine", "mineIn"], WORDS),
  ...each(["theirsInk2"], ["theirs", "theirsIn"], WORDS),
  ...each(["onAccent"], ["accent", "accentPressed"], WORDS),
  ...each(["onSnack", "snackAction"], ["snack"], WORDS),
  ...each(["onBadgeQuiet"], ["badgeQuiet"], WORDS),
  ...each(["onChip"], ["chip"], WORDS),
  ...["cobalt", "firuza", "ochre", "pomegranate", "pistachio", "clay"].map((g) => [
    camel(`glaze-${g}-ink`), camel(`glaze-${g}`), WORDS,
  ]),
  // Icons and edges that carry meaning.
  ...each(["accent"], ["ground", "bar", "paper", "field"], MARKS),
  ...each(["loss"], ["field", "ground", "paper"], MARKS),
  ...each(["switchOff"], ["ground", "paper"], MARKS),
  ...each(["mountain"], ["ground"], MARKS),
  ...each(["saffron"], ["ground"], MARKS),
  ...each(["mineTrack"], ["mine"], MARKS),
  ...each(["theirsTrack"], ["theirs"], MARKS),
];

/**
 * Pairs the approved design itself has under the line, with the number each one
 * has. They are printed and let through; a different number fails.
 */
const KNOWN = {};

function luminance(value) {
  const [r, g, b] = [2, 4, 6].map((i) => {
    const c = parseInt(value.slice(i, i + 2), 16) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a, b) {
  const [light, dark] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (light + 0.05) / (dark + 0.05);
}

for (const [name, held] of Object.entries(palettes)) {
  const short = [];
  const known = [];
  for (const [ink, ground, least] of PAIRS) {
    if (!held[ink] || !held[ground]) {
      short.push(`${ink} on ${ground}: not in the theme`);
      continue;
    }
    const ratio = contrast(held[ink], held[ground]);
    if (ratio >= least) continue;
    const words = `${ink} on ${ground} ${ratio.toFixed(2)}:1, under ${least}:1`;
    if (KNOWN[`${name} ${ink} on ${ground}`] === ratio.toFixed(2)) known.push(words);
    else short.push(words);
  }
  check(
    `the ${name} theme's words and marks can be told from what is behind them`,
    short.length === 0,
    short.length
      ? short.join("; ")
      : `${PAIRS.length} pairs${known.length ? `, ${known.length} known under the line` : ""}`,
  );
  for (const words of known) console.log(`      known, as approved: ${words}`);
}

console.log("");
console.log(failures === 0 ? "All checks passed.\n" : `${failures} check(s) failed.\n`);
process.exit(failures === 0 ? 0 : 1);
