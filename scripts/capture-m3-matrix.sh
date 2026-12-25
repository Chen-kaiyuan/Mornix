#!/bin/bash
# Capture the M3 screenshot matrix (brief §6.3).
#
# Output: docs/reports/m3-screenshots/m3-<device>-<page>-<lang><cycle>-<theme>.png
#
#   world-default   the four default cities
#   world-many      12 cities, with San Francisco, Kolkata, Kathmandu, Kuala Lumpur
#   world-sf        the four defaults with San Francisco added: London,
#                   Beijing, Sydney, San Francisco, New York — San Francisco
#                   is fourth here, so it is on the first screen of the
#                   smallest phone (in world-many it is tenth, scrolled out of
#                   a simctl capture's reach); the "San Francisco × en × 12h ×
#                   narrow phone" check is made on this set
#   world-dubai     the four default cities with Dubai added: London,
#                   Dubai, Beijing, Sydney, New York. In English 12h Dubai's
#                   "United Arab Emirates · Today" description wraps onto a
#                   second line on the 375pt phone — the two en12 shots show
#                   that wrap (se only)
#   sheet-results   the add-city sheet with results ("tok")
#   sheet-empty     the add-city sheet with no match ("zzzz")
#   world-empty     the empty list
#   stopwatch-idle  never started
#   stopwatch-running   1:05:23.45, the hour format
#   stopwatch-paused    03:23.10 with five laps
#
# Each of the nine full states on every device, in zh / en × 12 / 24h ×
# light / dark: 9 × 3 × 2 × 2 × 2 = 216 screenshots; the two world-dubai
# shots (se, en 12h, light and dark); and four alarm-row shots (below):
# 222 in all.
#
# Plus M2's missing alarm-row states (M2 report §4.3), se / std only:
#   alarm-states    one row each: 待重新调度 / 贪睡中 / 已暂停
#
# Every state is reached with the Debug-only launch arguments, so each capture
# is a fresh launch (simctl cannot tap or type):
#
#   -mxLang zh|en            app language          (-mxHourCycle 12|24)
#   -mxTheme light|dark      colour scheme
#   -mxTab clock|stopwatch|alarms
#   -mxSeed world-default|world-many|world-sf|world-dubai|world-empty
#           stopwatch-idle|stopwatch-running|stopwatch-paused|alarm-states
#   -mxEditor citySearch:<text>   open the add-city sheet with <text> typed
#
# Usage (from the repo root):
#   scripts/capture-m3-matrix.sh <derived-data-dir> [out-dir] [filter]
#
#   filter   optional: only pages whose name contains it (e.g. "stopwatch",
#            "sheet") — for a quick partial run. A filtered run does not
#            delete the rest of the directory.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [filter]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m3-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"
# Sat 19 Dec 2026, 10:00 in UTC+8 — the same frozen clock as M1's and M2's.
NOW="2026-12-19T02:00:00Z"
FILTER="${3:-}"

# code name|UDID
DEVICES=(
    "se|2605EAC5-D586-46F7-B730-F7172AA397E5"
    "std|FFD01FF8-2717-4A8B-966B-54A687CC6B2B"
    "max|077EA617-C4A9-4C6C-8E13-208173F34A44"
)
STD_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"

COMMON_BUILD_ARGS=(
    -project "$REPO/Mornix.xcodeproj"
    -scheme Mornix
    -configuration Debug
    -derivedDataPath "$DERIVED"
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO
    -destination "platform=iOS Simulator,id=$STD_UDID"
)

TOTAL=0
FAILED=0

# capture <udid> <out-file> <launch arguments...>
# capture <udid> <out-file> <lang> <launch arguments...>
# `lang` (zh|en) also sets the system language and locale, the way the UI
# tests do: Foundation's own formatting (the world clock's short date)
# follows the system locale, the app's strings follow -mxLang.
capture() {
    local udid="$1" out="$2" lang="$3"
    shift 3
    local syslang syslocale
    if [ "$lang" = "zh" ]; then syslang="zh-Hans"; syslocale="zh_CN"; else syslang="en"; syslocale="en_US"; fi
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -AppleLanguages "($syslang)" -AppleLocale "$syslocale" "$@" >/dev/null
    # Let the launch fade-in finish, and a sheet's presentation too. A shot
    # taken mid-transition is retaken.
    local attempt
    for attempt in 1 2 3 4 5; do
        sleep 4
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        if python3 "$REPO/scripts/check-m3-screenshots.py" --settled "$out" >/dev/null 2>&1; then
            echo "    $(basename "$out")"
            TOTAL=$((TOTAL + 1))
            return 0
        fi
        echo "    (unfinished frame on attempt $attempt for $(basename "$out"), retaking)"
    done
    echo "    WARNING: $(basename "$out") still unfinished after $attempt attempts" >&2
    TOTAL=$((TOTAL + 1))
    FAILED=$((FAILED + 1))
    return 0
}

echo "==> building (Debug)"
xcodebuild build "${COMMON_BUILD_ARGS[@]}" > "$DERIVED/m3-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m3-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m3-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m3-capture-build.log")"

# --- The matrix -------------------------------------------------------------------
# One row per screenshot:  devices|page|seed|launch arguments
#
# language, hour cycle and theme are added by the loop below, so each row is
# 8 screenshots (zh/en × 12/24 × light/dark).
PAGES=(
    "all|world-default|-mxTab clock -mxSeed world-default"
    "all|world-many|-mxTab clock -mxSeed world-many"
    "all|world-sf|-mxTab clock -mxSeed world-sf"
    "all|sheet-results|-mxTab clock -mxSeed world-default -mxEditor citySearch:tok"
    "all|sheet-empty|-mxTab clock -mxSeed world-default -mxEditor citySearch:zzzz"
    "all|world-empty|-mxTab clock -mxSeed world-empty"
    "all|stopwatch-idle|-mxTab stopwatch -mxSeed stopwatch-idle"
    "all|stopwatch-running|-mxTab stopwatch -mxSeed stopwatch-running"
    "all|stopwatch-paused|-mxTab stopwatch -mxSeed stopwatch-paused"
    # M2's missing row states, on the two phone widths the brief names.
    "se,std|alarm-states|-mxTab alarms -mxSeed alarm-states"
    # The wrap: se only, en 12h, both themes (two shots, see below).
    "se|world-dubai|-mxTab clock -mxSeed world-dubai"
)

mkdir -p "$OUT"
if [ -z "$FILTER" ]; then
    rm -f "$OUT"/m3-*.png
fi

echo "==> capturing"
for entry in "${DEVICES[@]}"; do
    IFS='|' read -r name udid <<< "$entry"
    # Does this device have anything to capture under the filter?
    wanted=0
    for page in "${PAGES[@]}"; do
        IFS='|' read -r devices pg _ <<< "$page"
        case "$devices" in
            all) on=1 ;;
            "$name") on=1 ;;
            "se,std") [ "$name" != "max" ] && on=1 || on=0 ;;
            *) on=0 ;;
        esac
        if [ "$on" = "1" ] && { [ -z "$FILTER" ] || [[ "$pg" == *"$FILTER"* ]]; }; then
            wanted=1
        fi
    done
    [ "$wanted" = "1" ] || continue

    was_booted=0
    if xcrun simctl list devices booted | grep -q "$udid"; then
        was_booted=1
    else
        xcrun simctl boot "$udid"
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
    # Install the freshly built app: `xcodebuild build` does not put it on the
    # simulator, and a stale binary would silently capture the old UI.
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "    device $name ($udid)"
    for page in "${PAGES[@]}"; do
        IFS='|' read -r devices pg args <<< "$page"
        on_this_device=0
        if [ "$devices" = "all" ]; then
            on_this_device=1
        elif [ "$devices" = "$name" ]; then
            on_this_device=1
        elif [ "$devices" = "se,std" ] && [ "$name" != "max" ]; then
            on_this_device=1
        fi
        [ "$on_this_device" = "1" ] || continue
        # world-dubai shows the wrapped description, which only the English
        # 12-hour row has on the 375pt phone: en 12h, light and dark.
        if [ "$pg" = "world-dubai" ]; then
            capture "$udid" "$OUT/m3-$name-$pg-en12-light.png" en \
                -mxLang en -mxHourCycle 12 -mxTheme light $args
            capture "$udid" "$OUT/m3-$name-$pg-en12-dark.png" en \
                -mxLang en -mxHourCycle 12 -mxTheme dark $args
            continue
        fi
        # The alarm rows are not part of the 216: one language and theme pair.
        if [ "$pg" = "alarm-states" ]; then
            capture "$udid" "$OUT/m3-$name-$pg-en24-light.png" en \
                -mxLang en -mxHourCycle 24 -mxTheme light $args
            capture "$udid" "$OUT/m3-$name-$pg-zh24-light.png" zh \
                -mxLang zh -mxHourCycle 24 -mxTheme light $args
            continue
        fi
        [ -z "$FILTER" ] || [[ "$pg" == *"$FILTER"* ]] || continue
        for lc in "zh 12" "zh 24" "en 12" "en 24"; do
            read -r lang cycle <<< "$lc"
            for theme in light dark; do
                # shellcheck disable=SC2086
                capture "$udid" "$OUT/m3-$name-$pg-$lang$cycle-$theme.png" "$lang" \
                    -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" $args
            done
        done
    done
    if [ "$was_booted" = "0" ]; then
        xcrun simctl shutdown "$udid"
    fi
done

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
