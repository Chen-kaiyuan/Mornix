#!/bin/bash
# Capture the M4 screenshot matrix (brief §5).
#
# Output: docs/reports/m4-screenshots/m4-<device>-<page>-<lang>24-<theme>.png
#
#   share-clock     the world clock's share preview sheet — the four default
#                   cities' card, Copy text and Share
#   share-sw30      the stopwatch's share preview sheet at its 30-row cap —
#                   30 laps, so the card is taller than the preview box and
#                   scrolls inside it
#
# Each on the 18 Pro (std), in zh / en × light / dark. `theme` is the colour
# scheme the screen is drawn in AND the app's appearance setting, so the card
# follows the screen here: 2 × 2 × 2 = 8 screenshots.
#
# Plus the two "a dark card on a light screen" shots the brief asks for as
# proof that the card follows the *setting*, not the system (brief §2):
#   share-clock-mismatch     light screen, dark card
#   share-sw30-mismatch      light screen, dark card
# 2 screenshots. 10 in all — not 220.
#
# Every state is reached with the Debug-only launch arguments, so each capture
# is a fresh launch (simctl cannot tap):
#
#   -mxLang zh|en            app language
#   -mxTheme light|dark      the colour scheme the screen is drawn in
#   -mxAppearance light|dark the app's appearance *setting* — what a share
#                            card follows (same as -mxTheme, except -mismatch)
#   -mxTab clock|stopwatch   -mxSeed world-default|stopwatch-thirtyLaps
#   -mxEditor shareCard      open the share preview on launch
#
# Usage (from the repo root):
#   scripts/capture-m4-matrix.sh <derived-data-dir> [out-dir] [filter]
#
#   filter   optional: only pages whose name contains it. A filtered run does
#            not delete the rest of the directory.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [filter]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m4-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"
# The same frozen clock as M1's, M2's and M3's matrices.
NOW="2026-12-19T02:00:00Z"
FILTER="${3:-}"

# code name|UDID. The 18 Pro only (brief appendix): the SE belongs to M5.
DEVICES=(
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

# capture <udid> <out-file> <lang> <launch arguments...>
capture() {
    local udid="$1" out="$2" lang="$3"
    shift 3
    local syslang syslocale
    if [ "$lang" = "zh" ]; then syslang="zh-Hans"; syslocale="zh_CN"; else syslang="en"; syslocale="en_US"; fi
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -mxHourCycle 24 -AppleLanguages "($syslang)" -AppleLocale "$syslocale" "$@" >/dev/null
    # Let the launch fade-in and the sheet's presentation finish. A shot
    # taken mid-transition is retaken.
    local attempt
    for attempt in 1 2 3 4 5; do
        sleep 4
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        if python3 "$REPO/scripts/check-m4-screenshots.py" --settled "$out" >/dev/null 2>&1; then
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
xcodebuild build "${COMMON_BUILD_ARGS[@]}" > "$DERIVED/m4-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m4-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m4-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m4-capture-build.log")"

# --- The matrix -------------------------------------------------------------------
# page|launch arguments (without language, theme and appearance)
PAGES=(
    "share-clock|-mxTab clock -mxSeed world-default -mxEditor shareCard"
    "share-sw30|-mxTab stopwatch -mxSeed stopwatch-thirtyLaps -mxEditor shareCard"
)

mkdir -p "$OUT"
if [ -z "$FILTER" ]; then
    rm -f "$OUT"/m4-*.png
fi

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
    # Install the freshly built app: `xcodebuild build` does not put it on the
    # simulator, and a stale binary would silently capture the old UI.
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "    device $name ($udid)"
    for page in "${PAGES[@]}"; do
        IFS='|' read -r pg args <<< "$page"
        [ -z "$FILTER" ] || [[ "$pg" == *"$FILTER"* ]] || continue
        for lang in zh en; do
            for theme in light dark; do
                out="$OUT/m4-$name-$pg-${lang}24-$theme.png"
                # shellcheck disable=SC2086
                capture "$udid" "$out" "$lang" \
                    -mxLang "$lang" -mxTheme "$theme" -mxAppearance "$theme" $args
            done
        done
    done

    # --- the setting, not the system: a dark card on a light screen -----------
    for page in "${PAGES[@]}"; do
        IFS='|' read -r pg args <<< "$page"
        pg="$pg-mismatch"
        [ -z "$FILTER" ] || [[ "$pg" == *"$FILTER"* ]] || continue
        # shellcheck disable=SC2086
        capture "$udid" "$OUT/m4-$name-$pg-en24-light.png" en \
            -mxLang en -mxTheme light -mxAppearance dark $args
    done

    if [ "$was_booted" = "0" ]; then
        xcrun simctl shutdown "$udid"
    fi
done

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
