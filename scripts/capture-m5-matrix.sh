#!/bin/bash
# Capture the M5 screenshots (brief §2.1): the three ad pages, on the SE
# (375pt), light, English — once from a default build (ads on) and once from
# a build made with MX_ADS=0 (ads off). Six images:
#
#   docs/reports/m5-screenshots/m5-se-<page>-ads-on.png    alarms | clock | stopwatch
#   docs/reports/m5-screenshots/m5-se-<page>-ads-off.png   alarms | clock | stopwatch
#
# `scripts/check-m5-screenshots.py` checks the pixels.
#
# Each configuration is built into its own DerivedData so the two .app
# products exist side by side; `xcodebuild build ... MX_ADS=0` does not put
# the app on the simulator, so each is installed with `xcrun simctl install`
# right before its captures (a stale binary would silently capture the other
# build's UI).
#
# Only the SE simulator is addressed (by UDID): the 18 Pro and 18 Pro Max are
# another agent's during M5, and "WorkBuddy iPhone 18 Pro" is never touched.
#
# Usage (from the repo root):
#   scripts/capture-m5-matrix.sh <derived-data-dir> [out-dir]

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m5-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="com.mornix.app"
# Sat 19 Dec 2026, 10:00 in UTC+8 — the same frozen clock as M1's, M2's and M3's.
NOW="2026-12-19T02:00:00Z"
UDID="2605EAC5-D586-46F7-B730-F7172AA397E5"

# The page content of each shot: the seeds the M2 / M3 matrices use.
PAGES=(
    "alarms|three"
    "clock|world-default"
    "stopwatch|stopwatch-idle"
)

# build <label> <setting...>
build() {
    local label="$1"; shift
    echo "==> building ($label)"
    xcodebuild build \
        -project "$REPO/Mornix.xcodeproj" -scheme Mornix -configuration Debug \
        -derivedDataPath "$DERIVED/$label" \
        -destination "platform=iOS Simulator,id=$UDID" \
        CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
        OTHER_SWIFT_FLAGS='-disable-sandbox' "$@" \
        > "$DERIVED/build-$label.log" 2>&1 || {
            grep -E 'error:' "$DERIVED/build-$label.log" | head -20
            echo "build failed, see $DERIVED/build-$label.log" >&2
            exit 1
        }
    echo "    $(grep -E '\*\* BUILD' "$DERIVED/build-$label.log")"
}

was_booted=0
if xcrun simctl list devices booted | grep -q "$UDID"; then
    was_booted=1
else
    xcrun simctl boot "$UDID"
    xcrun simctl bootstatus "$UDID" >/dev/null 2>&1 || true
fi

mkdir -p "$OUT"
rm -f "$OUT"/m5-*.png

# label|build settings (none = the default, ads on)
CONFIGS=(
    "ads-on|"
    "ads-off|MX_ADS=0"
)

for entry in "${CONFIGS[@]}"; do
    IFS='|' read -r label setting <<< "$entry"
    # shellcheck disable=SC2086
    build "$label" $setting
    # Confirm the product exists before anything reads the captures as
    # evidence of this build.
    APP="$DERIVED/$label/Build/Products/Debug-iphonesimulator/Mornix.app"
    if [ ! -d "$APP" ]; then
        echo "$APP was not produced" >&2
        exit 1
    fi
    echo "    app: $APP ($(stat -f '%z' "$APP/Mornix") bytes)"
    xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl install "$UDID" "$APP"

    echo "    capturing $label"
    for page in "${PAGES[@]}"; do
        IFS='|' read -r tab seed <<< "$page"
        out="$OUT/m5-se-$tab-$label.png"
        xcrun simctl launch "$UDID" "$BUNDLE_ID" \
            -mxTab "$tab" -mxSeed "$seed" -mxNow "$NOW" \
            -mxLang en -mxHourCycle 24 -mxTheme light \
            -AppleLanguages "(en)" -AppleLocale en_US >/dev/null
        # Let the launch fade-in finish; a mid-transition frame is retaken.
        attempt=0
        for attempt in 1 2 3 4 5; do
            sleep 4
            xcrun simctl io "$UDID" screenshot --type=png "$out" >/dev/null 2>&1
            if python3 "$REPO/scripts/check-m5-screenshots.py" --settled "$out" >/dev/null 2>&1; then
                break
            fi
            echo "    (unfinished frame on attempt $attempt for $(basename "$out"), retaking)"
        done
        xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
        echo "    $(basename "$out")"
    done
done

if [ "$was_booted" = "0" ]; then
    xcrun simctl shutdown "$UDID"
fi
echo "==> captured 6 screenshots into $OUT"
