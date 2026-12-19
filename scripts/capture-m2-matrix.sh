#!/bin/bash
# Capture the M2 screenshot matrix (brief §6.3).
#
# Output: docs/reports/m2-screenshots/m2-<device>-<page>-<lang><cycle>-<theme>.png
#
#   ring       the night ringing page: zh / en × light / dark × se / std = 8
#   permission the Settings page's permission row in its three states = 3
#
# Every state is reached with the Debug-only launch arguments, so each capture
# is a fresh launch (simctl cannot tap):
#
#   -mxLang zh|en            app language          (-mxHourCycle 12|24)
#   -mxTheme light|dark      system colour scheme
#   -mxSeed ring             the ringing alarm (07:30 "Wake up", weekdays, snooze)
#   -mxRing                  that alarm is alerting in the isolated Debug system
#   -mxPermission notDetermined|denied|authorized   the permission row's state
#
# The ringing page is always night #1C2842; the system appearance only changes
# the status bar, which is what the light / dark pair is for.
#
# Nothing of M1's matrix is retaken or touched (docs/reports/m1-screenshots).
#
# Usage (from the repo root):
#   scripts/capture-m2-matrix.sh <derived-data-dir> [out-dir]

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m2-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="com.mornix.app"
# Sat 19 Dec 2026, 10:00 in UTC+8 — the same frozen clock as M1's matrix.
NOW="2026-12-19T02:00:00Z"

# code name|UDID
DEVICES=(
    "se|2605EAC5-D586-46F7-B730-F7172AA397E5"
    "std|FFD01FF8-2717-4A8B-966B-54A687CC6B2B"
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
capture() {
    local udid="$1" out="$2"
    shift 2
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN "$@" >/dev/null
    # Let the launch fade-in and the cover's presentation finish. A shot taken
    # mid-transition is retaken.
    local attempt
    for attempt in 1 2 3 4 5; do
        sleep 4
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        if python3 "$REPO/scripts/check-m2-screenshots.py" --settled "$out" >/dev/null 2>&1; then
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
xcodebuild build "${COMMON_BUILD_ARGS[@]}" > "$DERIVED/m2-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m2-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m2-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m2-capture-build.log")"

# --- The matrix -------------------------------------------------------------------
# One row per screenshot:  device|page|lang|cycle|theme|launch arguments
#
# Ringing page: zh and en, light and dark, on the two phone widths the brief
# names (se = the narrowest, std). en uses 12h so "Snooze 9 minutes" is at its
# widest; zh uses 24h.
SHOTS=(
    "se|ring|en|12|light|-mxTab alarms -mxSeed ring -mxRing"
    "se|ring|en|12|dark|-mxTab alarms -mxSeed ring -mxRing"
    "se|ring|zh|24|light|-mxTab alarms -mxSeed ring -mxRing"
    "se|ring|zh|24|dark|-mxTab alarms -mxSeed ring -mxRing"
    "std|ring|en|12|light|-mxTab alarms -mxSeed ring -mxRing"
    "std|ring|en|12|dark|-mxTab alarms -mxSeed ring -mxRing"
    "std|ring|zh|24|light|-mxTab alarms -mxSeed ring -mxRing"
    "std|ring|zh|24|dark|-mxTab alarms -mxSeed ring -mxRing"
    # Settings: the permission row in its three states.
    "std|permission-nd|en|12|light|-mxTab settings -mxSeed three -mxPermission notDetermined"
    "std|permission-denied|en|12|light|-mxTab settings -mxSeed three -mxPermission denied"
    "std|permission-ok|zh|12|light|-mxTab settings -mxSeed three -mxPermission authorized"
)

mkdir -p "$OUT"
rm -f "$OUT"/m2-*.png

echo "==> capturing"
for entry in "${DEVICES[@]}"; do
    IFS='|' read -r name udid <<< "$entry"
    was_booted=0
    if xcrun simctl list devices booted | grep -q "$udid"; then
        was_booted=1
    else
        xcrun simctl boot "$udid"
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "    device $name ($udid)"
    for shot in "${SHOTS[@]}"; do
        IFS='|' read -r devices page lang cycle theme args <<< "$shot"
        if [ "$devices" != "all" ] && [ "$devices" != "$name" ]; then
            continue
        fi
        # shellcheck disable=SC2086
        capture "$udid" "$OUT/m2-$name-$page-$lang$cycle-$theme.png" \
            -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" $args
    done
    if [ "$was_booted" = "0" ]; then
        xcrun simctl shutdown "$udid"
    fi
done

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
