#!/usr/bin/env python3
"""Pixel-check the M6 screenshot matrix (brief §3).

Every screenshot in docs/reports/m6-screenshots/, verified from the rendered
pixels, not by eye. File names encode the state:

    m6-<device>-<page>-<lang><cycle>-<theme>-<size>[-bottom].png

  device  se (375pt, 2x, 667pt tall) | pro (402pt, 3x, the 18 Pro)
  page    alarms | alarms-empty | editor | clock | city-picker | stopwatch |
          share | settings | confirm | ringing
  lang    zh | en          cycle 12 | 24          theme  light | dark
  size    l | xl | xxl | xxxl | ax1   (`.large` … `.accessibility1`)
  -bottom every page scrolled to the very bottom at ax1 (8 files, taken by
          `DynamicTypeUITests.testCaptureScrolledToBottom`)

What is proved, per screenshot:

  size landed     the text size in the file name is the one on screen. The
                  page title's ink band is measured and compared with the same
                  page's `-l` shot: at ax1 it is 1.45–1.65× taller (the
                  `UIFontMetrics` factor for `.accessibilityMedium` is 1.55).
                  (At l the ratio is 1 by construction; at xl / xxl / xxxl the
                  ratio must grow with the size.) The brief's trap (1): a size
                  that did not land must not pass as one that did.
  title           on a tab page the title is present and not clipped: its ink
                  is entirely below the status bar, inside the page margins
                  and above the first card.
  banner          where a page has the ad banner (every tab page but
                  Settings, which has none by design), it is a 60pt band of
                  MxAd whose bottom is 8pt above the tab bar — the tab bar
                  below it — and nothing of the page's content shows on it.
  ellipsis        no text is truncated with an ellipsis, except where a
                  deliberate `lineLimit` is documented in EXEMPT below.
  safe area       primary controls sit inside the safe area: nothing of the
                  page's own ink is drawn under the home indicator, and the
                  Share sheet's buttons end above it.
  sheet           on the three sheet pages the sheet has risen: its top edge
                  is where a sheet's is (measured, see SHEET_TOP) with the
                  dimmed page above it, and its title (Cancel, the heading,
                  Save / the search field) is on it, clear of the top edge.
  contrast        the title's ink on the page background, as rendered: ≥ 4.5:1.

Colour constants are read from the asset catalog
(`Mornix/Resources/Assets.xcassets/<name>.colorset/Contents.json`), not typed
in here: the `components` are 0–1 floats and are multiplied by 255.

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m6-screenshots.py [screenshot-dir]        full check
  python3 scripts/check-m6-screenshots.py --settled <file.png>    exit 0 iff the
                                                                   frame is not
                                                                   one flat colour
"""

import glob
import json
import os
import re
import sys

from PIL import Image, ImageStat

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEFAULT_DIR = os.path.join(ROOT, "docs", "reports", "m6-screenshots")
ASSETS = os.path.join(ROOT, "Mornix", "Resources", "Assets.xcassets")

PAGES = ("alarms", "alarms-empty", "editor", "clock", "city-picker", "stopwatch",
         "share", "settings")
SPOTS = ("confirm", "ringing")
SIZES = ("l", "xl", "xxl", "xxxl", "ax1")
NAME = re.compile(r"^m6-(se|pro)-(" + "|".join(PAGES + SPOTS) + r")-(zh|en)(12|24)-"
                  r"(light|dark)-(" + "|".join(SIZES) + r")(-bottom)?\.png$")
# The ringing page on its side, written by `OrientationUITests`
# (`testRecordLandscapeFramesAndCapture`) to the runner's container and
# copied in by hand: the default size in both languages and both
# appearances, and `.accessibility1` in both. Not a `-size` tag like the
# matrix: `LANDSCAPE_SIZES` is its own.
LANDSCAPE_SIZES = ("l", "ax1")
LANDSCAPE_NAME = re.compile(r"^m6-ring-landscape-(zh|en)-(light|dark)("
                            + "|".join("-" + z for z in LANDSCAPE_SIZES if z != "l")
                            + r")?\.png$")

SCALE = {"se": 2, "pro": 3}
WIDTH_PT = {"se": 375, "pro": 402}
HEIGHT_PT = {"se": 667, "pro": 874}
TOLERANCE = 3                      # per channel, the M3 / M4 / M5 checkers' default

# --- geometry, measured on this SDK ----------------------------------------------
# Per device. The SE's values are the ones every earlier checker was written
# against; the 18 Pro's are measured on its own eight `ax1` shots (3x,
# 402×874pt) and are consistent with the SE's shifted by the 207pt the 18 Pro
# is taller: 583.5 + 207 = 790.5 against 790.7 measured, 646 + 207 = 853
# against 853.0.
MARGIN_PT = 16                     # the page margins (DESIGN.md §4)
BANNER_HEIGHT_PT = 60
BANNER_GAP_PT = 8
STATUS_BAR_PT = {"se": 20, "pro": 62}         # the status bar's height
# The floating tab bar capsule's rim rows.
TAB_BAR_RIM_PT = {"se": (583.5, 646.0), "pro": (790.7, 853.0)}
HOME_INDICATOR_PT = {"se": 34, "pro": 34}     # the bottom safe-area inset
# Each sheet's top edge, measured at every one of the five sizes: the same to
# the half point. The editor and the city picker are full-height sheets
# (`.large`), so their top edge is the status bar's; the share preview is
# presented at `.medium` and its height does not change with the text size —
# what changes is how much of it the header and the buttons leave for the
# card.
SHEET_TOP_PT = {
    "se": {"editor": 20.0, "city-picker": 20.0, "share": 312.0},
    "pro": {"editor": 62.0, "city-picker": 62.0, "share": 415.0},
}
TITLE_RATIO_AX1 = (1.45, 1.65)     # ink-band ratio ax1 / l; the metrics factor is 1.55
CONTRAST_FLOOR = 4.5

# Pages that carry the ad banner (MX_ADS=1: every tab page except Settings).
WITH_BANNER = ("alarms", "alarms-empty", "clock", "stopwatch")
SHEET_PAGES = ("editor", "city-picker", "share")

# Deliberate truncations, each with the `lineLimit` that causes it. Everything
# else that shows an ellipsis is a failure. Keyed (device, page, size).
#
# The city names that truncate at the accessibility sizes *beyond* ax1 (AX3 /
# AX5: "Lond…", "Bei…", `lineLimit(1)` in `CityRowView`; brief §0: the M3
# row-layout decision stands) are outside the five sizes this matrix captures
# and are recorded in the report instead. Within the five sizes this table is
# expected to stay empty; if the run finds an ellipsis it is either fixed or
# listed here with the `lineLimit` that causes it — never passed silently.
EXEMPT = {}

# Controls that reach into the bottom safe area *on `main` as well*. Keyed by
# page. The checker reports each as the exemption it is, never as a pass, and
# the report lists them under §Out of scope (brief §0: record, do not fix).
#
# How "on `main` as well" is known without a `main` build of these shots: at
# `.large` the M6 fonts render identically to `main`'s fixed ones (the brief's
# probe C), so the `-l` shot *is* main's layout; and the measurements are
# the same at `l` and at `ax1`, so M6's larger text did not move the control.
#
# M7 removed three entries — `editor`, `share` and `confirm` — because M7b
# fixed what they excused (the sheets' bottom padding, `MxPageScaffold.
# sheetBottomReserve` / `sheetBottomPadding`; the confirm dialog's scrollable
# content with its buttons fixed at the bottom). The removal was proved on
# both phones from screenshots of the merged tree, with the three entries
# popped from this dictionary: SE 48/48 clean (editor, share, confirm ×
# {zh, en} × {12, 24} × {light, dark} × {l, ax1}), 18 Pro 6/6 clean (the same
# pages, en 12h light, l and ax1) — 0 px of ink under the home indicator in
# any of them (m7b-report §Screenshots, and the coordinator's merge note).
SAFE_AREA_EXEMPT = {
    # The city picker is a full-height list: the rows scroll under the home
    # indicator as any list's do, and stop clear of it when scrolled to the
    # end. The content passing through is not a fixed control.
    "city-picker": "list rows scroll through the bottom safe area",
}

# History — what the three removed entries excused, before M7b:
#   editor:  the Delete button's fill measured 611.0–654.5pt on the SE at
#            `.large` and `.accessibility1` alike; the safe area starts at 633.
#   share:   the share sheet at `.medium` on the SE — its actions ended at
#            647.0pt. (On the 18 Pro the same sheet ended at 821.3 of 874,
#            inside the safe area: the SE's half-height sheet was too short.)
#   confirm: a card centred on the editor sheet; at `.accessibility1` in
#            English on the SE its lower edge reached past 633. (An earlier
#            comment here put that at the "Delete Alarm" label's baseline,
#            641.5pt; that label belongs to the editor footer, not the dialog
#            — the dialog's card ended at 434.0pt on the SE at that size.)

# Spots that are always night, whatever `-mxTheme` they were captured under:
# the ringing page forces the night appearance, so a `-light-` shot of it is
# a dark page. Their safe-area check reads the page with the dark palette —
# with the light one the night background (28, 40, 66) lies 32 from
# `INK["light"]` (42, 38, 34), inside the 40 tolerance, and the whole page
# counted as ink: 15300 px on every ringing shot.
ALWAYS_NIGHT = ("ringing",)

def colour(name, appearance):
    """(r, g, b) 0–255 of an asset-catalog colour, read from its JSON."""
    path = os.path.join(ASSETS, name + ".colorset", "Contents.json")
    with open(path) as f:
        doc = json.load(f)
    for entry in doc["colors"]:
        looks = entry.get("appearances", [])
        is_dark = any(a.get("value") == "dark" for a in looks)
        if is_dark == (appearance == "dark"):
            c = entry["color"]["components"]
            return tuple(int(round(float(c[k]) * 255)) for k in ("red", "green", "blue"))
    raise SystemExit(f"{name}.colorset has no {appearance} colour")


def load_colours():
    return {n: {a: colour(n, a) for a in ("light", "dark")}
            for n in ("MxInk", "MxBackground", "MxSurface", "MxSurface2", "MxAccentInk",
                      "MxAccent", "MxLine", "MxAd")}


C = load_colours()
INK, BG, SURFACE, SURFACE2 = C["MxInk"], C["MxBackground"], C["MxSurface"], C["MxSurface2"]
ACCENT_INK, ACCENT, LINE, AD = C["MxAccentInk"], C["MxAccent"], C["MxLine"], C["MxAd"]


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def dist(a, b):
    return max(abs(x - y) for x, y in zip(a[:3], b[:3]))


def parse(name):
    m = NAME.match(os.path.basename(name))
    return m.groups() if m else None


def load(path):
    return Image.open(path).convert("RGB")


def expected_names():
    """The files a complete matrix holds — the same rule as
    `capture-m6-matrix.sh`, which says why Tier 2 is 112 and not the brief's
    56 (the brief subtracts 8; the loop's skip leaves 2 × 2 × 2 × 2 per page)."""
    names = set()
    for page in PAGES:
        for size in SIZES:                                   # Tier 1
            names.add(f"m6-se-{page}-en12-light-{size}.png")
        for lang in ("zh", "en"):                            # Tier 2
            for cycle in ("12", "24"):
                for theme in ("light", "dark"):
                    for size in ("l", "ax1"):
                        if (lang, cycle, theme) == ("en", "12", "light"):
                            continue                         # already in Tier 1
                        names.add(f"m6-se-{page}-{lang}{cycle}-{theme}-{size}.png")
        names.add(f"m6-se-{page}-en12-light-ax1-bottom.png")  # scrolled to the end
        names.add(f"m6-pro-{page}-en12-light-ax1.png")        # the 18 Pro pass
    # The landscape ringing captures (SE only).
    for lang in ("zh", "en"):
        for theme in ("light", "dark"):
            names.add(f"m6-ring-landscape-{lang}-{theme}.png")
        # `.accessibility1` was captured in light only (the page is night
        # either way, so a dark twin would be the same file).
        names.add(f"m6-ring-landscape-{lang}-light-ax1.png")
    for page in SPOTS:                                       # Tier 3
        for lang in ("zh", "en"):
            for theme in ("light", "dark"):
                for size in ("l", "ax1"):
                    names.add(f"m6-se-{page}-{lang}12-{theme}-{size}.png")
    return names


# --- settled ----------------------------------------------------------------------

def flat(im):
    """True when the frame is one flat colour (a launch frame, a blank page)."""
    return max(ImageStat.Stat(im).stddev) < 2


# --- ink --------------------------------------------------------------------------

def is_ink(px, theme, x, y):
    c = px[x, y]
    return dist(c, INK[theme]) <= 40 or dist(c, ACCENT_INK[theme]) <= 60


def ink_rows(im, theme, x0=0, x1=None, y0=0, y1=None):
    """[(y_start, y_end, count)] bands of consecutive rows that hold ink
    between x0 and x1, each with its widest row's ink count."""
    w, h = im.size
    x1 = w if x1 is None else x1
    y1 = h if y1 is None else y1
    px = im.load()
    bands, start, widest = [], None, 0
    for y in range(y0, y1):
        n = sum(1 for x in range(x0, x1) if is_ink(px, theme, x, y))
        if n and start is None:
            start, widest = y, n
        elif n:
            widest = max(widest, n)
        elif start is not None:
            bands.append((start, y - 1, widest))
            start = None
    if start is not None:
        bands.append((start, y1 - 1, widest))
    return bands


def band_box(im, theme, band, x0=0, x1=None):
    """(x0, y0, x1, y1) px: the bounding box of the ink in one `ink_rows` band."""
    w = im.size[0]
    x1 = w if x1 is None else x1
    px = im.load()
    xs, ys = [], []
    for y in range(band[0], band[1] + 1):
        for x in range(x0, x1):
            if is_ink(px, theme, x, y):
                xs.append(x)
                ys.append(y)
    return min(xs), min(ys), max(xs), max(ys) if xs else None


def title_band(im, theme, s, device="se"):
    """The page title's ink band: the first band of ink below the status bar
    that is at least 14pt tall (the `title-page` row at `.large` measures
    31.0pt tall in English; the status-bar text above it is 11.5pt)."""
    top = int((STATUS_BAR_PT[device] + 2) * s)
    for b in ink_rows(im, theme, 0, int(im.size[0] * 0.72), top):
        if (b[1] - b[0] + 1) / s >= 14:
            return b
    return None


# --- the tab bar ------------------------------------------------------------------

def _lum(p):
    return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]


def tab_bar_rim(im, s):
    """(top, bottom) rows (px) of the floating tab bar capsule's rim, or None.

    The method of `check-m5-screenshots.py`, with two findings from this
    matrix built in. A rim row differs markedly in luminance from the rows
    above and below it over the middle half of the screen.

    * Which way it differs depends on the appearance — measured: in light the
      rim is darker than the page (253 → 222 at 583.5pt), in dark it is
      lighter (21 → 107 at 584.0pt). Both directions are tried.
    * The capsule is the last thing on the screen. On Settings — no banner
      there, the cards run down behind the bar — a card's 1pt `MxLine`
      separator is such a row too, and the first hit was one at 425.5pt. So
      the rows are merged into hairlines and the capsule's edges are the last
      two, not the first.
    """
    w, h = im.size
    px = im.load()
    cols = range(w // 4, 3 * w // 4, 4)
    for sign in (1, -1):
        rows = []
        for y in range(int(0.60 * h), h - 1):
            hit = sum(1 for x in cols
                      if sign * _lum(px[x, y]) < sign * _lum(px[x, y - 1]) - 8
                      and sign * _lum(px[x, y]) < sign * _lum(px[x, y + 1]) - 8)
            if hit >= 0.8 * len(cols):
                rows.append(y)
        lines, last = [], None
        for y in rows:
            if last is None or y - last > 2:
                lines.append(y)
            last = y
        if len(lines) >= 2:
            return lines[-2], lines[-1]
    return None


def ad_band(im, theme, s):
    """(top, bottom) px of the MxAd banner's band, or None: the last run of
    rows, at least 20pt tall, that are ≥ 80% MxAd between the page margins."""
    w, h = im.size
    px = im.load()
    x0, x1 = int(MARGIN_PT * s), w - int(MARGIN_PT * s)
    need = 0.80 * len(range(x0, x1, 3))
    runs, start = [], None
    for y in range(h):
        on = sum(1 for x in range(x0, x1, 3) if close(px[x, y], AD[theme], 2)) >= need
        if on and start is None:
            start = y
        elif not on and start is not None:
            runs.append((start, y - 1))
            start = None
    if start is not None:
        runs.append((start, h - 1))
    tall = [r for r in runs if (r[1] - r[0] + 1) >= 20 * s]
    return tall[-1] if tall else None


# --- ellipsis ---------------------------------------------------------------------

def has_ellipsis(im, theme, s, box=None):
    """True if the box (default: the whole frame) shows an ellipsis: three
    lone ink dots in a row, about as wide as one another and evenly spaced,
    with clear space above, below and beside each — so not the dot of an `i`,
    a colon, or the decimal point of a time. Modelled on the M4 checker."""
    px = im.load()
    w, h = im.size
    x0, y0, x1, y1 = box or (0, 0, w - 1, h - 1)

    def ink(x, y):
        return x0 <= x <= x1 and y0 <= y <= y1 and is_ink(px, theme, x, y)

    def lone_dot(x, y):
        if not ink(x, y) or ink(x - 1, y):
            return None
        end = x
        while ink(end + 1, y):
            end += 1
        run = end - x + 1
        if run > max(2, int(round(1.6 * s))):
            return None
        clear = max(2, int(round(1.0 * s)))
        for d in range(1, clear + 1):
            if ink(x - d, y) or ink(end + d, y):
                return None
            for xx in range(x - 1, end + 2):
                if ink(xx, y - d) or ink(xx, y + d):
                    return None
        return end

    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if not ink(x, y):
                continue
            end = lone_dot(x, y)
            if end is None:
                continue
            first = end - x + 1
            for gap in range(max(2, int(round(2.0 * s))), max(3, int(round(5.0 * s))) + 1):
                x2 = end + 1 + gap
                if x2 + first - 1 > x1:
                    continue
                end2 = lone_dot(x2, y)
                if end2 is None or end2 - x2 + 1 != first:
                    continue
                x3 = end2 + 1 + gap
                end3 = lone_dot(x3, y)
                if end3 is not None and end3 - x3 + 1 == first:
                    return (x, y)
    return None


# --- contrast ---------------------------------------------------------------------

def contrast(a, b):
    def lum(c):
        def f(v):
            v = v / 255.0
            return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
        return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def title_contrast(im, theme, band):
    """The contrast of the title's strongest ink against the page background,
    as rendered. "Strongest" = the pixel of the band furthest from the
    background in luminance; anti-aliased edge pixels are never it."""
    px = im.load()
    w = im.size[0]
    best, best_px = 0.0, None
    for y in range(band[0], band[1] + 1):
        for x in range(int(w * 0.72)):
            if not is_ink(px, theme, x, y):
                continue
            r = contrast(px[x, y], BG[theme])
            if r > best:
                best, best_px = r, (x, y)
    return best, best_px


# --- sheets -----------------------------------------------------------------------

def sheet_top(im, theme):
    """Top (px) of a presented sheet: the first row where 30% and 70% across
    are both MxSurface (`check-m3-screenshots.py`'s `sheet_top_of`)."""
    w, h = im.size
    px = im.load()
    xs = (int(w * 0.30), int(w * 0.70))
    for y in range(h):
        if all(close(px[x, y], SURFACE[theme]) for x in xs):
            return y
    return h


# --- the checks -------------------------------------------------------------------

def check(im, device, page, lang, cycle, theme, size, bottom, problems, baseline=None, notes=None):
    notes = [] if notes is None else notes
    s = SCALE[device]
    w, h = im.size
    px = im.load()

    # --- the frame has something on it -----------------------------------------
    if flat(im):
        problems.append("the frame is one flat colour")
        return

    # --- sheet pages: risen, with its header on it ------------------------------
    if page in SHEET_PAGES and not bottom:
        top = sheet_top(im, theme)
        want = SHEET_TOP_PT[device][page]
        if abs(top / s - want) > 3:
            problems.append(f"the sheet's top edge is at {top / s:.1f}pt, expected {want:.0f}pt")
        # The page behind a presented sheet is dimmed: the rows 1–4pt above
        # the sheet's edge are neither bare page nor sheet colour. (A card
        # on the bare page has page background right above it.) The half row
        # straight above the edge is the edge's own anti-aliased transition —
        # measured (19,21,29) against a dimmed (13,16,24) and a bare
        # (18,22,32) — and is left out of the test.
        if any(close(px[x, y], BG[theme]) or close(px[x, y], SURFACE[theme])
               for y in range(max(0, top - int(4 * s)), top - s)
               for x in (int(w * 0.30), int(w * 0.70))):
            problems.append("the rows above the sheet are bare page or sheet colour: the page behind is not dimmed (the sheet did not present)")
        # The header: Cancel at the left, the title centred, in the first
        # 70pt of the sheet, not touching the sheet's top edge, and the two
        # not on top of each other — Cancel's ink ends left of the title's.
        # The grabber (a 36×5pt capsule in MxLine, 8pt below the sheet's top
        # edge) is in this band too; the header's *text* starts below it.
        # Between the page margins, so that the dimmed page in the sheet's
        # rounded top corners is not read as header text.
        hx0, hx1 = int(MARGIN_PT * s), w - int(MARGIN_PT * s)
        header = ink_rows(im, theme, x0=hx0, x1=hx1, y0=top + int(14 * s), y1=top + int(70 * s))
        if not header:
            problems.append("no text in the sheet's header band (below the grabber, to 70pt)")
        else:
            hy0, hy1 = header[0][0], header[-1][1]
            # Split the header band by columns: the left 100pt is Cancel (or
            # the share sheet's Cancel), the middle third the title.
            left = ink_rows(im, theme, x0=0, x1=int(100 * s), y0=hy0, y1=hy1 + 1)
            middle = ink_rows(im, theme, x0=int(w * 0.33), x1=int(w * 0.67), y0=hy0, y1=hy1 + 1)
            if not left and page != "city-picker":
                problems.append("no Cancel text in the sheet's header (the left 100pt)")
            if not middle:
                problems.append("no title text in the sheet's header (the middle third)")
        # Size landed on a sheet too: the title in the header (the middle
        # third) is taller at ax1 than at l — the `title-sheet` row follows
        # the text size. Measured against the same sheet's `-l` shot.
        if baseline is not None and size in ("ax1", "xl", "xxl", "xxxl"):
            mid = ink_rows(im, theme, x0=int(w * 0.33), x1=int(w * 0.67), y0=top, y1=top + int(70 * s))
            height = (mid[0][1] - mid[0][0] + 1) / s if mid else 0.0
            ratio = height / baseline if baseline else 0.0
            if size == "ax1" and not TITLE_RATIO_AX1[0] <= ratio <= TITLE_RATIO_AX1[1]:
                problems.append(f"the sheet title's ink band is {height:.1f}pt at ax1 against {baseline:.1f}pt at l (×{ratio:.3f}): the text size did not land")
            if size != "ax1" and not height > baseline:
                problems.append(f"the sheet title's ink band is {height:.1f}pt at {size}, not taller than {baseline:.1f}pt at l: the text size did not land")
        # The actions end above the home-indicator inset — except where that
        # is not so on `main` either (SAFE_AREA_EXEMPT).
        if page == "share":
            rows = [y for y in range(top, h) if any(close(px[x, y], ACCENT[theme], tol=8) for x in range(0, w, 3))]
            if not rows:
                problems.append("the Share button (MxAccent fill) not found")
            else:
                last = rows[-1] / s
                if last > h / s - HOME_INDICATOR_PT[device] + 0.5 and "share" not in SAFE_AREA_EXEMPT:
                    problems.append(f"the Share button ends at {last:.1f}pt, inside the bottom safe area ({h / s - HOME_INDICATOR_PT[device]:.0f}pt)")

    # --- tab pages -------------------------------------------------------------
    if page in PAGES and page not in SHEET_PAGES:
        band = title_band(im, theme, s, device) if not bottom else None
        if band is None and not bottom:
            problems.append("the page title's ink band was not found below the status bar")
        if band is not None:
            x0, y0, x1, y1 = band_box(im, theme, band)
            # Present and not clipped: clear of the status bar, of the page
            # margins, and of the screen's edges.
            if y0 / s < STATUS_BAR_PT[device]:
                problems.append(f"the title starts at {y0 / s:.1f}pt: inside the status bar")
            if x0 / s < MARGIN_PT - 1.5:
                problems.append(f"the title starts at x={x0 / s:.1f}pt: outside the {MARGIN_PT}pt page margin (clipped)")
            if x1 / s > w / s - MARGIN_PT + 1.5:
                problems.append(f"the title ends at x={x1 / s:.1f}pt of {w / s}: outside the page margin (clipped)")
            # Size landed: against the same page's `-l` shot.
            height = (band[1] - band[0] + 1) / s
            if size == "l" and baseline is not None:
                pass
            if size == "ax1" and baseline is not None:
                ratio = height / baseline
                if not TITLE_RATIO_AX1[0] <= ratio <= TITLE_RATIO_AX1[1]:
                    problems.append(f"the title's ink band is {height:.1f}pt at ax1 against {baseline:.1f}pt at l (×{ratio:.3f}): "
                                    f"the text size did not land (expected ×{TITLE_RATIO_AX1[0]}–{TITLE_RATIO_AX1[1]})")
            if size in ("xl", "xxl", "xxxl") and baseline is not None:
                if not height > baseline:
                    problems.append(f"the title's ink band is {height:.1f}pt at {size}, not taller than {baseline:.1f}pt at l: the text size did not land")
            # Contrast, as rendered.
            ratio_c, _ = title_contrast(im, theme, band)
            if ratio_c < CONTRAST_FLOOR:
                problems.append(f"the title's contrast on the page background is {ratio_c:.2f}:1 as rendered, below {CONTRAST_FLOOR}:1")

        # The ad banner, where the page has one, with the tab bar below it.
        rim = tab_bar_rim(im, s)
        if page in WITH_BANNER:
            band_ad = ad_band(im, theme, s)
            if band_ad is None:
                problems.append("no MxAd band at least 20pt tall found — the banner is missing")
            else:
                height = (band_ad[1] - band_ad[0] + 1) / s
                if abs(height - BANNER_HEIGHT_PT) > 1.5:
                    problems.append(f"the banner is {height:.1f}pt tall, expected {BANNER_HEIGHT_PT}")
                if rim is None:
                    problems.append("the tab bar capsule's rim was not found — cannot place the banner")
                else:
                    gap = (rim[0] - band_ad[1] - 1) / s
                    if abs(gap - BANNER_GAP_PT) > 1.0:
                        problems.append(f"the gap between the banner and the tab bar is {gap:.1f}pt, expected {BANNER_GAP_PT} — the tab bar is not directly below the banner")
                    expected_top = rim[0] - int(BANNER_GAP_PT * s) - BANNER_HEIGHT_PT * s
                    if abs(band_ad[0] - expected_top) > 2 * s:
                        problems.append(f"the banner's top is at {band_ad[0] / s:.1f}pt, expected ~{expected_top / s:.1f}pt")
                    # Nothing of the page's cards shows on the banner.
                    x0, x1 = int(MARGIN_PT * s), w - int(MARGIN_PT * s)
                    card = sum(1 for y in range(band_ad[0], band_ad[1] + 1) for x in range(x0, x1, 2)
                               if close(px[x, y], SURFACE[theme]))
                    if card >= 4 * s * s:
                        problems.append(f"card fill shows on the ad banner ({card} px): content is not clipped at the banner")
                    # The gap is bare page background: no content shows through it.
                    # The row above the rim is the capsule's own rounded edge
                    # in anti-aliasing — background blended towards the bar's
                    # fill, measured (233, 229, 221) against a bare (247, 243,
                    # 236) on the 18 Pro at 3x — and is the tab bar's, not
                    # content's. It is left out, as the sheet edge's is above.
                    if any(not close(px[x, y], BG[theme])
                           for y in range(band_ad[1] + 1, rim[0] - 1) for x in range(x0, x1, 2)):
                        problems.append("something shows in the gap under the banner — content is not clipped at the banner")
        else:
            if ad_band(im, theme, s) is not None:
                problems.append("an MxAd band is on a page that has no banner")
        if rim is not None and abs(rim[0] / s - TAB_BAR_RIM_PT[device][0]) > 1.0:
            problems.append(f"the tab bar's rim is at {rim[0] / s:.1f}pt, expected {TAB_BAR_RIM_PT[device][0]}pt — the tab bar moved")

    # --- safe area: no ink under the home indicator ------------------------------
    # The bottom 34pt (the home-indicator inset on the SE; the tab bar's 83pt
    # layout frame is 49 + 34) belongs to the system gesture. A page's own
    # text or control in it is a failure — unless listed in SAFE_AREA_EXEMPT,
    # which the checker reports as the exemption it is, never as a pass.
    # (Scrolled-to-the-bottom shots are content passing through, not a layout.)
    if (page in PAGES or page in SPOTS) and not bottom:
        y_safe = h - int(HOME_INDICATOR_PT[device] * s)
        xm0, xm1 = int(w / 2) - int(75 * s), int(w / 2) + int(75 * s)
        inked = [(x, y) for y in range(y_safe, h) for x in range(0, w, 2)
                 if not (xm0 <= x <= xm1) and is_ink(px, "dark" if page in ALWAYS_NIGHT else theme, x, y)]
        if len(inked) >= 4 * s * s:
            where = f"({inked[0][0] / s:.0f},{inked[0][1] / s:.0f}pt)"
            if page in SAFE_AREA_EXEMPT:
                notes.append(f"{SAFE_AREA_EXEMPT[page]}: {len(inked)} px of ink at {where}")
            else:
                problems.append(f"{len(inked)} px of ink in the bottom safe area {where} — a control is under the home indicator")

    # --- no ellipsis, except where documented -------------------------------------
    found = has_ellipsis(im, theme, s)
    if found:
        reason = EXEMPT.get((device, page, size))
        if reason is None:
            problems.append(f"an ellipsis (…) at ({found[0] / s:.0f},{found[1] / s:.0f}pt): a text is truncated")
        # else: a deliberate `lineLimit`, listed in EXEMPT


def check_file(path, baselines):
    device, page, lang, cycle, theme, size, bottom = parse(path)
    im = load(path)
    problems, notes = [], []
    s = SCALE[device]
    want = (int(WIDTH_PT[device] * s), int(HEIGHT_PT[device] * s))
    if im.size != want:
        problems.append(f"{im.size[0]}x{im.size[1]} px, expected {want[0]}x{want[1]} ({device}, {s}x)")
        return "FAIL", "; ".join(problems), notes
    baseline = baselines.get((device, page, lang, cycle, theme))
    check(im, device, page, lang, cycle, theme, size, bool(bottom), problems, baseline, notes)
    if problems:
        return "FAIL", "; ".join(problems), notes
    return "ok", "", notes


def title_height(path):
    """The title's ink-band height in pt on the `-l` shot of a page — the
    baseline its other sizes are compared with. The tab pages' title is the
    first ink band under the status bar; a sheet's is the ink in the middle
    third of its header. None where there is no title to measure."""
    device, page, lang, cycle, theme, size, bottom = parse(path)
    im = load(path)
    s = SCALE[device]
    if page in SHEET_PAGES:
        top = sheet_top(im, theme)
        mid = ink_rows(im, theme, x0=int(im.size[0] * 0.33), x1=int(im.size[0] * 0.67),
                       y0=top, y1=top + int(70 * s))
        return (mid[0][1] - mid[0][0] + 1) / s if mid else None
    if page in SPOTS or bottom:
        return None
    band = title_band(im, theme, s, device)
    return (band[1] - band[0] + 1) / s if band else None


def check_landscape(path, twins):
    """The landscape ringing captures, structurally.

    What these files are: `XCUIScreen.main.screenshot()` on the SE with the
    device held sideways. The PNG keeps the screen's own portrait pixel grid
    (750×1334) and the *content* is rotated a quarter turn inside it — so
    they are not laid out like the matrix shots and the page checks above do
    not apply to them; where the time and the buttons sit is asserted from
    their real frames by `OrientationUITests`, which is the authority on the
    layout. Checked here: the pixel size, that the frame is not blank, and
    that the light and dark captures of a pair are the same image — the
    ringing page forces the night appearance, so `-light-` and `-dark-` must
    not differ. `twins` maps each file to its partner in the other
    appearance.
    """
    name = os.path.basename(path)
    problems = []
    im = load(path)
    want = (WIDTH_PT["se"] * SCALE["se"], HEIGHT_PT["se"] * SCALE["se"])
    if im.size != want:
        problems.append(f"{im.size[0]}x{im.size[1]} px, expected {want[0]}x{want[1]}")
    elif flat(im):
        problems.append("the frame is one flat colour")
    twin = twins.get(path)
    if twin is None:
        problems.append("its capture in the other appearance is missing — cannot compare")
    elif os.path.exists(twin) and flat(load(twin)) is False:
        with open(path, "rb") as a, open(twin, "rb") as b:
            if a.read() != b.read():
                problems.append(f"differs from {os.path.basename(twin)}: the ringing page is always night, "
                                "the two appearances must be the same image")
    return ("FAIL", "; ".join(problems)) if problems else ("ok", "")


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            return 2
        return 0 if not flat(load(args[1])) else 1

    directory = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(directory, "m6-*.png")))
    if not files:
        print(f"no M6 screenshots in {directory}", file=sys.stderr)
        return 2

    # The `-l` shot of each page is the baseline its other sizes are compared
    # with (the same device, language, cycle and appearance).
    baselines = {}
    for f in files:
        parsed = parse(f)
        if parsed and parsed[5] == "l" and not parsed[6]:
            t = title_height(f)
            if t is not None:
                baselines[(parsed[0], parsed[1], parsed[2], parsed[3], parsed[4])] = t

    expected = expected_names()
    names = {os.path.basename(f) for f in files}
    bad = 0
    print(f"{'screenshot':52s} result")
    print("-" * 130)
    passed = 0
    # The landscape captures come in light / dark pairs that must be identical.
    landscape = [f for f in files if LANDSCAPE_NAME.match(os.path.basename(f))]
    twins = {}
    for f in landscape:
        lang, theme, size = LANDSCAPE_NAME.match(os.path.basename(f)).groups()
        other = "dark" if theme == "light" else "light"
        twin = f"m6-ring-landscape-{lang}-{other}{size or ''}.png"
        twins[f] = os.path.join(os.path.dirname(f), twin)

    for f in files:
        if os.path.basename(f).startswith("m6-ring-landscape-"):
            if not LANDSCAPE_NAME.match(os.path.basename(f)):
                print(f"{os.path.basename(f):52s} not an M6 screenshot name  [FAIL]")
                bad += 1
                continue
            status, message = check_landscape(f, twins)
            passed += status == "ok"
            bad += status == "FAIL"
            print(f"{os.path.basename(f):52s} {message if status == 'FAIL' else 'ok'}  [{status}]")
            continue
        if parse(f) is None:
            print(f"{os.path.basename(f):52s} not an M6 screenshot name  [FAIL]")
            bad += 1
            continue
        status, message, notes = check_file(f, baselines)
        if status == "ok":
            passed += 1
        else:
            bad += 1
        line = message if status == "FAIL" else "ok"
        if notes:
            line += "  | exempt: " + "; ".join(notes)
        print(f"{os.path.basename(f):52s} {line}  [{status}]")
    print("-" * 130)
    missing = sorted(expected - names)
    for name in missing:
        bad += 1
        print(f"FAIL {name:52s} missing from the matrix")
    extra = sorted(names - expected)
    for name in extra:
        bad += 1
        print(f"FAIL {name:52s} not part of the M6 matrix")
    print(f"{passed}/{len(expected)} screenshots pass"
          + (f", {len(extra)} unexpected file(s)" if extra else "")
          + f"; {len(missing)} missing")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
