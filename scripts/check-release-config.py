#!/usr/bin/env python3
"""Guard the Release configuration: signed, and without the sandbox flag.

Release is what Archive builds and what goes to the App Store. Two things must
hold, and both are easy to break by editing an xcconfig without thinking:

  1. Release must resolve a DEVELOPMENT_TEAM. Without one the archive fails to
     sign ("Signing for "Mornix" requires a development team").
  2. Release must NOT resolve `OTHER_SWIFT_FLAGS` to anything containing
     `-disable-sandbox`. That flag lets the Swift compiler host external macro
     expansion outside the sandbox on this machine; it belongs to Debug builds
     only and must not reach a store build. It reaches Release the moment
     someone includes the Debug local file (Local.xcconfig) from Release.

The script does not read the xcconfig files and reason about them: it asks
xcodebuild what the Release configuration of the app and widget targets
actually resolves to, and asserts on that. Measurement, not inference.

    python3 scripts/check-release-config.py            # both targets, Release
    python3 scripts/check-release-config.py --debug    # also show Debug for comparison

Exit status 0 = both hold. Anything else prints what was found and exits 1.
The team id is never printed in full.
"""

import argparse
import os
import re
import subprocess
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT = os.path.join(REPO_ROOT, "Mornix.xcodeproj")
SCHEME = "Mornix"
SANDBOX_FLAG = "-disable-sandbox"
# The two targets that get signed and shipped. Tests are not archived.
TARGETS = ("Mornix", "MornixWidgets")


def resolved_settings(configuration):
    """Return {target: {setting: value}} for one configuration of the app scheme.

    `xcodebuild -showBuildSettings` prints one block per target; a block starts
    with "Build settings for action <action> and target <name>:" (Xcode 27).
    A setting the configuration does not define has no line at all, which is
    how "absent" is told apart from "set to empty".
    """
    cmd = ["xcodebuild", "-project", PROJECT, "-scheme", SCHEME,
           "-configuration", configuration, "-sdk", "iphoneos",
           "-showBuildSettings"]
    proc = subprocess.run(cmd, cwd=REPO_ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout[-4000:] + proc.stderr[-4000:])
        raise SystemExit(f"xcodebuild -showBuildSettings failed (exit {proc.returncode})")
    settings, current = {}, None
    # Xcode 27: "Build settings for action build and target Mornix:". Match on
    # "and target <name>:" so it does not depend on the action word.
    header = re.compile(r"Build settings for action \S+ and target (\S+):")
    for line in proc.stdout.splitlines():
        m = header.match(line.strip())
        if m:
            current = m.group(1)
            settings[current] = {}
            continue
        if current and " = " in line and line.startswith("    "):
            name, _, value = line.strip().partition(" = ")
            settings[current][name] = value
    missing = [t for t in TARGETS if t not in settings]
    if missing:
        raise SystemExit(f"no settings block for target(s) {missing}; saw {sorted(settings)}")
    return {t: settings[t] for t in TARGETS}


def mask(team):
    """Show enough of a team id to tell set from unset, never the whole id."""
    return "<unset>" if not team else f"<set, {len(team)} chars>"


def check(configuration):
    settings = resolved_settings(configuration)
    problems = []
    print(f"{configuration} configuration, targets {', '.join(TARGETS)}:")
    for target in TARGETS:
        team = settings[target].get("DEVELOPMENT_TEAM", "")
        flags = settings[target].get("OTHER_SWIFT_FLAGS", "")
        has_flag = SANDBOX_FLAG in flags
        print(f"  {target:15s} DEVELOPMENT_TEAM = {mask(team)}   "
              f"OTHER_SWIFT_FLAGS = {flags!r}   sandbox flag: {'YES' if has_flag else 'no'}")
        if not team:
            problems.append(f"{target}: Release has no DEVELOPMENT_TEAM; the archive cannot be signed. "
                            "Put the team id in Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig "
                            "(template: Config/Local-Release.xcconfig.example).")
        if has_flag:
            problems.append(f"{target}: Release resolves OTHER_SWIFT_FLAGS with {SANDBOX_FLAG}; "
                            "that must stay out of the store build. Check that Config/Release.xcconfig "
                            "includes Local-Release.xcconfig and not Local.xcconfig.")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--debug", action="store_true",
                        help="also print what Debug resolves to, for comparison (Debug is not checked)")
    args = parser.parse_args()
    if args.debug:
        check("Debug")
        print()
    problems = check("Release")
    if problems:
        print("\nFAIL")
        for p in problems:
            print("  - " + p)
        return 1
    print("\nOK: Release resolves a team and does not carry the sandbox flag.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
