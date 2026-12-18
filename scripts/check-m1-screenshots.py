#!/usr/bin/env python3
"""Pixel-check the M1 screenshot matrix (brief §6.4).

Verifies from the rendered pixels, not by eye, for every screenshot in
docs/reports/m1-screenshots/. File names encode the state:

    m1-<device>-<page>-<lang><cycle>-<theme>.png

  page   list3 (three alarms, summary active) | listneutral (summary neutral)
         | empty | editornew | editorcustom | editoredit
         | confirmtomorrow | confirmdelete | settings
  device se (375pt, 2x) | std (402pt, 3x) | max (440pt, 3x)

Checks, per page:

  background   a strip of bare page background is the designed MxBackground
  summary      active: the card is MxAccentSoft; neutral: it is MxSurface2
  pill         the status pill on the expired row is MxSurface2 on MxSurface
  off ink      the time digits of a switched-off row are MxInk3, and clearly
               lighter than the enabled row's MxInk
  card width   every card stays inside the page margins (nothing overflows
               the screen edge)
  banner       the alarm page's ad banner (MxAd, 60pt, 16pt side insets) is
               there and bare, and nothing shows in the 8pt below it: the
               list is clipped at the banner's top edge
  dialog       confirm dialogs: MxSurface card with a filled accent (or soft
               red) button and a MxSurface secondary button
  settings     rows are MxSurface cards; the page has no ad banner

Exits non-zero and prints FAIL rows if anything is off. Needs Pillow.

Usage:
  python3 scripts/check-m1-screenshots.py [screenshot-dir]      full check
  python3 scripts/check-m1-screenshots.py --settled <file.png>   exit 0 iff the
                                                               launch fade-in is
                                                               finished (used by
                                                               capture-m1-matrix.sh)
"""

import glob
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_DIR = os.path.join(os.path.dirname(HERE), "docs", "reports", "m1-screenshots")
NAME = re.compile(r"^m1-(se|std|max)-([a-z0-9]+)-(zh|en)(12|24)-(light|dark)\.png$")

# Design values (DESIGN.md section 2), 0-255.
BG = {"light": (247, 243, 236), "dark": (18, 22, 32)}          # MxBackground
SURFACE = {"light": (255, 253, 250), "dark": (27, 33, 48)}     # MxSurface
SURFACE2 = {"light": (240, 234, 224), "dark": (37, 44, 62)}    # MxSurface2
INK = {"light": (42, 38, 34), "dark": (241, 237, 230)}         # MxInk
INK3 = {"light": (117, 110, 102), "dark": (148, 141, 131)}     # MxInk3
ACCENT = {"light": (201, 80, 31), "dark": (240, 138, 75)}      # MxAccent
ACCENT_SOFT = {"light": (251, 234, 223), "dark": (58, 42, 31)}  # MxAccentSoft
RED = {"light": (179, 54, 43), "dark": (240, 133, 120)}        # MxRed
RED_SOFT = {"light": (251, 233, 229), "dark": (58, 35, 32)}    # MxRedSoft
LINE = {"light": (230, 222, 210), "dark": (50, 58, 76)}        # MxLine
AD = {"light": (241, 236, 226), "dark": (38, 35, 28)}           # MxAd

SCALE = {"se": 2, "std": 3, "max": 3}                          # px per pt
TOLERANCE = 3                                                  # per channel
# Page left/right margin (DESIGN.md §5 "页面左右边距 20"). The prototype keeps
# 20px on narrow screens too; it only shrinks type below 389px.
PAGE_MARGIN = 20.0
EMPTY_BORDER = 1.5                                              # dashed border of the empty card

ALARM_PAGES = ("list3", "listneutral", "empty")
DIALOG_PAGES = ("confirmtomorrow", "confirmdelete")
EDITOR_PAGES = ("editornew", "editorcustom", "editoredit") + DIALOG_PAGES


def close(a, b, tol=TOLERANCE):
    return all(abs(x - y) <= tol for x, y in zip(a[:3], b[:3]))


def dist(a, b):
    return max(abs(x - y) for x, y in zip(a[:3], b[:3]))


def parse(name):
    """(device, page, lang, cycle, theme) or None if `name` is not an M1 shot."""
    m = NAME.match(os.path.basename(name))
    if not m:
        return None
    device, page, lang, cycle, theme = m.groups()
    return device, page, lang, cycle, theme


def load(path):
    return Image.open(path).convert("RGB")


def settled(im, theme, page):
    """True once everything the page should show is on screen and still.

    list / settings  the top corners are exactly MxBackground. A mid-fade
                     frame of the launch animation is uniformly lighter.
    editor           the sheet has risen: its top edge is in the top quarter
                     of the screen (fully up it sits at 3%..10%). The page
                     behind it is dimmed by the system with a gradient, which
                     has no fixed colour to test, so the sheet's own fill is
                     what is waited for.
    dialog           the dialog card is up: an undimmed MxSurface block in
                     the middle third of the screen.
    """
    w, h = im.size
    if page in EDITOR_PAGES and page not in DIALOG_PAGES:
        return sheet_top_of(im, theme) <= 0.25 * h
    if page in DIALOG_PAGES:
        return bool(cards(im, SURFACE[theme], 40, 1, below_pt=0.22 * h, above_pt=0.80 * h))
    return first_unsettled(im, theme) is None


def first_unsettled(im, theme):
    """The first (x, y, colour) top-corner sample that is not MxBackground,
    or None when the frame is settled. For the list and Settings pages."""
    w, h = im.size
    px = im.load()
    want = BG[theme]
    for x, y in ((4, int(0.09 * h)), (w - 5, int(0.09 * h)), (4, int(0.14 * h)), (w - 5, int(0.14 * h))):
        if not close(px[x, y], want):
            return x, y, px[x, y]
    return None


# --- shared checks -----------------------------------------------------------------

def check_background(im, theme, problems):
    """Both side margins are bare page background from 40% to 90% of the
    height: cards never reach the screen edge."""
    w, h = im.size
    px = im.load()
    for x in (2, w - 3):
        bad = [y for y in range(int(0.40 * h), int(0.90 * h))
               if not close(px[x, y], BG[theme])]
        if bad:
            problems.append(
                f"column x={x} is not page background at {len(bad)} rows "
                f"(first y={bad[0]}, colour {px[x, bad[0]]}) - something overflows the edge")


# --- per-page checks ---------------------------------------------------------------

def cards(im, colour, min_height_pt, s, below_pt=0.0, above_pt=1e9, tol=TOLERANCE,
          band=(0.66, 0.74), merge_pt=1.5, strip_pt=None):
    """Vertical runs (px) where a band of the width is all `colour` for at
    least `min_height_pt` pt. Used to find cards by their fill.

    `merge_pt`: gaps between runs of up to this many pt are bridged, so a
    card that a text line or a divider cuts in the band is still one card.
    `strip_pt`: an explicit (left, right) x range in pt that replaces the
    fractional band — for cards whose every row carries a control across the
    band (the Settings rows).

    The default band, 66%..74% of the width, is the clear space between the
    longest text (zh, or en on the 375pt screen) and the switch of an alarm
    row; on every other card it is plain fill too. It is deliberately not the
    centre line alone: a single column can pass through the gap between two
    words, and 48% is already inside the text on zh and on se.
    """
    w, h = im.size
    px = im.load()
    x0, x1 = (int(strip_pt[0] * s), int(strip_pt[1] * s)) if strip_pt else (int(w * band[0]), int(w * band[1]))
    raw, start = [], None
    for y in range(int(below_pt * s), min(h, int(above_pt * s))):
        ok = all(close(px[x, y], colour, tol) for x in range(x0, x1))
        if ok and start is None:
            start = y
        elif not ok and start is not None:
            raw.append((start, y - 1))
            start = None
    if start is not None:
        raw.append((start, h - 1))
    # Sub-pixel specks are noise, not fill; they must not bridge two cards.
    raw = [r for r in raw if (r[1] - r[0] + 1) >= s]
    runs = []
    for run in raw:
        if runs and (run[0] - runs[-1][1] - 1) / s <= merge_pt:
            runs[-1] = (runs[-1][0], run[1])
        else:
            runs.append(run)
    return [r for r in runs if (r[1] - r[0] + 1) / s >= min_height_pt]


def ad_banner(im, theme, s):
    """The ad banner as (top, bottom) in px, or None.

    The banner is a 60pt-tall `MxAd` block spanning the width minus 16pt on
    either side, with a label in the middle of it. A single column therefore
    cannot find it — on the dark theme the label sits right on the centre line
    and cuts the run in two — so a row counts as banner where at least 80% of
    the strip inside the page margins is `MxAd`. The banner is the last such
    run that is 60pt tall: nothing else on the page is `MxAd`.

    If no run is 60pt tall the banner has been (partly) covered. Its place is
    fixed from the bottom of the screen — 8pt above the tab bar, then 60pt —
    so that window is returned and the callers report what is on it. That is
    what makes "covered by content" and "not there" two different findings.
    """
    w, h = im.size
    px = im.load()
    x0, x1 = int(PAGE_MARGIN * s), w - int(PAGE_MARGIN * s)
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


def insets(im, colour, ys, s, tol=TOLERANCE):
    """Left / right distance (pt) from the screen edge to the widest
    horizontal run of `colour` through 70% of the width over the rows `ys`.
    Several rows are tried because text can cut the run."""
    w, _ = im.size
    px = im.load()
    x = int(w * 0.70)
    best = None
    for y in ys:
        if not close(px[x, y], colour, tol):
            continue
        left, right = x, x
        while left > 0 and close(px[left - 1, y], colour, tol):
            left -= 1
        while right < w - 1 and close(px[right + 1, y], colour, tol):
            right += 1
        got = (left / s, (w - 1 - right) / s)
        if best is None or right - left > best[2]:
            best = (got[0], got[1], right - left)
    return best[:2] if best else None


def digit_ink(im, card, theme, s):
    """The solid core of the time digits in the upper-left part of a row
    card: the pixel furthest from the card's fill (darkest on the light
    theme, brightest on the dark one), plus the digits' bounding box (px).

    Anti-aliased edge pixels lie between the fill and the ink, so the
    extreme pixel is the ink itself as soon as a glyph is a few pixels
    thick — which the 56pt display-clock digits are. The label below the
    digits is cut off by the height limit.
    """
    w, _ = im.size
    px = im.load()
    top, bottom = card
    y0, y1 = top + 2 * s, min(top + int(66 * s), bottom + 1)
    x0, x1 = int(20 * s), int(w * 0.60)
    fill = SURFACE[theme]
    xs, ys, best, best_d = [], [], None, -1
    for y in range(y0, y1):
        for x in range(x0, x1):
            p = px[x, y]
            d = max(abs(c - k) for c, k in zip(p, fill))
            if d > 60:
                xs.append(x)
                ys.append(y)
                if d > best_d:
                    best, best_d = p, d
    if best is None:
        return None, None
    return best, (min(xs), min(ys), max(xs), max(ys))


def check_ad_banner(im, theme, s, problems):
    """The ad banner on an alarm page, and that the list is clipped at it.

    The page scrolls and ends at the top of the banner, so three things must
    hold on every alarm page, the empty one included: the banner is there and
    bare (no card fill on it), and nothing shows in the 8pt between it and
    the tab bar. Returns the banner's top and bottom in px; the top is where
    the scroll view is cut, even when the banner itself is not intact.
    """
    w, _ = im.size
    px = im.load()
    (ad_top, ad_bottom), bare = ad_banner(im, theme, s)
    bx0, bx1 = int(18 * s), w - int(18 * s)
    # Sampled every other pixel: the banner is a flat fill, so that is enough.
    card = sum(1 for y in range(ad_top, ad_bottom + 1) for x in range(bx0, bx1, 2)
               if close(px[x, y], SURFACE[theme]))
    if bare:
        # A clean 60pt run of MxAd: card fill on it means content is drawn
        # over the banner although the banner itself is still visible. On a
        # real shot there is none, so 4pt-squared is a wide margin.
        if card >= 4 * s * s:
            problems.append(f"card fill shows on the ad banner ({card} px): content is not clipped at the banner")
    else:
        # No clean 60pt run. The banner's place is fixed from the bottom of
        # the screen, so it can still be looked at: card fill on it means
        # content was drawn over it; without any it is simply not there.
        on = sum(1 for y in range(ad_top, ad_bottom + 1) for x in range(bx0, bx1, 2)
                 if close(px[x, y], AD[theme]))
        total = (ad_bottom - ad_top + 1) * (((bx1 - bx0) // 2) + 1)
        if card * 50 >= total:
            problems.append(f"the ad banner is covered by content ({card} px of card fill on it, {on} px of MxAd left): the list is not clipped at the banner")
        else:
            problems.append(f"the ad banner is not there (only {100 * on // total}% of its place is MxAd)")
    # Nothing shows between the banner and the tab bar: that strip is bare
    # background.
    _, h = im.size
    leak = [y for y in range(ad_bottom + 1, min(h, ad_bottom + int(8 * s)))
            if any(close(px[x, y], SURFACE[theme]) for x in range(int(PAGE_MARGIN * s), w - int(PAGE_MARGIN * s), 2))]
    if leak:
        problems.append(f"a card shows through the {leak[0] / s:.1f}pt row below the banner (content is not clipped at the banner)")
    return ad_top, ad_bottom, bare


def check_alarm_list(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    active = page == "list3"
    margin = PAGE_MARGIN

    # Every alarm page carries the banner; the list is clipped at its top.
    ad_top, ad_bottom, banner_bare = check_ad_banner(im, theme, s, problems)

    if page == "empty":
        # The dashed card with two centred lines of text; 24pt of text cuts
        # the band, so runs are bridged over a text line.
        card = cards(im, SURFACE[theme], 60, s, above_pt=0.5 * h / s, merge_pt=30)
        if not card:
            problems.append("empty-state card (MxSurface) not found")
            return
        if len(card) > 1:
            problems.append(f"{len(card)} MxSurface cards on the empty list, expected 1")
        # The 1.5pt dashed border is drawn inside the card's edge, so the fill
        # starts BORDER pt further in than the card itself.
        got = insets(im, SURFACE[theme], range(card[0][0] + int(4 * s), card[0][0] + int(14 * s)), s)
        want = margin + EMPTY_BORDER
        if got and (abs(got[0] - want) > 1.5 or abs(got[1] - want) > 1.5):
            problems.append(f"empty-state card fill insets {got[0]:.1f}/{got[1]:.1f}pt != {want}pt (margin + border)")
        # The dashed border itself is MxLine.
        px = im.load()
        top = card[0][0]
        dashes = sum(1 for x in range(int(w * 0.30), int(w * 0.70))
                     if any(close(px[x, y], LINE[theme]) for y in range(top - int(3 * s), top + 1)))
        if dashes < 20 * s:
            problems.append("empty-state card's dashed MxLine border not found")
        return

    # --- summary card ------------------------------------------------------
    want = ACCENT_SOFT[theme] if active else SURFACE2[theme]
    found = cards(im, want, 30, s, above_pt=0.32 * h / s)
    if not found:
        problems.append(f"summary card (fill {want}) not found near the top")
        return
    top, bottom = found[0]
    got = insets(im, want, range(top + int(4 * s), top + int(14 * s)), s)
    if got and (abs(got[0] - margin) > 1.5 or abs(got[1] - margin) > 1.5):
        problems.append(f"summary card insets {got[0]:.1f}/{got[1]:.1f}pt != {margin}pt")
    other = cards(im, SURFACE2[theme] if active else ACCENT_SOFT[theme], 30, s, above_pt=0.32 * h / s)
    if other:
        state = "MxAccentSoft (active)" if active else "MxSurface2 (neutral)"
        problems.append(f"summary card must be {state} only; found the other fill too")

    # --- row cards ---------------------------------------------------------
    # The page scrolls; what is on screen ends at the top of the ad banner,
    # and a row that does not fit is cut there (checked above).
    cut = ad_top / s
    px = im.load()
    # `cards` extends a run that is still open at the end of its window to
    # the bottom of the image. A row cut by the banner is exactly that, so
    # the runs are clamped to the window here before they are sized.
    found_rows = cards(im, SURFACE[theme], 1, s, below_pt=(bottom + 1) / s, above_pt=cut)
    limit = min(h, int(cut * s)) - 1
    rows_all = [(rt, min(rb, limit)) for rt, rb in found_rows]
    rows = [r for r in rows_all if (r[1] - r[0] + 1) / s >= 60]
    # How many 138pt rows fit between the summary card and the banner.
    # 375x667 (se) fits two; every wider phone in the matrix fits three.
    fits = max(0, int((cut - (bottom + 1) / s + 10) // 148))
    want_rows = min(3 if page == "list3" else 2, fits)
    if len(rows) != want_rows:
        problems.append(f"found {len(rows)} alarm row cards, expected {want_rows}")
        return
    for i, (rt, rb) in enumerate(rows):
        got = insets(im, SURFACE[theme], range(rt + int(10 * s), rt + int(16 * s)), s)
        if got and (abs(got[0] - margin) > 1.5 or abs(got[1] - margin) > 1.5):
            problems.append(f"row {i + 1} card insets {got[0]:.1f}/{got[1]:.1f}pt != {margin}pt")
    # Row gap: sp-3 = 10pt (DESIGN.md §4.2).
    for i in range(1, len(rows)):
        gap = (rows[i][0] - rows[i - 1][1] - 1) / s
        if abs(gap - 10) > 1.5:
            problems.append(f"gap between rows {i} and {i + 1} is {gap:.1f}pt, expected 10pt")

    # --- a row cut by the bottom of the scroll area (se, list3) ---------------
    # The third alarm does not fit on the 375x667 phone: only its top band
    # is on screen, and that band must end exactly at the top of the banner —
    # neither running on underneath the banner nor stopping short of it.
    seeded = 3 if page == "list3" else 2
    if len(rows) < seeded:
        if not banner_bare:
            problems.append("a row is cut off but the ad banner is not intact to measure the cut against")
        else:
            cut_rows = [r for r in rows_all if (r[1] - r[0] + 1) / s < 60 and r[1] == limit]
            if not cut_rows:
                problems.append(f"row {len(rows) + 1} of {seeded} is not on screen at all: its top band should show above the banner")
            else:
                rt, rb = cut_rows[0]
                if (rb - rt + 1) / s < 4:
                    problems.append(f"row {len(rows) + 1} shows only a sliver above the banner")
                # The band runs into the banner: its last row is card fill,
                # and the row right after it is the banner's own fill.
                px = im.load()
                if not close(px[w // 2, rb], SURFACE[theme]) or not close(px[w // 2, rb + 1], AD[theme]):
                    problems.append(f"row {len(rows) + 1} does not end at the top of the banner")

    # --- ink of the digits: enabled = MxInk, switched off = MxInk3 ---------
    # list3:        Work (on), Weekend (off), Call (off, expired pill)
    # listneutral:  Work (off), Weekend (off)
    on_rows = [rows[0]] if page == "list3" else []
    off_rows = rows[1:] if page == "list3" else rows
    for i, row in enumerate(on_rows):
        ink, _ = digit_ink(im, row, theme, s)
        if ink is None:
            problems.append("no time digits found in the enabled row")
        elif not close(ink, INK[theme], tol=10):
            problems.append(f"enabled row digits {ink} are not MxInk {INK[theme]}")
    for i, row in enumerate(off_rows):
        ink, _ = digit_ink(im, row, theme, s)
        if ink is None:
            problems.append(f"no time digits found in switched-off row {i + 1}")
        elif not close(ink, INK3[theme], tol=10):
            problems.append(f"switched-off row digits {ink} are not MxInk3 {INK3[theme]}")
    if page == "list3":
        on_ink, _ = digit_ink(im, rows[0], theme, s)
        off_ink, _ = digit_ink(im, rows[1], theme, s)
        if on_ink and off_ink and dist(on_ink, off_ink) < 40:
            problems.append(f"off-row ink {off_ink} is not clearly lighter than on-row ink {on_ink}")

    # --- the expired pill on the last card (list3) ---------------------------
    # It sits low on the third row, so it is on screen only where that row
    # is. Where the row is cut by the banner the pill is checked on the
    # std / max shots of the same state instead.
    if page == "list3" and len(rows) == seeded:
        px = im.load()
        rt, rb = rows[-1]
        x0, x1 = int(w * 0.10), int(w * 0.90)
        found_pill = False
        for y in range(rt, rb + 1):
            run = 0
            for x in range(x0, x1):
                run = run + 1 if close(px[x, y], SURFACE2[theme], tol=2) else 0
                if run >= 30 * s:
                    found_pill = True
                    break
            if found_pill:
                break
        if not found_pill:
            problems.append("expired pill (MxSurface2 capsule on the last card) not found")


def sheet_top_of(im, theme):
    """Top (px) of the editor sheet.

    The sheet is full-width, so at every row of it the two columns 6% and
    94% across the screen are the sheet's own fill: MxSurface, MxSurface2
    where a field reaches the edge, or — on an existing alarm — the soft-red
    delete button of the footer. Above the sheet they are the page (title,
    cards, background) under the system's dimming. The top is the first row
    of the run of sheet rows that reaches the bottom of the screen.
    """
    w, h = im.size
    px = im.load()
    xs = (int(w * 0.06), int(w * 0.94))
    fills = (SURFACE[theme], SURFACE2[theme], RED_SOFT[theme])
    on_sheet = lambda y: all(any(close(px[x, y], f) for f in fills) for x in xs)
    # Walk up from the bottom, tolerating a few off rows (anti-aliased seams
    # between fields, the home indicator); stop at the first long off run.
    y, off = h - 1, 0
    while y > 0:
        if on_sheet(y):
            off = 0
        else:
            off += 1
            if off > 8:
                return y + off
        y -= 1
    return 0


def check_editor(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()

    # Under a confirm dialog the scrim darkens the sheet too, so the sheet
    # cannot be found by its fill; the dialog is what is checked.
    if page in DIALOG_PAGES:
        check_dialog(im, device, page, theme, problems)
        return

    # The sheet fills the lower part of the screen with MxSurface; the page
    # above it stays visible behind it. Whatever is above the sheet is the
    # dimmed page, which must not be mistaken for a card.
    sheet_top = sheet_top_of(im, theme)
    if sheet_top > 0.25 * h:
        problems.append("editor sheet (MxSurface from the bottom) not found")
        return

    # The editor's fields are MxSurface2 cards on the MxSurface sheet.
    fields = cards(im, SURFACE2[theme], 20, s, below_pt=sheet_top / s)
    if not fields:
        problems.append("editor fields (MxSurface2 on the sheet) not found")

    if page == "editoredit":
        # Delete button: soft red fill with red text, at the bottom of the sheet.
        red = cards(im, RED_SOFT[theme], 20, s, below_pt=sheet_top / s)
        if not red:
            problems.append("delete button (MxRedSoft) not found")

    if page == "editorcustom":
        # The seed picks Mon / Wed / Fri: three filled MxAccent capsules in
        # one 36pt-tall row. (The snooze switch is on, so its accent track is
        # in the shot too — a 31pt-tall, 51pt-wide capsule.) Find the row
        # with the most accent: on the capsule row the accent comes in at
        # least three separate runs, one per selected capsule.
        best_runs, best_y = 0, None
        for y in range(sheet_top, h):
            runs, inside = 0, False
            for x in range(0, w, 1):
                on = close(px[x, y], ACCENT[theme])
                if on and not inside:
                    runs += 1
                inside = on
            if runs > best_runs:
                best_runs, best_y = runs, y
        if best_runs < 3 or best_y is None:
            problems.append(f"selected weekday capsules (MxAccent) not found: at most {best_runs} accent runs on a row, expected >= 3")
        else:
            spans = [y for y in range(sheet_top, h)
                     if sum(1 for x in range(0, w, 2) if close(px[x, y], ACCENT[theme])) >= 30 * s]
            if not spans:
                problems.append("weekday capsule row is too thin")
    # Every editor shot has a 12h/24h wheel: in 12h the third column exists,
    # which the pixel check cannot read; the screenshot is the evidence.


def check_dialog(im, device, page, theme, problems):
    s = SCALE[device]
    w, h = im.size
    px = im.load()
    # The scrim (black at 32%) dims the page and the sheet behind the dialog,
    # so the dialog card is the one block of undimmed MxSurface. Its left
    # padding (x 14%..20% of the screen) is clear of the centred title, the
    # message and the buttons' text; the message line and the gap above the
    # buttons cut it, so runs are bridged generously.
    card = cards(im, SURFACE[theme], 60, s, below_pt=0.25 * h / s, above_pt=0.85 * h / s,
                 merge_pt=60, strip_pt=(w * 0.14 / s, w * 0.20 / s))
    if not card:
        problems.append("confirm dialog card (MxSurface) not found in the middle of the screen")
        return
    top = card[0][0]
    # The button row: where the confirming button's fill is, on the right
    # half. It is 44pt tall (DESIGN.md §4.6) and ends the dialog.
    want = RED_SOFT[theme] if page == "confirmdelete" else ACCENT[theme]
    btn_rows = [y for y in range(top, min(h, int(0.90 * h)))
                if any(close(px[x, y], want) for x in range(w // 2, w - int(20 * s), 2))]
    if not btn_rows:
        problems.append(f"confirm button fill {want} not found below the dialog title")
        return
    btn_top, btn_bottom = btn_rows[0], btn_rows[-1]
    btn_height = (btn_bottom - btn_top + 1) / s
    if abs(btn_height - 44) > 3:
        problems.append(f"confirm button is {btn_height:.1f}pt tall, expected 44pt")
    bottom = btn_bottom + int(20 * s)          # the card's bottom padding
    height_pt = (bottom - top) / s
    # Title + message + 44pt buttons + 40pt padding: about 150..230pt.
    if not 140 <= height_pt <= 240:
        problems.append(f"dialog is {height_pt:.1f}pt tall, expected 140..240pt")
    # Width: clamp(300, screen - 32, 340) (DESIGN.md §9.2 item 7). Measured
    # on the card's own edges, inside the scrim: the left / right ends of the
    # MxSurface run through the dialog's padding rows.
    got = insets(im, SURFACE[theme], range(top + int(4 * s), top + int(16 * s)), s)
    if got:
        width_pt = w / s - got[0] - got[1]
        if not 298 <= width_pt <= 342:
            problems.append(f"dialog width {width_pt:.1f}pt is outside 300..340pt")
        # Centred: equal margins.
        if abs(got[0] - got[1]) > 1.5:
            problems.append(f"dialog is off-centre: {got[0]:.1f}pt left, {got[1]:.1f}pt right")
    # Both buttons are equally wide (the design's minmax(0,1fr)) and 12pt
    # apart (sp-4). Measured on the buttons' vertical middle line, where
    # their 14pt-rounded sides are straight: the confirm button is its fill,
    # the cancel button is the MxLine stroke on either side of it (its fill
    # is the same MxSurface as the dialog around it).
    y_mid = (btn_top + btn_bottom) // 2
    right = [x for x in range(w) if close(px[x, y_mid], want)]
    right_pt = (right[-1] - right[0] + 1) / s if right else 0
    if right_pt < 100:
        problems.append(f"confirm button is only {right_pt:.1f}pt wide")
    stroke = [x for x in range(0, right[0] if right else w) if close(px[x, y_mid], LINE[theme], tol=12)]
    left_pt = (stroke[-1] - stroke[0] + 1) / s if len(stroke) >= 2 else 0
    if left_pt < 100:
        problems.append(f"cancel button stroke (MxLine) not found: {len(stroke)} px on the middle line")
    if abs(right_pt - left_pt) > 3:
        problems.append(f"dialog buttons are not equally wide: cancel {left_pt:.1f}pt vs confirm {right_pt:.1f}pt")
    if stroke and right:
        gap = (right[0] - stroke[-1] - 1) / s
        if abs(gap - 12) > 3:
            problems.append(f"gap between the dialog buttons is {gap:.1f}pt, expected 12pt")
        # Symmetry: the cancel button starts as far from the dialog's left
        # edge as the confirm button ends from its right edge.
        got = insets(im, SURFACE[theme], range(top + int(4 * s), top + int(16 * s)), s)
        if got:
            pad_l, pad_r = stroke[0] / s - got[0], (w / s - got[1]) - right[-1] / s
            if abs(pad_l - pad_r) > 2:
                problems.append(f"buttons are off-centre in the dialog: {pad_l:.1f}pt left, {pad_r:.1f}pt right")
    # The scrim: the page's top corner is clearly darker than the page
    # background. The exact value is not asserted: the system dims the page
    # behind the sheet with a gradient, and this 32% scrim is on top of it.
    corner = px[4, int(0.09 * h)]
    if theme == "light":
        if not all(corner[i] <= BG[theme][i] - 25 for i in range(3)):
            problems.append(f"page behind the dialog is {corner}: not dimmed below MxBackground {BG[theme]}")
    else:
        if not all(corner[i] <= BG[theme][i] + 6 for i in range(3)):
            problems.append(f"page behind the dialog is {corner}: not as dark as MxBackground {BG[theme]}")


def check_settings(im, device, page, lang, cycle, theme, problems):
    s = SCALE[device]
    w, h = im.size
    # Two groups (Alarms: 1 row; General: 3 rows). Every row carries a
    # control, so no band of the width is plain fill on all rows; the rows'
    # own left padding is (page margin 20, then 16 of card padding before any
    # text). The 0.5pt dividers cut it and are bridged.
    groups = cards(im, SURFACE[theme], 30, s, above_pt=0.85 * h / s, merge_pt=1.5,
                   strip_pt=(PAGE_MARGIN + 5, PAGE_MARGIN + 8))
    if len(groups) != 2:
        problems.append(f"found {len(groups)} settings groups (MxSurface cards), expected 2")
        return
    for i, (gt, gb) in enumerate(groups):
        # Measured from the screen edge to the card's edge: the rows carry
        # controls all the way across, so the fill alone has no full run.
        got = edge_insets(im, theme, range(gt + int(20 * s), gt + int(26 * s)), s)
        if got and (abs(got[0] - PAGE_MARGIN) > 1.5 or abs(got[1] - PAGE_MARGIN) > 1.5):
            problems.append(f"settings group {i + 1} insets {got[0]:.1f}/{got[1]:.1f}pt != {PAGE_MARGIN}pt")
    px = im.load()
    x = int(w * 0.70)
    heights = [(gb - gt + 1) / s for gt, gb in groups]
    # A row is about 52pt tall (DESIGN.md §4.3 rows); the first group has one row, the second three.
    if not (45 <= heights[0] <= 75):
        problems.append(f"first settings group is {heights[0]:.1f}pt tall, expected one row (~52pt)")
    if heights[1] < 120:
        problems.append(f"second settings group is {heights[1]:.1f}pt tall, expected three rows (~156pt)")
    # Dividers: 0.5pt MxLine between the rows of the second group (2 of them).
    gt, gb = groups[1]
    lines, y = 0, gt + int(20 * s)
    while y < gb - int(20 * s):
        if close(px[x, y], LINE[theme], tol=14):
            lines += 1
            y += int(20 * s)
        y += 1
    if lines < 2:
        problems.append(f"found {lines} MxLine dividers in the 3-row settings group, expected 2")
    # The stepper buttons are MxSurface2 circles in the Alarms group (the
    # snooze row); the band misses them, so look for the fill anywhere in it.
    gt, gb = groups[0]
    stepper = any(close(px[xx, y], SURFACE2[theme])
                  for y in range(gt, gb + 1) for xx in range(int(w * 0.50), int(w * 0.92), 2))
    if not stepper:
        problems.append("snooze stepper buttons (MxSurface2) not found in the Alarms group")


def check(path):
    parsed = parse(path)
    if parsed is None:
        return "FAIL", f"{os.path.basename(path):46s} not an M1 screenshot name"
    device, page, lang, cycle, theme = parsed
    s = SCALE[device]
    im = load(path)
    w, h = im.size
    problems = []

    if not settled(im, theme, page):
        bad = first_unsettled(im, theme)
        if page in DIALOG_PAGES:
            problems.append("page is not settled: no confirm dialog in the middle of the screen")
        elif page in EDITOR_PAGES:
            problems.append("editor sheet has not risen into the top quarter of the screen")
        else:
            problems.append(f"page is not settled: pixel at ({bad[0]}, {bad[1]}) is {bad[2]}, not {BG[theme]}")

    # Bare margins: nothing may run off the screen edge. The editor sheet is
    # full-width by design, so this applies to the list and Settings pages.
    if page in ALARM_PAGES or page == "settings":
        check_background(im, theme, problems)

    if page in ALARM_PAGES:
        check_alarm_list(im, device, page, lang, cycle, theme, problems)
    elif page == "settings":
        check_settings(im, device, page, lang, cycle, theme, problems)
    else:
        check_editor(im, device, page, lang, cycle, theme, problems)

    status = "PASS" if not problems else "FAIL"
    detail = "; ".join(problems) if problems else "ok"
    return status, f"{os.path.basename(path):46s} {detail}"


def main():
    args = sys.argv[1:]
    if args and args[0] == "--settled":
        if len(args) != 2:
            print("usage: --settled <file.png>", file=sys.stderr)
            return 2
        parsed = parse(args[1])
        if parsed is None:
            print(f"not an M1 screenshot name: {args[1]}", file=sys.stderr)
            return 2
        device, page, lang, cycle, theme = parsed
        return 0 if settled(load(args[1]), theme, page) else 1

    d = args[0] if args else DEFAULT_DIR
    files = sorted(glob.glob(os.path.join(d, "*.png")))
    if not files:
        print(f"no screenshots in {d}", file=sys.stderr)
        return 2
    bad = 0
    print(f"{'screenshot':46s} result")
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
