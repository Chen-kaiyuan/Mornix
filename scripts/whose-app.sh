#!/bin/zsh
# Prints which engineer's build of com.mornix.app is installed on a simulator.
#
# Why: both worktrees share the bundle id com.mornix.app, so whoever installs last
# overwrites the other's app. A UI test run then launches the WRONG app and fails
# in ways that look like regressions. Debug builds keep their code in
# Mornix.debug.dylib (the main binary is a ~40 KB stub), so that is the file to look at.
#
# Fingerprint (read-only, installs nothing, launches nothing):
#   LAYOUT  = nameWraps / sheetBottomReserve / sheetBottomPadding   -> only in m7-layout's tree
#   FOUND   = PrivacyInfo.xcprivacy in the bundle                    -> only in m7-foundation's tree
# "none" in a column means the marker was not found in this build.
#
# Usage: m7b-whose-app.sh <udid> [app-bundle-id]

# Guard: has() below uses the zsh builtin `print`. In another shell print does not
# exist, has() answers "no" for every symbol, and the m7-layout column reads "no"
# whatever build is installed - a wrong "neither" that looks like a clean result.
# So refuse instead. ZSH_VERSION alone is not enough (a non-zsh shell can inherit
# it); the second test asks for the capability itself.
if [ -z "${ZSH_VERSION:-}" ] || [ "$(print -r -- ok 2>/dev/null)" != ok ]; then
  echo "$0: must be run with zsh - it uses the zsh builtin print, and another shell would read every m7-layout marker as 'no'. Try: zsh scripts/whose-app.sh <udid> [app-bundle-id]" >&2
  exit 1
fi

set -u
udid="$1"; bid="${2:-com.mornix.app}"
name=$(xcrun simctl list devices | grep "$udid" | sed -E 's/^ *//; s/ \(.*//')
app=$(xcrun simctl get_app_container "$udid" "$bid" app 2>/dev/null)
if [ -z "$app" ] || [ ! -d "$app" ]; then
  echo "$name ($udid): $bid is not installed"
  exit 2
fi
lib="$app/Mornix.debug.dylib"
[ -f "$lib" ] || { echo "$name: $bid installed but has no Mornix.debug.dylib (a Release build?)"; exit 3; }

# `nm`, not `strings`: the Swift symbol names are mangled into one long token
# (_$s6Mornix11CityRowViewV9nameWraps…) that `strings` splits, so `strings | grep`
# finds nothing even in a build that has the symbol. (It reported "no" on a build
# known to be m7-layout's; that is how this was caught.)
syms=$(nm "$lib" 2>/dev/null)
has() { print -r -- "$syms" | /usr/bin/grep -q "$1" && echo yes || echo no; }
layout=no
for s in nameWraps sheetBottomReserve sheetBottomPadding; do [ "$(has "$s")" = yes ] && { layout=yes; break; }; done
found=absent; [ -f "$app/PrivacyInfo.xcprivacy" ] && found=PRESENT

if [ "$layout" = yes ] && [ "$found" = PRESENT ]; then who="BOTH (a merged tree)"
elif [ "$layout" = yes ]; then who="m7-layout"
elif [ "$found" = PRESENT ]; then who="m7-foundation"
else who="neither (be82863, or an older build)"; fi

echo "$name ($udid): $bid is $who"
echo "    installed (app dir mtime): $(stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$app")"
echo "    dylib built:               $(stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$lib")"
echo "    dylib sha256:              $(shasum -a 256 "$lib" | cut -c1-16)…"
echo "    m7-layout markers:         $layout    (nameWraps / sheetBottomReserve / sheetBottomPadding)"
echo "    m7-foundation marker:      PrivacyInfo.xcprivacy $found"
echo "    container:                 $(basename "$(dirname "$app")")"
