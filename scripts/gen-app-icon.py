#!/usr/bin/env python3
"""Render the Mornix app icon (concept 5) into AppIcon.appiconset.

    PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-app-icon.py

The user's ruling (AGENT-GUIDE §M8 task 6): a solid coral field with a centred
`6:30` in an ultra-light weight, nothing else — no rounded corners (iOS masks
them), no transparency, no gradient, no shadow.

Colours are the DESIGN.md tokens, NOT the generated reference image (whose
colour is off: it measures ~#C24617 / #F7F3ED):

    background  --mx-accent  light   #C9501F   (DESIGN.md line 47)
    digits      --mx-bg      light   #F7F3EC   (DESIGN.md line 34)

WHY PIL AND NOT sips
--------------------
The brief's first choice was an SVG (`<text font-weight="300">`) rendered with
`sips -s format png`. That was tried and measured; it fails on both counts the
ruling cares about (see the m8a report):

  * sips ignores `font-weight="300"` — the digits come out Bold;
  * sips ignores `text-anchor` / `dominant-baseline` — the digits are not
    centred and overflow the left and right edges.

So the digits are drawn with Pillow's FreeType renderer from the system font
file instead. The app draws its time digits with
`Font.system(size:weight: .light).monospacedDigit()` (MxFont.swift), so the
icon uses the same family and weight:

    font file   /System/Library/Fonts/SFNS.ttf  (the system SF font)
    face        index 0 — "System Font / Regular", a VARIABLE font whose
                named instance "Light" is weight 300
                (`SFNS.ttf` exposes only one face to Pillow; the weight is a
                variation axis, not a separate index)

"Tabular figures": the app's `.monospacedDigit()` is a layout feature for
digits that CHANGE. For the fixed string `6:30` every digit appears once, so
tabular and proportional cells are indistinguishable here (advances at Light:
`6` 361, `3` 347, `0` 358 at 600px — under 2.5% apart), and this Pillow build
has no FreeType feature API for `tnum`. The icon therefore uses the font's
default digits; nothing is pretended to be tabular.

CENTRING
--------
The digits are placed by their MEASURED ink bounding box, not by the font's
ascender/descender metrics: the text is rendered once on a scratch layer, the
bbox of the ink is found, and the layer is pasted so that bbox's centre lands on
the canvas centre. The result does not depend on typographic offsets.

DETERMINISM
-----------
The output PNG is byte-for-byte identical on every run: the image is 8-bit RGB
(no alpha — the store rejects an icon with an alpha channel), and it is saved
without any metadata (no time stamp, no DPI chunk). Verify with:

    md5 -q Mornix/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "Mornix", "Resources", "Assets.xcassets", "AppIcon.appiconset")
OUT_PNG = os.path.join(OUT_DIR, "AppIcon.png")
OUT_JSON = os.path.join(OUT_DIR, "Contents.json")

SIZE = 1024
TEXT = "6:30"
BACKGROUND = (0xC9, 0x50, 0x1F)   # --mx-accent (light)
INK = (0xF7, 0xF3, 0xEC)         # --mx-bg (light)

FONT_PATH = "/System/Library/Fonts/SFNS.ttf"
FONT_INDEX = 0
VARIATION = "Light"              # weight 300

# The target the brief sets: the reference's ink is 71.5% of the canvas wide,
# and the product must land in 68%–75%. The font size is solved for this
# target rather than hard-coded, so a different font build still lands there.
TARGET_INK_WIDTH = 0.715
INK_WIDTH_TOLERANCE = (0.68, 0.75)


def font(size):
    f = ImageFont.truetype(FONT_PATH, size, index=FONT_INDEX)
    f.set_variation_by_name(VARIATION)
    return f


def ink_bbox(image):
    """(left, top, right, bottom) of the ink pixels in `image`, or None.

    The ink is much lighter than the background (warm white on dark coral), so
    it is isolated by brightness with a channel operation — not by comparing a
    million tuples in Python. Anti-aliased edge pixels count as ink, which is
    what a pixel measurement of the reference does too.
    """
    r, g, b = image.split()
    # The ink is the warm white #F7F3EC and the background the coral #C9501F.
    # The BLUE channel separates them cleanly (ink 0xEC = 236, background
    # 0x1F = 31), so it is one point operation on a channel — not a million
    # tuple comparisons in Python. Anti-aliased edge pixels count as ink.
    mask = b.point(lambda v: 255 if v > 128 else 0)
    return mask.getbbox()


def render_digits(size):
    """`TEXT` in ink on a transparent-free scratch canvas; returns (layer, bbox)."""
    layer = Image.new("RGB", (SIZE * 2, SIZE * 2), BACKGROUND)
    draw = ImageDraw.Draw(layer)
    draw.text((SIZE, SIZE), TEXT, font=font(size), fill=INK, anchor="mm")
    return layer, ink_bbox(layer)


def solve_font_size():
    """The font size whose ink width is TARGET_INK_WIDTH of the canvas.

    Ink width scales linearly with the font size, so two measurements give the
    answer; it is then confirmed by a third render (the width is what the brief
    measures, so it is solved, not guessed).
    """
    probe = 800
    _, box = render_digits(probe)
    if box is None:
        raise RuntimeError("the font drew no ink; is %s the right file?" % FONT_PATH)
    width_at_probe = box[2] - box[0]
    target_px = TARGET_INK_WIDTH * SIZE
    return max(1, round(probe * target_px / width_at_probe))


def measure(image):
    """The numbers the report quotes, measured on the finished image."""
    box = ink_bbox(image)
    left, top, right, bottom = box
    w, h = right - left, bottom - top
    cx, cy = (left + right - 1) / 2, (top + bottom - 1) / 2
    return {
        "ink_bbox": box,
        "ink_width_px": w,
        "ink_width_pct": w / SIZE * 100,
        "ink_height_pct": h / SIZE * 100,
        "offset_x_pct": (cx - (SIZE - 1) / 2) / SIZE * 100,
        "offset_y_pct": (cy - (SIZE - 1) / 2) / SIZE * 100,
    }


def main():
    if not os.path.exists(FONT_PATH):
        print("missing font: %s" % FONT_PATH, file=sys.stderr)
        return 1

    size = solve_font_size()
    layer, box = render_digits(size)
    left, top, right, bottom = box
    w, h = right - left, bottom - top

    # Centre the ink's bounding box on the canvas centre. `crop(box)` yields an
    # image whose own origin IS the bbox's top-left, so it is pasted straight
    # at the centred position (NOT minus (left, top) — that would move it off
    # the canvas).
    canvas = Image.new("RGB", (SIZE, SIZE), BACKGROUND)
    dst = (round((SIZE - w) / 2), round((SIZE - h) / 2))
    canvas.paste(layer.crop(box), dst)

    m = measure(canvas)
    ok = INK_WIDTH_TOLERANCE[0] * 100 <= m["ink_width_pct"] <= INK_WIDTH_TOLERANCE[1] * 100 \
        and abs(m["offset_x_pct"]) <= 1 and abs(m["offset_y_pct"]) <= 1
    if not ok:
        print("icon out of spec: %r" % m, file=sys.stderr)
        return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    # RGB, no metadata: byte-identical on every run.
    canvas.save(OUT_PNG, "PNG", optimize=False)

    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        fh.write('{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],'
                 '"info":{"author":"xcode","version":1}}\n')

    def hexpx(x, y):
        return "#%02X%02X%02X" % canvas.getpixel((x, y))

    print("wrote %s (%dx%d, RGB, no alpha)" % (os.path.relpath(OUT_PNG, REPO_ROOT), SIZE, SIZE))
    print("  font        %s index %d, named instance %r, size %dpx" % (FONT_PATH, FONT_INDEX, VARIATION, size))
    print("  background  #%02X%02X%02X — at (0,0) %s, (1023,1023) %s, (512,20) %s" % (
        BACKGROUND[0], BACKGROUND[1], BACKGROUND[2], hexpx(0, 0), hexpx(SIZE - 1, SIZE - 1), hexpx(512, 20)))
    left, top, right, bottom = m["ink_bbox"]
    print("  ink bbox    x %d..%d, y %d..%d" % (left, right, top, bottom))
    print("  ink width   %dpx = %.1f%% of canvas (target %.1f%%, allowed %.0f–%.0f%%)" % (
        m["ink_width_px"], m["ink_width_pct"], TARGET_INK_WIDTH * 100,
        INK_WIDTH_TOLERANCE[0] * 100, INK_WIDTH_TOLERANCE[1] * 100))
    print("  ink height  %.1f%% of canvas" % m["ink_height_pct"])
    print("  centring    x %+.2f%%, y %+.2f%% off the canvas centre (allowed ±1%%)" % (
        m["offset_x_pct"], m["offset_y_pct"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
