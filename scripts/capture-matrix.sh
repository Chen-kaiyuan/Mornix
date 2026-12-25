#!/bin/bash
# Capture the M0 screenshot matrix (brief §5.5).
#
#   24 screenshots  3 devices x 4 tabs x 2 themes, default build (ads on)
#    4 screenshots  std, light, ads-off build           (-adsoff suffix)
#
# Output: docs/reports/m0-screenshots/m0-<device>-<tab>-<light|dark>[-adsoff].png
#
# Tab and theme are selected with the Debug-only launch arguments -mxTab /
# -mxTheme, so each capture is a fresh launch (no in-app taps to script).
#
# Usage (from the repo root):
#   scripts/capture-matrix.sh <derived-data-dir> [out-dir]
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
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m0-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"

# code name|UDID|logical width in pt
DEVICES=(
    "se|2605EAC5-D586-46F7-B730-F7172AA397E5|375"
    "std|FFD01FF8-2717-4A8B-966B-54A687CC6B2B|402"
    "max|077EA617-C4A9-4C6C-8E13-208173F34A44|440"
)
TABS=(alarms clock stopwatch settings)
THEMES=(light dark)

COMMON_BUILD_ARGS=(
    -project "$REPO/Mornix.xcodeproj"
    -scheme Mornix
    -configuration Debug
    -derivedDataPath "$DERIVED"
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO
    # Nested sandbox-exec is blocked on this machine; without this flag the
    # SwiftUI/@State macros cannot expand. See the M0 report.
    OTHER_SWIFT_FLAGS='-disable-sandbox'
)

STD_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"

build_app() {
    local label="$1"; shift
    echo "==> building ($label)"
    xcodebuild build "${COMMON_BUILD_ARGS[@]}" \
        -destination "platform=iOS Simulator,id=$STD_UDID" "$@" \
        > "$DERIVED/capture-build-$label.log" 2>&1
    echo "    $(grep -E '\*\* BUILD' "$DERIVED/capture-build-$label.log")"
    # Keep this build's app bundle aside so the next build cannot overwrite it.
    rm -rf "$DERIVED/capture-app-$label"
    mkdir -p "$DERIVED/capture-app-$label"
    ditto "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app" \
          "$DERIVED/capture-app-$label/Mornix.app"
}

capture_one() {
    # capture_one <udid> <tab> <theme> <out-file>
    local udid="$1" tab="$2" theme="$3" out="$4"
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    # Language is pinned so titles do not depend on the simulator's setting.
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxTab "$tab" -mxTheme "$theme" -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN \
        >/dev/null
    # Let the launch fade-in finish. 2s was not always enough right after a
    # boot and caught a mid-fade frame (whole image uniformly lighter); a shot
    # whose page background is not already the exact designed colour is retaken.
    local attempt
    for attempt in 1 2 3 4; do
        sleep 4
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        if python3 "$REPO/scripts/check-screenshots.py" --bg-only "$out" >/dev/null 2>&1; then
            return 0
        fi
        echo "    (mid-fade frame on attempt $attempt for $(basename "$out"), retaking)"
    done
    echo "    WARNING: $(basename "$out") still off after $attempt attempts" >&2
    return 1
}

mkdir -p "$OUT"

echo "==> building both variants"
build_app adson
build_app adsoff MX_ADS=0

total=0
for entry in "${DEVICES[@]}"; do
    IFS='|' read -r name udid width <<< "$entry"
    echo "==> device $name ($udid, ${width}pt)"
    was_booted=0
    if xcrun simctl list devices booted | grep -q "$udid"; then
        was_booted=1
    else
        xcrun simctl boot "$udid"
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi

    xcrun simctl install "$udid" "$DERIVED/capture-app-adson/Mornix.app"
    for tab in "${TABS[@]}"; do
        for theme in "${THEMES[@]}"; do
            file="$OUT/m0-$name-$tab-$theme.png"
            capture_one "$udid" "$tab" "$theme" "$file"
            echo "    $(basename "$file")"
            total=$((total + 1))
        done
    done

    if [ "$name" = "std" ]; then
        # Ads-off proof: same device, light, default build swapped for the
        # ads-off build. The placeholder must be gone and must leave no hole.
        xcrun simctl uninstall "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
        xcrun simctl install "$udid" "$DERIVED/capture-app-adsoff/Mornix.app"
        for tab in "${TABS[@]}"; do
            file="$OUT/m0-std-$tab-light-adsoff.png"
            capture_one "$udid" "$tab" light "$file"
            echo "    $(basename "$file")"
            total=$((total + 1))
        done
    fi

    if [ "$was_booted" = "0" ]; then
        xcrun simctl shutdown "$udid"
    fi
done

echo "==> captured $total screenshots into $OUT"
