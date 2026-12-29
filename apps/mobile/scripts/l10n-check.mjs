#!/usr/bin/env node
/**
 * Is every user-facing string actually in all three languages?
 *
 *   node apps/mobile/scripts/l10n-check.mjs
 *
 * A missing key does not crash — `t()` falls back to Russian — which is what
 * makes this worth automating. An untranslated Tajik string looks completely
 * normal to anyone reading the app in Russian, and completely broken to the
 * audience the app exists for.
 *
 * There are three tables, held to the same rules: the app's own words in
 * l10n.dart, the prototype's in l10n_screens.dart (generated), and the demo's in
 * demo/demo_words.dart when it exists.
 *
 * It also checks things that are specific to this project:
 *
 *   - the six Tajik Cyrillic characters (ғ ӣ қ ӯ ҳ ҷ) appear in real strings,
 *     so the font choice is exercised by the UI rather than only by a doc;
 *   - no string is so much longer in Tajik than in Russian that a button sized
 *     against Russian would clip it. Tajik runs about a third longer as a rule;
 *     past roughly double, the string wants rewording rather than a wider
 *     button;
 *   - a `{place}` stands in all three languages or in none, and a call with
 *     values names exactly the places of its sentence;
 *   - a sentence about a count, `n('key', …)`, has its three forms.
 */
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const lib = join(here, "../lib");
const source = readFileSync(join(lib, "src/l10n.dart"), "utf8");

let failures = 0;
function check(label, condition, detail = "") {
  if (!condition) failures += 1;
  console.log(`  ${condition ? "✓" : "✗"} ${label}${detail ? ` — ${detail}` : ""}`);
}

const LANGS = ["ru", "tg", "en"];
const FORMS = ["one", "few", "many"];

// ---------------------------------------------------------------------------
// Reading Dart: just enough of it to read a map of strings and the arguments of
// a call.

/** Past a comment or nothing: the next position that holds code. */
function skipBlank(text, i) {
  for (;;) {
    while (i < text.length && /\s/.test(text[i])) i += 1;
    if (text.startsWith("//", i)) {
      const end = text.indexOf("\n", i);
      i = end < 0 ? text.length : end;
    } else if (text.startsWith("/*", i)) {
      const end = text.indexOf("*/", i + 2);
      i = end < 0 ? text.length : end + 2;
    } else {
      return i;
    }
  }
}

/** The string literal at `i`, as {value, end}, or null. */
function literalAt(text, i) {
  if (i >= text.length) return null;
  const raw = text[i] === "r" && (text[i + 1] === "'" || text[i + 1] === '"');
  if (raw) i += 1;
  const quote = text.startsWith("'''", i) || text.startsWith('"""', i)
    ? text.slice(i, i + 3)
    : text[i];
  if (quote[0] !== "'" && quote[0] !== '"') return null;
  let value = "";
  let j = i + quote.length;
  while (j < text.length && !text.startsWith(quote, j)) {
    if (!raw && text[j] === "\\") {
      const next = text[j + 1];
      if (next === "u") {
        const hex = /^\\u(?:\{([0-9a-fA-F]+)\}|([0-9a-fA-F]{4}))/.exec(text.slice(j));
        value += String.fromCodePoint(parseInt(hex[1] ?? hex[2], 16));
        j += hex[0].length;
        continue;
      }
      value += next === "n" ? "\n" : next === "t" ? "\t" : next;
      j += 2;
      continue;
    }
    if (!raw && text[j] === "$" && text[j + 1] === "{") {
      // An interpolation: kept as written, strings inside it and all.
      const end = closing(text, j + 1);
      value += text.slice(j, end + 1);
      j = end + 1;
      continue;
    }
    value += text[j];
    j += 1;
  }
  return { value, end: j + quote.length };
}

/** Where the bracket opened at `i` is closed. */
function closing(text, i) {
  let depth = 0;
  while (i < text.length) {
    i = skipBlank(text, i);
    const literal = literalAt(text, i);
    if (literal) {
      i = literal.end;
      continue;
    }
    if ("([{".includes(text[i])) depth += 1;
    else if (")]}".includes(text[i])) {
      depth -= 1;
      if (depth === 0) return i;
    }
    i += 1;
  }
  return text.length;
}

/** The pieces between the commas that stand directly inside `text`. */
function split(text) {
  const parts = [];
  let start = 0;
  let depth = 0;
  let i = 0;
  while (i < text.length) {
    i = skipBlank(text, i);
    if (i >= text.length) break;
    const literal = literalAt(text, i);
    if (literal) {
      i = literal.end;
      continue;
    }
    if ("([{".includes(text[i])) depth += 1;
    else if (")]}".includes(text[i])) depth -= 1;
    else if (text[i] === "," && depth === 0) {
      parts.push(text.slice(start, i));
      start = i + 1;
    }
    i += 1;
  }
  parts.push(text.slice(start));
  return parts.map((p) => p.slice(skipBlank(p, 0)).trim()).filter((p) => p !== "");
}

/** Every string literal of a piece of code, comments left out. */
function literalsIn(text) {
  const found = [];
  let i = 0;
  while (i < text.length) {
    i = skipBlank(text, i);
    const literal = literalAt(text, i);
    if (literal) {
      found.push(literal.value);
      i = literal.end;
    } else {
      i += 1;
    }
  }
  return found;
}

/**
 * The entries of `const <name> = <…>{ 'key': {'ru': …, 'tg': …, 'en': …}, };`.
 * Null when the file does not declare it.
 */
function readTable(text, name) {
  const declared = new RegExp(`const\\s+${name}\\s*=\\s*<[^={]*>\\s*\\{`).exec(text);
  if (!declared) return null;
  let i = declared.index + declared[0].length;
  const entries = [];
  const bad = (what) => {
    check(`${name} can be read`, false, `${what} after ${entries.at(-1)?.key ?? "the start"}`);
    return entries;
  };
  /** A string, with any written right after it. */
  const string = () => {
    let value = null;
    for (;;) {
      i = skipBlank(text, i);
      const literal = literalAt(text, i);
      if (!literal) return value;
      value = (value ?? "") + literal.value;
      i = literal.end;
    }
  };
  const mark = (ch) => {
    i = skipBlank(text, i);
    if (text[i] !== ch) return false;
    i += 1;
    return true;
  };
  for (;;) {
    if (mark("}")) return entries;
    const key = string();
    if (key === null || !mark(":") || !mark("{")) return bad("an entry of another shape");
    const langs = {};
    while (!mark("}")) {
      const lang = string();
      if (lang === null || !mark(":")) return bad("a language of another shape");
      const value = string();
      if (value === null) return bad("a value that is not a string");
      langs[lang] = value;
      mark(",");
    }
    entries.push({ key, langs });
    mark(",");
  }
}

// ---------------------------------------------------------------------------
const tables = [
  { name: "_strings", file: "src/l10n.dart" },
  { name: "screenWords", file: "src/l10n_screens.dart" },
  { name: "demoWords", file: "src/demo/demo_words.dart" },
];

console.log("\nSakina localisation\n");

/** Every key of every table, with the table it is in. */
const words = new Map();
const inTwo = [];

const places = (sentence) =>
  [...sentence.matchAll(/\{([a-zA-Z_][a-zA-Z0-9_]*)\}/g)].map((m) => m[1]);
const placeSet = (sentence) => [...new Set(places(sentence))].sort().join(" ");

for (const table of tables) {
  const path = join(lib, table.file);
  // The demo's table is checked when it exists; the other two must.
  if (!existsSync(path)) {
    check(`${table.file} is there`, table.name === "demoWords");
    continue;
  }
  const entries = readTable(readFileSync(path, "utf8"), table.name);
  if (entries === null) {
    check(`${table.file} declares ${table.name}`, false);
    continue;
  }

  console.log(`${table.name}: ${entries.length} strings, ${LANGS.length} languages`);

  const values = new Map();
  const duplicates = [];
  const missing = [];
  for (const { key, langs } of entries) {
    if (values.has(key)) duplicates.push(key);
    values.set(key, langs);
    for (const lang of LANGS) {
      if (langs[lang] === undefined) missing.push(`${key} is missing ${lang}`);
    }
    if (words.has(key) && words.get(key).table !== table.name) inTwo.push(key);
    words.set(key, { table: table.name, langs });
  }

  // Dart will not accept two equal keys in a const map — it is a compile error,
  // not a warning. This check exists because JavaScript *will*: `values` is a
  // Map, so without it a second `new_chat` would quietly replace the first and
  // the tree would look healthy right up until something tried to compile it.
  check("no key is defined twice", duplicates.length === 0,
    duplicates.length ? `duplicated: ${duplicates.join(", ")}` : `${values.size} distinct`);

  check("every string exists in all three languages", missing.length === 0,
    missing.length ? `${missing.length} gaps, first: ${missing[0]}` : `${entries.length} complete`);

  // The six characters that decide the font. If none of the UI copy contains
  // them, the font requirement in docs/BRAND.md is untested by the product.
  const tajik = [...values.values()].map((v) => v.tg ?? "").join("");
  const SPECIAL = [..."ғӣқӯҳҷ"];
  const absent = SPECIAL.filter((c) => !tajik.toLowerCase().includes(c));
  // A table with nothing in it yet has no words to hold to this.
  check("the six Tajik characters appear in real UI copy",
    values.size === 0 || absent.length === 0,
    values.size && absent.length ? `never used: ${absent.join(" ")}` : SPECIAL.join(" "));

  // Length. Tajik is reliably the longest of the three and is what buttons get
  // sized against; this catches the case where it is longer than that assumption.
  const overlong = [];
  let worstRatio = 0;
  let worstKey = "";
  for (const [key, v] of values) {
    if (!v.tg || !v.ru) continue;
    const ratio = v.tg.length / Math.max(v.ru.length, 1);
    if (ratio > worstRatio) {
      worstRatio = ratio;
      worstKey = key;
    }
    if (v.tg.length > v.ru.length * 2 && v.tg.length > 24) {
      overlong.push(`${key}: ${v.tg.length} vs ${v.ru.length}`);
    }
  }
  check("no Tajik string is more than twice its Russian length", overlong.length === 0,
    overlong.length ? overlong[0] : `worst is ${worstKey || "none"} at ${worstRatio.toFixed(2)}x`);

  // Russian is the default and the fallback; an empty one is a blank label.
  const empty = [...values.entries()].filter(([, v]) => (v.ru ?? "").trim() === "");
  check("no Russian string is empty", empty.length === 0,
    empty.length ? empty[0][0] : "all present");

  const uneven = [...values.entries()].filter(([, v]) => {
    const sets = LANGS.filter((l) => v[l] !== undefined).map((l) => placeSet(v[l]));
    return new Set(sets).size > 1;
  });
  check("a {place} stands in all three languages or in none", uneven.length === 0,
    uneven.length ? uneven.slice(0, 4).map(([k]) => k).join(", ") : "all even");

  // A sentence about a count comes in three forms. One key that happens to end
  // in such a word is only a name: `arrival.code.error.many`.
  const halves = [];
  for (const key of values.keys()) {
    const form = /^(.+)\.(one|few|many)$/.exec(key);
    if (!form) continue;
    const lacking = FORMS.filter((f) => !values.has(`${form[1]}.${f}`));
    if (lacking.length === 1) halves.push(`${form[1]} lacks ${lacking[0]}`);
  }
  check("every counted sentence has .one, .few and .many", halves.length === 0,
    halves.length ? halves[0] : "all three");
  console.log("");
}

check("no key is in two tables", inTwo.length === 0,
  inTwo.length ? inTwo.slice(0, 4).join(", ") : `${words.size} keys in all`);

// The declared order is the policy — Flutter falls through to the first entry.
const order = source.match(/supportedLocales\s*=\s*\[([^\]]*)\]/s)?.[1] ?? "";
const declared = [...order.matchAll(/Locale\('(\w+)'\)/g)].map((m) => m[1]);
check("Russian is the first supported locale", declared[0] === "ru",
  declared.join(" > "));
check("Tajik is second", declared[1] === "tg", declared.join(" > "));

// ---------------------------------------------------------------------------
// Every key the UI asks for must exist.
//
// This is the check that earns its keep. `t()` returns the KEY ITSELF when it
// misses, so a typo ships as a button labelled "chanel_name" — visible to
// nobody who tests in the language they wrote it in, and visible to everyone
// else.
// ---------------------------------------------------------------------------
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
 * The calls of `t(…)`, `n(…)` and `pick(…)`: which keys they ask for and which
 * values they give.
 *
 * A regex for `t('key')` alone misses the common shape in this codebase —
 * `t(isChannel ? 'channel_name' : 'group_name')` — which is exactly where a
 * typo hides, because only one branch is ever exercised by whoever wrote it.
 * So the whole argument that holds the key is searched for literals.
 */
function callsIn(text) {
  const calls = [];
  const call = /(?<![A-Za-z0-9_$])(t|n|pick)\(/g;
  let i = 0;
  while (i < text.length) {
    // Walk the code, so that nothing in a comment or a string is taken for a call.
    i = skipBlank(text, i);
    const literal = literalAt(text, i);
    if (literal) {
      // A call inside an interpolation is still a call.
      const held = literal.value;
      for (let at = held.indexOf("${"); at >= 0; at = held.indexOf("${", at + 2)) {
        calls.push(...callsIn(held.slice(at + 2, closing(held, at + 1))));
      }
      i = literal.end;
      continue;
    }
    call.lastIndex = i;
    const match = call.exec(text);
    if (!match || match.index !== i) {
      i += 1;
      continue;
    }
    const open = i + match[0].length - 1;
    const end = closing(text, open);
    const args = split(text.slice(open + 1, end));
    const kind = match[1];
    const at = kind === "pick" ? 1 : 0;
    const keys = args[at] === undefined ? [] : literalsIn(args[at]);
    const given = args[kind === "t" ? 1 : 2];
    let values = given === undefined ? [] : null;
    if (given !== undefined) {
      const body = given.replace(/^const\s+/, "");
      if (body.startsWith("{")) {
        values = split(body.slice(1, -1)).map((pair) => literalAt(pair, 0)?.value ?? null);
        // A spread or a name for a key: cannot be told from here.
        if (values.includes(null)) values = null;
      }
    }
    calls.push({ kind, keys, values });
    // On into the arguments, where there may be further calls.
    i = open + 1;
  }
  return calls;
}

const unknown = new Map();
const misfilled = [];
const formless = [];
const usedKeys = new Set();
const KEY = /^[a-z][a-z_0-9]*(\.[a-z_0-9]+)*$/;

for (const file of dartFiles(lib)) {
  const shortName = file.split("/apps/mobile/")[1];
  const text = readFileSync(file, "utf8");
  for (const { kind, keys, values } of callsIn(text)) {
    for (const key of keys) {
      // Built from a number or a name: at least one key has to begin so.
      const built = key.indexOf("$");
      if (built >= 0) {
        const start = key.slice(0, built);
        const family = [...words.keys()].filter((k) => k.startsWith(start));
        if (start && KEY.test(start.replace(/[._]+$/, ""))) {
          if (family.length === 0) unknown.set(key, shortName);
          for (const k of family) usedKeys.add(k);
        }
        continue;
      }
      if (!KEY.test(key)) continue;

      let entry = words.get(key);
      if (kind === "n") {
        const lacking = FORMS.filter((f) => !words.has(`${key}.${f}`));
        if (lacking.length) {
          formless.push(`${key} lacks ${lacking.join(", ")} (${shortName})`);
          continue;
        }
        for (const f of FORMS) usedKeys.add(`${key}.${f}`);
        entry = words.get(`${key}.many`);
      } else {
        usedKeys.add(key);
        if (!entry) unknown.set(key, shortName);
      }
      if (!entry || values === null) continue;

      let wanted = [...new Set(places(entry.langs.ru ?? ""))];
      let given = values;
      if (kind === "n") {
        // The count fills {n} by itself.
        wanted = wanted.filter((p) => p !== "n");
        given = given.filter((p) => p !== "n");
      }
      if ([...wanted].sort().join() !== [...given].sort().join()) {
        misfilled.push(`${key} has {${wanted.join("} {")}}, given ${given.join(", ") || "nothing"} (${shortName})`);
      }
    }
  }

  // The files of words and errors also name keys in plain tables.
  if (/\/src\/l10n_[a-z_]+\.dart$/.test(file) && !file.endsWith("l10n_screens.dart")) {
    for (const literal of literalsIn(text)) {
      if (!/^(app|arrival|conversations|kit|people|you)\.[a-z0-9_.]+[a-z0-9]$/.test(literal)) continue;
      const forms = FORMS.every((f) => words.has(`${literal}.${f}`));
      if (!words.has(literal) && !forms) unknown.set(literal, shortName);
      else usedKeys.add(literal);
    }
  }
}

check("every key the UI asks for is defined", unknown.size === 0,
  unknown.size
    ? [...unknown].slice(0, 4).map(([k, f]) => `${k} (${f})`).join(", ")
    : `${usedKeys.size} of ${words.size} keys reached from the UI`);
check("every n('key') has its three forms", formless.length === 0,
  formless.length ? formless.slice(0, 3).join("; ") : "all there");
check("the values given to a sentence are its places", misfilled.length === 0,
  misfilled.length ? misfilled.slice(0, 3).join("; ") : "all match");

// Not a failure: a string may land just ahead of the screen that uses it.
const unused = [...words.keys()].filter((k) => !usedKeys.has(k));
if (unused.length) {
  console.log(`  · ${unused.length} defined but unused: ${unused.slice(0, 8).join(", ")}`);
}

console.log(failures === 0 ? "\nAll checks passed.\n" : `\n${failures} check(s) failed.\n`);
process.exit(failures === 0 ? 0 : 1);
