#!/bin/bash
# Capture the M7b screenshot matrix: the four layout fixes, on their pages.
#
# Output: docs/reports/m7b-screenshots/<prefix>-<device>-<page>-<lang><cycle>-<theme>-<size>.png
#
#   prefix   m6-  the page is one `check-m6-screenshots.py` knows by that
#                  name, so the same checker reads it;
#            m7b- a page or state of this milestone's own
#   device   se (375pt, 2x) | pro (402pt, 3x, the 18 Pro)
#   page     m6-:  share | editor | confirm | clock
#            m7b-: share-sf | confirm-tomorrow | clock-sf | clock-dubai | clock-many
#   lang     zh | en          cycle 12 | 24        theme light | dark
#   size     l | ax1  (`.large`, `.accessibility1`)
#
# What each page shows, and the fix it is evidence for:
#
#   share           the share preview over the three-city card (M6's `share`)
#   share-sf        the share preview over the San Francisco card (the brief
#                   names it: en 12h)
#   editor          the editor in edit mode: the footer's red Delete button
#                   (fix 5 — was 611.0–654.5pt on the SE, into the safe area)
#   confirm         "Delete Alarm?" over the editor (fix 3)
#   confirm-tomorrow "Set for tomorrow?" over the editor (fix 3)
#   clock           the world clock, three cities
#   clock-sf        San Francisco only
#   clock-dubai     Dubai only — the one description that wraps in English
#   clock-many      the twelve-city list, the longest names together
#
# Buenos Aires (the one name that wraps) is added through the picker in a UI
# test, `DynamicTypeUITests.testCaptureBuenosAiresMatrix`; no seed carries
# it, and `simctl` cannot type. That test writes its 16 images to its own
# container; copy them here:
#   cp <runner>/Documents/m7b-buenosaires/*.png docs/reports/m7b-screenshots/
#
# The text size is the *system* setting (`simctl ui <udid> content_size`),
# as in `capture-m6-matrix.sh` — the checker measures the type it produced.
#
# Usage (from the repo root):
#   scripts/capture-m7b-matrix.sh <derived-data-dir> [out-dir] [device-filter]
#
#   device-filter   optional: "se" or "pro" — only that device. The two are
#                   meant to be run one at a time when another build shares
#                   the simulators.
#
# Run it in the background: the full set is over two hundred launches.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [se|pro]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m7b-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"
NOW="2026-12-19T02:00:00Z"
ONLY="${3:-}"
OTHER_SWIFT_FLAGS="${OTHER_SWIFT_FLAGS:--disable-sandbox}"

SE_UDID="2605EAC5-D586-46F7-B730-F7172AA397E5"
PRO_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"

SIZES=(
    "l|large"
    "ax1|accessibility-medium"
)
size_name() {
    local tag="$1"
    for s in "${SIZES[@]}"; do
        IFS='|' read -r t n <<< "$s"
        [ "$t" = "$tag" ] && { echo "$n"; return; }
    done
    echo "unknown size $tag" >&2; exit 2
}

# page|launch arguments (without language, cycle, theme)
PAGES=(
    "share|-mxTab clock -mxSeed world-default -mxEditor shareCard"
    "share-sf|-mxTab clock -mxSeed world-sf -mxEditor shareCard"
    "editor|-mxTab alarms -mxSeed three -mxEditor edit"
    "confirm|-mxTab alarms -mxSeed three -mxEditor confirmDelete"
    "confirm-tomorrow|-mxTab alarms -mxSeed three -mxEditor confirmTomorrow"
    "clock|-mxTab clock -mxSeed world-default"
    "clock-sf|-mxTab clock -mxSeed world-sf"
    "clock-dubai|-mxTab clock -mxSeed world-dubai"
    "clock-many|-mxTab clock -mxSeed world-many"
)

# SE, the full cross: {zh, en} × {12, 24} × {light, dark} × {l, ax1}.
FULL=(
    share share-sf editor confirm confirm-tomorrow clock
)
# SE, the two languages at 12h in light, l and ax1: the pages the brief
# names for their content (Dubai's wrapping description, the long names).
SPOT=(
    clock-dubai clock-many
)
# The 18 Pro: en 12h light at l and ax1 for every page, plus zh 12h light
# for the world clock (the Chinese 12-hour time is the widest time column).
PRO_FULL=(
    share share-sf editor confirm confirm-tomorrow clock clock-sf clock-dubai clock-many
)

TOTAL=0
FAILED=0

# capture <udid> <out-file> <size-tag> <lang> <cycle> <theme> <launch arguments...>
capture() {
    local udid="$1" out="$2" size="$3" lang="$4" cycle="$5" theme="$6"
    shift 6
    local syslang syslocale
    if [ "$lang" = "zh" ]; then syslang="zh-Hans"; syslocale="zh_CN"; else syslang="en"; syslocale="en_US"; fi

    xcrun simctl ui "$udid" content_size "$(size_name "$size")" >/dev/null
    xcrun simctl ui "$udid" appearance "$theme" >/dev/null
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" \
        -AppleLanguages "($syslang)" -AppleLocale "$syslocale" "$@" >/dev/null
    local attempt probe
    probe="$(mktemp -t m7b-probe).png"
    for attempt in 1 2 3 4 5; do
        sleep 2.5
        xcrun simctl io "$udid" screenshot --type=png "$out" >/dev/null 2>&1
        sleep 1.0
        xcrun simctl io "$udid" screenshot --type=png "$probe" >/dev/null 2>&1
        if [ -f "$out" ] && [ -f "$probe" ] && cmp -s "$out" "$probe" \
                && python3 "$REPO/scripts/check-m6-screenshots.py" --settled "$out" >/dev/null 2>&1; then
            rm -f "$probe"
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

prepare() {
    local udid="$1" name="$2"
    if ! xcrun simctl list devices booted | grep -q "$udid"; then
        xcrun simctl boot "$udid"
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "    device $name ($udid)"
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

run_se() {
    [ -z "$ONLY" ] || [ "$ONLY" = "se" ] || return 0
    prepare "$SE_UDID" se
    echo "==> SE: the full cross, {zh, en} × {12, 24} × {light, dark} × {l, ax1}"
    for pg in "${FULL[@]}"; do
        for lang in zh en; do
            for cycle in 12 24; do
                for theme in light dark; do
                    for size in l ax1; do
                        prefix=m6
                        case "$pg" in *-*) prefix=m7b ;; esac
                        out="$OUT/$prefix-se-$pg-${lang}${cycle}-${theme}-$size.png"
                        page_args "$pg"
                        # shellcheck disable=SC2086
                        capture "$SE_UDID" "$out" "$size" "$lang" "$cycle" "$theme" $PAGE_ARGS
                    done
                done
            done
        done
    done
    echo "==> SE: the named pages, {zh, en} × 12h × light × {l, ax1}"
    for pg in "${SPOT[@]}"; do
        for lang in zh en; do
            for size in l ax1; do
                out="$OUT/m7b-se-$pg-${lang}12-light-$size.png"
                page_args "$pg"
                # shellcheck disable=SC2086
                capture "$SE_UDID" "$out" "$size" "$lang" 12 light $PAGE_ARGS
            done
        done
    done
}

run_pro() {
    [ -z "$ONLY" ] || [ "$ONLY" = "pro" ] || return 0
    prepare "$PRO_UDID" pro
    echo "==> 18 Pro: every page, en 12h light × {l, ax1}; the clocks also zh 12h light"
    for pg in "${PRO_FULL[@]}"; do
        prefix=m6
        case "$pg" in *-*) prefix=m7b ;; esac
        for spec in "en light" "zh light"; do
            case "$pg" in clock*) ;; *) [ "$spec" = "en light" ] || continue ;; esac
            read -r lang theme <<< "$spec"
            for size in l ax1; do
                out="$OUT/$prefix-pro-$pg-${lang}12-${theme}-$size.png"
                page_args "$pg"
                # shellcheck disable=SC2086
                capture "$PRO_UDID" "$out" "$size" "$lang" 12 "$theme" $PAGE_ARGS
            done
        done
    done
}

mkdir -p "$OUT"

# Only the device about to be captured is booted, and only its settings are
# read and put back: the two may be run one at a time, each on a simulator
# another build is not using.
DEVICES=("$SE_UDID")
[ "$ONLY" = "pro" ] && DEVICES=("$PRO_UDID")
[ -z "$ONLY" ] && DEVICES=("$SE_UDID" "$PRO_UDID")
for udid in "${DEVICES[@]}"; do
    if ! xcrun simctl list devices booted | grep -q "$udid"; then
        xcrun simctl boot "$udid" >/dev/null 2>&1 || true
        xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    fi
done

SAVED_SIZE_SE="$(xcrun simctl ui "$SE_UDID" content_size 2>/dev/null || echo large)"
SAVED_SIZE_PRO="$(xcrun simctl ui "$PRO_UDID" content_size 2>/dev/null || echo large)"
SAVED_APPEARANCE_SE="$(xcrun simctl ui "$SE_UDID" appearance 2>/dev/null || echo light)"
SAVED_APPEARANCE_PRO="$(xcrun simctl ui "$PRO_UDID" appearance 2>/dev/null || echo light)"

echo "==> building (Debug)"
xcodebuild build \
    -project "$REPO/Mornix.xcodeproj" -scheme Mornix -configuration Debug \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS="$OTHER_SWIFT_FLAGS" \
    -destination "platform=iOS Simulator,id=$SE_UDID" > "$DERIVED/m7b-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m7b-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m7b-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m7b-capture-build.log")"

run_se
run_pro

for udid in "${DEVICES[@]}"; do
    if [ "$udid" = "$SE_UDID" ]; then
        xcrun simctl ui "$udid" content_size "$SAVED_SIZE_SE" >/dev/null
        xcrun simctl ui "$udid" appearance "$SAVED_APPEARANCE_SE" >/dev/null
    else
        xcrun simctl ui "$udid" content_size "$SAVED_SIZE_PRO" >/dev/null
        xcrun simctl ui "$udid" appearance "$SAVED_APPEARANCE_PRO" >/dev/null
    fi
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
done

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
