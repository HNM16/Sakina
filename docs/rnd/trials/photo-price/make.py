#!/usr/bin/env python3
"""Makes the pictures for the photo-price trial. Nothing leaves this computer.

    python3 -I make.py photos          # photos = a folder of real pictures

Writes set.js (read by index.html) and on-phone.html (one file with everything
in it, to open on a phone). Both hold the pictures: keep them off the internet
and delete them after the trial. .gitignore keeps them out of the repository.

A file's name says what it is, with any of these words, split by - or _:
    face  dim  group  a4  receipt  invoice  list  card  passport  other
for example  face-1.jpg  face-dim-2.jpg  group-1.jpg  a4-1.jpg

Needs Pillow. The JPEG here is made by the computer's libjpeg and Pillow's own
resizing, not by a phone, so the sizes are close to a phone's but not the same.
"""
import argparse
import base64
import datetime
import hashlib
import io
import json
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageCms, ImageOps

HERE = Path(__file__).resolve().parent
SETTINGS = [("2048", 2048, 82), ("1600", 1600, 80), ("1280", 1280, 80)]
PAPERS = ["a4", "receipt", "invoice", "list", "card", "passport"]
WORDS = ["face", "dim", "group", *PAPERS, "other"]


def load(path):
    img = Image.open(path)
    img = ImageOps.exif_transpose(img)
    icc = img.info.get("icc_profile")
    if img.mode in ("RGBA", "LA", "P"):
        img = img.convert("RGBA")
        flat = Image.new("RGB", img.size, (255, 255, 255))
        flat.paste(img, mask=img.getchannel("A"))
        img = flat
    if icc:
        try:
            img = ImageCms.profileToProfile(
                img, ImageCms.ImageCmsProfile(io.BytesIO(icc)),
                ImageCms.createProfile("sRGB"), outputMode="RGB")
        except ImageCms.PyCMSError:
            print(f"  {path.name}: colour profile not understood, taken as it is")
    return img.convert("RGB")


def shrink(img, long_side):
    scale = min(1.0, long_side / max(img.size))
    if scale == 1.0:
        return img
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    return img.resize(size, Image.BILINEAR)


def jpeg(img, quality):
    out = io.BytesIO()
    # A new JPEG with no EXIF: no place, date or phone model travels with it.
    img.save(out, "JPEG", quality=quality, subsampling=2, optimize=True)
    return out.getvalue()


# ---- the small preview ------------------------------------------------------
# The first terms of a cosine transform, four bits each. Our own layout:
#   shape, luma grid, colour grid, three averages, two scales, then the terms.
def terms(nx, ny):
    return [(i, j) for j in range(ny) for i in range(nx)
            if (i or j) and i * ny + j * nx < nx * ny]


def grid(long_terms, w, h):
    short = max(3, round(long_terms * min(w, h) / max(w, h)))
    return (long_terms, short) if w >= h else (short, long_terms)


def preview(img):
    w, h = img.size
    small = img.resize((48, max(1, round(48 * h / w))) if w >= h
                       else (max(1, round(48 * w / h)), 48), Image.BOX)
    sw, sh = small.size
    raw = small.tobytes()
    px = [raw[k:k + 3] for k in range(0, len(raw), 3)]
    luma = [0.299 * r + 0.587 * g + 0.114 * b for r, g, b in px]
    cp = [p[2] - y for p, y in zip(px, luma)]
    cq = [p[0] - y for p, y in zip(px, luma)]

    def coef(plane, i, j):
        cx = [math.cos(math.pi * (x + 0.5) * i / sw) for x in range(sw)]
        cy = [math.cos(math.pi * (y + 0.5) * j / sh) for y in range(sh)]
        s = sum(plane[y * sw + x] * cx[x] * cy[y] for y in range(sh) for x in range(sw))
        return s * (2 if i else 1) * (2 if j else 1) / (sw * sh)

    lx, ly = grid(14, w, h)
    colx, coly = grid(6, w, h)
    lac = [coef(luma, i, j) for i, j in terms(lx, ly)]
    pac = [coef(cp, i, j) for i, j in terms(colx, coly)]
    qac = [coef(cq, i, j) for i, j in terms(colx, coly)]
    ls = max(1, min(255, math.ceil(max(map(abs, lac)))))
    cs = max(1, min(255, math.ceil(max(map(abs, pac + qac)))))

    def nibble(v, s):
        v = max(-s, min(s, v))
        return round(math.copysign(math.sqrt(abs(v) / s), v) * 7) + 7

    nib = [nibble(v, ls) for v in lac] + [nibble(v, cs) for v in pac + qac]
    nib += [0] * (len(nib) % 2)

    def byte(v):
        return max(0, min(255, round(v)))

    head = [
        byte(math.log2(w / h) * 64 + 128),
        (lx << 4) | ly,
        (colx << 4) | coly,
        byte(coef(luma, 0, 0)),
        byte(coef(cp, 0, 0) / 2 + 128),
        byte(coef(cq, 0, 0) / 2 + 128),
        ls,
        cs,
    ]
    body = [(nib[k] << 4) | nib[k + 1] for k in range(0, len(nib), 2)]
    return bytes(head + body)


def b64(data):
    return base64.b64encode(data).decode("ascii")


def missing(photos):
    count = lambda word: sum(word in p["cats"] for p in photos)
    lack = []
    if len(photos) < 12:
        lack.append(f"{12 - len(photos)} more photos (12 to 20 in all)")
    if len(photos) > 20:
        lack.append(f"{len(photos) - 20} too many (12 to 20 in all)")
    for word, need in [("face", 4), ("dim", 2), ("group", 2)]:
        if count(word) < need:
            lack.append(f"{need - count(word)} with '{word}' in the name")
    papers = sum(any(c in PAPERS for c in p["cats"]) for p in photos)
    if papers < 6:
        lack.append(f"{6 - papers} more papers (6 at least)")
    lack += [f"a paper with '{w}' in the name" for w in PAPERS if not count(w)]
    return lack


def one_file(out, set_js):
    page = (HERE / "index.html").read_text(encoding="utf-8")
    page = page.replace('<script src="set.js"></script>',
                        "<script>" + set_js + "</script>")

    def font(match):
        path = (HERE / match.group(1)).resolve()
        if not path.is_file():
            return match.group(0)
        return f"url('data:font/ttf;base64,{b64(path.read_bytes())}')"

    page = re.sub(r"url\('(\.\./[^']+\.ttf)'\)", font, page)
    (out / "on-phone.html").write_text(page, encoding="utf-8")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folder", type=Path)
    ap.add_argument("--out", type=Path, default=HERE)
    args = ap.parse_args()
    if not args.folder.is_dir():
        sys.exit(f"No folder {args.folder}. Put the photos in it first.")

    photos, digest = [], hashlib.sha256()
    for path in sorted(args.folder.iterdir()):
        if not path.is_file() or path.name.startswith("."):
            continue
        try:
            img = load(path)
        except (OSError, ValueError, Image.DecompressionBombError) as err:
            print(f"  {path.name}: not read ({type(err).__name__}). HEIC: save as JPEG first.")
            continue
        cats = [w for w in re.split(r"[-_ .]+", path.stem.lower()) if w in WORDS] or ["other"]
        versions = {}
        for key, long_side, quality in SETTINGS:
            small = shrink(img, long_side)
            data = jpeg(small, quality)
            digest.update(data)
            versions[key] = {"q": quality, "w": small.width, "h": small.height,
                             "bytes": len(data), "url": "data:image/jpeg;base64," + b64(data)}
        thumb = preview(img)
        photos.append({"id": f"p{len(photos) + 1:02d}", "cats": cats, "w": img.width,
                       "h": img.height, "versions": versions, "preview": b64(thumb)})
        note = "" if max(img.size) >= 2048 else "  (smaller than 2048: a weak test)"
        print(f"  {path.name}: " + ", ".join(
            f"{k} {v['bytes'] / 1024:.0f} KB" for k, v in versions.items())
            + f", preview {len(thumb)} B{note}")

    if not photos:
        sys.exit("No photos read. Nothing written.")
    data = {"id": digest.hexdigest()[:12], "made": datetime.date.today().isoformat(),
            "photos": photos}
    set_js = "window.SET=" + json.dumps(data, separators=(",", ":")) + ";\n"
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "set.js").write_text(set_js, encoding="utf-8")
    one_file(args.out, set_js)
    print(f"{len(photos)} photos. Wrote set.js and on-phone.html in {args.out}")
    lack = missing(photos)
    if lack:
        print("The set is NOT complete, so no result counts yet. Missing:")
        for line in lack:
            print("  -", line)


if __name__ == "__main__":
    main()
