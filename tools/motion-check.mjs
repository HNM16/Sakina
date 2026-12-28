#!/usr/bin/env node
/**
 * Does every animation in the app have a path that removes it?
 *
 *   node tools/motion-check.mjs
 *
 * Guardrail G2 in the design-tells skill is explicit: motion without a
 * `prefers-reduced-motion` path is a defect, not a preference — and shortening
 * an animation is not the same as disabling it. `apps/mobile/lib/src/motion.dart`
 * exists so that branch is written once. Nothing enforced it, which is how a
 * guardrail decays: the first twelve widgets use the helper and the thirteenth
 * forgets, and nobody notices because the person who would notice has the
 * setting switched off.
 *
 * Two rules, both deliberately file-level rather than expression-level. A
 * precise rule would need a Dart parser; these are coarse enough to be honest
 * about what they check and strict enough to catch the actual failure, which is
 * somebody adding an animation and not thinking about the setting at all.
 *
 *   1. A file that animates must reference the reduce-motion gate.
 *   2. A `duration:` or `reverseDuration:` argument must come from the
 *      vocabulary, not from a hand-written Duration — otherwise rule 1 is
 *      satisfied by a file that gates one animation and hardcodes the next. The
 *      files that move pages, sheets and sections have their times in timers
 *      and simulations as well, so those hold no hand-written Duration at all.
 *   3. A file that animates must declare *which* motion it is, with a
 *      `MOTION:` line naming one of the kinds below.
 *   4. SECTION means that the strip moves sideways. Nothing in `src/ui/` that
 *      declares it fades or scales a section on the way.
 *
 * Rule 3 is about a different failure from the other two, and a worse one.
 * `docs/MOTION.md` says the light pass fires once, on success, and never while
 * waiting — that is the whole reason it means "delivered". Nothing stopped a
 * new animation from using it as a loading shimmer, at which point it means
 * nothing anywhere, including in the places that were right. The same goes for
 * the two that travel sideways: a page comes over another one, with the bar
 * under it, and the strip moves sections side by side, with the bar standing
 * still.
 *
 * So an animation has to say what it is. Adding one is then a choice between
 * declaring an existing kind — and inheriting its rules — or adding a kind to
 * the list, which is a deliberate act visible in the diff rather than a
 * meaning quietly borrowed.
 */
import { readdirSync, readFileSync, statSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join, relative } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..");
const lib = join(root, "apps/mobile/lib");

let failures = 0;
function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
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

/** Anything that moves pixels over time. */
const ANIMATION_APIS = [
  "AnimationController",
  "TweenAnimationBuilder",
  "AnimatedContainer",
  "AnimatedOpacity",
  "AnimatedPadding",
  "AnimatedPositioned",
  "AnimatedAlign",
  "AnimatedSize",
  "AnimatedSwitcher",
  "AnimatedDefaultTextStyle",
  "AnimatedCrossFade",
  "SlideTransition",
  "FadeTransition",
  "ScaleTransition",
  "RotationTransition",
  "SizeTransition",
  ".animateTo(",
  ".repeat(",
  ".fling(",
  ".forward(",
  ".reverse(",
  // The two that drive a controller with a place instead of a time.
  ".animateWith(",
  ".animateBackWith(",
  // All added after a deliberately illegal file passed every rule. Each one is
  // a way to move pixels that the list did not recognise, and an unrecognised
  // file was exempt from *all three* rules, not just this one.
  "AnimatedScale",
  "AnimatedRotation",
  "AnimatedSlide",
  "AnimatedFractionallySizedBox",
  "AnimatedTheme",
  "AnimatedPhysicalModel",
  "DecoratedBoxTransition",
  "AlignTransition",
  "RelativePositionedTransition",
  "AnimatedIcon",
  "AnimatedList",
  // The stock spinners. They are the most frequent animation in most apps and
  // were the most frequent in this one — seven of them, none reaching the
  // reduce-motion gate, while docs/MOTION.md said every primitive had a path
  // that removes it.
  "CircularProgressIndicator",
  "LinearProgressIndicator",
  "RefreshProgressIndicator",
];

/**
 * Expressions a `duration:` is allowed to be.
 *
 * `widget.duration` and `_duration` pass because they are parameters — the
 * value came from somewhere else, and that somewhere is subject to the same
 * rules. The vocabulary's own constants pass because reading
 * `SakinaMotion.travel` at a call site that is already gated is the intended
 * pattern.
 */
const ALLOWED_DURATION = [
  // Anything from the vocabulary. Deliberately not a list of names — an
  // allowlist that has to be edited every time a token is added is one that
  // gets loosened in a hurry the first time it blocks somebody.
  /\bSakinaMotion\.\w+/,
  /\.motion\s*\(/, // SakinaLayout.motion(), which gates internally
  /widget\.duration\b/,
  /Duration\.zero\b/,
  /_duration\b/,
];

/**
 * The kinds of motion this app has, and what each one means.
 *
 * Keep it short. A vocabulary of seven is a vocabulary; a vocabulary of twenty
 * is a synonym list, and synonyms are how a motion language stops meaning
 * anything.
 */
const MOTION_KINDS = {
  "ТОБ": "the light pass — fires once when something becomes true, never loops",
  "НАФАС": "the breath — the object in doubt expresses its own waiting",
  "ЧАРХ": "the mark at work — its black and white change places",
  PAGE: "hierarchical navigation — full-width travel meaning deeper, or back",
  SECTION: "lateral navigation — the strip moves sideways, nothing fades",
  ENTRANCE: "a one-shot arrival of a row or a bubble",
  GESTURE: "motion that tracks a finger and settles when released",
};

/** Rule 2, the strict half: no `Duration(…)` of their own anywhere. */
const NO_DURATIONS = new Set([
  "src/ui/page_route.dart",
  "src/ui/sheet.dart",
  "src/ui/shell.dart",
  "src/ui/tab_bar.dart",
]);

/** Rule 4: what a section on the strip never does. */
const FADES =
  /\b(FadeTransition|ScaleTransition|AnimatedOpacity|AnimatedSwitcher|AnimatedCrossFade|ZoomPageTransitionsBuilder)\b/;

const DECLARATION = /MOTION:\s*([^\n—-]+)/g;

/** The gate itself, in any of its forms. */
const GATE = /SakinaMotion\.(reduced|duration|curve|staggerFor)\s*\(|\.motion\s*\(|animationsDisabled|disableAnimations/;

/**
 * Files exempt from rule 1, with a reason each.
 *
 * motion.dart defines the gate, so requiring it to call itself is circular.
 * Nothing else is exempt; if this list grows, the rule is being worked around
 * rather than followed.
 */
const EXEMPT = new Set(["src/motion.dart"]);

console.log("\nSakina motion\n");

const files = dartFiles(lib);
const ungated = [];
const rawDurations = [];
const undeclared = [];
const loopedLight = [];
const fadingSections = [];
const unknownKinds = [];
let animatingFiles = 0;

for (const file of files) {
  const source = readFileSync(file, "utf8");
  const short = relative(lib, file);

  // Comments would otherwise satisfy the gate by talking about it.
  const code = source
    .replace(/\/\/[^\n]*/g, "")
    .replace(/\/\*[\s\S]*?\*\//g, "");

  // Rule 2 first, and for *every* file. A hand-written duration is a hazard
  // whether or not this script recognises what is being animated with it, and
  // gating it behind recognition meant an unknown API bought exemption from
  // the timing rule too.
  if (!EXEMPT.has(short)) {
    for (const match of code.matchAll(/\b(duration|reverseDuration):\s*([^,\n)]+)/g)) {
      const expression = match[2].trim();
      if (ALLOWED_DURATION.some((pattern) => pattern.test(expression))) continue;
      rawDurations.push(`${short}: ${match[1]}: ${expression}`);
    }
    if (NO_DURATIONS.has(short)) {
      for (const match of code.matchAll(/\bDuration\s*\([^)]*\)/g)) {
        rawDurations.push(`${short}: ${match[0]}`);
      }
    }
  }

  const animates = ANIMATION_APIS.some((api) => code.includes(api));
  if (!animates) continue;
  animatingFiles += 1;

  if (!EXEMPT.has(short) && !GATE.test(code)) {
    ungated.push(short);
  }

  // Rule 3. Read from `source`, not `code`: the declaration is a comment, and
  // stripping comments is exactly what would hide it.
  if (!EXEMPT.has(short)) {
    const declared = [...source.matchAll(DECLARATION)].map((m) => m[1].trim());
    if (declared.length === 0) {
      undeclared.push(short);
    } else {
      for (const kind of declared) {
        if (!(kind in MOTION_KINDS)) unknownKinds.push(`${short}: ${kind}`);
      }
      // BOUNDARIES.md says rule 3 exists because "nothing stopped a new
      // animation from using [the light pass] as a loading shimmer". Checking
      // the *name* never checked that. This does: a file that declares ТОБ and
      // nothing else must not loop.
      if (declared.includes("SECTION") && short.startsWith("src/ui/") && FADES.test(code)) {
        fadingSections.push(`${short}: ${code.match(FADES)[1]}`);
      }
      const onlyLight = declared.length === 1 && declared[0] === "ТОБ";
      if (onlyLight && /\.repeat\(|repeat\s*\(\s*reverse/.test(code)) {
        loopedLight.push(short);
      }
    }
  }
}

console.log(`${files.length} files, ${animatingFiles} of them animate`);
console.log("");

check("every animating file reaches the reduce-motion gate", ungated.length === 0,
  ungated.length ? ungated.join(", ") : `${animatingFiles} files`);

check("every duration comes from the motion vocabulary", rawDurations.length === 0,
  rawDurations.length ? rawDurations.slice(0, 3).join(" | ") : "no hand-written durations");

// The vocabulary has to actually exist and export what the rules assume.
const motionSource = readFileSync(join(lib, "src/motion.dart"), "utf8");
check(
  "every animating file declares which motion it is",
  undeclared.length === 0,
  undeclared.length
    ? `${undeclared.join(", ")} — add a "MOTION: <kind>" line`
    : `${animatingFiles} files declared`,
);

check(
  "the light pass never loops",
  loopedLight.length === 0,
  loopedLight.length
    ? `${loopedLight.join(", ")} — ТОБ fires once, on success. A looping one is a shimmer, and a shimmer means "waiting", which is the opposite`
    : "ТОБ stays a single crossing",
);

check(
  "the strip of sections moves and nothing on it fades",
  fadingSections.length === 0,
  fadingSections.length ? fadingSections.join("; ") : MOTION_KINDS.SECTION,
);

check(
  "every declared motion is one of the known kinds",
  unknownKinds.length === 0,
  unknownKinds.length
    ? `${unknownKinds.join("; ")} — known: ${Object.keys(MOTION_KINDS).join(", ")}`
    : Object.keys(MOTION_KINDS).join(", "),
);

for (const symbol of [
  "SakinaMotion",
  "SakinaHaptics",
  "SakinaReduceMotion",
  "reduced(",
  "staggerFor(",
]) {
  check(`motion.dart defines ${symbol.replace("(", "")}`, motionSource.includes(symbol));
}

// Returning exactly zero is the whole point of G2 — a short animation is still
// an animation. This catches somebody "fixing" a jarring cut by softening it.
check("the gate returns Duration.zero rather than something small",
  /reduced\(context\)\s*\?\s*Duration\.zero/.test(motionSource),
  "shortening is not disabling");

console.log(
  failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) failed.\n`,
);
process.exit(failures === 0 ? 0 : 1);
