#!/usr/bin/env node
/**
 * The release for Android: an APK per processor, or the bundle for Google Play.
 *
 *   pnpm build:demo                  the trial app (lib/main_demo.dart)
 *   pnpm build:android               the real app; needs API_URL and WS_URL,
 *                                    and the signing key
 *     --bundle                       the bundle Google Play takes, not the APKs
 *     --throwaway-key                sign with this machine's debug key
 *     --check                        read what was built back and compare it with
 *                                    what the shops and we ask for
 *
 * ANDROID_HOME must point at an Android SDK; tools/android/setup.sh makes one.
 */
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, copyFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { dirname, join, resolve } from "node:path";
import { homedir } from "node:os";
import { inflateRawSync } from "node:zlib";

const here = dirname(fileURLToPath(import.meta.url));
const app = resolve(here, "..");
const BUILD_TOOLS = "36.0.0";
const TARGET_SDK = "36";
const PAGE = 16384;
const ID = "tj.sakina.app";

const args = process.argv.slice(2).filter((a) => a !== "--");
const known = ["--demo", "--bundle", "--throwaway-key", "--check"];
const unknown = args.filter((a) => !known.includes(a));
const demo = args.includes("--demo");
const bundle = args.includes("--bundle");
const throwaway = args.includes("--throwaway-key");
const check = args.includes("--check");

function stop(sentence) {
  console.error(`\n  ✗ ${sentence}\n`);
  process.exit(1);
}

if (unknown.length) stop(`I do not know ${unknown.join(" ")}. I know ${known.join(", ")}.`);
if (demo && bundle) stop("The trial app is not in a shop, so it has no bundle.");

let failures = 0;
const expect = (what, ok, detail = "") => {
  console.log(`  ${ok ? "✓" : "✗"} ${what}${detail ? `: ${detail}` : ""}`);
  if (!ok) failures++;
};

// ------------------------------------------------------------- what is needed --
const env = { ...process.env, FLUTTER_SUPPRESS_ANALYTICS: "true" };
const defines = [];

if (!demo) {
  for (const [name, scheme] of [["API_URL", "https://"], ["WS_URL", "wss://"]]) {
    const value = process.env[name];
    if (!value) {
      stop(`The real app needs ${name}: set it to the server's ${scheme} address. The trial app (pnpm build:demo) needs none.`);
    }
    if (!value.startsWith(scheme)) stop(`${name} must begin with ${scheme} in a release.`);
    defines.push(`--dart-define=${name}=${value}`);
  }
  // Optional until there is one: without it the page for a version that is too
  // old has no button.
  const shop = process.env.SHOP_URL;
  if (shop && !shop.startsWith("https://")) stop("SHOP_URL must begin with https://.");
  if (shop) defines.push(`--dart-define=SHOP_URL=${shop}`);
}

if (!demo && !throwaway) {
  const file = process.env.SAKINA_KEY_PROPERTIES ?? join(homedir(), ".sakina", "key.properties");
  const inFile = existsSync(file) ? readFileSync(file, "utf8") : "";
  const missing = ["SAKINA_KEYSTORE", "SAKINA_KEYSTORE_PASSWORD", "SAKINA_KEY_ALIAS", "SAKINA_KEY_PASSWORD"]
    .filter((name) => !process.env[name] && !new RegExp(`^\\s*${name}\\s*[=:]\\s*\\S`, "m").test(inFile));
  if (missing.length) {
    stop(`The real app needs its signing key: set ${missing.join(", ")} in the environment or in ${file}. To try it on your own phone, add --throwaway-key.`);
  }
}

if (throwaway && !demo) env.SAKINA_THROWAWAY_KEY = "1";
else delete env.SAKINA_THROWAWAY_KEY;

const sdk = process.env.ANDROID_HOME;
if (!sdk || !existsSync(sdk)) {
  stop("ANDROID_HOME does not point at an Android SDK. Make one with: tools/android/setup.sh <folder> --accept-licenses");
}
env.ANDROID_SDK_ROOT = sdk;

function findFlutter() {
  const fromRoot = process.env.FLUTTER_ROOT ? join(process.env.FLUTTER_ROOT, "bin", "flutter") : null;
  if (fromRoot && existsSync(fromRoot)) return fromRoot;

  const onPath = spawnSync("which", ["flutter"], { encoding: "utf8" });
  if (onPath.status === 0 && onPath.stdout.trim()) return onPath.stdout.trim();

  for (const guess of [
    join(process.env.HOME ?? "", "flutter", "bin", "flutter"),
    "/opt/flutter/bin/flutter",
    "/usr/local/flutter/bin/flutter",
  ]) {
    if (guess && existsSync(guess)) return guess;
  }
  return null;
}

const flutter = findFlutter();
if (!flutter) stop("No Flutter SDK here. The pinned version is in .claude/hooks/session-start.sh.");

// ---------------------------------------------------------------------- build --
const outputs = join(app, "build", "app", "outputs");
const built = bundle ? join(outputs, "bundle", "release") : join(outputs, "flutter-apk");
// So that nothing left from the other entry point is taken for this one.
if (existsSync(built)) {
  for (const file of readdirSync(built)) {
    if (file.startsWith("app-") && /release\.(apk|aab)/.test(file)) rmSync(join(built, file));
  }
}

const command = bundle
  ? ["build", "appbundle", "--release", ...defines]
  : ["build", "apk", "--release", "--split-per-abi", ...defines];
if (demo) command.push("--target=lib/main_demo.dart");

console.log(`\nSakina: ${demo ? "the trial app" : "the real app"}\n`);
const run = spawnSync(flutter, command, { cwd: app, env, stdio: "inherit" });
if (run.status !== 0) stop("The build failed; Flutter's own words are above.");

const [, version = "0", code = "1"] =
  /^version:\s*([^\s+]+)(?:\+(\d+))?/m.exec(readFileSync(join(app, "pubspec.yaml"), "utf8")) ?? [];
const outDir = join(app, "build", "apk");
mkdirSync(outDir, { recursive: true });
const prefix = demo ? "sakina-trial-" : "sakina-";
for (const file of readdirSync(outDir)) {
  if (file.endsWith(".aab") === bundle && file.startsWith(prefix) && (demo || !file.startsWith("sakina-trial-"))) {
    rmSync(join(outDir, file));
  }
}

if (bundle) {
  const path = join(outDir, `${prefix}${version}.aab`);
  if (!existsSync(join(built, "app-release.aab"))) {
    stop(`Flutter reported success and left no bundle in ${built}.`);
  }
  copyFileSync(join(built, "app-release.aab"), path);
  console.log(`\n  ${(statSync(path).size / 1e6).toFixed(1).padStart(5)} MB  ${path}\n`);
  if (throwaway) console.log("  Signed with this machine's debug key. Google Play does not take it like this.\n");
  if (check) checkBundle(path);
  process.exit(0);
}

const apks = readdirSync(built)
  .map((file) => /^app-(.+)-release\.apk$/.exec(file))
  .filter(Boolean)
  .map(([file, abi]) => {
    const path = join(outDir, `${prefix}${version}-${abi}.apk`);
    copyFileSync(join(built, file), path);
    return { abi, path };
  });
if (!apks.length) stop(`Flutter reported success and left no APK in ${built}.`);

console.log("");
for (const { path } of apks) {
  console.log(`  ${(statSync(path).size / 1e6).toFixed(1).padStart(5)} MB  ${path}`);
}
if (throwaway && !demo) {
  console.log("\n  Signed with this machine's debug key. An app signed like this cannot be");
  console.log("  updated by the real one: a phone takes an update only under the same key.");
}
console.log("");

if (!check) process.exit(0);

// ---------------------------------------------------------------------- check --
const tool = (name) => {
  const path = join(sdk, "build-tools", BUILD_TOOLS, name);
  if (!existsSync(path)) stop(`${path} is not there; run tools/android/setup.sh.`);
  return path;
};
const aapt2 = tool("aapt2");
const zipalign = tool("zipalign");

const say = (tool, list) => {
  const result = spawnSync(tool, list, { encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
  return { ok: result.status === 0, text: `${result.stdout ?? ""}${result.stderr ?? ""}` };
};

/** The files inside an APK or a bundle that [wanted] says yes to. */
function filesIn(path, wanted) {
  const zip = readFileSync(path);
  let end = zip.length - 22;
  while (end >= 0 && zip.readUInt32LE(end) !== 0x06054b50) end--;
  if (end < 0) stop(`${path} is not a zip.`);
  const out = [];
  let at = zip.readUInt32LE(end + 16);
  for (let i = 0; i < zip.readUInt16LE(end + 10); i++) {
    const method = zip.readUInt16LE(at + 10);
    const size = zip.readUInt32LE(at + 20);
    const nameLength = zip.readUInt16LE(at + 28);
    const local = zip.readUInt32LE(at + 42);
    const name = zip.toString("utf8", at + 46, at + 46 + nameLength);
    if (wanted(name)) {
      const start = local + 30 + zip.readUInt16LE(local + 26) + zip.readUInt16LE(local + 28);
      const data = zip.subarray(start, start + size);
      out.push({ name, data: method === 8 ? inflateRawSync(data) : data });
    }
    at += 46 + nameLength + zip.readUInt16LE(at + 30) + zip.readUInt16LE(at + 32);
  }
  return out;
}

/** The native libraries inside an APK or a bundle. */
function libraries(path) {
  return filesIn(path, (name) => /^(base\/)?lib\/.+\.so$/.test(name));
}

/** The smallest alignment of the loaded parts of an ELF file. */
function alignment(elf) {
  const wide = elf[4] === 2;
  const headers = wide ? Number(elf.readBigUInt64LE(0x20)) : elf.readUInt32LE(0x1c);
  const size = elf.readUInt16LE(wide ? 0x36 : 0x2a);
  const count = elf.readUInt16LE(wide ? 0x38 : 0x2c);
  let smallest = Infinity;
  for (let i = 0; i < count; i++) {
    const at = headers + i * size;
    if (elf.readUInt32LE(at) !== 1) continue; // PT_LOAD
    const align = wide ? Number(elf.readBigUInt64LE(at + 48)) : elf.readUInt32LE(at + 28);
    smallest = Math.min(smallest, align);
  }
  return smallest;
}

/** What a bundle must have. Its manifest is a protobuf, so aapt2 cannot read it. */
function checkBundle(path) {
  const manifest = filesIn(path, (name) => name === "base/manifest/AndroidManifest.xml")[0].data;
  // An attribute: its name is field 2, its value field 3.
  const said = (name) => {
    const at = manifest.indexOf(Buffer.concat([Buffer.from([0x12, name.length]), Buffer.from(name), Buffer.from([0x1a])]));
    if (at < 0) return undefined;
    const start = at + name.length + 4;
    return manifest.toString("utf8", start, start + manifest[start - 1]);
  };
  console.log(path.slice(outDir.length + 1));
  expect("id", said("package") === ID, said("package"));
  expect("version code, the same as in every APK", said("versionCode") === code, said("versionCode"));
  expect("target SDK", said("targetSdkVersion") === TARGET_SDK, said("targetSdkVersion"));
  const libs = libraries(path);
  for (const abi of ["arm64-v8a", "armeabi-v7a", "x86_64"]) {
    expect(`${abi} is in it`, libs.some((lib) => lib.name.startsWith(`base/lib/${abi}/`)));
  }
  for (const lib of libs) {
    const align = alignment(lib.data);
    expect(`${lib.name} loads at 16 KB`, align >= PAGE, `${align}`);
  }
  console.log("");
  if (failures) stop(`${failures} of the checks failed.`);
  console.log("All checks passed.\n");
}

const id = demo ? `${ID}.demo` : ID;
const names = demo
  ? { "": "Сакина: проба", "-tg": "Сакина: санҷиш", "-en": "Sakina: trial" }
  : { "": "Сакина", "-tg": "Сакина", "-en": "Sakina" };
// The first five are ours: the last of them only up to Android 9, to put a photo
// among the person's own. The next three come with push: to receive it, to stay
// awake while taking it in, and to know whether there is a network. The last is
// androidx's own, private to this app.
const permissions = [
  "android.permission.INTERNET",
  "android.permission.POST_NOTIFICATIONS",
  "android.permission.CAMERA",
  "android.permission.RECORD_AUDIO",
  "android.permission.WRITE_EXTERNAL_STORAGE",
  "com.google.android.c2dm.permission.RECEIVE",
  "android.permission.WAKE_LOCK",
  "android.permission.ACCESS_NETWORK_STATE",
  `${id}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`,
].sort();

for (const { abi, path } of apks) {
  console.log(`\n${path.slice(outDir.length + 1)}`);
  const badging = say(aapt2, ["dump", "badging", path]).text;
  const found = /^package: name='([^']+)'/m.exec(badging)?.[1];
  expect("id", found === id, found);
  const number = /^package:.* versionCode='(\d+)'/m.exec(badging)?.[1];
  expect("version code, the same as in the bundle", number === code, number);
  for (const [locale, name] of Object.entries(names)) {
    const label = new RegExp(`^application-label${locale}:'(.*)'$`, "m").exec(badging)?.[1];
    expect(`name${locale || " (Russian, the default)"}`, label === name, label);
  }
  const target = /^targetSdkVersion:'(\d+)'/m.exec(badging)?.[1];
  expect("target SDK", target === TARGET_SDK, target);

  const asked = [...say(aapt2, ["dump", "permissions", path]).text.matchAll(/^uses-permission[^:]*: name='([^']+)'/gm)]
    .map((m) => m[1])
    .sort();
  expect("permissions, exactly", asked.join() === permissions.join(), asked.join(", "));

  const libs = libraries(path);
  const abis = [...new Set(libs.map((l) => l.name.split("/")[1]))];
  expect("native code for one processor", abis.length === 1 && abis[0] === abi, abis.join(", "));
  const zip = say(zipalign, ["-c", "-P", "16", "4", path]);
  expect("libraries lie on 16 KB boundaries in the APK (zipalign -P 16)", zip.ok);
  for (const lib of libs) {
    const align = alignment(lib.data);
    expect(`${lib.name} loads at 16 KB`, align >= PAGE, `${align}`);
  }
}

console.log("");
const abis = apks.map((a) => a.abi);
expect("64-bit ARM is built", abis.includes("arm64-v8a"));
expect("32-bit ARM is built", abis.includes("armeabi-v7a"));
console.log("");
if (failures) stop(`${failures} of the checks failed.`);
console.log("All checks passed.\n");
