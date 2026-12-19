#!/usr/bin/env python3
"""Pixel-check the M5 screenshots (brief §2.1).

Six files in docs/reports/m5-screenshots/, names encoding the state:

    m5-se-<page>-<ads-on|ads-off>.png        page: alarms | clock | stopwatch

All six are the SE (375pt wide, 2x, 667pt tall), light, English. The two
rules, from the brief:

  ads-on    a 60pt band of the MxAd colour sits directly above the tab bar
            on all three ad pages
  ads-off   no pixel of that colour is anywhere on screen, and the content
            area reaches down to the tab bar

"Directly above the tab bar" is measured, not assumed. The tab bar is the
floating capsule near the bottom of the screen. It is found by its rim, not
by its fill: the capsule has a one-pixel darker outline on its top and
bottom edge (`tab_bar_rim`), which reads as a dark hairline across the whole
middle of the screen — at 583.5pt (top) and 646.0pt (bottom) on all six M5
shots and on all 31 light tab-page shots of the M3 SE matrix (the rest of
that matrix is sheet pages, which cover the tab bar, and dark shots, which
these thresholds are not tuned for). (The capsule's fill is a tone only a few counts off the
page background, so it cannot be found by "first row that is not
background": on a page whose last card reaches down into the tab bar's
area, that finds the card.) The layout frame the UI test reads is y=584,
h=83: the same edge, 0.5pt lower, the usual visual-vs-layout half point.

The colour-reading helpers are those of `check-m3-screenshots.py`, imported
rather than copied.

A note on what "no pixel of MxAd" can and cannot mean, light appearance:
`MxAd` (241,236,226) is within a few counts of `MxSurface2` (240,234,224),
and `MxSurface2` is a real surface on these pages (the "+" button's circle on
Alarms and World Clock, the disabled Lap button's fill). With the default
tolerance of 3 counts they are told apart, and the rule is checked with a
tighter one (2 counts) so that the two cannot blur into each other; the
banner is a 60pt-tall solid block, so the rule is stated in terms of a
*band*: a run of MxAd rows at least 20pt tall spanning most of the width. A
scatter of individual near-coloured pixels from anti-aliasing is not an ad
banner and does not fail the rule; a collapsed-but-not-removed banner would.

What "the content area reaches down to the tab bar" means in pixels. The
tab bar floats: every page is laid out *under* it, and a banner, when there
is one, is the last thing in the page column above it. So the rule is not
"the pixels above the tab bar are empty" — with ads off the Alarms page's
third card legitimately runs down behind the capsule, which is exactly the
content taking the 68pt back. What is checked, per ads-off shot:

  no MxAd band anywhere (the rule above), and no pixel of MxAd's exact
  colour in the 68pt above the tab bar;
  the tab bar's rim is on the same two rows as with ads on — the bar did
  not move (this is the pixel half of the acceptance; the layout frames in
  the UI test are the other half);
  in those 68pt every pixel between the page margins is page background or
  card surface — nothing *else* is painted there.

And across the two states of a page (`check_pair`), which is where "the
area was handed back" is actually decided:

  the top 516pt — everything above the banner — are identical in the two
  shots (bar the clock in the status bar): the content did not move, only
  the area below it changed;
  on Alarms the third card, which the banner cuts off at 516pt with ads on,
  is showing in that area with ads off: card surface fills most of it.

One honest limit. On World Clock and Stopwatch the content is shorter than
the screen: with ads off the handed-back 68pt is bare page background, the
same thing a banner that collapsed into a *blank reserved strip* would
leave. Pixels cannot tell those two apart on those two pages. What does is
the layout: the UI test (`AdBannerUITests`) reads the scroll area's frame
as 667pt tall with ads off against 516pt with ads on, and a reserved strip
would leave it at 516. That number, not this script, is the proof for those
two pages; it is recorded in `docs/reports/m5-report.md`.

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m5-screenshots.py [screenshot-dir]        full check
  python3 scripts/check-m5-screenshots.py --settled <file.png>    exit 0 iff the
                                                                   frame is
                                                                   finished
"""

import glob
import importlib.util
import os
import re
import sys

from PIL import Image, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m5-screenshots")

# --- the colour helpers of check-m3-screenshots.py, reused -----------------------
# The file name has a hyphen, so it cannot be imported by `import`; load it by
# path. Nothing in it runs on import (the entry point is under __main__).
_spec = importlib.util.spec_from_file_location(
    "check_m3", os.path.join(HERE, "check-m3-screenshots.py"))
check_m3 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check_m3)

AD = check_m3.AD            # MxAd:           (241,236,226) light / (38,35,28) dark
BG = check_m3.BG            # MxBackground
SURFACE2 = check_m3.SURFACE2  # MxSurface2 — within a few counts of MxAd in light

PAGES = ("alarms", "clock", "stopwatch")
STATES = ("ads-on", "ads-off")
NAME = re.compile(r"^m5-se-(" + "|".join(PAGES) + r")-(ads-on|ads-off)\.png$")

SCALE = 2                 # SE: 2x
WIDTH_PT, HEIGHT_PT = 375, 667
TOLERANCE = 3             # per channel, the M3 checker's default
TIGHT = 2                 # for telling MxAd from MxSurface2 (4 / 2 / 2 counts apart)
BANNER_HEIGHT_PT = 60
BANNER_BLOCK_PT = 68       # the banner plus its 8pt gap to the tab bar
MIN_BAND_PT = 20          # a band shorter than this is not an ad banner
TAB_BAR_HEIGHT_PT = 83    # the layout frame: down to the screen's bottom edge
RIM_DROP = 8              # counts of luminance a capsule-rim row is below its neighbours
# Where the capsule's rim rows are on the SE, 2x (px): 583.5pt and 646.0pt.
# The layout frame's top is 584 = 667 − 83; the rim sits half a point above
# it. Measured, identical with ads on and off and on the M3 SE matrix.
TAB_BAR_RIM_PX = (int(583.5 * SCALE), int(646.0 * SCALE))
BANNER_TOP_PX = TAB_BAR_RIM_PX[0] - BANNER_BLOCK_PT * SCALE + int(0.5 * SCALE)   # 1032: 516pt
# The status-bar clock: a small box top-centre-right. The two shots of a
# pair are seconds apart, so it is the one thing allowed to differ above
# the banner (measured bbox of the difference on the SE: x 393–408, y 12–30).
STATUS_BAR_CLOCK_BOX = (380, 0, 420, 40)


def load(path):
    return Image.open(path).convert("RGB")


def parse(name):
    m = NAME.match(os.path.basename(name))
    return m.groups() if m else None


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


# --- settled ----------------------------------------------------------------------

def settled(im):
    """True once the launch fade-in is over: the top corners are exactly the
    page background (`check_m3.first_unsettled` is the M3 rule; the M5 pages
    are list pages without a sheet)."""
    return check_m3.first_unsettled(im, "light") is None


# --- where the tab bar is ---------------------------------------------------------

def _lum(p):
    return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]


def tab_bar_rim(im):
    """(top, bottom) rows (px) of the tab bar capsule's rim, or None.

    The capsule carries a one-pixel darker outline. On its top and bottom
    edge that outline is a straight hairline across the flat middle of the
    capsule, so a rim row is one that is markedly darker than the rows just
    above and below it over (nearly) the whole middle half of the screen.
    Scanning the lower 40% of the screen finds two such rows: the
    capsule's top and bottom.

    This works whatever is     behind the capsule — bare page background, an ad banner just above
    it, or a card running down under it — which "first row that is not
    background" does not. Measured on the SE (2x): rows 1167 and 1292,
    i.e. 583.5pt and 646.0pt, on all six M5 shots and on all 31 light
    tab-page shots of the M3 SE matrix; the layout frame the UI test reads
    is y=584, h=83 (its bottom is the screen's bottom edge, the home
    indicator included).
    """
    w, h = im.size
    px = im.load()
    cols = range(w // 4, 3 * w // 4, 4)
    rows = []
    for y in range(int(0.60 * h), h - 1):
        dark = sum(1 for x in cols
                   if _lum(px[x, y]) < _lum(px[x, y - 1]) - RIM_DROP
                   and _lum(px[x, y]) < _lum(px[x, y + 1]) - RIM_DROP)
        if dark >= 0.8 * len(cols):
            rows.append(y)
    if len(rows) < 2:
        return None
    return rows[0], rows[-1]


def ad_band(im, theme="light"):
    """(top, bottom) in px of the MxAd banner's band, or None.

    A row is "banner" where at least 80% of the strip between the page
    margins (16pt) is MxAd, the same test the M3 checker uses (`ad_banner`).
    Returns the last such run that is at least MIN_BAND_PT tall.
    """
    w, h = im.size
    px = im.load()
    x0, x1 = int(16 * SCALE), w - int(16 * SCALE)
    need = 0.80 * (x1 - x0)
    runs, start = [], None
    for y in range(h):
        on = 3 * sum(1 for x in range(x0, x1, 3) if close(px[x, y], AD[theme], TIGHT)) >= need
        if on and start is None:
            start = y
        elif not on and start is not None:
            runs.append((start, y - 1))
            start = None
    if start is not None:
        runs.append((start, h - 1))
    tall = [r for r in runs if (r[1] - r[0] + 1) >= MIN_BAND_PT * SCALE]
    return tall[-1] if tall else None


# --- the two rules ----------------------------------------------------------------

def check_ads_on(im, page, problems):
    """A 60pt band of MxAd sits directly above the tab bar."""
    band = ad_band(im)
    if band is None:
        problems.append("no MxAd band at least 20pt tall found — the banner is missing")
        return
    band_top, band_bottom = band
    height = (band_bottom - band_top + 1) / SCALE
    if abs(height - BANNER_HEIGHT_PT) > 1.5:
        problems.append(f"the banner is {height:.1f}pt tall, expected {BANNER_HEIGHT_PT}")
    rim = tab_bar_rim(im)
    if rim is None:
        problems.append("the tab bar capsule's rim was not found — cannot place the banner")
        return
    top, _ = rim
    # The banner is 8pt above the tab bar's layout top (DESIGN.md §5).
    gap = (top - band_bottom - 1) / SCALE
    if abs(gap - 8) > 1.0:
        problems.append(f"the gap between the banner and the tab bar is {gap:.1f}pt, expected 8")
    # The gap is bare page background all across between the margins: no
    # content shows through it.
    w, _ = im.size
    px = im.load()
    x0, x1 = int(16 * SCALE), w - int(16 * SCALE)
    for y in range(band_bottom + 1, top):
        if any(not close(px[x, y], BG["light"]) for x in range(x0, x1, 2)):
            problems.append(f"something shows in the gap under the banner (row {y / SCALE:.1f}pt) — content is not clipped at the banner")
            break
    # The banner is where it belongs: `tab-bar top − 8 − 60`.
    expected_top = top - int(8 * SCALE) - BANNER_HEIGHT_PT * SCALE
    if abs(band_top - expected_top) > 2 * SCALE:
        problems.append(f"the banner's top is at {band_top / SCALE:.1f}pt, expected ~{expected_top / SCALE:.1f}pt (tab bar top − 8 − 60)")
    # And it is the last thing above the tab bar: no second MxAd band, and
    # nothing of the page's cards on it (the banner is opaque and bare).
    card = sum(1 for y in range(band_top, band_bottom + 1) for x in range(x0, x1, 2)
               if close(px[x, y], check_m3.SURFACE["light"]))
    if card >= 4 * SCALE * SCALE:
        problems.append(f"card fill shows on the ad banner ({card} px): content is not clipped at the banner")


def check_ads_off(im, page, problems):
    """No MxAd anywhere on screen; the content area reaches down to the tab
    bar."""
    band = ad_band(im)
    if band is not None:
        problems.append(f"an MxAd band {((band[1] - band[0] + 1) / SCALE):.1f}pt tall is on screen at y={band[0] / SCALE:.1f}pt — the banner did not collapse")
    rim = tab_bar_rim(im)
    if rim is None:
        problems.append("the tab bar capsule's rim was not found — cannot tell whether the content reaches the tab bar")
        return
    top, bottom = rim
    # The tab bar is where it is with ads on (the same two rows on every
    # shot measured: 583.5pt and 646.0pt) — the acceptance's "标签栏贴底不变".
    if (top, bottom) != TAB_BAR_RIM_PX:
        problems.append(f"the tab bar's rim is on rows {top}/{bottom} ({top / SCALE:.1f}/{bottom / SCALE:.1f}pt), with ads on it is on {TAB_BAR_RIM_PX[0] / SCALE:.1f}/{TAB_BAR_RIM_PX[1] / SCALE:.1f}pt — the tab bar moved")
    # "The content area reaches down to the tab bar": in the 68pt above
    # the tab bar's top edge — the banner block's place — nothing *else*
    # is painted. A banner that was still there under another colour, or
    # a placeholder strip of some third tone, would show as rows that are
    # neither page background nor card surface nor ink drawn on them.
    # Page content legitimately being there is the point: on Alarms the
    # third card runs down behind the capsule. (A blank strip of *page
    # background* is not caught here — see the note at the top of the
    # file; `check_pair` catches it on Alarms, the UI test's scroll frame
    # catches it everywhere.)
    w, _ = im.size
    px = im.load()
    x0, x1 = int(16 * SCALE), w - int(16 * SCALE)
    allowed = (BG["light"], check_m3.SURFACE["light"])
    reserved = []
    for y in range(max(0, top - BANNER_BLOCK_PT * SCALE), top):
        row = [px[x, y] for x in range(x0, x1, 2)]
        share = max(sum(1 for p in row if close(p, c)) for c in allowed)
        if share < 0.60 * len(row):
            reserved.append(y)
    if reserved:
        problems.append(f"rows just above the tab bar are neither page background nor card surface ({reserved[0] / SCALE:.1f}–{reserved[-1] / SCALE:.1f}pt) — space is reserved there, the content does not reach the tab bar")
    # No pixel in that window is exactly MxAd either (the band rule above
    # only sees solid bands; this catches a thin or partial strip).
    ad = sum(1 for y in range(max(0, top - BANNER_BLOCK_PT * SCALE), top) for x in range(x0, x1)
             if px[x, y] == AD["light"])
    if ad >= 4 * SCALE * SCALE:
        problems.append(f"{ad} px of the exact MxAd colour in the 68pt above the tab bar — a remnant of the banner is showing")


def check_pair(on_path, off_path):
    """Across the two states of one page. Returns a list of problems.

    1. Everything above the banner (the top 516pt) is identical in the two
       shots, bar the clock in the status bar: the content did not move
       when the banner went away, only the area below it changed. (The
       two shots are taken a few seconds apart; the status-bar clock is a
       15×9pt box in the top-right corner.)
    2. On Alarms, the third card — which the banner cuts off at 516pt with
       ads on, only its top 10pt showing above the banner — is showing
       with ads off: card surface fills most of the handed-back 68pt. This
       is the one page where pixels alone tell "handed back" from "left
       as a blank strip".
    """
    problems = []
    on, off = load(on_path), load(off_path)
    page = parse(off_path)[0]
    w, h = on.size
    # 1. The content above the banner did not move.
    diff = ImageChops.difference(on.crop((0, 0, w, BANNER_TOP_PX)), off.crop((0, 0, w, BANNER_TOP_PX)))
    # Blank out the status-bar clock.
    diff.paste((0, 0, 0), STATUS_BAR_CLOCK_BOX)
    raw = diff.tobytes()
    moved = sum(1 for i in range(0, len(raw), 3) if max(raw[i], raw[i + 1], raw[i + 2]) >= 4)
    if moved:
        problems.append(f"{moved} px above the banner differ between ads on and ads off — the page content moved")
    # 2. On Alarms the card the banner was covering is visible again.
    if page == "alarms":
        px = off.load()
        x0, x1 = int(16 * SCALE), w - int(16 * SCALE)
        window = range(TAB_BAR_RIM_PX[0] - BANNER_BLOCK_PT * SCALE, TAB_BAR_RIM_PX[0])
        card = sum(1 for y in window for x in range(x0, x1, 2) if close(px[x, y], check_m3.SURFACE["light"]))
        total = len(window) * len(range(x0, x1, 2))
        if card < 0.60 * total:
            problems.append(f"with ads off only {100 * card / total:.0f}% of the handed-back 68pt is the third alarm card — the area was not handed back to the content")
    return problems


def check(path):
    parsed = parse(path)
    if parsed is None:
        return "FAIL", f"{os.path.basename(path):40s} not an M5 screenshot name"
    page, state = parsed
    im = load(path)
    problems = []
    if im.size != (WIDTH_PT * SCALE, HEIGHT_PT * SCALE):
        problems.append(f"{im.size[0]}x{im.size[1]} px, expected {WIDTH_PT * SCALE}x{HEIGHT_PT * SCALE} (SE, 2x)")
        return "FAIL", "; ".join(problems)
    if not settled(im):
        bad = check_m3.first_unsettled(im, "light")
        problems.append(f"page is not settled: pixel at ({bad[0]}, {bad[1]}) is {bad[2]}, not {BG['light']}")
    if state == "ads-on":
        check_ads_on(im, page, problems)
    else:
        check_ads_off(im, page, problems)
    return ("FAIL", "; ".join(problems)) if problems else ("ok", "")


def expected_names():
    return {f"m5-se-{page}-{state}.png" for page in PAGES for state in STATES}


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            return 2
        if parse(args[1]) is None:
            print(f"not an M5 screenshot name: {args[1]}", file=sys.stderr)
            return 2
        return 0 if settled(load(args[1])) else 1

    directory = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(directory, "m5-*.png")))
    if not files:
        print(f"no M5 screenshots in {directory}", file=sys.stderr)
        return 2
    names = {os.path.basename(f) for f in files}
    expected = expected_names()
    bad = 0
    print(f"{'screenshot':40s} result")
    print("-" * 120)
    passed = 0
    for f in files:
        status, message = check(f)
        if status == "ok":
            passed += 1
        else:
            bad += 1
        print(f"{os.path.basename(f):40s} {message if status == 'FAIL' else 'ok'}  [{status}]")
    print("-" * 120)
    missing = sorted(expected - names)
    for name in missing:
        bad += 1
        print(f"FAIL {name:40s} missing from the M5 set")
    extra = sorted(names - expected)
    for name in extra:
        bad += 1
        print(f"FAIL {name:40s} not part of the M5 set")
    # Across the two states of each page (both shots present). A failing
    # pair fails its ads-off shot: that is the shot making the claim.
    pairs = 0
    for page in PAGES:
        on_path = os.path.join(directory, f"m5-se-{page}-ads-on.png")
        off_path = os.path.join(directory, f"m5-se-{page}-ads-off.png")
        if not (os.path.exists(on_path) and os.path.exists(off_path)):
            continue
        pairs += 1
        label = f"{page}: ads on vs off"
        problems = check_pair(on_path, off_path)
        if problems:
            passed -= 1
            bad += 1
            print(f"{label:40s} {'; '.join(problems)}  [FAIL]")
        else:
            print(f"{label:40s} ok  [ok]")
    print("-" * 120)
    print(f"{passed}/{len(expected)} screenshots pass ({pairs} on/off pair(s) compared)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
