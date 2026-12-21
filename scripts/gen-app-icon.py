#!/usr/bin/env python3
"""Install the Mornix app icon (concept 4) into AppIcon.appiconset.

    PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-app-icon.py --source <concept-4.png>

WHY THIS IS A COPY AND NOT A RENDER
-----------------------------------
The user's ruling (2026-12-21) on the icon is two-fold: "方案④ 表盘 + 太阳"
and "照概念图原样做" — take concept 4 AS IS, background colour included, no
substitution with DESIGN.md tokens, no re-drawing. Concept 4 is a layered
illustration (white ring, two white hands with orange tips, hub dot, orange
half-disc sun overlapping the ring, a soft orange glow inside the dial, and a
faint paper grain in the navy field). None of that is reproducible from code
without re-interpreting it, and re-interpreting is exactly what the user
rejected. So the icon's pixels are the concept's pixels, unchanged.

What this script does add is everything the App Store requires of an asset and
that a generated image does not guarantee:

  * 1024×1024, 8-bit RGB, NO alpha channel (the store rejects an alpha icon);
  * NO metadata — the source carries EXIF from the generator; the output PNG
    has no EXIF, no ICC profile, no time stamp, no DPI chunk;
  * deterministic bytes — Pillow writes the same PNG for the same pixels every
    run, so the committed file never churns;
  * a geometry check — the ring, the sun, the hand tips and the hub are located
    by colour and their bounding boxes must agree with the numbers measured on
    concept 4 (tolerance 1%). This catches the wrong source image, a resized
    source, or a colour-managed load.

The measured reference numbers (1024 canvas; "W"/"O" = white / orange pixels):

    white ring      x 170..847   y 161..816   thickness 34px
    orange sun      x 335..682   y 712..871   (bottom edge overlaps the ring)
    minute-hand tip x 496..526   y 222..274
    hour-hand tip   x 397..442   y 627..678
    minute-hand bar x 496..526   at y=430     (31px wide)
    hub             x 475..545   at y=510     (71px wide, its widest row)

COLOUR CLASSIFICATION used for the check
    white   R>200, G>195, B>185
    orange  R>200, 90<G<190, B<140
The glow and the grain fall into neither class, so they do not disturb the
bounding boxes.

Verify the installed file with:

    md5 -q Mornix/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
"""

import os
import sys

from PIL import Image

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "Mornix", "Resources", "Assets.xcassets", "AppIcon.appiconset")
OUT_PNG = os.path.join(OUT_DIR, "AppIcon.png")
OUT_JSON = os.path.join(OUT_DIR, "Contents.json")

SIZE = 1024
TOLERANCE = 0.01   # fraction of the canvas, per edge

# name: (left, right, top, bottom) in pixels, right/bottom INCLUSIVE, measured
# on concept-4.png with the classifiers below.
#
# The minute hand, the hub and the hour hand are one connected white shape, so
# a connected-component bounding box cannot separate them. The hand and the hub
# are therefore measured as SINGLE-ROW extents: the hand at y=430 (above the
# hub, the bar is 31px wide there) and the hub at y=510 (its widest row, 71px).
# For the two single-row entries the row itself lives in ROW_MEASUREMENTS;
# here only left/right are compared.
REFERENCE = {
    "white ring":       (170, 847, 161, 816),
    "orange sun":       (335, 682, 712, 871),
    "minute-hand tip":  (496, 526, 222, 274),
    "hour-hand tip":    (397, 442, 627, 678),
    "minute-hand bar":  (496, 526, 0, 0),
    "hub":              (475, 545, 0, 0),
}
BACKGROUND = (0x15, 0x22, 0x44)   # sampled centre of the navy field


def classify(image):
    """Return (white_mask_image, orange_mask_image) as 1-bit-ish L images."""
    r, g, b = image.split()
    white = Image.eval(Image.merge("RGB", (r.point(lambda v: 255 if v > 200 else 0),
                                      g.point(lambda v: 255 if v > 195 else 0),
                                      b.point(lambda v: 255 if v > 185 else 0))).convert("L"),
                       lambda v: v)
    # AND the three channels: a pixel is white only if all three passed.
    white = _and3(r.point(lambda v: 255 if v > 200 else 0),
                  g.point(lambda v: 255 if v > 195 else 0),
                  b.point(lambda v: 255 if v > 185 else 0))
    orange = _and3(
        r.point(lambda v: 255 if v > 200 else 0),
        g.point(lambda v: 255 if 90 < v < 190 else 0),
        b.point(lambda v: 255 if v < 140 else 0),
    )
    return white, orange


def _and3(a, b, c):
    from PIL import ImageChops
    return ImageChops.multiply(ImageChops.multiply(a, b), c)


def bbox(mask):
    """(left, right, top, bottom) INCLUSIVE, or None if the mask is empty."""
    box = mask.getbbox()
    if box is None:
        return None
    l, t, r, b = box
    return (l, r - 1, t, b - 1)


def crop_mask(mask, box):
    l, t, r, b = box
    out = Image.new("L", mask.size, 0)
    out.paste(mask.crop((l, t, r + 1, b + 1)), (l, t))
    return out


def row_extent(mask, row, x0, x1):
    """(left, right) INCLUSIVE of mask pixels on `row` between x0..x1, or None.

    The window matters: on any row through the dial the white ring is present
    at the far left and right, so an unwindowed row measures the ring, not the
    element inside the dial.
    """
    xs = [x for x in range(x0, x1 + 1) if mask.getpixel((x, row))]
    if not xs:
        return None
    return (min(xs), max(xs))


# (row, x0, x1) of the single-row measurements; the window is the inside of
# the dial, which excludes the ring.
ROW_MEASUREMENTS = {
    "minute-hand bar": (430, 400, 620),
    "hub":             (510, 400, 620),
}


def measure(image):
    """Locate each element; returns {name: (l, r, t, b)}.

    For the two single-row entries only left/right are meaningful.
    """
    white, orange = classify(image)
    found = {
        "white ring": bbox(white),
        "orange sun": bbox(crop_mask(orange, (250, 700, 800, 1023))),
        "minute-hand tip": bbox(crop_mask(orange, (470, 150, 560, 400))),
        "hour-hand tip": bbox(crop_mask(orange, (380, 600, 460, 720))),
    }
    for name, (row, x0, x1) in ROW_MEASUREMENTS.items():
        extent = row_extent(white, row, x0, x1)
        found[name] = None if extent is None else (extent[0], extent[1], 0, 0)
    return found


def check(found):
    """Compare each element with REFERENCE; returns a list of problem strings."""
    problems = []
    tol_px = TOLERANCE * SIZE   # 10.24px
    for name, ref in REFERENCE.items():
        got = found.get(name)
        if got is None:
            problems.append("%s: not found" % name)
            continue
        for axis, g, r_ in zip(("left", "right", "top", "bottom"), got, ref):
            if axis in ("top", "bottom") and r_ == 0:
                continue   # single-row entry: no top/bottom to compare
            if abs(g - r_) > tol_px:
                problems.append("%s %s: %d, expected %d (±%.1f)" % (name, axis, g, r_, tol_px))
    return problems


def load_source(path):
    im = Image.open(path)
    if im.size != (SIZE, SIZE):
        raise SystemExit("source is %dx%d, expected %dx%d" % (im.size[0], im.size[1], SIZE, SIZE))
    # convert("RGB") on an RGB image is a no-op; on RGBA it composites nothing
    # (it DROPS alpha, which is what the store wants) — and ImageCms is not
    # involved, so no colour management is applied on load.
    return im.convert("RGB")


def main(argv):
    source = None
    if len(argv) >= 3 and argv[1] == "--source":
        source = argv[2]
    if not source:
        print("usage: gen-app-icon.py --source <path to concept-4.png>", file=sys.stderr)
        return 2
    if not os.path.exists(source):
        print("missing source: %s" % source, file=sys.stderr)
        return 1

    image = load_source(source)
    found = measure(image)
    problems = check(found)
    for name, ref in REFERENCE.items():
        print("  %-16s %s" % (name, found.get(name)))
    if problems:
        for p in problems:
            print("source out of spec: %s" % p, file=sys.stderr)
        return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    # RGB + no metadata (Image.save without exif/icc writes none), byte-identical
    # on every run for the same pixels.
    image.save(OUT_PNG, "PNG", optimize=False)

    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        fh.write('{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],'
                 '"info":{"author":"xcode","version":1}}\n')

    # Read the written file back and prove the pixels survived round-trip.
    back = Image.open(OUT_PNG)
    assert back.mode == "RGB" and back.size == (SIZE, SIZE), (back.mode, back.size)
    assert not back.info, "output carries metadata: %r" % sorted(back.info)
    from PIL import ImageChops
    diff = ImageChops.difference(back.convert("RGB"), image).getbbox()
    if diff is not None:
        print("round-trip changed pixels in %r" % (diff,), file=sys.stderr)
        return 1

    def hexpx(x, y):
        return "#%02X%02X%02X" % back.getpixel((x, y))

    print("wrote %s (%dx%d, RGB, no alpha, no metadata)" % (os.path.relpath(OUT_PNG, REPO_ROOT), SIZE, SIZE))
    print("  source      %s" % source)
    print("  background  #%02X%02X%02X sampled — at (0,0) %s, (512,20) %s, (1023,1023) %s" % (
        BACKGROUND[0], BACKGROUND[1], BACKGROUND[2], hexpx(0, 0), hexpx(512, 20), hexpx(SIZE - 1, SIZE - 1)))
    for name, ref in REFERENCE.items():
        print("  %-16s %s  (reference %s)" % (name, found[name], ref))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
