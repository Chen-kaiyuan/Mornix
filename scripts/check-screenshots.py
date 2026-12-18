#!/usr/bin/env python3
"""Pixel-check the M0 screenshot matrix (brief §5.5).

Verifies from the rendered pixels, not by eye, for every screenshot in
docs/reports/m0-screenshots/:

  background    the page background is the designed MxBackground for the theme
  banner        the ad banner is present on the three content tabs of the
                default build, and absent on Settings and on every -adsoff shot
  banner fill   the banner's fill is the designed MxAd colour
  banner height the banner is 60pt tall
  banner inset  the banner is 16pt from each side of the screen
  no hole       on -adsoff shots the page background reaches the same line as
                on the Settings page (which never has a banner), i.e. closing
                the ad leaves no empty band behind

What this script deliberately does NOT check: the 8pt gap between the banner
and the tab bar. That gap is measured against the tab bar's layout container,
which does not correspond to an edge visible in a screenshot (the bar is a
floating capsule shorter than its container), so it cannot be measured from
pixels. It is covered by the unit test "reserving the banner removes exactly
68pt of content height" (60 + 8) in MornixTests/AdBannerTests.swift.

The banner-to-tab-bar gap and the title/placeholder typography are likewise
covered by unit tests, not here.

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-screenshots.py [screenshot-dir]      full check
  python3 scripts/check-screenshots.py --bg-only <file.png>   exit 0 iff the
                                                            page background is
                                                            already the exact
                                                            designed colour
                                                            (used by capture-
                                                            matrix.sh to detect
                                                            mid-fade frames)
"""

import glob
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m0-screenshots")

# Design values (DESIGN.md §2 / §5), 0-255.
BG = {"light": (247, 243, 236), "dark": (18, 22, 32)}     # MxBackground #F7F3EC / #121620
AD = {"light": (241, 236, 226), "dark": (38, 35, 28)}     # MxAd         #F1ECE2 / #26231C
SCALE = {"se": 2, "std": 3, "max": 3}                     # px per pt
BANNER_HEIGHT_PT = 60
BANNER_SIDE_INSET_PT = 16
TOLERANCE = 3                                             # per channel
# Anti-aliased edges cost a fraction of a pt top and bottom.
HEIGHT_TOL_PT = 1.5
INSET_TOL_PT = 1.5


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def parse(name):
    # m0-<device>-<tab>-<theme>[-adsoff].png
    parts = os.path.splitext(os.path.basename(name))[0].split("-")
    adsoff = parts[-1] == "adsoff"
    if adsoff:
        parts = parts[:-1]
    return parts[1], parts[2], parts[3], adsoff   # device, tab, theme, adsoff


def longest_run(values):
    """Longest contiguous run of True in `values` as (start, end) indices."""
    best = (0, 0)
    start = None
    for i, v in enumerate(values):
        if v:
            if start is None:
                start = i
            if i - start > best[1] - best[0]:
                best = (start, i)
        else:
            start = None
    return best


def background_ok(im, theme):
    """True iff the page background in the content area is the designed colour."""
    w, h = im.size
    x = w // 2
    samples = [im.getpixel((x, y)) for y in range(int(0.30 * h), int(0.45 * h))]
    return all(close(c, BG[theme]) for c in samples)


def check(path):
    device, tab, theme, adsoff = parse(path)
    s = SCALE[device]
    im = Image.open(path).convert("RGB")
    w, h = im.size
    bg, ad = BG[theme], AD[theme]
    problems = []

    # --- background ------------------------------------------------------------
    if not background_ok(im, theme):
        mid = im.getpixel((w // 2, int(0.40 * h)))
        problems.append(f"background {mid} is not MxBackground {bg}")

    # --- banner ----------------------------------------------------------------
    # Sample a column a quarter of the way across the banner: clear of the 14pt
    # corner radius at both ends and of the centred label text.
    x_col = int((BANNER_SIDE_INSET_PT + (w / s - 2 * BANNER_SIDE_INSET_PT) * 0.25) * s)
    run = longest_run([close(im.getpixel((x_col, y)), ad) for y in range(h)])
    has_banner = (run[1] - run[0]) >= 0.8 * BANNER_HEIGHT_PT * s
    wants_banner = tab != "settings" and not adsoff

    if wants_banner and not has_banner:
        problems.append("banner expected but not found")
    if not wants_banner and has_banner:
        problems.append("banner must be absent but is present")

    if has_banner:
        top_pt, bottom_pt = run[0] / s, (run[1] + 1) / s
        height_pt = bottom_pt - top_pt
        if abs(height_pt - BANNER_HEIGHT_PT) > HEIGHT_TOL_PT:
            problems.append(f"banner height {height_pt:.1f}pt != {BANNER_HEIGHT_PT}pt")
        # Horizontal insets, measured along the banner's vertical centre.
        y_mid = int((run[0] + run[1]) / 2)
        xs = [x for x in range(w) if close(im.getpixel((x, y_mid)), ad)]
        left_pt = xs[0] / s
        right_pt = (w - 1 - xs[-1]) / s
        if abs(left_pt - BANNER_SIDE_INSET_PT) > INSET_TOL_PT or \
           abs(right_pt - BANNER_SIDE_INSET_PT) > INSET_TOL_PT:
            problems.append(f"banner side insets {left_pt:.1f}/{right_pt:.1f}pt != {BANNER_SIDE_INSET_PT}pt")

    # --- no hole on ads-off shots ----------------------------------------------
    # The page background must reach the same bottom line as on the Settings
    # page, which never carries a banner.
    bottom_pt = None
    if adsoff and tab != "settings":
        bottom_pt = background_bottom(im, bg, s)
        settings = os.path.join(os.path.dirname(path), f"m0-{device}-settings-{theme}.png")
        if os.path.exists(settings):
            ref = background_bottom(Image.open(settings).convert("RGB"), bg, s)
            if abs(bottom_pt - ref) > 1.0:
                problems.append(f"ads-off background stops at {bottom_pt:.1f}pt, Settings page at {ref:.1f}pt (hole of {ref - bottom_pt:.1f}pt)")
        else:
            problems.append("no Settings screenshot to compare the ads-off background against")

    status = "PASS" if not problems else "FAIL"
    detail = "; ".join(problems) if problems else "ok"
    return status, f"{os.path.basename(path):38s} {theme:5s} banner={'yes' if has_banner else 'no ':3s} {detail}"


def background_bottom(im, bg, s):
    """Lowest y (pt) of the page background along a column in the content area.

    Uses the horizontal centre; on content pages the placeholder text ends well
    above, so the run there is the uninterrupted page background.
    """
    w, h = im.size
    x = w // 2
    ys = [close(im.getpixel((x, y)), bg) for y in range(h)]
    run = longest_run(ys)
    return (run[1] + 1) / s


def main():
    args = sys.argv[1:]
    if args and args[0] == "--bg-only":
        if len(args) != 2:
            print("usage: --bg-only <file.png>", file=sys.stderr)
            return 2
        _, _, theme, _ = parse(args[1])
        return 0 if background_ok(Image.open(args[1]).convert("RGB"), theme) else 1

    d = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(d, "*.png")))
    if not files:
        print(f"no screenshots in {d}", file=sys.stderr)
        return 2
    bad = 0
    print(f"{'screenshot':38s} theme  ad banner  result")
    print("-" * 100)
    for f in files:
        status, line = check(f)
        bad += status == "FAIL"
        print(f"{line}  [{status}]")
    print("-" * 100)
    print(f"{len(files)} screenshots, {len(files) - bad} PASS, {bad} FAIL")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
