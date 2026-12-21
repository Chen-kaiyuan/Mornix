#!/bin/bash
# Capture the App Store screenshots (M8 stage A, item 5): only the combinations
# the store page needs, not the full test matrix.
#
# Output: docs/reports/m8-store-shots/<device>-<page>-<lang>-<theme>.png
#
#   device   promax (iPhone 18 Pro Max, 6.9", Dynamic Island)
#            | pro (iPhone 18 Pro, 6.3", Dynamic Island)
#   page     alarms | editor | clock | stopwatch | settings
#   lang     zh | en            theme light | dark
#
# The set, per device:
#   5 pages × {zh 24h, en 12h} × light  = 10   (the store page's main set)
#   5 pages × en 12h × dark              =  5   (one dark pass)
#                                         = 15 screenshots per device, 30 total
#
# SIZES AND THE APP STORE SPEC (AGENT-GUIDE §M8 task 11, revised 2026-12-21)
#
# Apple's 2026 specification requires ONE size tier: "iPhone with Dynamic Island
# (medium display)", accepting 1179×2556 or 1206×2622 portrait. The iPhone 18
# Pro simulator produces exactly 1206×2622, so its `pro-*` set is the REQUIRED
# tier and is what gets uploaded.
#
#   pro-*     1206×2622  iPhone 18 Pro (6.3")   REQUIRED tier
#   promax-*  1320×2868  iPhone 18 Pro Max (6.9") OPTIONAL tier (the large-
#                                                        display slot); if it is
#                                                        not uploaded, ASC scales
#                                                        the required set instead
#
# This machine has no 6.7" / 6.5" simulator and, under the 2026 spec, does not
# need one. Spec:
# https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
#
# NO ALPHA CHANNEL
#
# The spec rejects screenshots with an alpha channel, and `simctl io
# screenshot` writes RGBA. Every image is therefore flattened to RGB by Pillow
# right after it is captured. The captured alpha is always fully opaque (a
# simulator screenshot has no transparent pixels), so this drops the channel
# and changes no pixel value.
#
# PAGES — which prepared state each one shows, and why
#
#   alarms     `-mxSeed three`: three alarms, ONE ENABLED (07:00 "Work",
#              weekdays), so the "Next alarm" summary card is on the page
#              (it is hidden when no alarm is on), plus a switched-off alarm.
#   editor     the editor sheet in edit mode over the three-alarm list.
#   clock      `-mxSeed world-default`: the four default cities.
#   stopwatch  `-mxSeed stopwatch-paused`: PAUSED, with five laps.
#              DEVIATION FROM THE BRIEF, on purpose: the brief asks for
#              "running, with laps". No existing seed gives both —
#              `stopwatch-running` is running with an EMPTY lap list, which
#              renders as a large blank area under the digits and looks broken
#              in a store shot (verified by capturing both). Adding a new seed
#              would be a product-code change, which the brief forbids for
#              screenshots, so the laps win over "running". See the m8a report.
#   settings   the Settings page (it now carries the Privacy Policy row).
#
# Every state is reached with the Debug-only launch arguments, each capture a
# fresh launch; the text size is the *system* setting (`simctl ui <udid>
# content_size`), fixed at `.large` here:
#
#   -mxTab <tab> -mxSeed <set>      the page and its content
#   -mxEditor <state>               a sheet, opened on launch
#   -mxLang zh|en -mxHourCycle 12|24 -mxTheme light|dark
#   -mxNow <ISO-8601>               a frozen "now", so the summary card's time
#                                   is the same in every run
#
# Usage (from the repo root):
#   scripts/capture-store-shots.sh <derived-data-dir> [out-dir] [promax|pro]
#
#   device-filter   optional: only that device. The two are run one at a time
#                   on purpose — each simulator may be used by only one
#                   xcodebuild at once, and the other may be busy. The script
#                   only ever boots the device it is capturing.
#
# The simulators' text size and appearance are read first and put back at the
# end (a simulator left in dark mode breaks `AdBannerTests`, see
# `capture-m6-matrix.sh`).

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [promax|pro]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m8-store-shots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="com.mornix.app"
# The same frozen clock as every earlier matrix (2026-12-19 was a Saturday,
# so the weekdays alarm reads "Mon 7:00").
NOW="2026-12-19T02:00:00Z"
ONLY="${3:-}"
OTHER_SWIFT_FLAGS="${OTHER_SWIFT_FLAGS:--disable-sandbox}"
SIZE="large"

PROMAX_UDID="077EA617-C4A9-4C6C-8E13-208173F34A44"   # iPhone 18 Pro Max, 6.9"
PRO_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"      # iPhone 18 Pro, 6.3"

# page|launch arguments (without language, cycle, theme)
PAGES=(
    "alarms|-mxTab alarms -mxSeed three"
    "editor|-mxTab alarms -mxSeed three -mxEditor edit"
    "clock|-mxTab clock -mxSeed world-default"
    "stopwatch|-mxTab stopwatch -mxSeed stopwatch-paused"
    "settings|-mxTab settings -mxSeed neutral"
)

TOTAL=0
FAILED=0

# capture <udid> <out-file> <lang> <cycle> <theme> <launch arguments...>
capture() {
    local udid="$1" out="$2" lang="$3" cycle="$4" theme="$5"
    shift 5
    local syslang syslocale
    if [ "$lang" = "zh" ]; then syslang="zh-Hans"; syslocale="zh_CN"; else syslang="en"; syslocale="en_US"; fi

    xcrun simctl ui "$udid" content_size "$SIZE" >/dev/null
    xcrun simctl ui "$udid" appearance "$theme" >/dev/null
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" \
        -AppleLanguages "($syslang)" -AppleLocale "$syslocale" "$@" >/dev/null
    # The frame is settled when two shots a moment apart are identical and not
    # one flat colour (a launch frame). Same test as the M6/M7b scripts.
    local attempt probe
    probe="$(mktemp -t m8-probe).png"
    for attempt in 1 2 3 4 5; do
        sleep 2.5
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        sleep 1.0
        xcrun simctl io "$udid" screenshot --type=png "$probe" >/dev/null 2>&1
        if [ -f "$out" ] && [ -f "$probe" ] && cmp -s "$out" "$probe" \
                && python3 "$REPO/scripts/check-m6-screenshots.py" --settled "$out" >/dev/null 2>&1; then
            rm -f "$probe"
            # Drop the alpha channel the store rejects (see the header).
            PYTHONDONTWRITEBYTECODE=1 python3 -c '
import sys
from PIL import Image
path = sys.argv[1]
im = Image.open(path)
if im.mode != "RGB":
    im = im.convert("RGB")
im.save(path, "PNG", optimize=False)
' "$out"
            echo "    $(basename "$out")"
            TOTAL=$((TOTAL + 1))
            return 0
        fi
        echo "    (the frame is still changing on attempt $attempt for $(basename "$out")), retaking"
    done
    rm -f "$probe"
    echo "    WARNING: $(basename "$out") still unfinished after $attempt attempts" >&2
    TOTAL=$((TOTAL + 1))
    FAILED=$((FAILED + 1))
    return 0
}

# Sets PAGE_ARGS to the launch arguments of page $1.
page_args() {
    local pg="$1" p name args
    PAGE_ARGS=""
    for p in "${PAGES[@]}"; do
        IFS='|' read -r name args <<< "$p"
        if [ "$name" = "$pg" ]; then PAGE_ARGS="$args"; return; fi
    done
    echo "unknown page $pg" >&2; exit 2
}

# run_device <udid> <device-tag>
# Light: zh 24h and en 12h. Dark: en 12h, one pass over the five pages.
run_device() {
    local udid="$1" device="$2" pg lang cycle theme
    if ! xcrun simctl list devices booted | grep -q "$udid"; then
        xcrun simctl boot "$udid"
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
    # Install the freshly built app: `xcodebuild build` does not put it on the
    # simulator, and a stale binary would silently capture the old UI.
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "==> $device ($udid): light, zh 24h + en 12h"
    for pg in alarms editor clock stopwatch settings; do
        page_args "$pg"
        for spec in "zh 24" "en 12"; do
            read -r lang cycle <<< "$spec"
            out="$OUT/$device-$pg-$lang-light.png"
            # shellcheck disable=SC2086
            capture "$udid" "$out" "$lang" "$cycle" light $PAGE_ARGS
        done
    done
    echo "==> $device ($udid): dark, en 12h"
    for pg in alarms editor clock stopwatch settings; do
        page_args "$pg"
        out="$OUT/$device-$pg-en-dark.png"
        # shellcheck disable=SC2086
        capture "$udid" "$out" en 12 dark $PAGE_ARGS
    done
}

mkdir -p "$OUT"

case "$ONLY" in
    "")     DEVICES=("$PROMAX_UDID" "$PRO_UDID") ;;
    promax) DEVICES=("$PROMAX_UDID") ;;
    pro)    DEVICES=("$PRO_UDID") ;;
    *)      echo "unknown device filter '$ONLY' (promax | pro)" >&2; exit 2 ;;
esac

# Boot only what is about to be captured, so a simulator another build is
# using is left alone.
for udid in "${DEVICES[@]}"; do
    if ! xcrun simctl list devices booted | grep -q "$udid"; then
        xcrun simctl boot "$udid" >/dev/null 2>&1 || true
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
done

# What the simulators were set to, to put back at the end. Plain scalars, as
# in `capture-m6-matrix.sh`: /bin/bash here is 3.2, which has no
# associative arrays (`declare -A`).
# shellcheck disable=SC2155
saved_size()      { xcrun simctl ui "$1" content_size 2>/dev/null || echo large; }
# shellcheck disable=SC2155
saved_appearance() { xcrun simctl ui "$1" appearance 2>/dev/null || echo light; }
SAVED_SIZE_PROMAX="$(saved_size "$PROMAX_UDID")"
SAVED_SIZE_PRO="$(saved_size "$PRO_UDID")"
SAVED_APPEARANCE_PROMAX="$(saved_appearance "$PROMAX_UDID")"
SAVED_APPEARANCE_PRO="$(saved_appearance "$PRO_UDID")"

echo "==> building (Debug)"
xcodebuild build \
    -project "$REPO/Mornix.xcodeproj" -scheme Mornix -configuration Debug \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS="$OTHER_SWIFT_FLAGS" \
    -destination "platform=iOS Simulator,id=${DEVICES[0]}" > "$DERIVED/m8-store-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m8-store-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m8-store-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m8-store-capture-build.log")"

[ "$ONLY" = "pro" ] || run_device "$PROMAX_UDID" promax
[ "$ONLY" = "promax" ] || run_device "$PRO_UDID" pro

# Leave the simulators as they were found: text size *and* appearance.
restore() {
    # restore <udid> <size> <appearance>
    xcrun simctl ui "$1" content_size "$2" >/dev/null
    xcrun simctl ui "$1" appearance "$3" >/dev/null
    xcrun simctl terminate "$1" "$BUNDLE_ID" >/dev/null 2>&1 || true
}
[ "$ONLY" = "pro" ]    || restore "$PROMAX_UDID" "$SAVED_SIZE_PROMAX" "$SAVED_APPEARANCE_PROMAX"
[ "$ONLY" = "promax" ] || restore "$PRO_UDID" "$SAVED_SIZE_PRO" "$SAVED_APPEARANCE_PRO"

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
