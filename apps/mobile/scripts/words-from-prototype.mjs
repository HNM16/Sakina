#!/usr/bin/env node
/**
 * Takes the words of the approved prototype into the app.
 *
 *   pnpm words:take            write apps/mobile/lib/src/l10n_screens.dart
 *   pnpm words:take --check    fail if that file is not what the prototype says
 *
 * The prototype's own words files, and the `strings` calls of kit.js, are run in
 * node's vm with a small stand-in for window.Sakina that collects what they
 * give. Calls and Explore are closed, so a sentence that changes with them takes
 * its closed form. The keys keep the prototype's names, sorted.
 *
 * Left out, and listed on the terminal: screens/systems (the specimen sheet),
 * words that speak of the prototype itself, and words that only the closed
 * screens use.
 *
 * It reads docs/design/app and writes nothing there.
 */
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import vm from "node:vm";

const here = dirname(fileURLToPath(import.meta.url));
const app = join(here, "../../../docs/design/app");
const out = join(here, "../lib/src/l10n_screens.dart");
const check = process.argv.includes("--check");

const LANGS = ["ru", "tg", "en"];
const CLOSED_SECTIONS = ["calls", "explore"];
/** The files that draw the screens of those sections. */
const CLOSED_SCREENS = [
  "screens/people/b-call.js",
  "screens/people/b-calls.js",
  "screens/people/b-explore.js",
];
/** Words about the prototype, which the app has nothing to say with. */
const OF_THE_PROTOTYPE = {
  "conversations.file_opens": "says that this is a sample and what the app will do",
  "kit.sample": "the label on a drawn sample picture",
};

function fail(message) {
  console.error(`words-from-prototype: ${message}`);
  process.exit(1);
}

function jsFiles(dir) {
  const found = [];
  for (const entry of readdirSync(dir).sort()) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) found.push(...jsFiles(full));
    else if (entry.endsWith(".js")) found.push(full);
  }
  return found;
}

const name = (file) => relative(app, file).split("\\").join("/");
const screenFiles = jsFiles(join(app, "screens"));
const wordsFiles = screenFiles.filter(
  (f) => f.endsWith("words.js") && !name(f).startsWith("screens/systems/"),
);
if (wordsFiles.length === 0) fail(`no words files under ${app}/screens`);

// ---------------------------------------------------------------------------
// Running the words.

/** The `strings(…)` calls of a file that does much else besides. */
function stringsCalls(source) {
  const calls = [];
  const start = /\bS\.strings\(\{/g;
  let match;
  while ((match = start.exec(source)) !== null) {
    let i = match.index + match[0].length - 1;
    let depth = 1;
    while (i < source.length && depth > 0) {
      const ch = source[i];
      if (ch === "'" || ch === '"' || ch === "`") {
        for (i += 1; i < source.length && source[i] !== ch; i += 1) {
          if (source[i] === "\\") i += 1;
        }
      } else if (source.startsWith("//", i)) {
        i = source.indexOf("\n", i);
        if (i < 0) break;
      } else if (source.startsWith("/*", i)) {
        i = source.indexOf("*/", i + 2) + 1;
      } else if (ch === "(" || ch === "{" || ch === "[") {
        depth += 1;
      } else if (ch === ")" || ch === "}" || ch === "]") {
        depth -= 1;
      }
      i += 1;
    }
    if (depth !== 0) fail("a strings(…) call in kit.js does not close");
    calls.push(source.slice(match.index, i));
  }
  return calls;
}

const words = new Map();
const from = new Map();
let running = "";

const Sakina = {
  world: {},
  open: (section) => !CLOSED_SECTIONS.includes(section),
  strings(table) {
    for (const [key, value] of Object.entries(table)) {
      for (const lang of LANGS) {
        if (typeof value[lang] !== "string" || value[lang] === "") {
          fail(`${key} has no ${lang} (${running})`);
        }
      }
      const entry = LANGS.map((lang) => value[lang]);
      const known = words.get(key);
      if (known && JSON.stringify(known) !== JSON.stringify(entry)) {
        fail(`${key} is given twice with different words (${from.get(key)} and ${running})`);
      }
      words.set(key, entry);
      from.set(key, running);
    }
  },
};

const context = vm.createContext({ Sakina, window: { Sakina } });
for (const file of wordsFiles) {
  running = name(file);
  vm.runInContext(readFileSync(file, "utf8"), context, { filename: running });
}
running = "kit/kit.js";
const kit = stringsCalls(readFileSync(join(app, running), "utf8"));
if (kit.length === 0) fail("kit.js has no strings(…) call");
vm.runInContext(
  `(() => { const S = window.Sakina; const w = (ru, tg, en) => ({ ru, tg, en });\n${kit.join(";\n")};\n})();`,
  context,
  { filename: running },
);

// ---------------------------------------------------------------------------
// Who uses a key: by its whole name, or by a beginning it is built from.

const uses = [...screenFiles, ...jsFiles(join(app, "kit"))]
  .filter((f) => !f.endsWith("words.js"))
  .map((f) => ({ file: name(f), source: readFileSync(f, "utf8") }));
for (const closed of CLOSED_SCREENS) {
  if (!existsSync(join(app, closed))) fail(`the closed screen ${closed} is not there`);
}

const literals = uses.map(({ file, source }) => ({
  file,
  whole: new Set([...source.matchAll(/['"`]([a-z][a-z_0-9]*(?:\.[a-z_0-9]+)+)['"`]/g)].map((m) => m[1])),
  starts: [...source.matchAll(/['"`]((?:[a-z][a-z_0-9]*\.)+)(?:['"`]\s*\+|\$\{)/g)].map((m) => m[1]),
}));

const usersOf = (key) =>
  literals
    .filter((u) => u.whole.has(key) || u.starts.some((s) => key.startsWith(s)))
    .map((u) => u.file);

const left = [];
for (const key of [...words.keys()].sort()) {
  let why = OF_THE_PROTOTYPE[key];
  if (!why) {
    const users = usersOf(key);
    if (users.length > 0 && users.every((f) => CLOSED_SCREENS.includes(f))) {
      why = `only in ${users.join(", ")}, which is closed`;
    }
  }
  if (why) {
    left.push([key, why]);
    words.delete(key);
  }
}

// ---------------------------------------------------------------------------
// Writing.

const dart = (text) =>
  `'${text
    .replace(/\\/g, "\\\\")
    .replace(/'/g, "\\'")
    .replace(/\$/g, "\\$")
    .replace(/\n/g, "\\n")
    .replace(/[^\S \\]/g, (c) => `\\u${c.charCodeAt(0).toString(16).padStart(4, "0")}`)}'`;

const lines = [...words.keys()]
  .sort()
  .map((key) => {
    const value = words.get(key);
    return `  ${dart(key)}: {${LANGS.map((lang, i) => `'${lang}': ${dart(value[i])}`).join(", ")}},`;
  });

const text = [
  "// Generated by apps/mobile/scripts/words-from-prototype.mjs (pnpm words:take)",
  "// from the words of docs/design/app. Do not edit: change the prototype's words",
  "// and take them again.",
  "",
  "const screenWords = <String, Map<String, String>>{",
  ...lines,
  "};",
  "",
].join("\n");

console.log(`\nWords of the prototype\n`);
console.log(`  ${words.size} keys taken from ${wordsFiles.length} words files and kit.js`);
console.log(`  ${left.length} left out:`);
for (const [key, why] of left) console.log(`    ${key}: ${why}`);
const specimen = screenFiles
  .filter((f) => name(f).startsWith("screens/systems/"))
  .flatMap((f) => stringsCalls(readFileSync(f, "utf8")))
  .flatMap((call) => [...call.matchAll(/^\s*'([a-z_0-9.]+)':/gm)].map((m) => m[1]));
console.log(`  ${specimen.length} more left out, those of screens/systems, the specimen sheet:`);
console.log(`    ${specimen.join(" ")}`);

const before = existsSync(out) ? readFileSync(out, "utf8") : "";
if (check) {
  if (before !== text) {
    const now = new Set(before.split("\n"));
    const differing = lines.filter((line) => !now.has(line)).slice(0, 5);
    console.error("\nl10n_screens.dart is not what the prototype says. Run pnpm words:take.");
    for (const line of differing) console.error(`  new or changed: ${line.trim().slice(0, 90)}`);
    process.exit(1);
  }
  console.log("\n  l10n_screens.dart is up to date.\n");
} else if (before === text) {
  console.log("\n  l10n_screens.dart was up to date already.\n");
} else {
  writeFileSync(out, text);
  console.log("\n  wrote apps/mobile/lib/src/l10n_screens.dart\n");
}
