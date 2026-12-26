# The first Archive (2026-12-27): what went wrong, and the three fixes

Branch `fix/archive-signing-and-widget-name`, based on `main` @ `569221e`. Not a milestone. The user archived
1.0 (1) in Xcode to upload it to App Store Connect; the first attempt failed twice, for reasons the test suite
could not see. This is the record of what was observed, what was changed so that it cannot come back, and the
evidence for each change. The user drove Xcode and sent screenshots; the coordinator read them and worked on the
tree. Nothing here was done in the Xcode GUI by the coordinator.

Every test count below is read with `xcrun xcresulttool get test-results summary` from the bundle named next
to it and cross-checked against the summary lines of the log named next to it. Every DerivedData directory is
fresh for its run; the log header of each run records `DD-before: 0 entries`. Logs and bundles under
`/tmp/m12-coord/archive-fix/` and `/tmp/m12-coord/widget-mut/`.

## 0. What the user saw, in order

Observations only. The explanations are in §1–§3 and are marked as such.

1. **Product → Archive failed.** `Signing for "Mornix" requires a development team`. The Signing & Capabilities
   pane, with its `All | Release` toggle on Release, showed no team.
2. The user picked the team in that pane for Release. **Archive succeeded.** (The Organiser then opened.)
3. **Distribute App → App Store Connect → Upload was refused.** `The app extension has no CFBundleDisplayName`
   — `MornixWidgets.appex/Info.plist does not contain a CFBundleDisplayName`. Build number 1 was not consumed;
   App Store Connect never received the build.
4. After the archive, the issue navigator listed, for GoogleMobileAds 13.13.0 and UserMessagingPlatform 3.1.0,
   that no dSYM was found. It also listed the known `currentOrientationAnchoredAdaptiveBanner` deprecation
   (`AdBannerView.swift:306`, M11) and "Update to recommended settings", which must not be clicked (the project
   file is generator-owned).
5. After the archive, `git status` in the main checkout showed `project.pbxproj`, `InfoPlist.xcstrings` and
   `Localizable.xcstrings` as modified, although nobody had edited them.

## 1. Release had no team

**Observed.** `xcodebuild -showBuildSettings -configuration Release` on `569221e` has no `DEVELOPMENT_TEAM` line
for either target; the Debug one has it. `Config/Debug.xcconfig` is the Debug base configuration and ends with
`#include? "../Mornix.xcodeproj/xcuserdata/Local.xcconfig"`. `Local.xcconfig` is untracked and holds two
settings: `DEVELOPMENT_TEAM` and `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`. Release had no base
configuration at all.

**Why it was built that way (M8 report §2).** `#include?` is all-or-nothing: the same file cannot be included
for its team id alone, so including `Local.xcconfig` from Release would put `-disable-sandbox` into the store
build. That report left open "a SEPARATE local file that contains only DEVELOPMENT_TEAM". This is that file.

**Change.**

- `Config/Release.xcconfig` (new, tracked): the Release base configuration, with one real include,
  `#include? "../Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig"`.
- `Config/Local-Release.xcconfig.example` (new, tracked): the template. One rule, stated in the file: the team
  id and nothing else.
- `Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig` (new, **untracked**, ignored by `.gitignore` line 6):
  the team id. It was checked against two other sources before being trusted — the id in `Local.xcconfig`,
  and the id Xcode wrote into `project.pbxproj` when the user picked the team (step 2 above). All three agree.
- `scripts/gen-project.py`: the project-level base configuration is `Debug.xcconfig` for Debug and
  `Release.xcconfig` for Release; both files are in the required-file check.
- `scripts/check-release-config.py` (new, tracked): the guard. It runs `xcodebuild -showBuildSettings` for a
  configuration and, for both targets, requires a non-empty `DEVELOPMENT_TEAM` and an `OTHER_SWIFT_FLAGS`
  without `-disable-sandbox`. The team id is masked in its output.

**Measured.** `python3 scripts/check-release-config.py` → `OK: Release resolves a team and does not carry the
sandbox flag.` `--debug` prints, for comparison, Debug with the flag and exit 0.

**Mutations.** Each in place, each restored and re-run.

| Mutation | Expected | Observed |
|---|---|---|
| `Release.xcconfig` includes `Local.xcconfig` instead | FAIL, sandbox flag | FAIL `Release resolves OTHER_SWIFT_FLAGS with -disable-sandbox`, exit 1 |
| `Local-Release.xcconfig` removed | FAIL, no team | FAIL `Release has no DEVELOPMENT_TEAM; the archive cannot be signed`, exit 1 |
| Restored | OK | OK, exit 0 |

One of these was first run against an unmutated file: the Python that applied the first mutation asserted an
anchor that the file's shape (no trailing newline) did not contain, raised, and left the file untouched, so the
"OK" that followed was of the control. Caught by the assertion firing; redone with an anchor that matched, and
the rule since is to `cmp` the mutated file against its source before trusting any result.

**Still not done by the coordinator.** `xcodebuild archive` (Release, signed) fails in the sandbox with
`external macro implementation type 'PreviewsMacros.SwiftUIView' could not be found` — Release `-O` runs the
macro plugin as a separate process, which the nested sandbox blocks. Evidence `/tmp/m12-coord/archive-probe.log`,
exit 65. So the Release product was verified with an unsigned device build instead (§2), and the signed archive
remains the user's step.

## 2. The widget extension had no display name

**Observed, from the refused archive itself** (`~/Library/Developer/Xcode/Archives/2026-12-27/Mornix 2026-12-27,
01.26.xcarchive`, read only): `PlugIns/MornixWidgets.appex/Info.plist` has no `CFBundleDisplayName`
(`PlistBuddy` → `Does Not Exist`), and the appex contains 0 `.lproj` directories. The app's own `Info.plist`
and its three `.lproj/InfoPlist.strings` were correct — which is why `LocalizationTests.infoPlist` was green
while the upload failed: it tests the app, never the extension.

**Explanation.** `Mornix/Resources/InfoPlist.xcstrings` (which carries `CFBundleDisplayName` = Mornix / 简醒 /
簡醒) was in the app target's Resources phase only. The widget target had neither the catalog nor an
`INFOPLIST_KEY_CFBundleDisplayName`.

**Change, in `scripts/gen-project.py`.**

- `SHARED_WITH_WIDGET_FILES` gains `Mornix/Resources/InfoPlist.xcstrings`, so the catalog is in the widget
  target's Resources phase too.
- The `MornixWidgets` target gains `INFOPLIST_KEY_CFBundleDisplayName = Mornix`.

Both are needed, and the mutation below shows why: the key alone gives the plist an English name and passes
the upload check, but with no `.lproj` the extension shows `Mornix` on a Chinese device, where the app shows
简醒. The catalog alone is the reverse — the name follows the language, but the plist has no key.

**The extension is named after the app.** This is a choice, not a platform rule. The extension is the alarm's
Live Activity (`ActivityConfiguration`, M2), not a gallery widget, and it has no `configurationDisplayName`;
no string in the app names it separately. Giving it a second user-visible name would invent one. The catalog
already carries the app's name in three languages, so the extension is 简醒 / 簡醒 / Mornix where the app is.
A first draft of the comment claimed the widget gallery groups by display name; that could not be verified
against Apple's documentation and was removed.

**Measured, on the built product.** Unsigned Release device build (§"Release build" below):
`/tmp/dd-release-probe/Build/Products/Release-iphoneos/Mornix.app/PlugIns/MornixWidgets.appex`.

| | Before (refused archive) | After |
|---|---|---|
| `Info.plist` `CFBundleDisplayName` | does not exist | `Mornix` |
| `.lproj` directories | 0 | `en`, `zh-Hans`, `zh-Hant` |
| `en.lproj/InfoPlist.strings` | — | `Mornix` |
| `zh-Hans.lproj/InfoPlist.strings` | — | `简醒` |
| `zh-Hant.lproj/InfoPlist.strings` | — | `簡醒` |

The appex `InfoPlist.strings` also carry `NSAlarmKitUsageDescription`, because the catalog is shared whole.
The extension does not use that key; harmless, not changed.

**Test.** `LocalizationTests.widgetExtensionDisplayName` (new) reads the extension from the built product,
`Bundle.main.bundleURL/PlugIns/MornixWidgets.appex`, and requires: the raw `Info.plist` has
`CFBundleDisplayName == "Mornix"`; each of the three languages ships an `InfoPlist.strings` with a non-empty
`CFBundleDisplayName`; zh-Hans is 简醒 and zh-Hant is 簡醒.

Its first run was red for a reason in the test, not the product: it used
`object(forInfoDictionaryKey:)`, which returns the value localised to the test host's language — on the zh-Hans
simulator that is 简醒, not the plist's `Mornix`. The failure line read
`widget.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String → "简醒"`. The test now reads
`infoDictionary` directly. The comment on that line records the measurement, not a claim about what App Store
Connect reads.

**Mutations.** Isolated sibling checkouts (`git archive HEAD` + the working-tree files overlaid), generator
re-run in each, fresh DerivedData, `-only-testing:MornixTests/LocalizationTests`. The mutated generator was
`cmp`'d against the source before the build (`DIFFERENT`); `InfoPlist.xcstrings in Resources` went from 4
references in the pbxproj to 2.

| Arm | pbxproj | Built appex | `LocalizationTests` |
|---|---|---|---|
| Control (file as delivered) | `f83e2ef1…` = worktree | name `Mornix`, 3 `.lproj` | 32 = 32 passed / 0 failed |
| Experimental (`InfoPlist.xcstrings` dropped from `SHARED_WITH_WIDGET_FILES`) | `5971cd48…` | name `Mornix`, **0** `.lproj` | 32 = 31 passed / **1 failed** |

The one failure is `widgetExtensionDisplayName`, with 4 issues: three `ships no InfoPlist.strings` (one per
language, line 155) and the `#require` of the zh-Hans path (line 161). The other 31 tests were green in both
arms — the new test alone holds this behaviour. The refused archive is the natural control for the other half:
there the plist had no key at all.

## 3. Xcode rewrote both string catalogs

**Observed.** After the archive the two catalogs differed from `HEAD`. Read from the evidence copies
(`/tmp/m12-coord/xcode-rewritten-{InfoPlist,Localizable}.xcstrings`) and from the clean files:

| File | `HEAD` | After Xcode |
|---|---|---|
| `InfoPlist.xcstrings` | 2 keys | 3 keys (+ `CFBundleName`) |
| `Localizable.xcstrings` | 170 keys, 0 stale | 179 keys, 169 marked `extractionState: stale`; added `%@%@%@`, `%@%@%@%@%@`, `0`, `1`, `Alarm`, `Pause`, `Resume`, `Snooze`, `Stop` |

**Explanation.** `SWIFT_EMIT_LOC_STRINGS = YES` on all eight target-configuration pairs lets the build extract
localisable strings into the catalogs. Both catalogs are generator-owned and the app contains no
`String(localized:)` or `NSLocalizedString` (every string is an `mx` key lookup), so nothing built depends on
the extraction; it only dirtied the files.

**Change.** `SWIFT_EMIT_LOC_STRINGS = NO` on every target, with the reason in the generator. Both catalogs were
restored with `git checkout --` (md5 back to `858320c2…` and `8e602b94…`), as were `project.pbxproj` and the
scheme, per AGENT-GUIDE "本机事实".

**Measured.** The Release device build of the fixed tree leaves both catalogs byte-identical (md5 before =
after). The full runs below record the two md5s in each log header and again after both runs
(`after-run.txt`): unchanged.

## 4. The dSYM warnings — not fixed, on purpose

The archive's `dSYMs/` holds `Mornix.app.dSYM` and `MornixWidgets.appex.dSYM` and nothing else. The two Google
frameworks are binary XCFrameworks that ship without dSYMs; there is nothing in this repository to upload for
them. The upload does not depend on it (the refusal in §0 named one reason, the display name). Recorded here and
in AGENT-GUIDE so that the next reader does not chase it.

## 5. Verification of the delivered tree

**Two cold full runs**, serial, SE then 18 Pro, fresh DerivedData for each (`DD-before: 0 entries` in each log
header). Logs `/tmp/m12-coord/archive-fix/full-{se,18pro}.log`, bundles of the same name. Each log header records
the md5 of the test file, the generator, the pbxproj, the three new or changed config and script files, the guide
and both catalogs; `after-run.txt` records them again after both runs — all nine unchanged.

| Device | Read from the bundle | Unit | UI | Result |
|---|---|---|---|---|
| SE | **542 = 539 passed / 1 failed / 2 expected failures / 0 skipped** | 407 passed | 134 passed, 1 failed | `TEST FAILED`, exit 65 |
| 18 Pro | **542 = 541 passed / 0 failed / 1 expected failure / 0 skipped** | 407 passed | 135 passed | `TEST SUCCEEDED`, exit 0 |

`Restarting` 0 and `.ips` 0 in both logs. The new test `widgetExtensionDisplayName` passed on both.

**Where 542 comes from.** The last two-device run before this one (`/tmp/m12-coord/full-se.xcresult`, 12-26
13:54) predates PR #22 and has 540 cases. Diffing the case names of that bundle against today's SE bundle adds
exactly two and removes none: `every listed glyph has a different form in the other script` (PR #22, which was
merged without a two-device run because it changed one test file) and `the widget extension carries
CFBundleDisplayName in every language` (this branch). So the expected figure for this tree is 542 = 540 / 0 /
2 / 0 on the SE and 542 = 541 / 0 / 1 / 0 on 18 Pro, and this is the first two-device run of PR #22 as well.

**The one failure, and why it is not counted against this branch.** SE only:
`ShareUITests.testWorldClockShareOpensThePreviewAndCopyTextShowsTheToast` at `ShareUITests.swift:158`
(`element(app, "mx.toast").label` — `No matches found`). The same test passed on 18 Pro in the same run, and
**10 of 10** when re-run alone on the SE from the full run's build products (`-test-iterations 10`,
`test-without-building`, `/tmp/m12-coord/archive-fix/toast-rerun-se.{log,xcresult}`; `Executed 10 tests, with 0
failures`).

The timeline in the SE log explains the shape, and is an explanation, not a proof of the cause: the copy button
is tapped at t = 12.07 s; the toast lives 2.5 s (`ToastCenter.duration`, `Toast.swift:23`); `waitFor` confirms
`mx.toast` at t = 14.70 s — already 2.6 s after the tap — and the next line's own query retries at 15.03,
16.26 and 17.39 s without finding it. `waitFor` returns the element it confirmed (`ShareUITests.swift:37–40`),
but line 158 issues a fresh query, and the toast was gone by then. This branch does not touch `Toast.swift`,
`ShareUITests.swift`, the share code or the world clock, and `Localizable.xcstrings` has the same md5 before and
after.

**Not fixed here.** It is a timing race in the test, not a product defect, and fixing it is a change to a test
rule that deserves its own rule → test → mutation cycle. It is recorded in AGENT-GUIDE's known-flaky list next to
the `ShareUITests` share-sheet item. The figure to hold this branch to is therefore **542 with at most this one
failure on the SE, and 542 = 541 / 0 / 1 / 0 on 18 Pro**; the SE has not been re-run cold without it.

**Release build, both configurations** (`xcodebuild build -configuration Release -destination
generic/platform=iOS`, unsigned, `OTHER_SWIFT_FLAGS=-disable-sandbox` from the command line so that the nested
sandbox can compile; it is not in the product). Fresh DerivedData each; logs
`/tmp/m12-coord/archive-fix/release-{default,ads-off}.log`.

| Arm | `MX_ADS` | `ENABLE_ADS` | Result | Errors | Warnings | `Mornix` binary |
|---|---|---|---|---|---|---|
| default (nothing passed) | 1 | `-DENABLE_ADS` × 6 | `BUILD SUCCEEDED`, exit 0 | 0 | 2 lines, one distinct: `AdBannerView.swift:306:25` `currentOrientationAnchoredAdaptiveBanner(width:)` is deprecated (known, M11) | 8,107,112 bytes |
| ads off | 0 | 0 | `BUILD SUCCEEDED`, exit 0 | 0 | 0 | 3,660,792 bytes |

Both arms leave the two catalogs and the pbxproj byte-identical (md5 before = after). In the default arm the
appex under `PlugIns/` has `CFBundleDisplayName` = `Mornix`, three `.lproj`, 简醒 / 簡醒 (§2).

**Generator.** Run twice in an isolated copy (`git archive HEAD` + the four changed or new files + the two
local xcconfig files): the two runs produce the same `project.pbxproj`, and it is byte-identical to the one
committed (md5 `f83e2ef1…`). `DEVELOPMENT_TEAM` 0 hits; `SWIFT_EMIT_LOC_STRINGS = NO` × 8.

**Guard.** `check-release-config.py` OK on the delivered tree.

**Not verified.** The signed archive of the fixed tree — the user's step, and the reason this branch exists.
The upload. Anything on a device.

## 6. What the user does next

1. In Xcode, with the `main` checkout after this merges: Product → Archive. The team should already be resolved
   for Release from `Local-Release.xcconfig`; if Signing & Capabilities shows none, the file
   `Mornix.xcodeproj/xcuserdata/Local-Release.xcconfig` is missing — copy `Config/Local-Release.xcconfig.example`
   there and put the team id in it, then run `python3 scripts/check-release-config.py`.
2. Organizer → Distribute App → App Store Connect → Upload. Version and build stay **1.0 (1)**.
3. The dSYM lines for the two Google frameworks are expected (§4). Do not click "Update to recommended
   settings".
4. If Xcode still rewrites `project.pbxproj` on open (it does, AGENT-GUIDE "本机事实"): before any commit,
   `git checkout -- Mornix.xcodeproj/project.pbxproj Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme`.

## 7. Deviations and process notes

- The first two-device full run was launched 34 seconds before the new test existed in the file (SE log header
  01:44:21, test file 01:44:55). It was stopped after 4m24s and is not counted. The runs in §5 are of the final
  tree.
- A draft of this work proposed three separate names for the extension (简醒小组件 / 簡醒小工具 / Mornix
  Widgets). Replaced by the app's own name for the reasons in §2; the user asked for the problems to be fixed
  and did not ask for a second name.
- Three sentences in the first draft of the AGENT-GUIDE entry went beyond the evidence and were rewritten before
  commit: that the dSYM notice came "after a successful upload" (the upload was refused), that the "TestFlight
  Internal Only" option is for team members only (not verified against Apple's text; removed), and that an
  uploaded build serves TestFlight and the store (not verified here; the guide now says it has not been done).
- **The first Release build measured nothing.** The script passed `MX_ADS=` (an empty value) for the
  default arm. `MX_ADS_$(MX_ADS)` then expands to nothing, so `ENABLE_ADS` was undefined and *both* arms were
  built without ads: identical binary sizes, 0 of 400 SDK strings in the on-arm too, and the two known
  deprecation warnings gone. Three "results" that agreed were one bug. Caught because a control and an
  experimental arm with the same number mean the method is wrong, not that there is no effect. The script now
  passes no `MX_ADS` for the default arm (project default 1) and `MX_ADS=0` for the off arm, and the log of each
  arm records the resolved `MX_ADS` and `SWIFT_ACTIVE_COMPILATION_CONDITIONS`. Also corrected while chasing it:
  the SDK-string method from M11 applies to the Debug product (`Mornix.debug.dylib`); in Release the object
  files under `Build/Intermediates.noindex` are the place to look, and the 33 KB `.framework` bundles in the
  app are wrappers, not the SDK.
- The new test's first run was red for a reason in the test (localised value vs. raw plist, §2). Recorded, not
  hidden: a red first run of a new test is the expected outcome of writing a test before running it, and the
  failure line is what showed the localisation behaviour.
