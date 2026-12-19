#!/usr/bin/env python3
"""Pixel-check the M2 screenshot matrix (brief §6.3).

Verifies from the rendered pixels, not by eye, for every screenshot in
docs/reports/m2-screenshots/. File names encode the state:

    m2-<device>-<page>-<lang><cycle>-<theme>.png

  page   ring | permission-nd | permission-denied | permission-ok
  device se (375pt, 2x) | std (402pt, 3x)

Checks:

  ring      background   every sampled point of the page is the fixed night
                          #1C2842 (top corners, side margins, bottom band)
             accent       the time's large digits are the dawn #FF9B5E
             buttons      exactly two filled blocks (snooze #28375A, stop
                          #FF9B5E) on one line, equal width, 52pt tall, 12pt
                          apart, inside the page margins
             one line     the label inside each button occupies one band of
                          text pixels no taller than 26pt (not wrapped)
             no ad        nothing in the bottom 12% of the screen is the ad
                          banner colour, and the bottom band is bare night
  permission the "Alarm permission" group is the first card under the title:
             state text + a button whose fill says the state —
               notDetermined  MxAccent filled (request)
               denied        MxAccentSoft filled (open Settings)
               authorized    no button at all
             and the page has no ad banner

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m2-screenshots.py [screenshot-dir]     full check
  python3 scripts/check-m2-screenshots.py --settled <file.png>  exit 0 iff the
                                                              launch fade-in and
                                                              the cover are finished
"""

import glob
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m2-screenshots")

NAME = re.compile(r"^m2-(se|std)-(ring|permission-(?:nd|denied|ok))-(zh|en)(12|24)-(light|dark)\.png$")

# DESIGN.md colours, 0-255.
NIGHT = (28, 40, 66)            # #1C2842  mxNight (light value: the page is fixed night)
NIGHT2 = (40, 55, 90)           # #28375A  mxNight2 — the snooze button
DAWN = (255, 155, 94)           # #FF9B5E  the time and the stop button
BG = {"light": (247, 243, 236), "dark": (18, 22, 32)}       # MxBackground
SURFACE = {"light": (255, 253, 250), "dark": (27, 33, 48)}  # MxSurface
SURFACE2 = {"light": (243, 236, 224), "dark": (37, 44, 62)} # MxSurface2
ACCENT = {"light": (201, 80, 31), "dark": (240, 138, 75)}   # MxAccent
ACCENT_SOFT = {"light": (251, 234, 223), "dark": (58, 42, 31)}  # MxAccentSoft
AD = {"light": (241, 236, 226), "dark": (38, 35, 28)}       # MxAd — the ad banner

SCALE = {"se": 2, "std": 3}
TOLERANCE = 3                                                   # per channel
PAGE_MARGIN = 20.0                                              # pt, list & Settings pages


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def dist(a, b):
    return max(abs(x - y) for x, y in zip(a[:3], b[:3]))


def parse(name):
    m = NAME.match(os.path.basename(name))
    if not m:
        return None
    return m.groups()


def load(path):
    return Image.open(path).convert("RGB")


# --- settled ----------------------------------------------------------------------

def is_ring(im):
    """True when the page is the fixed night colour at its four corners and
    along both side margins — a launching or dismissing cover is not."""
    w, h = im.size
    px = im.load()
    for x in (2, w - 3):
        for y in (int(0.20 * h), int(0.50 * h), int(0.80 * h), h - 3):
            if not close(px[x, y], NIGHT):
                return False
    return True


def settled(im, page, theme):
    if page == "ring":
        return is_ring(im)
    w, h = im.size
    px = im.load()
    want = BG[theme]
    for x, y in ((4, int(0.09 * h)), (w - 5, int(0.09 * h)), (4, int(0.14 * h)), (w - 5, int(0.14 * h))):
        if not close(px[x, y], want):
            return False
    return True


# --- helpers ----------------------------------------------------------------------

def merge(spans, gap):
    """Joins runs whose gap is at most `gap` pixels."""
    out = []
    for sp in spans:
        if out and sp[0] - out[-1][1] - 1 <= gap:
            out[-1] = (out[-1][0], sp[1])
        else:
            out.append(sp)
    return out


def spans_in_row(im, y, colour, tol=TOLERANCE, min_px=1, invert=False):
    """[(x0, x1)] runs of `colour` along row y, each at least min_px long.
    With `invert`, the runs of pixels that are NOT `colour`."""
    w = im.size[0]
    px = im.load()
    out, start = [], None
    for x in range(w):
        hit = not close(px[x, y], colour, tol) if invert else close(px[x, y], colour, tol)
        if hit:
            if start is None:
                start = x
        elif start is not None:
            if x - start >= min_px:
                out.append((start, x - 1))
            start = None
    if start is not None and w - start >= min_px:
        out.append((start, w - 1))
    return out


def spans_in_column(im, x, colour, tol=TOLERANCE, min_px=1):
    """[(y0, y1)] runs of `colour` along column x, each at least min_px long."""
    h = im.size[1]
    px = im.load()
    out, start = [], None
    for y in range(h):
        if close(px[x, y], colour, tol):
            if start is None:
                start = y
        elif start is not None:
            if y - start >= min_px:
                out.append((start, y - 1))
            start = None
    if start is not None and h - start >= min_px:
        out.append((start, h - 1))
    return out


def rows_with_colour(im, colour, y0, y1, x0, x1, tol=TOLERANCE):
    """The y range (min, max) of rows in [y0, y1) where at least one pixel in
    [x0, x1) is `colour`, or None."""
    px = im.load()
    ys = [y for y in range(y0, y1) if any(close(px[x, y], colour, tol) for x in range(x0, x1, 2))]
    return (min(ys), max(ys)) if ys else None


def ad_banner_height(im, theme, y0):
    """How many rows from y0 down are a solid ad-banner colour across most of
    the width (the banner is inset 16pt, so 60%..95% of the row). The height
    of the first such run, in pixels; 0 when there is none."""
    w = im.size[1] and im.size[0]
    h = im.size[1]
    px = im.load()
    x0, x1 = int(w * 0.08), int(w * 0.92)
    run, best = 0, 0
    for y in range(y0, h):
        solid = sum(1 for x in range(x0, x1, 4) if close(px[x, y], AD[theme], tol=4)) >= 0.95 * len(range(x0, x1, 4))
        run = run + 1 if solid else 0
        best = max(best, run)
    return best


def text_band(im, box, fill, tol=40):
    """The vertical extent of the pixels inside `box` (x0, y0, x1, y1) that
    are not the button `fill` — the glyph rows. Returns a list of
    (y0, y1) runs, merging gaps of up to 3px (dots of i, accents)."""
    x0, y0, x1, y1 = box
    px = im.load()
    rows = []
    for y in range(y0, y1):
        if any(dist(px[x, y], fill) > tol for x in range(x0, x1)):
            rows.append(y)
    runs, start, prev = [], None, None
    for y in rows:
        if start is None:
            start = y
        elif y - prev > 3 * (SCALE["std"] // 2):
            runs.append((start, prev))
            start = y
        prev = y
    if start is not None:
        runs.append((start, prev))
    return runs


# --- the ringing page -------------------------------------------------------------

def check_ring(im, device, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()

    # Background: four corners, the side margins at several heights, and the
    # whole bottom band — all the fixed night.
    # 12px in from the edges: the display's own rounded corners are black
    # outside the panel and are not the page.
    e = 12
    for x, y in ((e, e), (w - 1 - e, e), (e, int(0.30 * h)), (w - 1 - e, int(0.30 * h)),
                 (e, int(0.60 * h)), (w - 1 - e, int(0.60 * h)), (e, h - 1 - e), (w - 1 - e, h - 1 - e)):
        if not close(px[x, y], NIGHT):
            problems.append(f"pixel at ({x}, {y}) is {px[x, y]}, not the night {NIGHT}")
    # The band under the buttons' line (below 76% of the height) holds only the
    # no-ads note and bare night: no ad banner may start there.
    band_y0 = int(0.76 * h)
    if ad_banner_height(im, theme, band_y0) >= 20 * s:
        problems.append(f"an ad banner ({AD[theme]}, a solid block) is in the bottom band")
    # And that band is mostly bare night: the note is one short line.
    bare = sum(1 for y in range(band_y0, h, 3) for x in range(0, w, 12) if close(px[x, y], NIGHT))
    total = len(range(band_y0, h, 3)) * len(range(0, w, 12))
    if bare < 0.90 * total:
        problems.append(f"bottom band is only {100 * bare / total:.0f}% bare night (an ad banner?)")

    # The time: dawn digits somewhere in the middle third of the height.
    time_rows = rows_with_colour(im, DAWN, int(0.30 * h), int(0.56 * h), int(0.10 * w), int(0.90 * w), tol=8)
    if not time_rows:
        problems.append("the time's dawn digits were not found in the middle of the page")
    elif (time_rows[1] - time_rows[0]) / s < 60:
        problems.append(f"the time is only {(time_rows[1] - time_rows[0]) / s:.0f}pt tall, expected the display-ring size (~88pt)")

    # The buttons: the stop button's dawn fill. Look for a row where dawn
    # spans a wide block on the right half.
    stop_rows = rows_with_colour(im, DAWN, int(0.55 * h), int(0.76 * h), int(0.50 * w), w, tol=TOLERANCE)
    if not stop_rows:
        problems.append("the stop button (dawn fill) was not found in the lower half of the page")
        return
    mid = (stop_rows[0] + stop_rows[1]) // 2
    # A button is a run of "not the page background": its own fill, with the
    # glyph rows of its title cutting through it. Runs closer than 10pt are
    # one button (a word gap); the buttons are 12pt apart at the closest.
    blocks = merge(spans_in_row(im, mid, NIGHT, tol=6, invert=True, min_px=2), gap=int(10 * s))
    blocks = [sp for sp in blocks if sp[1] - sp[0] >= 60 * s]
    if len(blocks) != 2:
        problems.append(f"found {len(blocks)} buttons on the buttons' line, expected 2 (snooze and stop)")
        return
    (nx0, nx1), (sx0, sx1) = blocks
    # Which is which: the stop button is the dawn one.
    if not close(px[(sx0 + sx1) // 2, stop_rows[0] + 4 * s], DAWN):
        problems.append("the right button is not the dawn (stop) button")
    width_pt, height_pt = (sx1 - sx0 + 1) / s, (stop_rows[1] - stop_rows[0] + 1) / s
    if abs((sx1 - sx0) - (nx1 - nx0)) > 2 * s:
        problems.append(f"buttons are not equal width: stop {(sx1 - sx0 + 1) / s:.1f}pt, snooze {(nx1 - nx0 + 1) / s:.1f}pt")
    if not (50 <= height_pt <= 54):
        problems.append(f"the stop button is {height_pt:.1f}pt tall, expected 52pt")
    gap_pt = (sx0 - nx1 - 1) / s
    if abs(gap_pt - 12) > 2:
        problems.append(f"the gap between the buttons is {gap_pt:.1f}pt, expected 12pt")
    if nx0 / s > PAGE_MARGIN + 8 or (w - 1 - sx1) / s > PAGE_MARGIN + 8:
        problems.append(f"buttons overflow the page margins: left inset {nx0 / s:.1f}pt, right inset {(w - 1 - sx1) / s:.1f}pt")

    # One line of text in each button: a single band of glyph rows, and it is
    # well under the button's height (two lines of 17pt text would be ~44pt).
    inset = 6 * s
    for name, (x0, x1), fill in (("snooze", (nx0, nx1), NIGHT2), ("stop", (sx0, sx1), DAWN)):
        bands = text_band(im, (x0 + inset, stop_rows[0] + inset, x1 - inset, stop_rows[1] - inset), fill)
        if len(bands) != 1:
            problems.append(f"the {name} button's text is in {len(bands)} bands, expected 1 (single line)")
        elif (bands[0][1] - bands[0][0] + 1) / s > 26:
            problems.append(f"the {name} button's text is {(bands[0][1] - bands[0][0] + 1) / s:.1f}pt tall: it wrapped")


# --- the permission row -----------------------------------------------------------

def check_permission(im, device, state, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()
    # Settings has no ad banner: no solid MxAd block anywhere (icons and
    # anti-aliasing produce near colours, a banner is a wide solid block).
    if ad_banner_height(im, theme, 0) >= 20 * s:
        problems.append("an ad banner (a solid MxAd block) is on the Settings page")
    # The permission group is the first MxSurface card below the title. Its
    # band: from just under the title to the top of the second group.
    # x just inside the page margin: the card's own fill, left of its text.
    xin = int((PAGE_MARGIN + 3) * s)
    card_spans = [sp for sp in spans_in_column(im, xin, SURFACE[theme], min_px=30 * s)]
    if not card_spans:
        problems.append("the permission group (an MxSurface card under the title) was not found")
        return
    top, bottom = card_spans[0]
    # The row is laid out like the snooze row (title, caption, a 44pt
    # control): 44 + 9pt padding above and below = 43.3pt on a 3x screen,
    # measured on M1's merged Settings page. A state without a button keeps
    # the height so the row does not shrink.
    height = (bottom - top + 1) / s
    if abs(height - 43.3) > 2:
        problems.append(f"the permission row is {height:.1f}pt tall, expected ~43pt like the snooze row")
    # The card's edges: from the screen edge to the first pixel that is not
    # the page background, on the rows through the card's middle (past its
    # rounded corners) — the way M1's check measures a Settings card.
    mid_rows = range(top + int(14 * s), bottom - int(14 * s))
    px_ = im.load()
    left = 0
    while left < w - 1 and close(px_[left, top + int(20 * s)], BG[theme]):
        left += 1
    if abs(left / s - PAGE_MARGIN) > 1.5:
        problems.append(f"the permission card's left inset is {left / s:.1f}pt, expected {PAGE_MARGIN:.0f}pt")
    card_right = w - 1
    while card_right > 0 and close(px_[card_right, top + int(20 * s)], BG[theme]):
        card_right -= 1
    # What is on the right of the row decides the state.
    right = (int(w * 0.50), card_right - int(6 * s))
    filled_accent = rows_with_colour(im, ACCENT[theme], top, bottom + 1, right[0], right[1], tol=8)
    filled_soft = rows_with_colour(im, ACCENT_SOFT[theme], top, bottom + 1, right[0], right[1], tol=4)
    if state == "permission-nd":
        if not filled_accent:
            problems.append("notDetermined: no filled MxAccent (request) button on the right of the row")
    elif state == "permission-denied":
        if not filled_soft:
            problems.append("denied: no MxAccentSoft (open Settings) button on the right of the row")
        if filled_accent and filled_accent[1] - filled_accent[0] > 10 * s:
            problems.append("denied: a filled MxAccent button is shown; only the soft (Settings) one should be")
    else:
        if filled_accent or filled_soft:
            problems.append("authorized: a button is shown on the right of the row; there should be none")
    # The state text, left of the button: a second line of ink under the title.
    ink = (42, 38, 34) if theme == "light" else (241, 237, 230)
    lines = text_band(im, (int((PAGE_MARGIN + 16) * s), top + int(4 * s), int(w * 0.50), bottom - int(4 * s)),
                      SURFACE[theme], tol=60)
    if len(lines) < 2:
        problems.append(f"the permission row shows {len(lines)} text line(s), expected 2 (title + state)")


def check(path):
    parsed = parse(path)
    if parsed is None:
        return "FAIL", f"{os.path.basename(path):46s} not an M2 screenshot name"
    device, page, lang, cycle, theme = parsed
    im = load(path)
    problems = []
    if not settled(im, page, theme):
        problems.append("page is not settled (still launching, or the ringing cover is not up)")
    if page == "ring":
        check_ring(im, device, lang, cycle, theme, problems)
    else:
        check_permission(im, device, page, lang, cycle, theme, problems)
    return ("FAIL", "; ".join(problems)) if problems else ("ok", "")


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            sys.exit(2)
        parsed = parse(args[1])
        if parsed is None:
            print(f"{os.path.basename(args[1])} is not an M2 screenshot name", file=sys.stderr)
            sys.exit(2)
        im = load(args[1])
        sys.exit(0 if settled(im, parsed[1], parsed[4]) else 1)

    directory = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(directory, "m2-*.png")))
    if not files:
        print(f"no M2 screenshots in {directory}", file=sys.stderr)
        sys.exit(2)
    expected = {
        f"m2-{device}-ring-{lang}{cycle}-{theme}.png"
        for device in ("se", "std") for lang, cycle in (("en", "12"), ("zh", "24"))
        for theme in ("light", "dark")
    } | {
        "m2-std-permission-nd-en12-light.png",
        "m2-std-permission-denied-en12-light.png",
        "m2-std-permission-ok-zh12-light.png",
    }
    names = {os.path.basename(f) for f in files}
    failures = 0
    for f in files:
        status, message = check(f)
        if status == "FAIL":
            failures += 1
            print(f"FAIL {os.path.basename(f):46s} {message}")
        else:
            print(f"ok   {os.path.basename(f)}")
    missing = sorted(expected - names)
    for name in missing:
        failures += 1
        print(f"FAIL {name:46s} missing from the matrix")
    extra = sorted(names - expected)
    for name in extra:
        failures += 1
        print(f"FAIL {name:46s} not part of the M2 matrix")
    total = len(files)
    print(f"{total - failures}/{len(expected)} screenshots pass" if not extra else f"{total} screenshots, {failures} failures")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
