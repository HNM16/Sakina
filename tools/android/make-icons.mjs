#!/usr/bin/env node
/**
 * Every icon and launch picture of both phone projects, drawn from one
 * description of the mark.
 *
 *   node tools/android/make-icons.mjs
 *
 * The description below is the geometry of SakinaMark in
 * apps/mobile/lib/src/theme.dart, in a box of 100. Change it there and here
 * together, then run this again; the files it writes are kept in the
 * repository. No packages: vectors are written as text and the pictures are
 * rasterised here.
 *
 * The iPhone pictures are here too, so that there is one place that draws.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { crc32, deflateSync } from "node:zlib";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const android = join(root, "apps/mobile/android/app/src");
const assets = join(root, "apps/mobile/ios/Runner/Assets.xcassets");

// ---------------------------------------------------------------- the mark --
// Two halves that hold each other. Black is above and white below; the edge
// between them is an S.
const CORNER = 22;
const EDGE = 5;
const [HIGH, MIDDLE, LOW] = [28.5, 50, 71.5];
const [LEFT, RIGHT] = [40.5, 59.5];
const ROUND = (MIDDLE - HIGH) / 2;

const BLACK = "#0C0C0C";
const WHITE = "#FFFFFF";
// As the app has them in lib/src/ui/themes: the ground of a page and the mark
// on it, so that nothing changes colour when the app takes over.
const NIGHT = "#0C0C0C";
const NIGHT_MARK = "#F2F2F3";
const DAY = "#FBFBFB";
const DAY_MARK = "#151517";

// ------------------------------------------------------------------ vectors --
const n = (value) => Number(value.toFixed(3)).toString();

/** Path data in a box of 100, put where [at] says. */
const placed = ({ scale, x, y }) => ({
  p: (px, py) => `${n(x + px * scale)},${n(y + py * scale)}`,
  r: (r) => `${n(r * scale)},${n(r * scale)}`,
});

/** One half out to [reach] past the box on every side. */
function halfPath(half, at, reach) {
  const { p, r } = placed(at);
  const far = half === "above" ? -reach : 100 + reach;
  return [
    `M${p(100 + reach, far)}`,
    `L${p(100 + reach, HIGH)}`,
    `L${p(LEFT, HIGH)}`,
    `A${r(ROUND)} 0 0 0 ${p(LEFT, MIDDLE)}`,
    `L${p(RIGHT, MIDDLE)}`,
    `A${r(ROUND)} 0 0 1 ${p(RIGHT, LOW)}`,
    `L${p(-reach, LOW)}`,
    `L${p(-reach, far)}`,
    "Z",
  ].join(" ");
}

/** One half with the corners of the tile. */
function tileHalfPath(half, at) {
  const { p, r } = placed(at);
  const c = CORNER;
  return half === "above"
    ? [
        `M${p(0, LOW)}`,
        `L${p(0, c)}`,
        `A${r(c)} 0 0 1 ${p(c, 0)}`,
        `L${p(100 - c, 0)}`,
        `A${r(c)} 0 0 1 ${p(100, c)}`,
        `L${p(100, HIGH)}`,
        `L${p(LEFT, HIGH)}`,
        `A${r(ROUND)} 0 0 0 ${p(LEFT, MIDDLE)}`,
        `L${p(RIGHT, MIDDLE)}`,
        `A${r(ROUND)} 0 0 1 ${p(RIGHT, LOW)}`,
        "Z",
      ].join(" ")
    : [
        `M${p(100, HIGH)}`,
        `L${p(100, 100 - c)}`,
        `A${r(c)} 0 0 1 ${p(100 - c, 100)}`,
        `L${p(c, 100)}`,
        `A${r(c)} 0 0 1 ${p(0, 100 - c)}`,
        `L${p(0, LOW)}`,
        `L${p(RIGHT, LOW)}`,
        `A${r(ROUND)} 0 0 0 ${p(RIGHT, MIDDLE)}`,
        `L${p(LEFT, MIDDLE)}`,
        `A${r(ROUND)} 0 0 1 ${p(LEFT, HIGH)}`,
        "Z",
      ].join(" ");
}

/** The thin edge round the tile, [width] of 100. */
function edgePath(at, width) {
  const { p, r } = placed(at);
  const ring = (inset, sweep) => {
    const [a, z, c] = [inset, 100 - inset, CORNER - inset];
    return [
      `M${p(a + c, a)}`,
      ...(sweep
        ? [
            `L${p(z - c, a)}`,
            `A${r(c)} 0 0 1 ${p(z, a + c)}`,
            `L${p(z, z - c)}`,
            `A${r(c)} 0 0 1 ${p(z - c, z)}`,
            `L${p(a + c, z)}`,
            `A${r(c)} 0 0 1 ${p(a, z - c)}`,
            `L${p(a, a + c)}`,
            `A${r(c)} 0 0 1 ${p(a + c, a)}`,
          ]
        : [
            `A${r(c)} 0 0 0 ${p(a, a + c)}`,
            `L${p(a, z - c)}`,
            `A${r(c)} 0 0 0 ${p(a + c, z)}`,
            `L${p(z - c, z)}`,
            `A${r(c)} 0 0 0 ${p(z, z - c)}`,
            `L${p(z, a + c)}`,
            `A${r(c)} 0 0 0 ${p(z - c, a)}`,
          ]),
      "Z",
    ].join(" ");
  };
  // The two go round in opposite ways, so the inside is left out whichever rule
  // fills them.
  return `${ring(0, true)} ${ring(width, false)}`;
}

/** A vector drawable of [viewport] dp square. */
function vector({ viewport, colour, paths }) {
  return `<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/android/make-icons.mjs. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="${viewport}dp"
    android:height="${viewport}dp"
    android:viewportWidth="${viewport}"
    android:viewportHeight="${viewport}">
${paths
  .map(
    (path) => `    <path
        android:pathData="${path}"
        android:fillColor="${colour}"/>`,
  )
  .join("\n")}
</vector>
`;
}

/** The mark in the middle of [viewport], [size] across. */
const middle = (viewport, size) => ({
  scale: size / 100,
  x: (viewport - size) / 2,
  y: (viewport - size) / 2,
});

/** The mark on a page: one half and the edge, the page shows through the rest. */
const markPaths = (half, at, edge = EDGE) => [tileHalfPath(half, at), edgePath(at, edge)];

// ----------------------------------------------------------------- pictures --
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

/** Signed distance to the border of the tile, [inset] in from its outside. */
function distance(x, y, inset) {
  const half = 50 - inset;
  const radius = CORNER - inset;
  const qx = Math.abs(x - 50) - (half - radius);
  const qy = Math.abs(y - 50) - (half - radius);
  return (
    Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - radius
  );
}

/** Whether a point of the box is over the S. */
function above(x, y) {
  if (y < HIGH) return true;
  if (y > LOW) return false;
  if (y < MIDDLE) return x < LEFT && Math.hypot(x - LEFT, y - (HIGH + ROUND)) > ROUND;
  return x < RIGHT || Math.hypot(x - RIGHT, y - (MIDDLE + ROUND)) < ROUND;
}

/**
 * A PNG of [size] pixels, each point of the mark's box coloured by [paint]: a
 * colour, or null for nothing.
 */
function picture({ size, mark, opaque = false, paint }) {
  const samples = 6;
  const channels = opaque ? 3 : 4;
  const rows = Buffer.alloc(size * (size * channels + 1));
  const unit = mark / 100;
  const start = (size - mark) / 2;

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0];
      let covered = 0;
      for (let sy = 0; sy < samples; sy++) {
        for (let sx = 0; sx < samples; sx++) {
          const colour = paint(
            (x + (sx + 0.5) / samples - start) / unit,
            (y + (sy + 0.5) / samples - start) / unit,
          );
          if (colour === null) continue;
          covered++;
          for (let i = 0; i < 3; i++) sum[i] += colour[i];
        }
      }
      const at = y * (size * channels + 1) + 1 + x * channels;
      for (let i = 0; i < 3; i++) {
        rows[at + i] = covered === 0 ? 0 : Math.round(sum[i] / covered);
      }
      if (!opaque) rows[at + 3] = Math.round((covered / samples ** 2) * 255);
    }
  }

  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
    const out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length, 0);
    body.copy(out, 4);
    out.writeUInt32BE(crc32(body), body.length + 4);
    return out;
  };
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header.set([8, opaque ? 2 : 6, 0, 0, 0], 8);
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header),
    chunk("IDAT", deflateSync(rows, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

// -------------------------------------------------------------------- files --
let written = 0;
function write(path, content) {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, content);
  written++;
}

const json = (value) => `${JSON.stringify(value, null, 2)}\n`;

// Android launcher: a layer of 108 dp of which a mask of the phone's own shape
// leaves the 72 in the middle, and that is the tile. The black runs on past it
// on all sides, for a launcher that shifts the layers against each other. The
// trial app has the same icon; its name says that it is one.
const launcher = halfPath("above", middle(108, 72), 40);
const DENSITIES = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };

for (const folder of ["real", "demo"]) {
  const res = join(android, folder, "res");
  write(
    join(res, "mipmap-anydpi-v26/ic_launcher.xml"),
    `<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/android/make-icons.mjs. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_ground"/>
    <foreground android:drawable="@drawable/ic_launcher_mark"/>
    <monochrome android:drawable="@drawable/ic_launcher_mark"/>
</adaptive-icon>
`,
  );
  write(
    join(res, "drawable/ic_launcher_mark.xml"),
    vector({ viewport: 108, colour: BLACK, paths: [launcher] }),
  );
  write(
    join(res, "values/ic_launcher.xml"),
    `<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/android/make-icons.mjs. -->
<resources>
    <color name="ic_launcher_ground">${WHITE}</color>
</resources>
`,
  );
  // Android 7 has no adaptive icons: the shape is ours, so it has its edge and
  // is whole on a white wallpaper.
  for (const [density, factor] of Object.entries(DENSITIES)) {
    write(
      join(res, `mipmap-${density}/ic_launcher.png`),
      picture({
        size: 48 * factor,
        mark: 42 * factor,
        paint: (x, y) =>
          distance(x, y, 0) > 0
            ? null
            : rgb(above(x, y) || distance(x, y, EDGE) > 0 ? BLACK : WHITE),
      }),
    );
  }
}

// The status bar icon: Android keeps only its shape. The edge is a little
// thicker there, or it would be one pixel.
write(
  join(android, "main/res/drawable/ic_notification.xml"),
  vector({
    viewport: 24,
    colour: "#FFFFFF",
    paths: markPaths("above", middle(24, 20), 7),
  }),
);

// The launch screen: the mark 84 across in the middle, where the opening of the
// app has it (SakinaOpening.mark). A box of 96 dp before Android 12, where a
// layer list draws it, and 288 after, for the system's own splash screen. At
// night the lower half is the light one: black stays above.
const LAUNCH = 84;
for (const [folder, half] of [["drawable", "above"], ["drawable-night", "below"]]) {
  for (const [name, viewport] of [["launch_mark", 96], ["splash_mark", 288]]) {
    write(
      join(android, `main/res/${folder}/${name}.xml`),
      vector({
        viewport,
        colour: "@color/sakina_mark",
        paths: markPaths(half, middle(viewport, LAUNCH)),
      }),
    );
  }
}

// iPhone icon: 1024, no transparency and no corners; the phone rounds it.
write(
  join(assets, "AppIcon.appiconset/AppIcon-1024.png"),
  picture({
    size: 1024,
    mark: 1024,
    opaque: true,
    paint: (x, y) => rgb(above(x, y) ? BLACK : WHITE),
  }),
);
write(
  join(assets, "AppIcon.appiconset/Contents.json"),
  json({
    images: [
      { filename: "AppIcon-1024.png", idiom: "universal", platform: "ios", size: "1024x1024" },
    ],
    info: { author: "xcode", version: 1 },
  }),
);

const dark = [{ appearance: "luminosity", value: "dark" }];
const launchImages = [];
for (const scale of [1, 2, 3]) {
  for (const [suffix, colour, light, appearances] of [
    ["", DAY_MARK, false, undefined],
    ["-dark", NIGHT_MARK, true, dark],
  ]) {
    const filename = `LaunchImage${suffix}@${scale}x.png`;
    write(
      join(assets, "LaunchImage.imageset", filename),
      picture({
        size: 96 * scale,
        mark: LAUNCH * scale,
        paint: (x, y) =>
          distance(x, y, 0) <= 0 && (above(x, y) !== light || distance(x, y, EDGE) > 0)
            ? rgb(colour)
            : null,
      }),
    );
    launchImages.push({ appearances, filename, idiom: "universal", scale: `${scale}x` });
  }
}
write(
  join(assets, "LaunchImage.imageset/Contents.json"),
  json({ images: launchImages, info: { author: "xcode", version: 1 } }),
);

const component = (hex) => {
  const [red, green, blue] = rgb(hex).map((v) => (v / 255).toFixed(4));
  return { "color-space": "srgb", components: { alpha: "1.000", blue, green, red } };
};
write(
  join(assets, "LaunchGround.colorset/Contents.json"),
  json({
    colors: [
      { color: component(DAY), idiom: "universal" },
      { appearances: dark, color: component(NIGHT), idiom: "universal" },
    ],
    info: { author: "xcode", version: 1 },
  }),
);

console.log(`${written} files written`);
