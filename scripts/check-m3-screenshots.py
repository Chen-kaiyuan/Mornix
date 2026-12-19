#!/usr/bin/env python3
"""Pixel-check the M3 screenshot matrix (brief §6.3).

Verifies from the rendered pixels, not by eye, for every screenshot in
docs/reports/m3-screenshots/. File names encode the state:

    m3-<device>-<page>-<lang><cycle>-<theme>.png

  page    world-default | world-many | world-sf | world-dubai | sheet-results
          | sheet-empty | world-empty | stopwatch-idle | stopwatch-running
          | stopwatch-paused | alarm-states
  device  se (375pt, 2x) | std (402pt, 3x) | max (440pt, 3x)

The page margin is the device's (DESIGN.md §8): 16pt on se, 20pt on std and
max. Since M3's compact-margin fix every check below that names "the page
margin" means that.

Checks, per page:

  common        background   both side margins are bare page background
                              (MxBackground) from 40% to 90% of the height:
                              nothing overflows the screen edge
                banner       the tab's ad banner is there and bare, and nothing
                              shows in the 8pt between it and the tab bar
  world-*       cards        every city row is an MxSurface card, inside the
                              page margins, 79.5pt (se) / 79.3pt (std,
                              max) tall (14pt vertical padding + the time
                              column), all equal within the file
                rows         how many rows are on the first screen
                inside       no row's content reaches into the 14pt the card
                              keeps clear on its left, nor runs past the
                              delete button's column on its right
  world-dubai   wrap          the Dubai row's description is on two text
                              lines and neither line is cut (no ellipsis):
                              its last ink is clear of the time column
  sheet-*       up           the sheet has risen (its top edge is in the top
                              quarter of the screen) — a shot of the bare list
                              means the presentation was missed
                grabber      the 36x5 MxLine grabber, centred, just under the
                              sheet's top edge
                field        the search field: an MxSurface2 block 16pt inside
                              the screen, 70..95pt tall, in the top of the sheet
                results      sheet-results: a result row with a MxLine
                              separator under it; sheet-empty: no separator
  world-empty   card         the dashed MxLine empty-state card (MxSurface)
  stopwatch-*   digits       the digits are one centred block; the main digits
                              are MxInk, and the hundredths are MxAccentInk only
                              on the running page (MxInk when idle / paused);
                              the block's height says which token is used
                              (display-clock 56pt under an hour,
                              display-clock-sm 44pt from an hour up)
                buttons      Lap + main on one line (equal width, 44pt tall,
                              12pt apart, inside the page margins) and a
                              full-width 44pt Reset under them; the main
                              button is the green-soft one; a disabled Lap
                              keeps its size (opacity .38)
                laps         paused: the lap header's and the lap rows' 1px
                              MxLine separators, at the 40pt row pitch — six
                              on std / max, four on se (the ad banner
                              covers the last two lap rows there)
  alarm-states  rows         the alarm row cards that are whole above the ad
                              banner (three on std, two on se: the third is
                              cut by the banner), each inside the page
                              margins; row 1 carries a status pill (an
                              MxSurface2 capsule), rows 2+ carry none —
                              贪睡中 / 已暂停 are plain meta text

Across files (the brief's acceptance item 3): the city row's height on the
smallest phone is the same for zh 12h, zh 24h, en 12h and en 24h — asserted
from the pixels, not by eye.

What this does NOT check in general: truncation. A one-line text that
does not fit is cut with an ellipsis inside its own frame, so the card keeps
its height and its insets and every check above still passes. The `wrap`
rule checks it for the one row it is written for (Dubai, world-dubai); for
every other row, "does it fit" is measured by `WorldClockTests`
(`everyRowFits375`), not here. See the M3 report.

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m3-screenshots.py [screenshot-dir]        full check
  python3 scripts/check-m3-screenshots.py --settled <file.png>    exit 0 iff the
                                                                   frame is
                                                                   finished
"""

import glob
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m3-screenshots")

PAGES = ("world-default", "world-many", "world-sf", "world-dubai", "sheet-results", "sheet-empty",
         "world-empty", "stopwatch-idle", "stopwatch-running", "stopwatch-paused",
         "alarm-states")
NAME = re.compile(r"^m3-(se|std|max)-(" + "|".join(PAGES) + r")-(zh|en)(12|24)-(light|dark)\.png$")

# DESIGN.md colours, 0-255.
BG = {"light": (247, 243, 236), "dark": (18, 22, 32)}          # MxBackground
SURFACE = {"light": (255, 253, 250), "dark": (27, 33, 48)}      # MxSurface
SURFACE2 = {"light": (240, 234, 224), "dark": (37, 44, 62)}     # MxSurface2
INK = {"light": (42, 38, 34), "dark": (241, 237, 230)}          # MxInk
INK3 = {"light": (117, 110, 102), "dark": (148, 141, 131)}      # MxInk3
LINE = {"light": (230, 222, 210), "dark": (50, 58, 76)}         # MxLine
ACCENT = {"light": (169, 67, 26), "dark": (246, 166, 113)}      # MxAccentInk — the stopwatch
#   hundredths are text, so they use the ink variant (M3 decision B); MxAccent
#   itself (201,80,31 / 240,138,75) is for fills and icons only.
GREEN = {"light": (39, 107, 67), "dark": (123, 203, 154)}       # MxGreen
GREEN_SOFT = {"light": (230, 242, 234), "dark": (30, 50, 38)}   # MxGreenSoft
AD = {"light": (241, 236, 226), "dark": (38, 35, 28)}           # MxAd

SCALE = {"se": 2, "std": 3, "max": 3}
TOLERANCE = 3                                                   # per channel
# The page margin of each device (DESIGN.md §8: 16 up to 375pt, 20 from
# 376pt; `MxPageLayout.pageMargin(forWidth:)` in the app).
PAGE_MARGIN = {"se": 16.0, "std": 20.0, "max": 20.0}            # pt

# How far a measured city row card may differ from ROW_HEIGHT[device]
# (defined below, with the measured values).
ROW_TOLERANCE = 1.5                                             # pt

SHEET_PAGES = ("sheet-results", "sheet-empty")
WORLD_PAGES = ("world-default", "world-many", "world-sf", "world-dubai")
STOPWATCH_PAGES = ("stopwatch-idle", "stopwatch-running", "stopwatch-paused")
# The lap table's 1px MxLine separators (the header's + each lap row's) that
# are on the screen above the ad banner on the paused page: all six on std
# and max; on se (667pt tall) the last two lap rows are under the banner.
LAP_LINES = {"se": 4, "std": 6, "max": 6}


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def dist(a, b):
    return max(abs(x - y) for x, y in zip(a[:3], b[:3]))


def parse(name):
    m = NAME.match(os.path.basename(name))
    return m.groups() if m else None


def load(path):
    return Image.open(path).convert("RGB")


# --- settled ----------------------------------------------------------------------

def sheet_top_of(im, theme):
    """Top (px) of a presented sheet, from the top of the screen down.

    The sheet is full-width, so along the two columns 30% and 70% across the
    screen its body is MxSurface from its top edge to the bottom of the
    screen: both are past the rounded corners' curve, clear of the grabber
    (36pt about the centre), of the "Cancel" button (the left 70pt) and of
    the result rows' captions (the right 60pt). Walking up from the bottom
    instead stops on the first text line or separator that crosses such a
    column (measured: "Cancel" on a 4% column, a row's caption on a 60%
    one), so the first surface row from the top is used.

    On a page without a sheet the city cards are MxSurface too, so this
    alone does not tell a sheet from a list: `settled` also requires the
    rows just above that edge to be neither the page background nor the
    card fill — a presented sheet dims the page behind it, and the dimmed
    status-bar area shows above its top edge; a card has bare page
    background right above it.
    """
    w, h = im.size
    px = im.load()
    xs = (int(w * 0.30), int(w * 0.70))
    for y in range(h):
        if all(close(px[x, y], SURFACE[theme]) for x in xs):
            return y
    return h


def first_unsettled(im, theme):
    """The first (x, y, colour) top-corner sample that is not MxBackground,
    or None when the frame is settled. For the list and stopwatch pages."""
    w, h = im.size
    px = im.load()
    want = BG[theme]
    for x, y in ((4, int(0.09 * h)), (w - 5, int(0.09 * h)), (4, int(0.14 * h)), (w - 5, int(0.14 * h))):
        if not close(px[x, y], want):
            return x, y, px[x, y]
    return None


def settled(im, page, theme):
    """True once everything the page should show is on screen and still.

    sheet     the sheet has risen: its top edge is in the top quarter of the
              screen with the dimmed page above it (fully up it is at 3% on
              se, where the sheet is nearly full-screen, and about 7% on std
              and max), so a shot of the bare list (a missed presentation) or
              of a half-risen sheet is not settled.
    otherwise the top corners are exactly MxBackground. A mid-fade frame of
              the launch animation is uniformly off that colour.
    """
    w, h = im.size
    if page in SHEET_PAGES:
        top = sheet_top_of(im, theme)
        if top > 0.25 * h:
            return False
        px = im.load()
        s = 2 if w < 1000 else 3
        xs = (int(w * 0.30), int(w * 0.70))
        # The dimmed page shows above the sheet's top edge: those rows are
        # neither the bare page background nor the sheet's / a card's fill.
        return all(not close(px[x, y], BG[theme]) and not close(px[x, y], SURFACE[theme])
                   for y in range(max(0, top - int(4 * s)), top) for x in xs)
    return first_unsettled(im, theme) is None


# --- shared helpers ---------------------------------------------------------------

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


def merge(spans, gap):
    """Joins runs whose gap is at most `gap` pixels."""
    out = []
    for sp in spans:
        if out and sp[0] - out[-1][1] - 1 <= gap:
            out[-1] = (out[-1][0], sp[1])
        else:
            out.append((sp[0], sp[1]))
    return out


def cards(im, colour, min_height_pt, s, below_pt=0.0, above_pt=1e9, tol=TOLERANCE,
          merge_pt=1.5, strip_pt=None):
    """Vertical runs (px) where a strip of the width is all `colour` for at
    least `min_height_pt` pt. Used to find cards by their fill.

    `merge_pt`: gaps between runs of up to this many pt are bridged, so a
    card that a text line or a divider cuts in the strip is still one card.
    `strip_pt`: an explicit (left, right) x range in pt.
    """
    w, h = im.size
    px = im.load()
    x0, x1 = (int(strip_pt[0] * s), int(strip_pt[1] * s)) if strip_pt else (int(w * 0.66), int(w * 0.74))
    raw, start = [], None
    for y in range(int(below_pt * s), min(h, int(above_pt * s))):
        ok = all(close(px[x, y], colour, tol) for x in range(x0, x1))
        if ok and start is None:
            start = y
        elif not ok and start is not None:
            raw.append((start, y - 1))
            start = None
    if start is not None:
        raw.append((start, min(h, int(above_pt * s)) - 1))
    # Sub-pixel specks are noise, not fill; they must not bridge two cards.
    raw = [r for r in raw if (r[1] - r[0] + 1) >= s]
    runs = []
    for run in raw:
        if runs and (run[0] - runs[-1][1] - 1) / s <= merge_pt:
            runs[-1] = (runs[-1][0], run[1])
        else:
            runs.append(run)
    return [r for r in runs if (r[1] - r[0] + 1) / s >= min_height_pt]


def edge_insets(im, theme, ys, s, tol=TOLERANCE):
    """Left / right distance (pt) from the screen edge to the nearest pixel
    that is not the page background, over the rows `ys` (the closest one
    wins). Measures a card's own edge, whatever is drawn inside it."""
    w, _ = im.size
    px = im.load()
    best = None
    for y in ys:
        left = 0
        while left < w - 1 and close(px[left, y], BG[theme], tol):
            left += 1
        right = w - 1
        while right > 0 and close(px[right, y], BG[theme], tol):
            right -= 1
        got = (left / s, (w - 1 - right) / s)
        if not close(px[left, y], BG[theme], tol) and (best is None or got < best):
            best = got
    return best


def rows_with_colour(im, colour, y0, y1, x0, x1, tol=TOLERANCE):
    """The y range (min, max) of rows in [y0, y1) where at least one pixel in
    [x0, x1) is `colour`, or None."""
    px = im.load()
    ys = [y for y in range(y0, y1) if any(close(px[x, y], colour, tol) for x in range(x0, x1, 2))]
    return (min(ys), max(ys)) if ys else None


def text_band(im, box, fill, tol=40, gap_px=6):
    """(y0, y1) runs of rows inside `box` (x0, y0, x1, y1) that hold pixels
    more than `tol` from `fill` — the glyph rows. Gaps of up to `gap_px` are
    merged (dots of i, accents, the dot of the colon)."""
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
        elif y - prev > gap_px:
            runs.append((start, prev))
            start = y
        prev = y
    if start is not None:
        runs.append((start, prev))
    return runs


def ad_banner(im, theme, s, margin):
    """The ad banner as ((top, bottom), bare) in px.

    The banner is a 60pt-tall `MxAd` block spanning the width minus 16pt on
    either side, with a label in the middle of it, so a row counts as banner
    where at least 80% of the strip inside the page margins is `MxAd`. The
    banner is the last 60pt-tall run. If no run is 60pt tall it has been
    (partly) covered; its place is fixed from the bottom of the screen — 8pt
    above the tab bar, then 60pt — so that window is returned and `bare` is
    False.
    """
    w, h = im.size
    px = im.load()
    x0, x1 = int(margin * s), w - int(margin * s)
    need = 0.80 * (x1 - x0)
    runs, start = [], None
    for y in range(h):
        on = 3 * sum(1 for x in range(x0, x1, 3) if close(px[x, y], AD[theme])) >= need
        if on and start is None:
            start = y
        elif not on and start is not None:
            runs.append((start, y - 1))
            start = None
    if start is not None:
        runs.append((start, h - 1))
    hits = [r for r in runs if abs((r[1] - r[0] + 1) / s - 60) <= 3]
    if hits:
        return hits[-1], True
    # Where the banner belongs, measured from the bottom of the screen: 8pt
    # below it, then the tab bar with the home indicator (83pt on every
    # phone in the matrix), so its bottom edge is always 91pt from the bottom.
    bottom = h - 1 - int(91 * s)
    return (bottom - int(60 * s) + 1, bottom), False


def check_ad_banner(im, theme, s, margin, problems):
    """The ad banner on the tab, and that the content is clipped at it: the
    banner is there and bare (no card fill on it) and nothing shows in the
    8pt between it and the tab bar. Returns the banner's top in px."""
    w, h = im.size
    px = im.load()
    (ad_top, ad_bottom), bare = ad_banner(im, theme, s, margin)
    bx0, bx1 = int(18 * s), w - int(18 * s)
    card = sum(1 for y in range(ad_top, ad_bottom + 1) for x in range(bx0, bx1, 2)
               if close(px[x, y], SURFACE[theme]))
    if bare:
        if card >= 4 * s * s:
            problems.append(f"card fill shows on the ad banner ({card} px): content is not clipped at the banner")
    else:
        on = sum(1 for y in range(ad_top, ad_bottom + 1) for x in range(bx0, bx1, 2)
                 if close(px[x, y], AD[theme]))
        total = (ad_bottom - ad_top + 1) * (((bx1 - bx0) // 2) + 1)
        if card * 50 >= total:
            problems.append(f"the ad banner is covered by content ({card} px of card fill on it, {on} px of MxAd left)")
        else:
            problems.append(f"the ad banner is not there (only {100 * on // total}% of its place is MxAd)")
    leak = [y for y in range(ad_bottom + 1, min(h, ad_bottom + int(8 * s)))
            if any(close(px[x, y], SURFACE[theme]) for x in range(int(margin * s), w - int(margin * s), 2))]
    if leak:
        problems.append(f"a card shows through the {leak[0] / s:.1f}pt row below the banner (content is not clipped at the banner)")
    return ad_top


def check_background(im, theme, problems):
    """Both side margins are bare page background from 40% to 90% of the
    height: cards never reach the screen edge. (Not for the sheet pages: a
    presented sheet is full-width by design.)"""
    w, h = im.size
    px = im.load()
    for x in (2, w - 3):
        bad = [y for y in range(int(0.40 * h), int(0.90 * h))
               if not close(px[x, y], BG[theme])]
        if bad:
            problems.append(
                f"column x={x} is not page background at {len(bad)} rows "
                f"(first y={bad[0]}, colour {px[x, bad[0]]}) - something overflows the edge")

# --- finding things by their edges ------------------------------------------------

def card_runs(im, theme, s, x_pt, min_height_pt=20):
    """Vertical runs (px) of card fill along the column `x_pt` pt from the
    left edge, each at least `min_height_pt` tall: the body of a row card.

    `x_pt` must be a column that is plain card fill over the whole body of
    every card — inside the card's rounded corners and left of its text
    (the city rows: the page margin, 16 or 20pt, + the first few of the
    card's 16pt padding, so 24..30pt is clear on every device).
    """
    return spans_in_column(im, int(x_pt * s), SURFACE[theme], min_px=min_height_pt * s)


def card_bounds(im, theme, s, body, x0_pt, x1_pt):
    """(top, bottom) in px of the card whose body (a run of plain fill) is
    `body`: grown upwards / downwards while the row still has pixels that
    are not the page background between `x0_pt` and `x1_pt`. A card that
    touches the ad banner (no page background between them) grows into it
    and comes out far too tall — which is how a cut row tells itself
    apart; see `whole_rows`."""
    w, h = im.size
    px = im.load()
    xa, xb = int(x0_pt * s), w - int(x1_pt * s)
    step = max(1, s)

    def on(y):
        return any(not close(px[x, y], BG[theme]) for x in range(xa, xb, step))
    top = body[0]
    while top > 0 and on(top - 1):
        top -= 1
    bottom = body[1]
    while bottom < h - 1 and on(bottom + 1):
        bottom += 1
    return top, bottom


def whole_rows(rows, device):
    """The rows whose measured height is ROW_HEIGHT within the tolerance.

    A city row cut by the ad banner has no page background between its
    card and the banner (measured on se: the fifth card's fill runs to
    515.5pt and the banner starts at 516pt, while the card's own bottom
    edge would be at 517.5pt), so it grows into the banner and measures
    far too tall. It is left out: its height cannot be measured."""
    lo, hi = ROW_HEIGHT[device] - ROW_TOLERANCE, ROW_HEIGHT[device] + ROW_TOLERANCE
    return [r for r in rows if lo <= (r[1] - r[0] + 1) / SCALE[device] <= hi]


# --- the world clock lists --------------------------------------------------------

# The rows on the first screen, by page and device. The list scrolls and is
# cut at the top of the ad banner.
#   world-default  4 rows: all of them, on every device
#   world-sf       5 rows (London, Beijing, Sydney, San Francisco, New York):
#                  San Francisco is fourth, so it is on the first screen on
#                  every device; on se the fifth (New York) is cut by the
#                  banner — its card's bottom edge would be at 517.5pt, the
#                  banner's top is at 516pt
#   world-many     12 rows: 4 whole rows on se (the fifth is cut the same
#                  way), 6 on std, 7 on max
ROWS_ON_SCREEN = {
    ("world-default", "se"): 4, ("world-default", "std"): 4, ("world-default", "max"): 4,
    ("world-many", "se"): 4, ("world-many", "std"): 6, ("world-many", "max"): 7,
    ("world-sf", "se"): 4, ("world-sf", "std"): 5, ("world-sf", "max"): 5,
    #   world-dubai    5 rows (the four defaults and Dubai): 4 whole on se
    #                  (the fifth is cut by the banner as on world-sf)
    ("world-dubai", "se"): 4, ("world-dubai", "std"): 5, ("world-dubai", "max"): 5,
}
# A city row card (measured on the matrix phones): 79.5pt at 2x, 79.3pt at
# 3x — 14pt vertical padding (sp5) around the time column (display-city
# 30pt, a 2pt gap, the micro-ink3 offset line), which is taller than the
# name column on every device. So the row's height does not depend on the
# language or on the 12-hour period (the brief's acceptance item 3).
ROW_HEIGHT = {"se": 79.5, "std": 79.3, "max": 79.3}             # pt
ROW_TOLERANCE = 1.5                                             # pt
ROW_PITCH = ROW_HEIGHT["se"] + 10                               # card + 10pt gap


def city_rows(im, device, theme, s):
    """The city row cards on screen as [(top, bottom)] in px: blocks of
    MxSurface between the title and the ad banner. A row cut by the banner
    is included and comes out too tall (it grows into the banner);
    `whole_rows` tells the whole ones from it."""
    margin = PAGE_MARGIN[device]
    cut = ad_banner(im, theme, s, margin)[0][0]
    out = []
    # 10pt inside the card's left edge: past the corner radius, left of the
    # text, on every device whatever the margin.
    probe = margin + 10
    for body in card_runs(im, theme, s, probe):
        if body[0] >= cut or body[1] >= cut - 1:
            # Not on screen at all, or its plain fill runs into the ad
            # banner: the card is cut, so its height cannot be measured.
            continue
        top, bottom = card_bounds(im, theme, s, body, margin + 6, margin + 6)
        out.append((top, bottom))
    return out


def check_world(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()
    margin = PAGE_MARGIN[device]
    cut = check_ad_banner(im, theme, s, margin, problems)
    check_background(im, theme, problems)

    rows = city_rows(im, device, theme, s)
    if not rows:
        problems.append("no city row cards (MxSurface blocks between the title and the ad banner) found")
        return
    want = ROWS_ON_SCREEN[(page, device)]
    # A row cut by the banner is not counted: its height cannot be measured.
    full = whole_rows(rows, device)
    if len(full) != want:
        problems.append(f"{len(full)} whole city rows on the first screen, expected {want}")
        return
    heights = [(b - a + 1) / s for a, b in full]
    for i, height in enumerate(heights):
        if abs(height - ROW_HEIGHT[device]) > ROW_TOLERANCE:
            problems.append(f"row {i + 1} is {height:.1f}pt tall, expected {ROW_HEIGHT[device]}pt")
    if max(heights) - min(heights) > 0.75:
        problems.append(f"rows are not equal height: {min(heights):.1f}pt .. {max(heights):.1f}pt")
    # 10pt between rows (sp-3, DESIGN.md §4.2).
    for i in range(1, len(full)):
        gap = (full[i][0] - full[i - 1][1] - 1) / s
        if abs(gap - 10) > 1.5:
            problems.append(f"gap between rows {i} and {i + 1} is {gap:.1f}pt, expected 10pt")
    # Every card inside the page margins, and as wide as the page allows.
    for i, (a, b) in enumerate(full):
        got = edge_insets(im, theme, range(a + int(10 * s), a + int(16 * s)), s)
        if got and (abs(got[0] - margin) > 1.5 or abs(got[1] - margin) > 1.5):
            problems.append(f"row {i + 1} card insets {got[0]:.1f}/{got[1]:.1f}pt != {margin:.0f}pt")
    # Each row's content stays inside its card with the card's own padding
    # clear: nothing in the first 6pt of the card (16pt padding, less the
    # anti-aliased edge of the corner) and nothing in the last 3pt (the
    # delete button's hit area ends 4pt inside the card).
    for i, (a, b) in enumerate(full):
        y0, y1 = a + int(20 * s), b - int(20 * s)
        l = 0
        while l < w - 1 and close(px[l, (a + b) // 2], BG[theme]):
            l += 1
        r = w - 1
        while r > 0 and close(px[r, (a + b) // 2], BG[theme]):
            r -= 1
        # The card's edge row is an anti-aliased blend of page and card; the
        # fill proper starts 2px further in.
        l += 2 * s
        r -= 2 * s
        inner_l, inner_r = None, None
        for y in range(y0, y1):
            x = l + 1
            while x < r and close(px[x, y], SURFACE[theme]):
                x += 1
            if inner_l is None or x < inner_l:
                inner_l = x
            x = r - 1
            while x > l and close(px[x, y], SURFACE[theme]):
                x -= 1
            if inner_r is None or x > inner_r:
                inner_r = x
        if inner_l is None:
            problems.append(f"row {i + 1} is empty")
            continue
        left_gap = (inner_l - l + 2 * s) / s
        right_gap = (r - inner_r + 2 * s) / s
        # Left: the text starts after the 16pt padding. Right: the "x" of the
        # delete button ends 24pt inside the card (16pt padding + the 8pt
        # the 20pt glyph is inset in its 44pt hit area).
        if left_gap < 14 or left_gap > 19:
            problems.append(f"row {i + 1}: content starts {left_gap:.1f}pt inside the card, expected 16pt (padding)")
        if right_gap < 17 or right_gap > 25:
            problems.append(f"row {i + 1}: content ends {right_gap:.1f}pt from the card's right edge, expected ~21pt")
        # Two text columns, neither wrapped. The gutter between them is
        # found from the pixels: in the left 60% of the card, the last column
        # of plain fill before the time column's first ink. (A fixed split
        # cut into the time column on zh, where "10:00" is narrower than
        # "10:00 AM", and the two columns merged into one band.)
        ink_cols = [x for x in range(inner_l, inner_r + 1)
                    if any(dist(px[x, y], SURFACE[theme]) > 50 for y in range(y0, y1))]
        gaps = [(ink_cols[j + 1] - ink_cols[j], j) for j in range(len(ink_cols) - 1)]
        widest = max(gaps) if gaps else (0, 0)
        if widest[0] < 10 * s:
            problems.append(f"row {i + 1}: the name column and the time column are less than 10pt apart")
            gutter = l + int((r - l) * 0.60)
        else:
            j = widest[1]
            gutter = (ink_cols[j] + ink_cols[j + 1]) // 2
        bands = text_band(im, (inner_l, y0, gutter, y1), SURFACE[theme], tol=50, gap_px=int(3 * s))
        # Two bands: name, description. Three: the description wrapped onto
        # a second line (DESIGN.md §8 allows it; the row keeps its height).
        # Anything else — a wrapped name, or nothing at all — is a fault.
        if len(bands) not in (2, 3):
            problems.append(f"row {i + 1}: the name column is in {len(bands)} text bands, expected 2 (name, description) or 3 (description wrapped)")
        elif bands:
            name_h = (bands[0][1] - bands[0][0] + 1) / s
            if not 11 <= name_h <= 20:
                problems.append(f"row {i + 1}: the city name is {name_h:.1f}pt tall (it wrapped or is truncated to nothing)")
            if page == "world-dubai" and i == 1:
                check_dubai_wrap(im, theme, s, bands, gutter, i, problems)
            elif len(bands) == 3:
                problems.append(f"row {i + 1}: the description wrapped; on this page every row is known to fit on one line")
        bands = text_band(im, (gutter, y0, inner_r + 1, y1), SURFACE[theme], tol=50, gap_px=int(3 * s))
        if len(bands) < 2:
            problems.append(f"row {i + 1}: the time column is in {len(bands)} text bands, expected 2 (time, offset)")


def check_dubai_wrap(im, theme, s, bands, gutter, i, problems):
    """`world-dubai`, row 2 (Dubai): the description "United Arab Emirates ·
    Today" does not fit the text column and wraps onto two lines. Asserted
    from the pixels: three text bands (name, description line 1, line 2),
    the two description lines each one line tall, and neither line cut —
    a truncated line runs to the very edge of its frame, i.e. up to the
    gutter, while a wrapped one ends after its last word.
    """
    if len(bands) != 3:
        problems.append(f"row {i + 1} (Dubai): the description is on {max(0, len(bands) - 1)} line(s), expected 2 (it should wrap)")
        return
    # One line of micro-ink3 (11pt type) has an ink extent of 5..9pt
    # depending on what is in it: "United Arab Emirates" measures 8.0pt,
    # "· Today" 5.0pt as a merged band / 7.0pt with its descender-free
    # x-height rows — both measured on the se shots. Two lines would be
    # 26.5pt, the frame height `WorldClockTests` reads back.
    line_heights = [(b - a + 1) / s for a, b in bands[1:]]
    for n, height in enumerate(line_heights):
        if not 4 <= height <= 16:
            problems.append(f"row {i + 1} (Dubai): description line {n + 1} is {height:.1f}pt tall, not one line of micro-ink3")
    px = im.load()
    for n, (a, b) in enumerate(bands[1:]):
        ink = [x for x in range(0, gutter) if any(dist(px[x, y], SURFACE[theme]) > 50 for y in range(a, b + 1))]
        if not ink:
            problems.append(f"row {i + 1} (Dubai): description line {n + 1} has no ink")
            continue
        last_ink = max(ink)
        # A line cut with an ellipsis fills its frame to the end; the
        # description's frame ends at the gutter (less half the gap).
        if (gutter - last_ink) / s < 2:
            problems.append(f"row {i + 1} (Dubai): description line {n + 1} runs to the edge of its frame ({(gutter - last_ink) / s:.1f}pt short of the gutter) — it is truncated, not wrapped")
    # The two lines must both start at the text column's left edge (a wrap
    # continues on a new line; it does not indent).
    lefts = []
    for a, b in bands[1:]:
        ink = [x for x in range(0, gutter) if any(dist(px[x, y], SURFACE[theme]) > 50 for y in range(a, b + 1))]
        if ink:
            lefts.append(min(ink))
    if len(lefts) == 2 and abs(lefts[0] - lefts[1]) / s > 2:
        problems.append(f"row {i + 1} (Dubai): the description's second line starts {(abs(lefts[0] - lefts[1]) / s):.1f}pt away from the first — it is not a wrap")


# --- the add-city sheet -----------------------------------------------------------

def check_sheet(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()
    top = sheet_top_of(im, theme)
    if top > 0.25 * h:
        problems.append("the add-city sheet has not risen (its top edge is not in the top quarter of the screen)")
        return
    # The grabber: a 36x5 MxLine capsule, centred, in the first 16pt of the
    # sheet. Sought from 1pt under the sheet's edge: the edge row itself is
    # the anti-aliased corner and reads as "not surface" across the width.
    grabber = None
    for y in range(top + 2 * s, min(h, top + int(16 * s))):
        # The sheet's top edge row is an anti-aliased corner that reads as
        # one wide line; the grabber is a short centred run.
        run = [sp for sp in spans_in_row(im, y, LINE[theme], tol=14, min_px=24 * s)
               if (sp[1] - sp[0] + 1) / s <= 42]
        if run:
            grabber = (y, run[0])
            break
    if not grabber:
        problems.append("the sheet's grabber (a 36x5 MxLine capsule at the top) not found")
    else:
        gy, (gx0, gx1) = grabber
        gy1 = gy
        while gy1 + 1 < h and close(px[(gx0 + gx1) // 2, gy1 + 1], LINE[theme], 14):
            gy1 += 1
        width = (gx1 - gx0 + 1) / s
        height = (gy1 - gy + 1) / s
        if not 30 <= width <= 42:
            problems.append(f"the grabber is {width:.1f}pt wide, expected 36pt")
        if not 3 <= height <= 7:
            problems.append(f"the grabber is {height:.1f}pt tall, expected 5pt")
        if abs((gx0 + gx1) / 2 - (w - 1) / 2) > 3 * s:
            problems.append("the grabber is not centred")
    # The search field: an MxSurface2 block, 16pt inside the screen, under
    # the 56pt header. Its height is 16 + 44 (the field) + 16 = 76pt, plus
    # the 11pt caption line inside it.
    field = cards(im, SURFACE2[theme], 40, s, below_pt=top / s, above_pt=(top / s) + 160,
                  merge_pt=30, strip_pt=(20, 30))
    field_bottom = top + int(130 * s)
    if not field:
        problems.append("the search field (an MxSurface2 block near the top of the sheet) not found")
    else:
        ft, fb = field[0]
        field_bottom = fb
        height = (fb - ft + 1) / s
        if not 70 <= height <= 95:
            problems.append(f"the search field is {height:.1f}pt tall, expected ~82pt")
        y = ft + int(4 * s)
        l = int(28 * s)
        while l > 0 and close(px[l - 1, y], SURFACE2[theme]):
            l -= 1
        r = int(28 * s)
        while r < w - 1 and close(px[r + 1, y], SURFACE2[theme]):
            r += 1
        if abs(l / s - 16) > 2.5 or abs((w - 1 - r) / s - 16) > 2.5:
            problems.append(f"the search field's insets are {l / s:.1f}/{(w - 1 - r) / s:.1f}pt, expected 16pt")
        # Two lines inside it: the caption and the typed text (or placeholder).
        bands = text_band(im, (l + int(8 * s), ft + int(2 * s), r - int(8 * s), fb - int(2 * s)), SURFACE2[theme], tol=50, gap_px=int(3 * s))
        if len(bands) != 2:
            problems.append(f"the search field shows {len(bands)} text line(s), expected 2 (caption, query)")
    # The results: a 1px MxLine separator under each result row.
    x0, x1 = int(30 * s), w - int(30 * s)
    seps = [y for y in range(field_bottom + 1, h)
            if sum(1 for x in range(x0, x1, 2) if close(px[x, y], LINE[theme], tol=6)) >= 0.80 * len(range(x0, x1, 2))]
    lines, last = [], None
    for y in seps:
        if last is None or y - last > 2 * s:
            lines.append(y)
        last = y
    if page == "sheet-results":
        if not lines:
            problems.append("no result row (no MxLine separator under a row) on the results sheet")
        # The result: a name on the left (at the sheet's 16pt padding) and a
        # caption on the right, on one line.
        band = text_band(im, (int(20 * s), field_bottom + 1, w - int(20 * s), min(h, field_bottom + int(60 * s))),
                         SURFACE[theme], tol=50, gap_px=int(3 * s))
        if not band:
            problems.append("no result row text found under the search field")
        else:
            a, b = band[0]
            xs = [x for x in range(0, w) if any(dist(px[x, y], SURFACE[theme]) > 50 for y in range(a, b + 1))]
            if abs(min(xs) / s - 16) > 3:
                problems.append(f"the result's name starts at {min(xs) / s:.1f}pt, expected the sheet's 16pt padding")
            if (w - 1 - max(xs)) / s < 12:
                problems.append("the result's caption reaches the sheet's right padding")
            if len(band) != 1:
                problems.append(f"the result row is in {len(band)} text bands, expected 1")
    else:
        if lines:
            problems.append(f"{len(lines)} result row(s) on the empty-results sheet; there should be none")
        band = text_band(im, (int(0.10 * w), field_bottom + 1, int(0.90 * w), min(h, field_bottom + int(90 * s))),
                         SURFACE[theme], tol=50, gap_px=int(3 * s))
        if not band:
            problems.append("the 'no matching cities' text was not found under the search field")
        else:
            a, b = band[0]
            xs = [x for x in range(int(0.05 * w), int(0.95 * w))
                  if any(dist(px[x, y], SURFACE[theme]) > 50 for y in range(a, b + 1))]
            if xs and abs((min(xs) + max(xs)) / 2 - (w - 1) / 2) > 6 * s:
                problems.append("the 'no matching cities' text is not centred")


# --- the empty world clock --------------------------------------------------------

def check_world_empty(im, device, theme, s, problems):
    w, h = im.size
    px = im.load()
    margin = PAGE_MARGIN[device]
    check_ad_banner(im, theme, s, margin, problems)
    check_background(im, theme, problems)
    # The dashed card: a block that is not the page background, under the
    # title, about 108pt tall, with two centred lines of text.
    rows = [y for y in range(int(0.05 * h), int(0.6 * h))
            if any(not close(px[x, y], BG[theme], 8) for x in range(int(24 * s), w - int(24 * s), 2))]
    bands, start, prev = [], None, None
    for y in rows:
        if start is None:
            start = y
        elif y - prev > int(6 * s):
            bands.append((start, prev))
            start = y
        prev = y
    if start is not None:
        bands.append((start, prev))
    card = [(a, b) for a, b in bands if 80 <= (b - a + 1) / s <= 140]
    if len(card) != 1:
        problems.append(f"found {len(card)} empty-state card(s) (a block 80..140pt tall under the title), expected 1")
        return
    a, b = card[0]
    y = (a + b) // 2
    l = 0
    while l < w - 1 and close(px[l, y], BG[theme], 8):
        l += 1
    r = w - 1
    while r > 0 and close(px[r, y], BG[theme], 8):
        r -= 1
    if abs(l / s - margin) > 2.5 or abs((w - 1 - r) / s - margin) > 2.5:
        problems.append(f"the empty-state card's insets are {l / s:.1f}/{(w - 1 - r) / s:.1f}pt, expected {margin:.0f}pt")
    # The border is a 1.5pt dashed MxLine stroke just inside that edge, so
    # along the card's left edge most rows are within a few counts of MxLine.
    edge = [px[int((margin + 1.5) * s), yy] for yy in range(a + int(12 * s), b - int(12 * s))]
    on_edge = sum(1 for p in edge if dist(p, LINE[theme]) <= 40)
    if on_edge < 0.45 * len(edge):
        problems.append("the empty-state card's dashed MxLine border was not found along its left edge")
    # It is dashed, not solid: along that edge the colour alternates.
    solid = sum(1 for p in edge if close(p, LINE[theme], 14))
    if solid > 0.80 * len(edge):
        problems.append("the empty-state card's border is solid; it should be dashed")
    # The fill inside is MxSurface.
    inside = px[int((margin + 12) * s), (a + b) // 2]
    if not close(inside, SURFACE[theme]):
        problems.append(f"the empty-state card's fill is {inside}, not MxSurface {SURFACE[theme]}")
    # Two centred lines of text.
    tbands = text_band(im, (l + int(8 * s), a, r - int(8 * s), b), SURFACE[theme], tol=50, gap_px=int(3 * s))
    if len(tbands) != 2:
        problems.append(f"the empty state shows {len(tbands)} text line(s), expected 2")
    for (ta, tb) in tbands:
        xs = [x for x in range(l, r)
              if any(dist(px[x, yy], SURFACE[theme]) > 50 for yy in range(ta, tb + 1))]
        if xs and abs((min(xs) + max(xs)) / 2 - (w - 1) / 2) > 6 * s:
            problems.append("an empty-state line is not centred")

# --- the stopwatch ----------------------------------------------------------------

def check_stopwatch(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()
    margin = PAGE_MARGIN[device]
    check_ad_banner(im, theme, s, margin, problems)
    check_background(im, theme, problems)

    # --- the main button: the one green-soft block -----------------------------
    gs_rows = [y for y in range(h) if any(close(px[x, y], GREEN_SOFT[theme], tol=4) for x in range(0, w, 3))]
    if not gs_rows:
        problems.append("the main button (green-soft fill) not found")
        return
    btn_top, btn_bottom = gs_rows[0], gs_rows[-1]
    btn_height = (btn_bottom - btn_top + 1) / s
    if abs(btn_height - 44) > 1.5:
        problems.append(f"the main button is {btn_height:.1f}pt tall, expected 44pt")

    # --- the digits -------------------------------------------------------------
    # Ink / accent pixels between the page title and the buttons. The title
    # ("Stopwatch", 30pt) ends well above; the digits are the last band.
    ink_box, accent_box = None, None
    for colour, which in ((INK[theme], "ink"), (ACCENT[theme], "accent")):
        xs, ys = [], []
        for y in range(int(0.05 * h), btn_top - int(8 * s)):
            for x in range(0, w):
                if close(px[x, y], colour, tol=24):
                    xs.append(x)
                    ys.append(y)
        if xs:
            if which == "ink":
                ink_box = (min(xs), min(ys), max(xs), max(ys))
            else:
                accent_box = (min(xs), min(ys), max(xs), max(ys))
    if ink_box is None:
        problems.append("the digits (MxInk) were not found above the buttons")
        return
    # Drop the title band: the digits are the last band of ink above the
    # buttons (the page title is more than 100pt higher).
    ink_rows = [y for y in range(int(0.05 * h), btn_top - int(8 * s))
                if any(close(px[x, y], INK[theme], 24) for x in range(0, w))]
    bands_of = []
    start = prev = None
    for y in ink_rows:
        if start is None:
            start = y
        elif y - prev > int(6 * s):
            bands_of.append((start, prev))
            start = y
        prev = y
    if start is not None:
        bands_of.append((start, prev))
    if not bands_of:
        problems.append("no MxInk digits above the buttons")
        return
    dy0, dy1 = bands_of[-1]
    dx = [x for x in range(w) if any(close(px[x, y], INK[theme], 24) for y in range(dy0, dy1 + 1))]
    left, right = min(dx), max(dx)
    acc_rows = [y for y in range(dy0 - int(2 * s), dy1 + int(2 * s) + 1)
                if any(close(px[x, y], ACCENT[theme], 24) for x in range(0, w))]
    acc_x = [x for x in range(w) if any(close(px[x, y], ACCENT[theme], 24) for y in range(dy0 - int(2 * s), dy1 + int(2 * s) + 1))]
    if acc_x:
        right = max(right, max(acc_x))
    if abs((left + right) / 2 - (w - 1) / 2) > 4 * s:
        problems.append(f"the digits are off-centre by {((left + right) / 2 - (w - 1) / 2) / s:.1f}pt")
    # Which token: display-clock (56pt) under an hour, display-clock-sm
    # (44pt) from an hour up. Measured on the cap height of the digits: the
    # light-weight numerals are 40pt tall at 56pt type and 32pt at 44pt type
    # (measured on the matrix phones: 40.3 / 31.7pt on std). "00:00.00" is
    # the same numerals, so the same height.
    digit_height = (dy1 - dy0 + 1) / s
    if page == "stopwatch-running":
        if not 27 <= digit_height <= 37:
            problems.append(f"the digits are {digit_height:.1f}pt tall, expected the display-clock-sm size (~32pt)")
    else:
        if not 36 <= digit_height <= 45:
            problems.append(f"the digits are {digit_height:.1f}pt tall, expected the display-clock size (~40pt)")
    # The hundredths: MxAccentInk only while running, right after the main digits.
    if page == "stopwatch-running":
        if not acc_x:
            problems.append("running: the hundredths are not in MxAccentInk")
        elif min(acc_x) <= max(dx):
            problems.append("running: accent pixels overlap the main digits")
        elif (min(acc_x) - max(dx)) / s > 8:
            problems.append("running: the hundredths are more than 8pt away from the main digits")
    elif acc_x:
        problems.append(f"{page}: hundredths in MxAccentInk; they should be MxInk unless running")
    # The main digits' core is MxInk.
    core = None
    for y in range(dy0, dy1 + 1):
        for x in range(left, min(right + 1, left + 40 * s)):
            d = dist(px[x, y], BG[theme])
            if core is None or d > core[0]:
                core = (d, px[x, y])
    if core and not close(core[1], INK[theme], tol=14):
        problems.append(f"the digits' core colour is {core[1]}, not MxInk {INK[theme]}")

    # --- the buttons' line -------------------------------------------------------
    ymid = (btn_top + btn_bottom) // 2
    blocks = merge(spans_in_row(im, ymid, BG[theme], tol=6, invert=True, min_px=2), gap=int(8 * s))
    blocks = [sp for sp in blocks if sp[1] - sp[0] >= 40 * s]
    # Idle / paused: Lap is disabled, drawn at opacity .38 — its fill is then
    # within a few counts of the page background and drops out of the "not
    # background" runs. Its stroke is still MxLine at .38: find it as the
    # left end of anything that is not the background, else from geometry.
    running = page == "stopwatch-running"
    disabled_lap_fill = tuple(round(b + 0.38 * (f - b)) for b, f in zip(BG[theme], SURFACE[theme]))
    lap_box = None
    if len(blocks) == 2:
        lap_box, main_box = blocks
    elif len(blocks) == 1 and not running:
        main_box = blocks[0]
        # The disabled Lap keeps the same frame: as wide as the main button,
        # ending 12pt to its left.
        lap_box = (main_box[0] - int(12 * s) - (main_box[1] - main_box[0]), main_box[0] - int(12 * s) - 1)
    else:
        problems.append(f"found {len(blocks)} buttons on the buttons' line, expected 2 (Lap and the main button)")
        return
    (lx0, lx1), (mx0, mx1) = lap_box, main_box
    lap_width, main_width = (lx1 - lx0 + 1) / s, (mx1 - mx0 + 1) / s
    if abs(lap_width - main_width) > 2:
        problems.append(f"Lap and the main button are not equal width: {lap_width:.1f}pt vs {main_width:.1f}pt")
    if lx0 / s > margin + 2:
        problems.append(f"the buttons start {lx0 / s:.1f}pt from the left edge, expected {margin:.0f}pt")
    if (w - 1 - mx1) / s > margin + 2:
        problems.append(f"the buttons end {(w - 1 - mx1) / s:.1f}pt from the right edge, expected {margin:.0f}pt")
    # Lap's fill 20pt inside its left edge (past the 14pt corner radius,
    # clear of its label): the disabled one is the .38 blend, the enabled
    # one is MxSurface.
    lap_fill = px[lx0 + int(20 * s), btn_top + int(3 * s)]
    expected_lap = SURFACE[theme] if running else disabled_lap_fill
    if not close(lap_fill, expected_lap, tol=5):
        state = "enabled (MxSurface)" if running else "disabled (opacity .38)"
        problems.append(f"Lap's fill is {lap_fill}, expected {state} {expected_lap}")
    # Lap keeps the main button's size in every state (DESIGN.md §4.1: a
    # disabled button keeps its size): its outline, found along the same
    # column as its fill, is 44pt tall and on the same rows as the main
    # button. (The acceptance item's frame assertion is the UI test's; this
    # is its pixel counterpart on each captured state.)
    lap_rows_ = [y for y in range(max(0, btn_top - int(4 * s)), min(h, btn_bottom + int(4 * s)))
                 if not close(px[lx0 + int(20 * s), y], BG[theme])]
    if lap_rows_:
        lap_top, lap_bottom = lap_rows_[0], lap_rows_[-1]
        lap_h = (lap_bottom - lap_top + 1) / s
        if abs(lap_h - btn_height) > 1.5:
            problems.append(f"Lap is {lap_h:.1f}pt tall, the main button {btn_height:.1f}pt; they should be the same height")
        if abs((lap_top - btn_top) / s) > 1.5 or abs((lap_bottom - btn_bottom) / s) > 1.5:
            problems.append("Lap and the main button are not on the same rows")
    else:
        problems.append("Lap's outline not found")
    # The main button's text: green, one line.
    bands = text_band(im, (mx0 + int(6 * s), btn_top + int(6 * s), mx1 - int(6 * s), btn_bottom - int(6 * s)),
                      GREEN_SOFT[theme], tol=60)
    if len(bands) != 1:
        problems.append(f"the main button's text is in {len(bands)} bands, expected 1 (single line)")
    elif (bands[0][1] - bands[0][0] + 1) / s > 26:
        problems.append("the main button's text wrapped")
    greens = 0
    for y in range(btn_top + int(8 * s), btn_bottom - int(8 * s)):
        greens += sum(1 for x in range(mx0 + int(6 * s), mx1 - int(6 * s), 2) if close(px[x, y], GREEN[theme], tol=24))
    if greens < 20:
        problems.append("the main button's text is not MxGreen")

    # --- Reset: full width, 12pt under the two --------------------------------------
    # Reset is found by its outline, not its fill: a disabled one (opacity
    # .38) is only 7..9 counts off the page, as are the anti-aliased rows of
    # the main button, so fill colour cannot place its edges. Along a column
    # 20pt inside Reset's left edge (past the 14pt corner radius, inside the
    # padding, clear of the label) the button — stroke and fill — is the
    # first run of non-background rows under the buttons' line.
    idle = page == "stopwatch-idle"
    disabled_blend = tuple(round(b + 0.38 * (f - b)) for b, f in zip(BG[theme], SURFACE[theme]))
    expected_reset = disabled_blend if idle else SURFACE[theme]
    rx = lx0 + int(20 * s)
    below = [y for y in range(btn_bottom + 1, min(h, btn_bottom + int(80 * s)))
             if not close(px[rx, y], BG[theme])]
    if not below:
        problems.append("the Reset button (full width, under Lap and the main button) not found")
        return
    reset_top = below[0]
    reset_bottom = reset_top
    while reset_bottom + 1 < h and not close(px[rx, reset_bottom + 1], BG[theme]):
        reset_bottom += 1
    reset_height = (reset_bottom - reset_top + 1) / s
    if abs(reset_height - 44) > 1.5:
        problems.append(f"Reset is {reset_height:.1f}pt tall, expected 44pt")
    gap = (reset_top - btn_bottom - 1) / s
    if abs(gap - 12) > 2.5:
        problems.append(f"the gap above Reset is {gap:.1f}pt, expected 12pt")
    # Full width: its left and right ends (the outermost non-background
    # pixels over its middle rows) are Lap's left edge and the main
    # button's right edge.
    ends = []
    for y in range(reset_top + int(16 * s), reset_bottom - int(16 * s) + 1):
        xs_ = [x for x in range(w) if not close(px[x, y], BG[theme])]
        if xs_:
            ends.append((min(xs_), max(xs_)))
    if ends:
        left_end = min(e[0] for e in ends) / s
        right_end = (w - 1 - max(e[1] for e in ends)) / s
        if abs(left_end - lx0 / s) > 2 or abs(right_end - (w - 1 - mx1) / s) > 2:
            problems.append(
                f"Reset spans {left_end:.1f}..{right_end:.1f}pt from the screen edges; "
                f"Lap / the main button span {lx0 / s:.1f}..{(w - 1 - mx1) / s:.1f}pt")
    reset_fill = px[rx, (reset_top + reset_bottom) // 2]
    if not close(reset_fill, expected_reset, tol=5):
        state = "disabled (opacity .38)" if idle else "enabled (MxSurface)"
        problems.append(f"Reset's fill is {reset_fill}, expected {state} {expected_reset}")

    # --- the lap table -------------------------------------------------------------
    if page == "stopwatch-paused":
        cut = ad_banner(im, theme, s, margin)[0][0]
        x0, x1 = int((margin + 10) * s), w - int((margin + 10) * s)
        # The separators are full-width 1px MxLine rows between the page
        # insets (the cells' own 1px bottom overlay).
        seps = [y for y in range(reset_bottom + 1, cut)
                if sum(1 for x in range(x0, x1, 2) if close(px[x, y], LINE[theme], tol=6)) >= 0.80 * len(range(x0, x1, 2))]
        lines, last = [], None
        for y in seps:
            if last is None or y - last > 2 * s:
                lines.append(y)
            last = y
        # The header and the five laps each end in a 1px MxLine. The header
        # sits 20pt under Reset with no extra top padding, so its line comes
        # first (about 53.5pt below Reset's bottom); the lap rows follow at
        # the row pitch (11 + 18 + 11 + the 1px line = 40pt). On se the ad
        # banner covers the fourth and fifth lap rows: only the header and
        # three laps are on the screen (measured). Exactly that many lines
        # must show — one fewer means a separator is missing.
        want = LAP_LINES[device]
        if len(lines) != want:
            problems.append(f"{len(lines)} MxLine separators between Reset and the ad banner, expected {want} "
                            f"(the lap header + {'5' if want == 6 else '3 visible'} laps)")
        else:
            pitch = [(lines[i + 1] - lines[i]) / s for i in range(1, len(lines) - 1)]
            if any(abs(p - 40) > 2 for p in pitch):
                problems.append(f"the lap rows are not at the 40pt pitch: {[round(p, 1) for p in pitch]}")


# --- the alarm row states (M2's missing screenshots) ------------------------------

def check_alarm_states(im, device, theme, s, problems):
    w, h = im.size
    px = im.load()
    margin = PAGE_MARGIN[device]
    cut = check_ad_banner(im, theme, s, margin, problems)
    check_background(im, theme, problems)
    # Three alarm row cards under the summary card: blocks of MxSurface in
    # the strip past the time digits and left of the switch.
    found = cards(im, SURFACE[theme], 60, s, below_pt=0.20 * h / s, above_pt=cut / s)
    whole = [c for c in found if abs((c[1] - c[0] + 1) / s - 137.7) <= 3]
    if len(whole) < 2:
        problems.append(f"found {len(whole)} whole alarm row cards, expected at least 2 (three on std)")
        return
    # Each row's meta line (the second text line from the bottom of the
    # card): its text and, on row 1, a status pill after it.
    for i, (a, b) in enumerate(whole):
        got = edge_insets(im, theme, range(a + int(10 * s), a + int(16 * s)), s)
        if got and (abs(got[0] - margin) > 1.5 or abs(got[1] - margin) > 1.5):
            problems.append(f"alarm row {i + 1} card insets {got[0]:.1f}/{got[1]:.1f}pt != {margin:.0f}pt")
    # Row 1 (待重新调度 / To reschedule): a status pill — an MxSurface2
    # capsule at least 40pt wide — right of the meta text.
    a, b = whole[0]
    pill = None
    for y in range(b - int(50 * s), b + 1):
        run, start = 0, None
        for x in range(int(36 * s), int(w * 0.60)):
            if close(px[x, y], SURFACE2[theme], tol=2):
                if start is None:
                    start = x
                run += 1
            else:
                if run >= 40 * s:
                    pill = (start, x - 1, y)
                    break
                run, start = 0, None
        if pill:
            break
    if not pill:
        problems.append("alarm row 1 has no status pill (an MxSurface2 capsule right of its meta text)")
    else:
        px0, px1, py = pill
        # The capsule: the same run is shorter a few rows above and below.
        above = 0
        for x in range(px0, px1 + 1):
            if close(px[x, py - int(5 * s)], SURFACE2[theme], 2):
                above += 1
        if above > 0.9 * (px1 - px0 + 1):
            problems.append("the status pill on row 1 is a rectangle, not a capsule")
    # Rows 2 and 3 (贪睡中 / 已暂停): the live state replaces the repeat
    # line — text only, no capsule anywhere on the row.
    for i in range(1, len(whole)):
        a, b = whole[i]
        has_pill = False
        for y in range(b - int(50 * s), b + 1):
            run = 0
            for x in range(int(36 * s), int(w * 0.60)):
                run = run + 1 if close(px[x, y], SURFACE2[theme], tol=2) else 0
                if run >= 40 * s:
                    has_pill = True
                    break
            if has_pill:
                break
        if has_pill:
            problems.append(f"alarm row {i + 1} shows a status pill; 贪睡中 / 已暂停 are plain meta text")
        # The meta line is there: one band of text under the label line.
        bands = text_band(im, (int(36 * s), b - int(50 * s), int(w * 0.60), b - int(8 * s)),
                          SURFACE[theme], tol=50, gap_px=int(3 * s))
        if not bands:
            problems.append(f"alarm row {i + 1} has no meta line")
    # The summary card on top is the accent-soft "next alarm" card.
    ACCENT_SOFT = {"light": (251, 234, 223), "dark": (58, 42, 31)}
    summary = cards(im, ACCENT_SOFT[theme], 30, s, above_pt=0.22 * h / s)
    if not summary:
        problems.append("the summary card (MxAccentSoft) not found above the rows")


# --- across files: the row height vs the language / hour cycle -------------------

def row_heights(directory, device, theme, page):
    """{combo: height} of the first whole city row for zh12 / zh24 / en12 /
    en24, from the files that exist."""
    out = {}
    for lang in ("zh", "en"):
        for cycle in ("12", "24"):
            path = os.path.join(directory, f"m3-{device}-{page}-{lang}{cycle}-{theme}.png")
            if not os.path.exists(path):
                continue
            im = load(path)
            s = SCALE[device]
            rows = whole_rows(city_rows(im, device, theme, s), device)
            if rows:
                out[f"{lang}{cycle}"] = (rows[0][1] - rows[0][0] + 1) / s
    return out


def check_across_files(directory):
    """Acceptance item 3: the Chinese 12-hour 上午 / 下午 does not change the
    city row's height. The first row's height is compared across the four
    language / cycle combos, per device, theme and list page."""
    problems = []
    for device in SCALE:
        for page in WORLD_PAGES:
            for theme in ("light", "dark"):
                got = row_heights(directory, device, theme, page)
                if len(got) < 4:
                    continue
                lo, hi = min(got.values()), max(got.values())
                if hi - lo > 0.75:
                    problems.append(
                        f"{device} {page} {theme}: the city row's height differs by language / hour cycle: "
                        + ", ".join(f"{k} {v:.1f}pt" for k, v in sorted(got.items())))
    return problems


# --- entry point ------------------------------------------------------------------

def check(path):
    parsed = parse(path)
    if parsed is None:
        return "FAIL", f"{os.path.basename(path):52s} not an M3 screenshot name"
    device, page, lang, cycle, theme = parsed
    s = SCALE[device]
    im = load(path)
    problems = []
    if not settled(im, page, theme):
        if page in SHEET_PAGES:
            problems.append("page is not settled: the add-city sheet has not risen")
        else:
            bad = first_unsettled(im, theme)
            problems.append(f"page is not settled: pixel at ({bad[0]}, {bad[1]}) is {bad[2]}, not {BG[theme]}")
    if page in WORLD_PAGES:
        check_world(im, device, page, lang, cycle, theme, problems)
    elif page in SHEET_PAGES:
        check_sheet(im, device, page, lang, cycle, theme, problems)
    elif page == "world-empty":
        check_world_empty(im, device, theme, s, problems)
    elif page in STOPWATCH_PAGES:
        check_stopwatch(im, device, page, lang, cycle, theme, problems)
    elif page == "alarm-states":
        check_alarm_states(im, device, theme, s, problems)
    return ("FAIL", "; ".join(problems)) if problems else ("ok", "")


def expected_names():
    """The files a complete matrix holds: every full page on every device in
    zh / en × 12 / 24h × light / dark; the alarm rows on se and std only,
    en 24h and zh 24h light; the world-dubai wrap on se only, en 12h light
    and dark. 9 × 24 + 4 + 2 = 222."""
    names = set()
    for device in SCALE:
        for page in PAGES:
            if page == "alarm-states":
                if device == "max":
                    continue
                for lang in ("zh", "en"):
                    names.add(f"m3-{device}-{page}-{lang}24-light.png")
                continue
            if page == "world-dubai":
                if device != "se":
                    continue
                for theme in ("light", "dark"):
                    names.add(f"m3-{device}-{page}-en12-{theme}.png")
                continue
            for lang in ("zh", "en"):
                for cycle in ("12", "24"):
                    for theme in ("light", "dark"):
                        names.add(f"m3-{device}-{page}-{lang}{cycle}-{theme}.png")
    return names


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            return 2
        parsed = parse(args[1])
        if parsed is None:
            print(f"not an M3 screenshot name: {args[1]}", file=sys.stderr)
            return 2
        device, page, lang, cycle, theme = parsed
        return 0 if settled(load(args[1]), page, theme) else 1

    directory = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(directory, "m3-*.png")))
    if not files:
        print(f"no M3 screenshots in {directory}", file=sys.stderr)
        return 2
    expected = expected_names()
    names = {os.path.basename(f) for f in files}
    bad = 0
    print(f"{'screenshot':52s} result")
    print("-" * 120)
    for f in files:
        status, message = check(f)
        bad += status == "FAIL"
        line = f"{os.path.basename(f):52s} {message if status == 'FAIL' else 'ok'}"
        print(f"{line}  [{status}]")
    across = check_across_files(directory)
    for message in across:
        bad += 1
        print(f"{'(across files)':52s} {message}  [FAIL]")
    print("-" * 120)
    missing = sorted(expected - names)
    for name in missing:
        bad += 1
        print(f"FAIL {name:52s} missing from the matrix")
    extra = sorted(names - expected)
    for name in extra:
        bad += 1
        print(f"FAIL {name:52s} not part of the M3 matrix")
    print(f"{len(expected) - len(missing)}/{len(expected)} screenshots pass"
          + (f", {len(across)} cross-file check(s) failed" if across else "")
          + (f", {len(extra)} unexpected file(s)" if extra else ""))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
