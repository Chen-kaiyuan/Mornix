#!/usr/bin/env python3
"""Pixel-check the M4 screenshot matrix (brief §5).

Verifies from the rendered pixels, not by eye, for every screenshot in
docs/reports/m4-screenshots/. File names encode the state:

    m4-<device>-<page>-<lang>24-<theme>.png

  page    share-clock | share-sw30 | share-clock-mismatch | share-sw30-mismatch
  device  std (402pt, 3x) — the 18 Pro, the one device the brief names
  theme   light | dark — the colour scheme the *screen* is drawn in

`theme` is the screen's. A card follows the app's appearance *setting*
(`-mxAppearance`), which the matrix sets to the same value — except on the
two `-mismatch` pages, where the screen is light and the setting dark: those
prove the card follows the setting, not the system (brief §2).

Checks, per page:

  common      sheet     the share sheet has risen: MxSurface from its top edge
                        (in the lower half of the screen) to the bottom, with
                        the dimmed page above it — a shot of the bare page
                        means the presentation was missed
              card      the card is a block of the card background (MxBackground
                        of the card's appearance) inside the sheet, between
                        the header and the buttons: full width for a card
                        that scrolls, narrower and centred for one that is
                        scaled to fit. It ends above the buttons: nothing of
                        the card shows under or beside them (acceptance 2:
                        "30 圈计次的成绩卡可滚动、不溢出")
              brand     the `MORNIX` line: MxAccentInk ink in the card's top
                        padding band, starting at the card's left padding
                        (acceptance 4: the brand line is on every card)
              buttons   Copy text (MxSurface fill, MxLine stroke) and Share
                        (MxAccent fill), 44pt tall, on one line, inside the
                        sheet, below the card
              ellipsis  no text on the card ends in an ellipsis: no run of
                        three short, evenly spaced ink marks on one baseline
              contrast  two pixel spot-checks against the card's background:
                        the city name / total (MxInk) and the brand line
                        (MxAccentInk), each ≥ 4.5:1 as rendered
  share-sw30  rows      the lap table: a `#` / `Lap` / `Total` header and at
                        least three lap rows of MxLine separators, at the
                        40pt row pitch, before the card is cut
  *-mismatch dark      the card is dark (night MxBackground) while the sheet
                        and the page behind it are light

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m4-screenshots.py [screenshot-dir]        full check
  python3 scripts/check-m4-screenshots.py --settled <file.png>    exit 0 iff the
                                                                   frame is
                                                                   finished
"""

import glob
import importlib.util
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m4-screenshots")

PAGES = ("share-clock", "share-sw30", "share-clock-mismatch", "share-sw30-mismatch")
NAME = re.compile(r"^m4-std-(" + "|".join(PAGES) + r")-(zh|en)24-(light|dark)\.png$")

# DESIGN.md colours, 0-255 — the same table as check-m3-screenshots.py.
BG = {"light": (247, 243, 236), "dark": (18, 22, 32)}          # MxBackground
SURFACE = {"light": (255, 253, 250), "dark": (27, 33, 48)}      # MxSurface
INK = {"light": (42, 38, 34), "dark": (241, 237, 230)}          # MxInk
ACCENT_INK = {"light": (169, 67, 26), "dark": (246, 166, 113)}  # MxAccentInk
ACCENT = {"light": (201, 80, 31), "dark": (240, 138, 75)}       # MxAccent (fill)
LINE = {"light": (230, 222, 210), "dark": (50, 58, 76)}         # MxLine

SCALE = {"std": 3}
TOLERANCE = 3                                                   # per channel

# Measured on the 18 Pro's screenshots of the matrix (see the M4 report).
SHEET_INSET = 24.0          # pt: the preview box's horizontal padding
BUTTON_HEIGHT = 44.0        # pt
CARD_PADDING = 24.0         # pt: the card's own padding, at full width
CONTRAST_FLOOR = 4.5


def _m3():
    """The M3 checker's helpers, loaded by path (the scripts are not a package)."""
    spec = importlib.util.spec_from_file_location("check_m3", os.path.join(HERE, "check-m3-screenshots.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def dist(a, b):
    return max(abs(x - y) for x, y in zip(a[:3], b[:3]))


def parse(name):
    m = NAME.match(os.path.basename(name))
    return m.groups() if m else None


def load(path):
    return Image.open(path).convert("RGB")


def spans(im, y, colour, tol=TOLERANCE, min_px=1, invert=False):
    """[(x0, x1)] runs of `colour` along row y, each at least min_px long.
    With `invert`, the runs of pixels that are NOT `colour`."""
    return _m3().spans_in_row(im, y, colour, tol=tol, min_px=min_px, invert=invert)


def card_appearance(page, theme):
    """The appearance the *card* is drawn in: the screen's, except on a
    `-mismatch` page, where the setting is dark and the screen light."""
    return "dark" if page.endswith("-mismatch") else theme


# --- settled ----------------------------------------------------------------------

def sheet_top_of(im, theme):
    """Top (px) of the share sheet: the first row where 30% and 70% across
    the screen are both the sheet's MxSurface (past the corner curve, clear
    of the grabber, of "Cancel" and of the buttons' text)."""
    w, h = im.size
    px = im.load()
    xs = (int(w * 0.30), int(w * 0.70))
    for y in range(h):
        if all(close(px[x, y], SURFACE[theme]) for x in xs):
            return y
    return h


def settled(im, page, theme):
    """True once the sheet has risen and the card is in it.

    The sheet's top edge is in the lower half of the screen (a medium detent
    is about half: measured 415pt of 874 on std) with the dimmed page above
    it — a presented sheet dims what is behind it. Below the header some row
    is the card's background: a shot of the sheet before the card rendered
    (the first frames) shows MxSurface all the way down and is not settled.
    """
    w, h = im.size
    px = im.load()
    top = sheet_top_of(im, theme)
    if not 0.30 * h <= top <= 0.60 * h:
        return False
    xs = (int(w * 0.30), int(w * 0.70))
    dimmed = all(not close(px[x, y], BG[theme]) and not close(px[x, y], SURFACE[theme])
                 for y in range(max(0, top - int(4 * 3)), top) for x in xs)
    if not dimmed:
        return False
    card = BG[card_appearance(page, theme)]
    return any(close(px[int(w * 0.50), y], card) for y in range(top + int(60 * 3), top + int(160 * 3)))


# --- the card ---------------------------------------------------------------------

def card_box(im, page, theme, button_top):
    """(x0, y0, x1, y1) in px of the card: the block of the card's background
    between the sheet's top and the buttons.

    Found from the top: the card's first rows are its top padding band —
    bare card background across its whole width (the brand line comes 24pt
    further down). That band gives the card's exact left and right edges; a
    row through the text would be cut into runs by the letters. The bottom
    is the last row before the buttons that is card background across the
    middle (a 30-lap card is cut there; a scaled one ends in its rounded
    corners a few rows earlier).
    """
    w = im.size[0]
    px = im.load()
    card = BG[card_appearance(page, theme)]
    top = sheet_top_of(im, theme)
    xm = (int(w * 0.45), int(w * 0.55))
    y0 = None
    for y in range(top + int(40 * 3), button_top):
        if all(close(px[x, y], card) for x in range(xm[0], xm[1])):
            y0 = y
            break
    if y0 is None:
        return None
    # The card's edges: the widest run of card background over the lower part
    # of the top padding band. (Near the top the 20pt corner curve narrows a
    # row by a few points on each side: measured 348pt at 8pt, 354pt at 18pt.)
    x0 = x1 = None
    for y in range(y0 + int(16 * 3), y0 + int(22 * 3)):
        runs = [r for r in spans(im, y, card, min_px=int(40 * 3))]
        if runs:
            a, b = max(runs, key=lambda r: r[1] - r[0])
            if x0 is None or b - a > x1 - x0:
                x0, x1 = a, b
    if x0 is None:
        return None
    y1 = y0
    for y in range(y0, button_top):
        if all(close(px[x, y], card) for x in range(xm[0], xm[1])):
            y1 = y
    return x0, y0, x1, y1


def brand_line(im, box, appearance):
    """True if the card's top padding band holds MxAccentInk ink that starts
    at the card's left padding — the `MORNIX` line. Returns (found, left_gap_pt,
    top_gap_pt)."""
    s = SCALE["std"]
    px = im.load()
    x0, y0, x1, _ = box
    # The brand line sits in the card's first 50pt; scaled with the card.
    scale = (x1 - x0 + 1) / s / 390.0
    band_bottom = y0 + int(50 * s * scale)
    xs, ys = [], []
    for y in range(y0, min(band_bottom, im.size[1])):
        for x in range(x0, x1 + 1):
            if dist(px[x, y], ACCENT_INK[appearance]) <= 60:
                xs.append(x)
                ys.append(y)
    if not xs:
        return False, None, None
    left_gap = (min(xs) - x0) / s
    top_gap = (min(ys) - y0) / s
    return True, left_gap, top_gap


def has_ellipsis(im, box, appearance):
    """True if the card shows an ellipsis: three lone ink dots in a row, about
    as wide as one another and evenly spaced, with clear card above and below
    each — so not the dot of an `i`, a colon, or the decimal point of a time
    (which is a dot on its own).

    A card's texts wrap rather than truncate (`lineLimit(2)` +
    `fixedSize(horizontal: false, vertical: true)`), so this is expected to
    find nothing; it is here so that a truncation that is ever introduced is
    caught from the pixels.
    """
    s = SCALE["std"]
    px = im.load()
    x0, y0, x1, y1 = box
    bg = BG[appearance]
    scale = (x1 - x0 + 1) / s / 390.0

    def ink(x, y):
        if not (x0 <= x < x1 and y0 <= y < y1):
            return False
        c = px[x, y]
        return dist(c, INK[appearance]) <= 40 or dist(c, ACCENT_INK[appearance]) <= 60

    def lone_dot(x, y):
        """A 1–3px run of ink on this row with bare card above, below and on
        both sides of it."""
        if not ink(x, y) or ink(x - 1, y):
            return None
        end = x
        while ink(end + 1, y):
            end += 1
        run = end - x + 1
        if run > max(2, int(round(1.6 * s * scale))):
            return None
        clear = max(2, int(round(1.0 * s * scale)))
        for d in range(1, clear + 1):
            if ink(x - d, y) or ink(end + d, y):
                return None
            for xx in range(x - 1, end + 2):
                if ink(xx, y - d) or ink(xx, y + d):
                    return None
        return end

    for y in range(y0, y1 + 1):
        x = x0
        while x < x1:
            if ink(x, y):
                end = lone_dot(x, y)
                if end is not None:
                    # A second and a third dot, the same size, the same gaps.
                    first = end - x + 1
                    gaps = range(max(2, int(round(2.0 * s * scale))), max(3, int(round(5.0 * s * scale))) + 1)
                    for gap in gaps:
                        x2 = end + 1 + gap
                        if x2 + first - 1 >= x1:
                            continue
                        end2 = lone_dot(x2, y)
                        if end2 is None or end2 - x2 + 1 != first:
                            continue
                        x3 = end2 + 1 + gap
                        end3 = lone_dot(x3, y)
                        if end3 is not None and end3 - x3 + 1 == first:
                            return True
                x += 1
            else:
                x += 1
    return False


def contrast(a, b):
    """WCAG 2.x contrast ratio of two rendered colours."""
    def lum(c):
        def f(v):
            v = v / 255.0
            return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
        return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def contrast_spots(im, box, page, theme):
    """Two pixel spot-checks on the card as rendered, against the card's own
    background (sampled in its top padding band): the strongest ink that is
    nearer MxInk than MxAccentInk (the city name / the total) and the
    strongest ink that is nearer MxAccentInk (the brand line). "Strongest" is
    the pixel furthest from the background in luminance — the darkest in the
    light appearance, the lightest in the dark one. Anti-aliased edge pixels
    are weaker than both, so they are never picked. Returns [(name, ratio)]."""
    appearance = card_appearance(page, theme)
    px = im.load()
    x0, y0, x1, y1 = box
    s = SCALE["std"]
    bg = px[(x0 + x1) // 2, y0 + int(8 * s)]
    # The box is its bounding rectangle: outside the 20pt corner curve of the
    # preview it holds sheet pixels, which on a dark card are lighter than any
    # ink. The corner squares are left out.
    r = int(22 * s)
    best = {"ink": 0.0, "brand": 0.0}
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x < x0 + r or x > x1 - r) and (y < y0 + r or y > y1 - r):
                continue
            c = px[x, y]
            if close(c, bg, tol=2):
                continue
            kind = "brand" if dist(c, ACCENT_INK[appearance]) < dist(c, INK[appearance]) else "ink"
            best[kind] = max(best[kind], contrast(c, bg))
    return [("ink (city name / total)", best["ink"]), ("brand (MxAccentInk)", best["brand"])]


def check(im, page, lang, theme, problems):
    s = SCALE["std"]
    w, h = im.size
    px = im.load()
    top = sheet_top_of(im, theme)
    if not 0.30 * h <= top <= 0.60 * h:
        problems.append(f"the share sheet's top edge is at {top / s:.0f}pt of {h / s:.0f}pt: it has not risen")
        return

    # --- the buttons: found first, the card is what is above them ---------------
    # Share's fill is the one MxAccent block on the sheet; Copy text is an
    # MxSurface fill with a 1px MxLine stroke — the same colour as the sheet,
    # so it is found by its stroke, to the left of Share on the same rows.
    rows = [y for y in range(top, h) if any(close(px[x, y], ACCENT[theme], tol=8) for x in range(0, w, 3))]
    if not rows:
        problems.append("the Share button (MxAccent fill) not found")
        return
    button_top, button_bottom = rows[0], rows[-1]
    button_height = (button_bottom - button_top + 1) / s
    if abs(button_height - BUTTON_HEIGHT) > 2.5:
        problems.append(f"the Share button is {button_height:.1f}pt tall, expected {BUTTON_HEIGHT:.0f}pt")
    ymid = (button_top + button_bottom) // 2
    # Share's extent: the columns that hold MxAccent anywhere in the button's
    # rows. (A single row is cut into two runs by the white label; every column
    # of the button keeps accent above or below it.)
    cols = [x for x in range(w) if any(close(px[x, y], ACCENT[theme], tol=8) for y in (button_top + int(3 * s), ymid, button_bottom - int(3 * s)))]
    share = []
    for x in cols:
        if share and x - share[-1][1] <= int(4 * s):
            share[-1][1] = x
        else:
            share.append([x, x])
    if len(share) != 1:
        problems.append(f"found {len(share)} MxAccent blocks on the actions line, expected 1 (the Share button)")
        return
    s0, s1 = share[0]
    # Copy text: the MxLine stroke left of Share on the same row.
    left_strokes = [x for x in range(int(SHEET_INSET * s) - int(4 * s), s0 - int(4 * s))
                    if close(px[x, ymid], LINE[theme], tol=8)]
    if not left_strokes:
        problems.append("the Copy text button (MxLine stroke left of Share) not found on the actions line")
    else:
        c0, c1 = min(left_strokes), max(left_strokes)
        copy_w, share_w = (c1 - c0 + 1) / s, (s1 - s0 + 1) / s
        if abs(copy_w - share_w) > 3:
            problems.append(f"Copy text is {copy_w:.1f}pt wide and Share {share_w:.1f}pt; they should be equal")
        gap = (s0 - c1 - 1) / s
        if not 8 <= gap <= 16:
            problems.append(f"the two buttons are {gap:.1f}pt apart, expected about 12pt")
        left, right = c0 / s, (w - 1 - s1) / s
        if abs(left - SHEET_INSET) > 3 or abs(right - SHEET_INSET) > 3:
            problems.append(f"the buttons span {left:.1f}..{right:.1f}pt from the screen edges, expected {SHEET_INSET:.0f}pt")
        # Copy text is on the same rows as Share: its top and bottom strokes.
        xc = (c0 + c1) // 2
        strokes = [y for y in range(button_top - int(3 * s), button_bottom + int(3 * s) + 1)
                   if close(px[xc, y], LINE[theme], tol=8)]
        if not strokes or (strokes[0] - button_top) / s > 2.5 or (button_bottom - strokes[-1]) / s > 2.5:
            problems.append("Copy text is not on the same rows as Share")

    # --- the card ---------------------------------------------------------------
    box = card_box(im, page, theme, button_top)
    if box is None:
        problems.append("the card (its background) not found between the sheet's top and the buttons")
        return
    x0, y0, x1, y1 = box
    card_w, card_h = (x1 - x0 + 1) / s, (y1 - y0 + 1) / s
    appearance = card_appearance(page, theme)
    gap = (button_top - y1 - 1) / s
    if gap < 4:
        problems.append(f"the card ends {gap:.1f}pt above the buttons: it runs under them")
    if x0 / s < SHEET_INSET - 3 or (w - 1 - x1) / s < SHEET_INSET - 3:
        problems.append(f"the card spans {x0 / s:.1f}..{(w - 1 - x1) / s:.1f}pt from the screen edges, "
                        f"expected at least {SHEET_INSET:.0f}pt of sheet on each side")
    off_centre = ((x0 + x1) / 2 - (w - 1) / 2) / s
    if abs(off_centre) > 2:
        problems.append(f"the card is off-centre by {off_centre:.1f}pt")
    full = w / s - 2 * SHEET_INSET
    if page in ("share-sw30", "share-sw30-mismatch"):
        if abs(card_w - full) > 3:
            problems.append(f"a 30-lap card is {card_w:.1f}pt wide, expected the full {full:.0f}pt (it scrolls, it is not scaled)")
        if card_h < 200:
            problems.append(f"a 30-lap card shows only {card_h:.1f}pt of itself")
    else:
        if card_w > full + 1:
            problems.append(f"the card is {card_w:.1f}pt wide, wider than the {full:.0f}pt the sheet leaves")
        # A 4-city card is scaled to fit: whole, so narrower than the box.
        if card_w >= full - 1:
            problems.append("a 4-city card is at full width: it was not scaled to fit the box")
    if page.endswith("-mismatch") and not close(px[(x0 + x1) // 2, y0 + int(8 * s)], BG["dark"], tol=2):
        problems.append("a -mismatch card is not dark: it did not follow the app's appearance setting")

    # --- the brand line ---------------------------------------------------------
    found, left_gap, top_gap = brand_line(im, box, appearance)
    if not found:
        problems.append("the brand line (MORNIX in MxAccentInk) not found in the card's top padding band")
    else:
        # At full width the gaps are the card's own 24pt; scaled with the card.
        scale = card_w / 390.0
        if abs(top_gap - CARD_PADDING * scale) > 6 * max(scale, 0.5):
            problems.append(f"the brand line is {top_gap:.1f}pt below the card's top edge, "
                            f"expected about {CARD_PADDING * scale:.0f}pt")
        if left_gap > CARD_PADDING * scale + 6 or left_gap < 0:
            problems.append(f"the brand line starts {left_gap:.1f}pt from the card's left edge, "
                            f"expected at most {CARD_PADDING * scale:.0f}pt")

    # --- no ellipsis ------------------------------------------------------------
    if has_ellipsis(im, box, appearance):
        problems.append("an ellipsis (…) on the card: a text is truncated")

    # --- the lap table (30 laps) -------------------------------------------------
    if page in ("share-sw30", "share-sw30-mismatch"):
        cut = y1
        xa, xb = x0 + int(10 * s), x1 - int(10 * s)
        seps = [y for y in range(y0, cut + 1)
                if sum(1 for x in range(xa, xb, 2) if close(px[x, y], LINE[appearance], tol=8)) >= 0.80 * len(range(xa, xb, 2))]
        lines, last = [], None
        for y in seps:
            if last is None or y - last > 2 * s:
                lines.append(y)
            last = y
        # The header and the first three lap rows are above the cut (measured: 4).
        if len(lines) < 4:
            problems.append(f"a 30-lap card shows {len(lines)} table separator(s), expected at least 4 (the header and three laps)")

    # --- contrast, two pixel spot-checks ----------------------------------------
    for name, ratio in contrast_spots(im, box, page, theme):
        if ratio < CONTRAST_FLOOR:
            problems.append(f"contrast of the {name} on the card is {ratio:.2f}:1 as rendered, below {CONTRAST_FLOOR}:1")


def expected_names():
    """The files a complete matrix holds: both sheets in zh / en × light /
    dark (8) and the two light-screen / dark-card shots, en (2): 10."""
    names = set()
    for page in ("share-clock", "share-sw30"):
        for lang in ("zh", "en"):
            for theme in ("light", "dark"):
                names.add(f"m4-std-{page}-{lang}24-{theme}.png")
    for page in ("share-clock-mismatch", "share-sw30-mismatch"):
        names.add(f"m4-std-{page}-en24-light.png")
    return names


def check_file(path):
    page, lang, theme = parse(path)
    problems = []
    check(load(path), page, lang, theme, problems)
    return ("FAIL", "; ".join(problems)) if problems else ("ok", "")


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            return 2
        parsed = parse(args[1])
        if parsed is None:
            print(f"not an M4 screenshot name: {args[1]}", file=sys.stderr)
            return 2
        page, _, theme = parsed
        return 0 if settled(load(args[1]), page, theme) else 1

    directory = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(directory, "m4-*.png")))
    if not files:
        print(f"no M4 screenshots in {directory}", file=sys.stderr)
        return 2
    expected = expected_names()
    names = {os.path.basename(f) for f in files}
    bad = 0
    print(f"{'screenshot':48s} result")
    print("-" * 120)
    for f in files:
        if parse(f) is None:
            print(f"{os.path.basename(f):48s} not an M4 screenshot name  [FAIL]")
            bad += 1
            continue
        status, message = check_file(f)
        bad += status == "FAIL"
        print(f"{os.path.basename(f):48s} {message if status == 'FAIL' else 'ok'}  [{status}]")
    print("-" * 120)
    missing = sorted(expected - names)
    for name in missing:
        bad += 1
        print(f"FAIL {name:48s} missing from the matrix")
    extra = sorted(names - expected)
    for name in extra:
        bad += 1
        print(f"FAIL {name:48s} not part of the M4 matrix")
    print(f"{len(expected) - len(missing)}/{len(expected)} screenshots pass"
          + (f", {len(extra)} unexpected file(s)" if extra else ""))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
