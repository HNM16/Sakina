#!/usr/bin/env node
/**
 * Every icon and launch picture of both phone projects, drawn from one
 * description of the mark.
 *
 *   node tools/android/make-icons.mjs
 *
 * The description below is the geometry of ChorkhonaMark in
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
const STROKE = 5;
const OUTER = { side: 76, radius: 3, turned: false };
const MIDDLE = { side: 52, radius: 3, turned: true };
const INNER = { side: 34, radius: 3, turned: false };
const CORE = { side: 16, radius: 2, turned: true };
/** How far the drawing reaches across, stroke included. */
const EXTENT = OUTER.side + STROKE;

/** As theme.dart: under 40 logical pixels the inner square is left out. */
function mark({ inner = true, core = true } = {}) {
  return {
    outlines: inner ? [OUTER, MIDDLE, INNER] : [OUTER, MIDDLE],
    filled: core ? [CORE] : [],
  };
}

const NIGHT = "#0C0C0C";
const NIGHT_MARK = "#ECECEC";
const DAY = "#FBFBFB";
const DAY_MARK = "#151515";

// ------------------------------------------------------------------ vectors --
const n = (value) => Number(value.toFixed(3)).toString();

/** A rounded square as path data, turned about its centre if it says so. */
function squarePath({ side, radius, turned }, centre, scale) {
  const h = (side / 2) * scale;
  const r = radius * scale;
  const angle = turned ? Math.PI / 4 : 0;
  const at = (x, y) =>
    `${n(centre + x * Math.cos(angle) - y * Math.sin(angle))},${n(
      centre + x * Math.sin(angle) + y * Math.cos(angle),
    )}`;
  const arc = (x, y) => `A${n(r)},${n(r)} 0 0 1 ${at(x, y)}`;
  return [
    `M${at(-h + r, -h)}`,
    `L${at(h - r, -h)}`,
    arc(h, -h + r),
    `L${at(h, h - r)}`,
    arc(h - r, h),
    `L${at(-h + r, h)}`,
    arc(-h, h - r),
    `L${at(-h, -h + r)}`,
    arc(-h + r, -h),
    "Z",
  ].join(" ");
}

/** A vector drawable of [viewport] dp square with the mark in its middle. */
function vector({ viewport, unit, colour, shape }) {
  const centre = viewport / 2;
  const outlines = shape.outlines.map(
    (s) => `    <path
        android:pathData="${squarePath(s, centre, unit)}"
        android:strokeColor="${colour}"
        android:strokeWidth="${n(STROKE * unit)}"
        android:strokeLineJoin="round"/>`,
  );
  const filled = shape.filled.map(
    (s) => `    <path
        android:pathData="${squarePath(s, centre, unit)}"
        android:fillColor="${colour}"/>`,
  );
  return `<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/android/make-icons.mjs. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="${viewport}dp"
    android:height="${viewport}dp"
    android:viewportWidth="${viewport}"
    android:viewportHeight="${viewport}">
${[...outlines, ...filled].join("\n")}
</vector>
`;
}

// ----------------------------------------------------------------- pictures --
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

/** Signed distance from a point to a rounded square's edge. */
function distance(x, y, half, radius) {
  const qx = Math.abs(x) - (half - radius);
  const qy = Math.abs(y) - (half - radius);
  return (
    Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) +
    Math.min(Math.max(qx, qy), 0) -
    radius
  );
}

/** Whether a point, in mark units from the centre, is inked. */
function inked(shape, x, y) {
  const d = ({ side, radius, turned }) => {
    const c = Math.SQRT1_2;
    const [px, py] = turned ? [c * x + c * y, -c * x + c * y] : [x, y];
    return distance(px, py, side / 2, radius);
  };
  return (
    shape.outlines.some((s) => Math.abs(d(s)) <= STROKE / 2) ||
    shape.filled.some((s) => d(s) <= 0)
  );
}

/**
 * A PNG of [size] pixels. [ground] null leaves what is not inked see-through;
 * [plate] draws the ground as a rounded square of that share of the picture.
 */
function picture({ size, unit, colour, shape, ground = null, plate = null }) {
  const samples = 4;
  const opaque = ground !== null && plate === null;
  const channels = opaque ? 3 : 4;
  const ink = rgb(colour);
  const back = ground === null ? null : rgb(ground);
  const rows = Buffer.alloc(size * (size * channels + 1));

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let marked = 0;
      let covered = 0;
      for (let sy = 0; sy < samples; sy++) {
        for (let sx = 0; sx < samples; sx++) {
          const px = x + (sx + 0.5) / samples - size / 2;
          const py = y + (sy + 0.5) / samples - size / 2;
          const onPlate =
            plate === null
              ? back !== null
              : distance(px, py, (size * plate) / 2, size * 0.21) <= 0;
          if (inked(shape, px / unit, py / unit)) marked++;
          else if (onPlate) covered++;
        }
      }
      const total = marked + covered;
      const at = y * (size * channels + 1) + 1 + x * channels;
      for (let i = 0; i < 3; i++) {
        rows[at + i] =
          total === 0
            ? ink[i]
            : Math.round((ink[i] * marked + (back?.[i] ?? 0) * covered) / total);
      }
      if (!opaque) rows[at + 3] = Math.round((total / samples ** 2) * 255);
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

// Android launcher. The mark keeps inside the circle of 66 in 108 that every
// launcher's mask leaves: its farthest corner is 55 units from the centre.
const ADAPTIVE_UNIT = 33 / 55;
const DENSITIES = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };

for (const [folder, ground, colour, shape] of [
  ["real", NIGHT, NIGHT_MARK, mark()],
  // The trial app: inverted, and the core left open.
  ["demo", DAY, DAY_MARK, mark({ core: false })],
]) {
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
    vector({ viewport: 108, unit: ADAPTIVE_UNIT, colour, shape }),
  );
  write(
    join(res, "values/ic_launcher.xml"),
    `<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/android/make-icons.mjs. -->
<resources>
    <color name="ic_launcher_ground">${ground}</color>
</resources>
`,
  );
  // Android 7 has no adaptive icons.
  for (const [density, factor] of Object.entries(DENSITIES)) {
    write(
      join(res, `mipmap-${density}/ic_launcher.png`),
      picture({
        size: 48 * factor,
        unit: (44 * 0.675 * factor) / EXTENT,
        colour,
        shape,
        ground,
        plate: 44 / 48,
      }),
    );
  }
}

// The status bar icon: white only, and at 24 dp without the inner square.
write(
  join(android, "main/res/drawable/ic_notification.xml"),
  vector({
    viewport: 24,
    unit: 20 / EXTENT,
    colour: "#FFFFFF",
    shape: mark({ inner: false }),
  }),
);

// The launch screen: the mark in a box of 96 dp, the same size before Android
// 12 (a layer list) and after (the system's splash screen, 288 dp wide).
const LAUNCH_UNIT = 96 / 100;
for (const [name, viewport] of [["launch_mark", 96], ["splash_mark", 288]]) {
  write(
    join(android, `main/res/drawable/${name}.xml`),
    vector({ viewport, unit: LAUNCH_UNIT, colour: "@color/sakina_mark", shape: mark() }),
  );
}

// iPhone icon: 1024 with no transparency.
write(
  join(assets, "AppIcon.appiconset/AppIcon-1024.png"),
  picture({
    size: 1024,
    unit: (1024 * 0.62) / EXTENT,
    colour: NIGHT_MARK,
    shape: mark(),
    ground: NIGHT,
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
  for (const [suffix, colour, appearances] of [
    ["", DAY_MARK, undefined],
    ["-dark", NIGHT_MARK, dark],
  ]) {
    const filename = `LaunchImage${suffix}@${scale}x.png`;
    write(
      join(assets, "LaunchImage.imageset", filename),
      picture({ size: 96 * scale, unit: LAUNCH_UNIT * scale, colour, shape: mark() }),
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
