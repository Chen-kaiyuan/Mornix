#!/bin/zsh
# Prints which engineer's build of xyz.mornix.app is installed on a simulator.
#
# Why: two worktrees can share the bundle id xyz.mornix.app, so whoever
# installs last overwrites the other's app. A UI test run then launches the
# WRONG app and fails in ways that look like regressions. Debug builds keep
# their code in Mornix.debug.dylib (the main binary is a ~40 KB stub), so
# that is the file to look at.
#
# Fingerprint (read-only: installs nothing, launches nothing):
#   LAYOUT  = nameWraps / sheetBottomReserve / sheetBottomPadding   -> only in the m7-layout tree
#   FOUND   = PrivacyInfo.xcprivacy in the bundle                    -> only in the m7-foundation tree
#
# It must never answer from a measurement that failed. If the dylib cannot be
# read, or `nm` returns no symbols at all, the script exits non-zero and says
# why: a silent "neither" is worse than an error (the first version did that
# — run with bash, `print` was not found, and it called m7-layout's own build
# "neither").
#
# Usage: scripts/whose-app.sh <udid> [app-bundle-id]
#   exit 0  answered; 1 nothing to fingerprint; 2 not installed; 3 no debug dylib

set -u
udid="$1"; bid="${2:-xyz.mornix.app}"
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
#
# The symbols go to a file, not through a pipe into `grep -q`: `grep -q` quits
# at its first match and the writer then gets SIGPIPE ("printf: write error:
# Broken pipe" under bash) — noise, and a status the caller may read as failure.
syms="$(mktemp -t whose-app).syms"
trap 'rm -f "$syms"' EXIT
nm "$lib" > "$syms" 2>/dev/null
# A Debug dylib of this app has thousands of symbol lines (`nm` prints one
# per symbol: address, type letter, name); fewer than a thousand is not the
# file this fingerprint was written for.
count=$(wc -l < "$syms" | tr -d ' ')
if [ "$count" -lt 1000 ]; then
  echo "$name: only $count symbols from $lib (nm failed, or not the Debug dylib) — not answering" >&2
  exit 4
fi
has() { /usr/bin/grep -q "$1" "$syms" && echo yes || echo no; }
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
echo "    symbols:                   $count"
echo "    m7-layout markers:         $layout    (nameWraps / sheetBottomReserve / sheetBottomPadding)"
echo "    m7-foundation marker:      PrivacyInfo.xcprivacy $found"
echo "    container:                 $(basename "$(dirname "$app")")"
