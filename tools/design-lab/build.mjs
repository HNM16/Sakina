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
import { readFileSync, writeFileSync, readdirSync, statSync, mkdirSync } from "node:fs";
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
  const html = readFileSync(join(app, "index.html"), "utf8")
    .replace("<!--SCREEN-CSS-->", css.map((c) => `<link rel="stylesheet" href="${c}">`).join("\n"))
    .replace("<!--SCREENS-->", js.map((s) => `<script src="${s}"></script>`).join("\n"));
  writeFileSync(join(app, out), html);
  return { js, css, html };
}

export function bundle(target) {
  const { html } = build();
  const used = new Set();
  const everything = [...walk(join(app, "screens"), ".js"), join(app, "kit/kit.js"), join(app, "data/world.js")]
    .map((f) => readFileSync(f, "utf8")).join("\n");
  const all = JSON.parse(readFileSync(join(app, "kit/icons.js"), "utf8").replace("window.Sakina.icons=", "").replace(/;\s*$/, ""));
  for (const k of Object.keys(all)) if (everything.includes(k.replace("-fill", ""))) used.add(k);
  const slim = Object.fromEntries([...used].map((k) => [k, all[k]]));
  const page = html
    .replace(/<link rel="stylesheet" href="([^"]+)">/g, (_, h) => {
      let css = readFileSync(join(app, h), "utf8");
      css = css.replace(/url\('([^']+\.ttf)'\)/g, (_, u) =>
        `url(data:font/ttf;base64,${readFileSync(join(app, dirname(h), u)).toString("base64")})`);
      return `<style>${css}</style>`;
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
