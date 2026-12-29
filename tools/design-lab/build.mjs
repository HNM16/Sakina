#!/usr/bin/env node
/**
 * Assembles the design prototype.
 *
 *   node tools/design-lab/build.mjs            dev page: docs/design/app/dev.html
 *   node tools/design-lab/build.mjs --bundle   one self-contained file, for a phone
 *
 * Departments add files under docs/design/app/screens/<dept>/ and nothing else
 * has to change: the list of screens is the directory listing.
 */
import { existsSync, readFileSync, writeFileSync, readdirSync, statSync, mkdirSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const app = join(root, "docs/design/app");
export const walk = (dir, ext) =>
  readdirSync(dir).sort().flatMap((n) => {
    const f = join(dir, n);
    return statSync(f).isDirectory() ? walk(f, ext) : f.endsWith(ext) ? [f] : [];
  });

export function build({ out = "dev.html" } = {}) {
  const icons = {};
  for (const f of walk(join(app, "icons"), ".svg")) {
    const name = f.split("/").pop().replace(".svg", "");
    icons[name] = readFileSync(f, "utf8").match(/<path[^>]*d="([^"]+)"/)?.[1] ?? "";
  }
  writeFileSync(join(app, "kit/icons.js"), `window.Sakina.icons=${JSON.stringify(icons)};\n`);
  const js = walk(join(app, "screens"), ".js").map((f) => relative(app, f));
  const css = walk(join(app, "screens"), ".css").map((f) => relative(app, f));
  // The iPhone team and the Android team each own a folder in the kit. Their style sheets say whose they are
  // (data-kit), and runtime.js keeps the other platform's switched off.
  const teams = ["ios", "android"].map((p) => join(app, "kit", p)).filter(existsSync);
  const own = (ext) => teams.flatMap((d) => walk(d, ext)).map((f) => relative(app, f));
  const html = readFileSync(join(app, "index.html"), "utf8")
    .replace("<!--PLATFORM-CSS-->", own(".css").map((c) => `<link rel="stylesheet" href="${c}" data-kit="${c.split("/")[1]}">`).join("\n"))
    .replace("<!--PLATFORM-JS-->", own(".js").map((s) => `<script src="${s}"></script>`).join("\n"))
    .replace("<!--SCREEN-CSS-->", css.map((c) => `<link rel="stylesheet" href="${c}">`).join("\n"))
    .replace("<!--SCREENS-->", js.map((s) => `<script src="${s}"></script>`).join("\n"));
  writeFileSync(join(app, out), html);
  return { js, css, html };
}

export function bundle(target) {
  const { html } = build();
  const used = new Set();
  const everything = [...walk(join(app, "screens"), ".js"), join(app, "kit/kit.js"), join(app, "data/world.js"), ...["ios", "android"].map((p) => join(app, "kit", p)).filter(existsSync).flatMap((d) => walk(d, ".js"))]
    .map((f) => readFileSync(f, "utf8")).join("\n");
  const all = JSON.parse(readFileSync(join(app, "kit/icons.js"), "utf8").replace("window.Sakina.icons=", "").replace(/;\s*$/, ""));
  for (const k of Object.keys(all)) if (everything.includes(k.replace("-fill", ""))) used.add(k);
  const slim = Object.fromEntries([...used].map((k) => [k, all[k]]));
  const about = "A tappable design prototype of Sakina, a messenger for Tajikistan in the shape of Telegram. "
    + "Open it with sample chats or start as a new person, look at it as on Android or on an iPhone, in Russian, Tajik or English. "
    + "Every person and message in it is made up, and nothing typed is sent anywhere.";
  const page = html
    // The bench's own page goes in; the specimens of buttons and colours stay with the team.
    .replace("</title>", `</title>\n<meta name="claude:search" content="${about}">`)
    .replace(/<(script src|link rel="stylesheet" href)="screens\/systems\/[^>]+>(<\/script>)?\n?/g, "")
    .replace("</body>", '<script src="kit/start.js"></script>\n</body>')
    .replace(/<link rel="stylesheet" href="([^"]+)"( data-kit="\w+")?>/g, (_, h, kit = "") => {
      let css = readFileSync(join(app, h), "utf8");
      css = css.replace(/url\('([^']+\.ttf)'\)/g, (_, u) =>
        `url(data:font/ttf;base64,${readFileSync(join(app, dirname(h), u)).toString("base64")})`);
      return `<style${kit}>${css}</style>`;
    })
    .replace(/<script src="([^"]+)"><\/script>/g, (_, s) => {
      const body = s === "kit/icons.js" ? `window.Sakina.icons=${JSON.stringify(slim)};` : readFileSync(join(app, s), "utf8");
      return `<script>${body.replaceAll("</script>", "<\\/script>")}</script>`;
    });
  mkdirSync(dirname(target), { recursive: true });
  writeFileSync(target, page);
  return page.length;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv.includes("--bundle")) {
    const target = join(root, "docs/design/sakina-prototype.html");
    console.log(`${relative(root, target)}  ${(bundle(target) / 1024).toFixed(0)} KB`);
  } else {
    const { js, css } = build();
    console.log(`docs/design/app/dev.html  ${js.length} screen files, ${css.length} stylesheets`);
  }
}
