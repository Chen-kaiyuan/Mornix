#!/bin/bash
# Capture the M1 screenshot matrix (brief §6.4).
#
# Output: docs/reports/m1-screenshots/m1-<device>-<page>-<lang><cycle>-<theme>.png
#
# Every state is reached with the Debug-only launch arguments added in M1, so
# each capture is a fresh launch (simctl cannot tap):
#
#   -mxLang zh|en           app language           (-mxHourCycle 12|24  hour cycle)
#   -mxTheme light|dark     colour scheme          (-mxTab settings      page)
#   -mxSeed three|neutral   prepared alarms        (-mxNow <ISO-8601>    frozen clock)
#   -mxEditor new|custom|edit|confirmTomorrow|confirmDelete   editor state
#
# "now" is frozen at 2026-12-19T02:00:00Z = Sat 19 Dec, 10:00 in UTC+8, so the
# list shows the summary card as active (Work next rings on Monday) and the
# expired pill on the one-time alarm.
#
# Usage (from the repo root):
#   scripts/capture-m1-matrix.sh <derived-data-dir> [out-dir]
#
# DerivedData must be passed explicitly so nothing lands inside the repo.
# The three simulators are addressed by UDID only (device names are not
# unique on this machine); the simulator named "WorkBuddy iPhone 18 Pro" is
# never touched.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir]" >&2
    exit 2
fi

DERIVED="$1"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m1-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"
# Sat 19 Dec 2026, 10:00 in UTC+8.
NOW="2026-12-19T02:00:00Z"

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
capture() {
    local udid="$1" out="$2"
    shift 2
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN "$@" >/dev/null
    # Let the launch fade-in finish. A shot whose page background is not yet
    # the exact designed colour is a mid-fade frame and is retaken.
    local attempt
    for attempt in 1 2 3 4 5; do
        sleep 4
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        if python3 "$REPO/scripts/check-m1-screenshots.py" --settled "$out" >/dev/null 2>&1; then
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
xcodebuild build "${COMMON_BUILD_ARGS[@]}" > "$DERIVED/m1-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m1-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m1-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m1-capture-build.log")"

# --- The matrix -------------------------------------------------------------------
# One row per screenshot:  device|page|lang|cycle|theme|launch arguments
#
# "std" rows are taken on the standard-width simulator. Rows that must exist at
# every width (brief §6.4: en + 12h on se / std / max) carry "all" instead.
SHOTS=(
    # Alarms page, en + 12h, three widths — the widest text of the matrix.
    "all|list3|en|12|light|-mxTab alarms -mxSeed three"
    "all|list3|en|12|dark|-mxTab alarms -mxSeed three"
    "all|empty|en|12|light|-mxTab alarms -mxSeed empty"
    # Alarms page: zh + 12h (with 上午 / 下午), and the 24h variants.
    "std|list3|zh|12|light|-mxTab alarms -mxSeed three"
    "std|list3|zh|12|dark|-mxTab alarms -mxSeed three"
    "std|list3|zh|24|light|-mxTab alarms -mxSeed three"
    "std|list3|en|24|light|-mxTab alarms -mxSeed three"
    "std|empty|zh|12|light|-mxTab alarms -mxSeed empty"
    "std|empty|zh|24|dark|-mxTab alarms -mxSeed empty"
    # Summary card, neutral state.
    "std|listneutral|en|12|light|-mxTab alarms -mxSeed neutral"
    "std|listneutral|zh|12|dark|-mxTab alarms -mxSeed neutral"
    # Editor: new (12h on se as the brief asks, 24h, zh), custom repeat, edit.
    "se|editornew|en|12|light|-mxTab alarms -mxSeed three -mxEditor new"
    "se|editornew|en|12|dark|-mxTab alarms -mxSeed three -mxEditor new"
    "std|editornew|zh|24|light|-mxTab alarms -mxSeed three -mxEditor new"
    "se|editorcustom|en|12|light|-mxTab alarms -mxSeed three -mxEditor custom"
    "std|editorcustom|zh|24|light|-mxTab alarms -mxSeed three -mxEditor custom"
    "std|editoredit|en|12|light|-mxTab alarms -mxSeed three -mxEditor edit"
    "std|editoredit|zh|24|dark|-mxTab alarms -mxSeed three -mxEditor edit"
    # The two confirm dialogs.
    "se|confirmtomorrow|en|12|light|-mxTab alarms -mxSeed three -mxEditor confirmTomorrow"
    "std|confirmtomorrow|zh|24|light|-mxTab alarms -mxSeed three -mxEditor confirmTomorrow"
    "se|confirmdelete|en|12|light|-mxTab alarms -mxSeed three -mxEditor confirmDelete"
    "std|confirmdelete|zh|24|dark|-mxTab alarms -mxSeed three -mxEditor confirmDelete"
    # Settings page.
    "std|settings|en|12|light|-mxTab settings -mxSeed three"
    "std|settings|en|12|dark|-mxTab settings -mxSeed three"
    "std|settings|zh|12|light|-mxTab settings -mxSeed three"
    "std|settings|zh|24|dark|-mxTab settings -mxSeed three"
)

mkdir -p "$OUT"
rm -f "$OUT"/m1-*.png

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
        capture "$udid" "$OUT/m1-$name-$page-$lang$cycle-$theme.png" \
            -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" $args
    done
    if [ "$was_booted" = "0" ]; then
        xcrun simctl shutdown "$udid"
    fi
done

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
