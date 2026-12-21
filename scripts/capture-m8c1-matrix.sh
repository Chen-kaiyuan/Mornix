#!/bin/bash
# Capture the M8-C1 screenshot matrix: Traditional Chinese (zh-Hant, Hong Kong
# wording) on the pages the brief names (§4), plus the two controls the brief
# asks for next to them — the Simplified fixes, and English untouched.
#
# Output: docs/reports/m8-zh-hant-screenshots/m8c1-<device>-<page>-<lang>-<cycle>-<theme>-<size>.png
#
#   device  se (375pt, 2x) | pro (402pt, 3x, the 18 Pro)
#   page    see PAGES below
#   lang    zh-Hant | zh-Hans | en      cycle 12 | 24      theme light | dark
#   size    l (`.large`) — the matrix is taken at the default text size only
#
# Language and cycle are launched the way every earlier matrix launches them:
#   -mxLang <lang> -mxHourCycle <cycle> -AppleLanguages "(<tag>)" -AppleLocale <locale>
# with `zh-Hant` / `(zh-Hant)` / `zh_HK` as the Traditional branch (brief §4).
# `-mxLang zh` still means Simplified (the existing scripts depend on it); this
# script passes `zh` for Simplified and names the file `zh-Hans`.
#
# The two items a launch argument cannot reach are taken by UI tests, which
# copy their images here (run them on each device, then copy from the runner's
# container — `xcrun simctl get_app_container <udid> com.mornix.app.uitests.xctrunner data`):
#   Documents/m8c1-zh/settings-languagemenu-zh-Hant.png   (§4 item 3: the open menu)
#   Documents/m8c1-ring/m8c1-ring-<lang>.png              (§4 item 6: the ringing page)
#
# Usage (from the repo root):
#   scripts/capture-m8c1-matrix.sh <derived-data-dir> [out-dir] [se|pro]
#
# Run it in the background: the set is over fifty launches.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 <derived-data-dir> [out-dir] [se|pro]" >&2
    exit 2
fi

DERIVED="$1"
mkdir -p "$DERIVED"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/docs/reports/m8-zh-hant-screenshots}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE_ID="com.mornix.app"
NOW="2026-12-19T02:00:00Z"
ONLY="${3:-}"
OTHER_SWIFT_FLAGS="${OTHER_SWIFT_FLAGS:--disable-sandbox}"

SE_UDID="2605EAC5-D586-46F7-B730-F7172AA397E5"
PRO_UDID="FFD01FF8-2717-4A8B-966B-54A687CC6B2B"

TOTAL=0
FAILED=0

# page|launch arguments (without language, cycle, theme)
PAGES=(
    "alarms-empty|-mxTab alarms"
    "alarms-one|-mxTab alarms -mxSeed ring"
    "alarms-three|-mxTab alarms -mxSeed three"
    "editor|-mxTab alarms -mxSeed three -mxEditor edit"
    "editor-custom|-mxTab alarms -mxSeed three -mxEditor custom"
    "settings|-mxTab settings"
    "clock|-mxTab clock -mxSeed world-default"
    "clock-add|-mxTab clock -mxSeed world-default -mxEditor citySearch:"
    "stopwatch|-mxTab stopwatch -mxSeed stopwatch-paused"
    "stopwatch-idle|-mxTab stopwatch -mxSeed stopwatch-idle"
)

# lang|-mxLang value|AppleLanguages tag|AppleLocale
LANGS=(
    "zh-Hant|zh-Hant|zh-Hant|zh_HK"
    "zh-Hans|zh|zh-Hans|zh_CN"
    "en|en|en|en_US"
)

lang_field() {
    local lang="$1" field="$2" entry l
    for entry in "${LANGS[@]}"; do
        IFS='|' read -r l _ _ _ <<< "$entry"
        if [ "$l" = "$lang" ]; then
            IFS='|' read -r _ a b c <<< "$entry"
            case "$field" in
                mx) echo "$a" ;;
                tag) echo "$b" ;;
                locale) echo "$c" ;;
            esac
            return 0
        fi
    done
    echo "unknown language $lang" >&2; exit 2
}

# capture <udid> <out-file> <lang> <cycle> <theme> <launch arguments...>
capture() {
    local udid="$1" out="$2" lang="$3" cycle="$4" theme="$5"
    shift 5
    local mxlang tag locale
    mxlang="$(lang_field "$lang" mx)"
    tag="$(lang_field "$lang" tag)"
    locale="$(lang_field "$lang" locale)"

    xcrun simctl ui "$udid" content_size large >/dev/null
    xcrun simctl ui "$udid" appearance "$theme" >/dev/null
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -mxNow "$NOW" -mxLang "$mxlang" -mxHourCycle "$cycle" -mxTheme "$theme" \
        -AppleLanguages "($tag)" -AppleLocale "$locale" "$@" >/dev/null
    local attempt probe
    probe="$(mktemp -t m8c1-probe).png"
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

# shoot <udid> <device> <page> <lang> <cycle> <theme>
shoot() {
    local udid="$1" device="$2" pg="$3" lang="$4" cycle="$5" theme="$6"
    local out="$OUT/m8c1-$device-$pg-${lang}${cycle}-${theme}-l.png"
    page_args "$pg"
    # shellcheck disable=SC2086
    capture "$udid" "$out" "$lang" "$cycle" "$theme" $PAGE_ARGS
}

run_device() {
    local device="$1" udid="$2"
    prepare "$udid" "$device"

    echo "==> $device: §4 items 1, 2, 4, 5 — zh-Hant, 24h, light (the brief's default)"
    # stopwatch: paused (分圈 / 分段 / 總計, 繼續, 重設); stopwatch-idle: not
    # started, the one state that shows 開始.
    for pg in alarms-empty alarms-one editor clock clock-add stopwatch stopwatch-idle; do
        shoot "$udid" "$device" "$pg" zh-Hant 24 light
    done

    echo "==> $device: §4 item 7 — the Simplified fixes, zh-Hans 24h light"
    # editor: 保存 on the Save button. clock-add: the search placeholder 例如：东京.
    # (The two toasts — 闹钟已保存, 已添加城市 — need a tap; the UI test
    #  M8C1ZHTests.testCaptureToasts takes them.)
    for pg in editor clock-add; do
        shoot "$udid" "$device" "$pg" zh-Hans 24 light
    done

    echo "==> $device: §4 item 8 — English untouched, 24h light"
    for pg in alarms-one alarms-empty; do
        shoot "$udid" "$device" "$pg" en 24 light
    done

    echo "==> $device: the neighbours — zh-Hans and en on the same pages, and zh-Hant at 12h and in the dark"
    for pg in alarms-one editor clock clock-add stopwatch settings; do
        shoot "$udid" "$device" "$pg" zh-Hans 24 light
        shoot "$udid" "$device" "$pg" en 24 light
    done
    for pg in alarms-one clock stopwatch; do
        shoot "$udid" "$device" "$pg" zh-Hant 12 light
    done
    for pg in alarms-one clock stopwatch; do
        shoot "$udid" "$device" "$pg" zh-Hant 24 dark
    done
    shoot "$udid" "$device" alarms-three zh-Hant 24 light
    shoot "$udid" "$device" editor-custom zh-Hant 24 light
}

mkdir -p "$OUT"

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
restore() {
    for udid in "${DEVICES[@]}"; do
        if [ "$udid" = "$SE_UDID" ]; then
            xcrun simctl ui "$udid" content_size "$SAVED_SIZE_SE" >/dev/null
            xcrun simctl ui "$udid" appearance "$SAVED_APPEARANCE_SE" >/dev/null
        else
            xcrun simctl ui "$udid" content_size "$SAVED_SIZE_PRO" >/dev/null
            xcrun simctl ui "$udid" appearance "$SAVED_APPEARANCE_PRO" >/dev/null
        fi
    done
}
trap restore EXIT

echo "==> building (Debug)"
xcodebuild build \
    -project "$REPO/Mornix.xcodeproj" -scheme Mornix -configuration Debug \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO \
    OTHER_SWIFT_FLAGS="$OTHER_SWIFT_FLAGS" \
    -destination "platform=iOS Simulator,id=$SE_UDID" > "$DERIVED/m8c1-capture-build.log" 2>&1 || {
    grep -E 'error:' "$DERIVED/m8c1-capture-build.log" | head -20
    echo "build failed, see $DERIVED/m8c1-capture-build.log" >&2
    exit 1
}
echo "    $(grep -E '\*\* BUILD' "$DERIVED/m8c1-capture-build.log")"
echo "    compiler warnings in the build: $(grep -cE 'file:[0-9]+:[0-9]+: warning:|macro expansion .* warning:' "$DERIVED/m8c1-capture-build.log" || true)"

if [ -z "$ONLY" ] || [ "$ONLY" = "se" ]; then run_device se "$SE_UDID"; fi
if [ -z "$ONLY" ] || [ "$ONLY" = "pro" ]; then run_device pro "$PRO_UDID"; fi

echo "==> $TOTAL captured, $FAILED unfinished"
[ "$FAILED" -eq 0 ]
