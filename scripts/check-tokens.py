#!/usr/bin/env python3
"""Compare the color sets in Assets.xcassets against DESIGN.md §2 (brief §5.2).

Parses the four tables of DESIGN.md §2 (2.1, 2.2, 2.3, 2.4) and, for every
token that must exist as a color set, compares the light and dark value in
Mornix/Resources/Assets.xcassets/<Asset>.colorset/Contents.json with the
designed value. Tolerance is 1/255 per channel.

Also checks that there is no extra and no missing color set:
  - every color set in the catalog must be one of the 24 tokens or AccentColor
  - every one of the 24 tokens must be present
  - AccentColor must be identical to MxAccent in both appearances

Exit code is non-zero on any mismatch. Prints one table of
token -> expected -> actual -> PASS/FAIL.

Usage:  python3 scripts/check-tokens.py [DESIGN.md] [Assets.xcassets]
"""

import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
DEFAULT_DESIGN = "/Users/chenkaiyuan/WorkBuddy AI/spaces/2026_12_17_16-45-44/DESIGN.md"
DEFAULT_ASSETS = os.path.join(REPO, "Mornix", "Resources", "Assets.xcassets")
TOLERANCE = 1.0 / 255.0

# DESIGN.md §2.3 and §2.4 have no "Asset 名" column. Their CSS-variable column
# is mapped to the asset name here, explicitly, rather than by a rule.
CSS_TO_ASSET = {
    "--mx-night": "MxNight",
    "--mx-night-2": "MxNight2",
    "--mx-night-3": "MxNight3",
    "--mx-night-ink": "MxNightInk",
    "--mx-dawn": "MxDawn",
    "--mx-green": "MxGreen",
    "--mx-green-soft": "MxGreenSoft",
    "--mx-red": "MxRed",
    "--mx-red-soft": "MxRedSoft",
    "--mx-ad": "MxAd",
    "--mx-ad-ink": "MxAdInk",
    "--mx-ad-badge": "MxAdBadge",
    "--mx-tab-bg": "MxTabBg",
}

HEX_RE = re.compile(r"#([0-9A-Fa-f]{6})")
RGBA_RE = re.compile(r"rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d*\.?\d+)\s*\)")


def parse_value(text):
    """'#F7F3EC' or 'rgba(247,243,236,.92)' -> (r, g, b, a) as 0-1 floats."""
    text = text.strip().strip("`")
    m = HEX_RE.fullmatch(text)
    if m:
        r, g, b = (int(m.group(1)[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        return (r, g, b, 1.0)
    m = RGBA_RE.fullmatch(text)
    if m:
        r, g, b = (int(m.group(i)) / 255.0 for i in (1, 2, 3))
        # Alpha is written as a 0-1 float: '.92', '0.92', or '1'.
        a = float(m.group(4))
        return (r, g, b, a)
    raise ValueError(f"unparsable colour value: {text!r}")


def parse_design(path):
    """Return {asset_name: (light_rgba, dark_rgba)} from the §2 tables."""
    lines = open(path, encoding="utf-8").read().split("\n")
    # Locate section 2.
    start = next(i for i, l in enumerate(lines) if l.startswith("## 2. "))
    end = next(i for i, l in enumerate(lines) if i > start and re.match(r"^## \d+\. ", l))
    section = lines[start:end]

    tokens = {}
    in_table = False
    header = None
    for line in section:
        if not line.startswith("|"):
            in_table = False
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if not in_table:
            header = cells
            in_table = True
            continue
        if all(re.fullmatch(r":?-+:?", c) for c in cells):
            continue
        row = dict(zip(header, cells))

        # §2.3 heads its columns 浅色模式/深色模式, §2.4 浅色/深色.
        light_col = next(c for c in header if c.startswith("浅色"))
        dark_col = next(c for c in header if c.startswith("深色"))
        asset_col = next((c for c in header if "Asset" in c), None)
        if asset_col:
            asset = row[asset_col].replace("`", "")
            if asset in ("—", "-"):
                continue                      # no color set for this row
            asset = re.sub(r"（.*?）|\(.*?\)", "", asset).strip()   # 'MxAccent（=AccentColor）' -> 'MxAccent'
            if "同上" in row[light_col]:
                continue
            light, dark = row[light_col], row[dark_col]
        else:
            # §2.3 / §2.4: no asset column; map the CSS variable explicitly.
            css = row["CSS 变量"].replace("`", "")
            light, dark = row[light_col], row[dark_col]
            if " / " in css:                   # one row, two tokens
                (c1, c2), (l1, l2), (d1, d2) = css.split(" / "), light.split(" / "), dark.split(" / ")
                tokens[CSS_TO_ASSET[c1]] = (parse_value(l1), parse_value(d1))
                tokens[CSS_TO_ASSET[c2]] = (parse_value(l2), parse_value(d2))
                continue
            asset = CSS_TO_ASSET[css]
        tokens[asset] = (parse_value(light), parse_value(dark))
    return tokens


def load_colorset(path):
    """Return (universal_rgba_or_None, dark_rgba_or_None) for a color set."""
    data = json.load(open(path, encoding="utf-8"))
    universal = dark = None
    for entry in data["colors"]:
        comp = entry["color"]["components"]
        rgba = tuple(float(comp[k]) for k in ("red", "green", "blue", "alpha"))
        appearances = entry.get("appearances", [])
        is_dark = any(a.get("appearance") == "luminosity" and a.get("value") == "dark" for a in appearances)
        if is_dark:
            dark = rgba
        elif not appearances:
            universal = rgba
    return universal, dark


def fmt(rgba):
    return "rgba(%d,%d,%d,%s)" % (round(rgba[0] * 255), round(rgba[1] * 255), round(rgba[2] * 255),
                                   ("%.3f" % rgba[3]).rstrip("0").rstrip("."))


def within(actual, expected):
    return all(abs(a - e) <= TOLERANCE for a, e in zip(actual, expected))


def main():
    design_path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_DESIGN
    assets = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_ASSETS

    tokens = parse_design(design_path)
    rows, failures = [], []

    # --- the 24 tokens -----------------------------------------------------------
    for asset in sorted(tokens):
        expected_light, expected_dark = tokens[asset]
        path = os.path.join(assets, f"{asset}.colorset", "Contents.json")
        if not os.path.exists(path):
            rows.append((asset, "light", fmt(expected_light), "(missing color set)", "FAIL"))
            rows.append((asset, "dark", fmt(expected_dark), "(missing color set)", "FAIL"))
            failures.append(asset)
            continue
        universal, dark = load_colorset(path)
        # Light = the universal entry. Dark = the dark entry if there is one,
        # otherwise the universal entry (tokens with one value for both modes).
        actual_light = universal
        actual_dark = dark if dark is not None else universal
        for mode, expected, actual in (("light", expected_light, actual_light), ("dark", expected_dark, actual_dark)):
            ok = actual is not None and within(actual, expected)
            rows.append((asset, mode, fmt(expected), fmt(actual) if actual else "(none)", "PASS" if ok else "FAIL"))
            if not ok and asset not in failures:
                failures.append(asset)

    # --- AccentColor == MxAccent ---------------------------------------------------
    accent = os.path.join(assets, "AccentColor.colorset", "Contents.json")
    mx_accent = os.path.join(assets, "MxAccent.colorset", "Contents.json")
    if os.path.exists(accent) and os.path.exists(mx_accent):
        au, ad = load_colorset(accent)
        mu, md = load_colorset(mx_accent)
        for mode, a, m in (("light", au, mu), ("dark", ad, md)):
            ok = within(a, m)
            rows.append(("AccentColor", mode, f"= MxAccent {fmt(m)}", fmt(a), "PASS" if ok else "FAIL"))
            if not ok and "AccentColor" not in failures:
                failures.append("AccentColor")
    else:
        rows.append(("AccentColor", "light", "= MxAccent", "(missing color set)", "FAIL"))
        failures.append("AccentColor")

    # --- no extra, no missing --------------------------------------------------------
    present = sorted(d[:-len(".colorset")] for d in os.listdir(assets) if d.endswith(".colorset"))
    allowed = set(tokens) | {"AccentColor"}
    extra = [p for p in present if p not in allowed]
    missing = [a for a in allowed if a not in present]
    for name in extra:
        rows.append((name, "-", "(not in DESIGN.md §2)", "present", "FAIL"))
        failures.append(name)
    for name in missing:
        rows.append((name, "-", "in DESIGN.md §2", "(missing)", "FAIL"))
        failures.append(name)

    print(f"DESIGN.md: {design_path}")
    print(f"Assets:    {assets}")
    print(f"Tolerance: {TOLERANCE:.6f} per channel (1/255)")
    print()
    print(f"{'token':16s} {'mode':5s} {'expected (DESIGN.md)':28s} {'actual (Assets.xcassets)':28s} result")
    print("-" * 92)
    for asset, mode, expected, actual, result in rows:
        print(f"{asset:16s} {mode:5s} {expected:28s} {actual:28s} {result}")
    print("-" * 92)
    total = len(tokens)
    print(f"{total} tokens x 2 appearances compared, + AccentColor x 2, + "
          f"{len(extra)} extra, {len(missing)} missing; {len(failures)} failing token(s)")
    if failures:
        print("FAIL:", ", ".join(sorted(set(failures))))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
