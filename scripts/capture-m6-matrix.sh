#!/bin/bash
# Capture the M6 screenshot matrix (brief §3): every page at five text sizes.
#
# Output: docs/reports/m6-screenshots/m6-<device>-<page>-<lang><cycle>-<theme>-<size>.png
#
#   device   se (375pt, 2x) | pro (402pt, 3x, the 18 Pro)
#   page     alarms | alarms-empty | editor | clock | city-picker | stopwatch |
#            share | settings
#   lang     zh | en          cycle 12 | 24
#   theme    light | dark
#   size     l | xl | xxl | xxxl | ax1
#            (`.large`, `.extraLarge`, `.xxLarge`, `.xxxLarge`, `.accessibility1`
#            — the brief's five sizes from the default to 1.5×)
#
# Three tiers, as the brief sizes them (the report says which tier each image
# is from):
#
#   Tier 1  the size axis, full: 8 pages × en 12h light × 5 sizes = 40
#   Tier 2  language / cycle / appearance at the two ends: 8 pages × {zh, en}
#           × {12, 24} × {light, dark} × {l, ax1} = 64, less Tier 1's 8 = 56
#   Tier 3  spot: the confirm dialog and the ringing page, at l and ax1
#   Pro     one `.accessibility1` pass per page, en 12h light, on the 18 Pro
#
# The text size is the *system* setting, set with `simctl ui <udid>
# content_size <name>` before each launch — not the launch argument. Measured
# on this SDK (M6 report, §Screenshots): the setting changes what the app
# draws — the Settings title's ink is 31.0 / 33.5 / 36.5 / 41.0 / 48.0pt tall
# at l / xl / xxl / xxxl / ax1 — and `check-m6-screenshots.py` measures that
# height on every image it checks, so a size that did not land cannot pass as
# one that did.
#
# "Scrolled to the very bottom" cannot be reached with `simctl` (it cannot
# swipe); `DynamicTypeUITests.testCaptureScrolledToBottom` takes those eight
# from inside a UI test.
#
# Every state is reached with the Debug-only launch arguments, so each capture
# is a fresh launch:
#
#   -mxTab <tab> -mxSeed <set>      the page and its content
#   -mxEditor <state>               a sheet, opened on launch
#   -mxLang zh|en -mxHourCycle 12|24 -mxTheme light|dark
#
# Usage (from the repo root):
#   scripts/capture-m6-matrix.sh <derived-data-dir> [out-dir] [filter]
#
#   filter   optional: only the page whose name contains it ("settings",
#            "city"), plus "pro" for the 18 Pro pass. A filtered run leaves
#            the rest of the directory alone.
#
# Run it in the background: the full set is over a hundred launches.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [filter]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m6-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="xyz.mornix.app"
# The same frozen clock as the earlier matrices.
NOW="2026-12-19T02:00:00Z"
FILTER="${3:-}"
OTHER_SWIFT_FLAGS="${OTHER_SWIFT_FLAGS:--disable-sandbox}"

# device|UDID. The SE for the three tiers (brief §3: the narrowest width,
# where enlarged text clips first); the 18 Pro for the one ax1 pass.
SE_UDID="2605EAC5-D586-46F7-B730-F7172AA397E5"
PRO_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"

# The five sizes, in order: tag|`simctl ui content_size` name.
SIZES=(
    "l|large"
    "xl|extra-large"
    "xxl|extra-extra-large"
    "xxxl|extra-extra-extra-large"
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
    "alarms|-mxTab alarms -mxSeed alarm-states"
    "alarms-empty|-mxTab alarms -mxSeed empty"
    "editor|-mxTab alarms -mxSeed three -mxEditor edit"
    "clock|-mxTab clock -mxSeed world-default"
    "city-picker|-mxTab clock -mxSeed world-default -mxEditor citySearch:"
    "stopwatch|-mxTab stopwatch -mxSeed stopwatch-paused"
    "share|-mxTab clock -mxSeed world-default -mxEditor shareCard"
    "settings|-mxTab settings"
)

TOTAL=0
FAILED=0

# capture <udid> <out-file> <size-tag> <lang> <cycle> <theme> <launch arguments...>
capture() {
    local udid="$1" out="$2" size="$3" lang="$4" cycle="$5" theme="$6"
    shift 6
    local syslang syslocale
    if [ "$lang" = "zh" ]; then syslang="zh-Hans"; syslocale="zh_CN"; else syslang="en"; syslocale="en_US"; fi

    # The system's text size and appearance, then a fresh launch.
    xcrun simctl ui "$udid" content_size "$(size_name "$size")" >/dev/null
    xcrun simctl ui "$udid" appearance "$theme" >/dev/null
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -mxLang "$lang" -mxHourCycle "$cycle" -mxTheme "$theme" \
        -AppleLanguages "($syslang)" -AppleLocale "$syslocale" "$@" >/dev/null
    # Let the launch fade-in and any sheet presentation finish. The frame is
    # settled when two shots a moment apart are the same image: a transition
    # in progress (the launch fade, a sheet rising, the time wheel spinning
    # to its value) changes the pixels between the two. Checked on the
    # bytes, not on what the page looks like — a light sheet over a dimmed
    # page and a dark page over a banner are both "settled" when they stop
    # changing.
    local attempt probe
    probe="$(mktemp -t m6-probe).png"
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
    # Install the freshly built app: `xcodebuild build` does not put it on the
    # simulator, and a stale binary would silently capture the old UI.
    xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/Mornix.app"
    echo "    device $name ($udid)"
}

page_filter() {
    [ -z "$FILTER" ] || [[ "$1" == *"$FILTER"* ]]
}

mkdir -p "$OUT"
if [ -z "$FILTER" ]; then
    # Not `rm -f "$OUT"/m6-*.png`: a bulk delete is blocked by the policy.
    # The directory is overwritten image by image; stale images are caught by
    # the checker, which fails on a file it does not expect.
    :
fi

for udid in "$SE_UDID" "$PRO_UDID"; do
    if ! xcrun simctl list devices booted | grep -q "$udid"; then
        xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    fi
done

# What the two simulators were set to, to put back at the end. `simctl ui
# <udid> <setting>` with no value prints the current one.
# The appearance is restored as well as the text size, and that is load-bearing:
# a simulator left in dark mode makes `AdBannerTests` read 0.0 ad fill on every
# page — the test resolves its reference colour against the process's traits —
# so the next test run on that simulator failed for a reason that had nothing
# to do with the code under it.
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
    -destination "platform=iOS Simulator,id=$SE_UDID" > "$DERIVED/m6-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m6-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m6-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m6-capture-build.log")"

# --- Tier 1: the size axis, full ------------------------------------------------
echo "==> Tier 1: 8 pages × en 12h light × 5 sizes"
prepare "$SE_UDID" se
for page in "${PAGES[@]}"; do
    IFS='|' read -r pg args <<< "$page"
    page_filter "$pg" || continue
    for s in "${SIZES[@]}"; do
        IFS='|' read -r size _ <<< "$s"
        out="$OUT/m6-se-$pg-en12-light-$size.png"
        # shellcheck disable=SC2086
        capture "$SE_UDID" "$out" "$size" en 12 light $args
    done
done

# --- Tier 2: language / cycle / appearance, at l and ax1 ------------------------
echo "==> Tier 2: 8 pages × {zh, en} × {12, 24} × {light, dark} × {l, ax1}, less Tier 1"
for page in "${PAGES[@]}"; do
    IFS='|' read -r pg args <<< "$page"
    page_filter "$pg" || continue
    for lang in zh en; do
        for cycle in 12 24; do
            for theme in light dark; do
                for size in l ax1; do
                    # Tier 1 already has en 12h light at every size.
                    if [ "$lang$cycle" = "en12" ] && [ "$theme" = "light" ]; then continue; fi
                    out="$OUT/m6-se-$pg-${lang}${cycle}-${theme}-$size.png"
                    # shellcheck disable=SC2086
                    capture "$SE_UDID" "$out" "$size" "$lang" "$cycle" "$theme" $args
                done
            done
        done
    done
done

# --- Tier 3: spot ----------------------------------------------------------------
echo "==> Tier 3: the confirm dialog and the ringing page, at l and ax1"
SPOTS=(
    "confirm|-mxTab alarms -mxSeed three -mxEditor confirmDelete"
    "ringing|-mxTab alarms -mxSeed ring -mxRing"
)
for spot in "${SPOTS[@]}"; do
    IFS='|' read -r pg args <<< "$spot"
    page_filter "$pg" || continue
    for lang in zh en; do
        for theme in light dark; do
            for size in l ax1; do
                out="$OUT/m6-se-$pg-${lang}12-${theme}-$size.png"
                # shellcheck disable=SC2086
                capture "$SE_UDID" "$out" "$size" "$lang" 12 "$theme" $args
            done
        done
    done
done

# --- The 18 Pro: one ax1 pass ----------------------------------------------------
echo "==> 18 Pro: 8 pages, en 12h light, ax1"
if [ -z "$FILTER" ] || [[ "$FILTER" == "pro" ]]; then
    prepare "$PRO_UDID" pro
    for page in "${PAGES[@]}"; do
        IFS='|' read -r pg args <<< "$page"
        out="$OUT/m6-pro-$pg-en12-light-ax1.png"
        # shellcheck disable=SC2086
        capture "$PRO_UDID" "$out" ax1 en 12 light $args
    done
fi

# Leave both simulators as they were found: text size *and* appearance.
xcrun simctl ui "$SE_UDID" content_size "$SAVED_SIZE_SE" >/dev/null
xcrun simctl ui "$PRO_UDID" content_size "$SAVED_SIZE_PRO" >/dev/null
xcrun simctl ui "$SE_UDID" appearance "$SAVED_APPEARANCE_SE" >/dev/null
xcrun simctl ui "$PRO_UDID" appearance "$SAVED_APPEARANCE_PRO" >/dev/null
xcrun simctl terminate "$SE_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl terminate "$PRO_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true

echo "==> captured $TOTAL screenshots ($FAILED unfinished) into $OUT"
[ "$FAILED" -eq 0 ]
