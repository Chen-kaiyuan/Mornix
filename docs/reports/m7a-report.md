# M7a report — Foundation: blocked-toggle toast UI tests, privacy manifest, Dubai separator

> Branch `feat/m7-foundation` from `main` (`be82863`). Written by the implementation agent (`m7-foundation`).
> **Status: done.** Both devices have been run on the final tree, and this file is part of the commit that carries the three changes — `1ed41d2`, see "The commit" at the end of the acceptance table; nothing is pushed, no PR. Two follow-up commits made after the review add a script and its generator registration and touch no source file ("Follow-up commits" at the end). Every number below was read off a log produced from the **final tree** — the tree that commit contains. The SE run is mine; **the 18 Pro run was made by the coordinator** from this worktree (why: "Test environment"), and its lines are transcribed from his log with their line numbers.
> Devices: SE `2605EAC5-D586-46F7-B730-F7172AA397E5` (375pt, 2×); 18 Pro `FFD01FF8-2717-4A8B-966B-54A687CC6B2B` (402pt, 3×).
> **Read "Test environment" before trusting any run on this machine today**: two engineers were sharing these two
> simulators, and their builds overwrite each other's app under test.

## 0. Summary

| Item | Result | Evidence |
|---|---|---|
| 1. Three "cannot enable" toasts have UI-level assertions | **Done** — `BlockedToggleUITests` 4/4 on the SE and 4/4 on the 18 Pro (coordinator's run), each reason asserted in **en and zh**: switch stays `"0"`, `mx.toast` appears, its `label` equals that reason's text | §Change 1 |
| 2. `PrivacyInfo.xcprivacy` | **Done** — Tracking `false`, domains `[]`, collected data types `[]`, one accessed-API entry (`UserDefaults`, `CA92.1`); in the bundle, `plutil -lint` OK | §Change 2 |
| 3. Dubai description no longer breaks before "·" | **Done** — `country\u{00A0}· day`; second line now reads `Emirates · Today`; 2 new unit tests | §Change 3 |
| Unit tests | SE **257 / 257 in 24 suites** (my run); 18 Pro **257 / 257 in 24 suites** (coordinator's run). Both cold, both on the final tree | §Builds and tests |
| UI tests | SE **77 / 77** (my run); 18 Pro **77 / 77** (coordinator's run). Same runs as above | §Builds and tests |
| Warnings | Source warnings **0 / 0** on both (file:line and macro-expansion patterns). The 18 Pro log also contains **one tool-chain notice** with the word `warning:` (`appintentsmetadataprocessor`, line 1672) — not from a source file; said here, not hidden and not counted as a source warning | §Builds and tests |
| Restarts | **0** on the SE and **0** on the 18 Pro | §Builds and tests |
| Generator | `gen-project.py` run 3× → `project.pbxproj` byte-identical (`d16faa5e…`); +8 lines / −0 against `be82863` — that is the state in `1ed41d2`. A later run on the tree with `scripts/whose-app.sh` adds 4 more lines, in a commit of its own | §Change 2, §Follow-up |

**The one thing to know — whose run is whose.** The final tree has now been run on both devices: **SE 257 / 257 unit, 77 / 77 UI**
(my run, 18:08) and **18 Pro 257 / 257 unit, 77 / 77 UI** (**the coordinator's run**, 20:49–21:16, from this worktree). Both cold,
0 source warnings, 0 restarts, 0 failures. The 18 Pro lines below are transcribed from his log with their line numbers; I grepped
that log myself and they match. Why that run is his and not mine is next.

A full suite was started **nine** times today. **Two count**: the SE (18:08) and the 18 Pro (20:49, the coordinator's). Seven do not,
and each is explained by evidence in "Test environment" rather than called flaky: three SE runs cut short or voided while the other
engineer was on the same simulator; three 18 Pro runs overtaken by his run, stopped by me, or killed under my session 34 s after
starting; and one 18 Pro run that passed on the tree before the `@MainActor` fix. No test was changed to make it pass.

**The 18 Pro run on the final tree is not mine.** Two of my own runs in a row were killed under my session 34 s and 48 s after
starting (the second after its unit tests had already passed), so the coordinator ran the suite himself from this worktree. Its
numbers are copied below as his, with his evidence.

> **Correction made to this file on 2026-12-20 at 19:40.** An earlier version of the Summary table carried 18 Pro
> numbers ("257 / 257", "77 / 77", "on both") and an acceptance row saying the commit was done. Neither was true: no
> 18 Pro run on the final tree existed, and HEAD was still `be82863`. They were typed ahead of the run — placeholders in
> all but name — and should never have been written as results. They were removed. **How it ended (21:20):** the 18 Pro numbers
> above are filled from `/tmp/m7a-18pro-final3-lead.log` — the coordinator's run, made after two of my own were killed — and not
> from the earlier log this note first named. The rule kept since: no cell holds a number before the line that proves it exists.

---

## Acceptance

One row per item of the brief.

| # | Acceptance | Result | Evidence |
|---|---|---|---|
| 1 | 三种不能开启的 toast 各至少一条 UI 测试：开关仍为 `"0"`、`mx.toast` 出现、`label` 等于正确文案；中英各跑一遍 | **Pass** | `BlockedToggleUITests`: `testSwitchingOnAnExpiredOneTimeAlarm…`, `…AlreadyRang…`, `…CustomRepeatWithNoWeekday…` — each loops `en`, `zh` on its own launch and asserts all three things; plus `testTheThreeReasonsAreToldApartOnOneLaunch` (en). 4/4 on the SE in my final run and 4/4 on the 18 Pro in the coordinator's (log lines 5281, 5379, 5486, 5534). Seed `-mxSeed blocked` added (the brief allows a new seed when none fits). |
| 2 | 新增 `PrivacyInfo.xcprivacy` 并进入 App target 资源；内容逐条核实 | **Pass** | In `Mornix.app/PrivacyInfo.xcprivacy` of the built product, byte-identical to the source, `plutil -lint` OK. Every category checked against the source and against Apple's list — §Change 2. **`ContinuousClock` is not a required-reason API** per Apple's own list. |
| 3 | 迪拜描述行第二行不以「·」开头；M3 §4.1 的 NBSP 修法；单元测试钉住 | **Pass** | `m7a-se-world-dubai-en12-light.png`: line 1 `United Arab`, line 2 `Emirates · Today`. `WorldClockTests.separatorIsBoundToTheCountry` + `descriptionShapeIsUniform` (40 cities × 2 languages). |
| 4 | 全量测试，SE 与 18 Pro 各一遍，空 DerivedData | **Pass** | SE: my run, §Builds and tests, `ls -la` shown empty. 18 Pro: **the coordinator's run** from this worktree, fresh DerivedData `/tmp/m7a-lead-dd-18pro-final3` listed `total 0` before the run, **257 / 257 + 77 / 77**, `** TEST SUCCEEDED **` (log line 11062). |
| 5 | 警告 0 | **Pass on both** | Source warnings 0 / 0 on the SE (my run) and 0 / 0 on the 18 Pro (coordinator's run). The 18 Pro log has one tool-chain notice containing `warning:` (`appintentsmetadataprocessor`, line 1672) — no source file, not a source warning; the SE log has the same notice. The first 18 Pro run (17:40) had **2** source warnings — both mine (`WorldClockTests.swift:307,331`, `@MainActor` isolation); fixed in the test before the final SE run. |
| 6 | 本地提交、不 push、不开 PR | **Done** | `1ed41d2` on `feat/m7-foundation`, parent `be82863`, exactly nine paths (listed under "The commit"); two later commits carry a script and generator output only ("Follow-up commits"). Nothing pushed, no PR. |
| 7 | `docs/reports/m7a-report.md` | **Pass** | This file. |

**The commit** — the one that carries the three changes and was reviewed: `1ed41d2049768b61df366eff120363da3f3644b3`. At the time it was
made it was the only commit on `feat/m7-foundation` whose parent is `be82863`, and `git show --stat 1ed41d2` gives exactly these
nine paths and no others. Further commits were added after the review, none touching a source file — they are listed in
"Follow-up commits" at the end of this report; `be82863..feat/m7-foundation` is therefore no longer one line:

```
Mornix.xcodeproj/project.pbxproj                      generator output: +8 / −0 (PrivacyInfo.xcprivacy, BlockedToggleUITests.swift)
Mornix/App/MornixApp.swift                             the `-mxSeed blocked` seed, inside `#if DEBUG`
Mornix/Features/WorldClock/CityRowView.swift           description: `country\u{00A0}· day`
Mornix/Resources/PrivacyInfo.xcprivacy                 new
MornixTests/WorldClockTests.swift                      +2 unit tests, `measure()` through the helper
MornixUITests/WorldClockUITests.swift                  2 cityMeta assertions expect `\u{00A0}`
MornixUITests/BlockedToggleUITests.swift               new, 4 UI tests
docs/reports/m7a-report.md                             this file
docs/reports/m7a-screenshots/m7a-se-world-dubai-en12-light.png
```

`AGENT-GUIDE.md`, `DESIGN.md`, `Localizable.xcstrings` and `gen-project.py` are not in it: none was changed.
`docs/reports/m7a-report.md` in that commit is an earlier version of this file; its later edits are in the follow-up commits.
---

## Change 1 — UI assertions for the three "cannot enable" toasts

**What was missing.** M1 report §5 item 1: no UI test switches on an expired, a rang, or a weekday-less custom alarm
and asserts the toast. `AlarmFlowUITests.swift:102` waits for `mx.toast` after a *normal* switch-off.

**What was added.**

- `MornixUITests/BlockedToggleUITests.swift` (new, 4 tests). A shared helper `assertBlocked(app:row:reason:expected:)`
  taps one row's switch and asserts, in order: the switch still reads `"0"`; `mx.toast` exists (waited ≤ 2 s, inside
  the 2.5 s `ToastCenter.duration`); `toast.label == expected`; and the switch is **still** `"0"` after the toast has
  gone, so nothing was switched on behind it.
- Three tests, one per reason, each looping `["en", "zh"]` on its own launch (`-mxLang` + `-AppleLanguages`/`-AppleLocale`,
  the existing hooks). The expected strings are the exact values of `toast.cannotEnable.{expired,rang,noTime}` in
  `Localizable.xcstrings`.
- A fourth test taps all three on one launch and asserts each toast is its own row's — `ToastCenter.show` replaces the
  toast on screen, so it waits for the text to change.

**How the state is reached.** No existing seed had a rang alarm or a weekday-less custom one, so a seed was added,
following the existing naming and fixed-UUID pattern: `-mxSeed blocked` (`DebugSeeds.blocked`, `MornixApp.swift:529`),
three switched-off alarms in time order so a test addresses a row by index:

| Row | Time | Label | State | Why it is that reason |
|---|---|---|---|---|
| 0 | 06:30 | Rang | `.once`, `targetDate` **tomorrow**, `rangAt` = now − 24 h | `nextOccurrence` returns `nil` for a rang one-time alarm even when its nominal time is ahead (`NextOccurrenceCalculator.swift:24`); `blockedReason` then returns `.rang` **not** `.expired` — so this row is the proof of that precedence |
| 1 | 08:45 | Expired | `.once`, `targetDate` = today − 2, never rang | nominal time passed → `.expired` |
| 2 | 20:15 | No repeat | `.custom`, `weekdays: []` | no weekday matches → `.noRingTime` |

Each test first asserts the three labels in order, so the index it taps is the row it means. The launch-argument
comment above `rootContent` (`MornixApp.swift:69`) lists the new seed.

**Not changed:** `AlarmStore.blockedReason`, `AlarmRowView`, `Toast.swift`. Product code for this change is the Debug-only
seed alone.

**The seed is not in Release — shown from the source and from the binary.**

*Source.* `grep -n "blocked" Mornix/App/MornixApp.swift` gives four lines:

```
69:    ///                                            or, for M7, blocked (three alarms
462:        case "blocked": blocked(now: now, calendar: calendar)
516:    /// `-mxSeed blocked`: three switched-off alarms, one per reason the app
529:    static func blocked(now: Date, calendar: Calendar) -> [AlarmRecord] {
```

The three that are code — the `case`, the doc comment and the function — sit inside one `#if DEBUG` that opens at
**line 250** and closes at **line 655**, with no `#else` in between; `enum DebugLaunchOptions` (252) and `enum DebugSeeds`
(451) are both inside it, as every existing seed already was. **Line 69 is the exception and is said to be one:** it is the
launch-argument doc comment above `rootContent`, which is outside the block, where the `-mxNow` and `-mxSeed` lines around
it already were. It is a comment; it compiles to nothing in any configuration.

*Binary.* `xcodebuild build -configuration Release` from an empty directory (`/tmp/m7a-dd-release-1797765670`): `** BUILD
SUCCEEDED **`, 0 errors, 0 / 0 warnings; one 6.3 MB `Mornix` and no debug dylib. The seed's strings are searched for with
`strings -a` / `nm`, with a positive control (the same search on the Debug product must find them) and a negative one
(product strings must still be found in Release, so the search is not simply blind):

| String / symbol | Debug product (`Mornix.debug.dylib`) | Release product (`Mornix`) |
|---|---|---|
| `blocked` (seed name) | 1 | **0** |
| `No repeat` (seed label) | 1 | **0** |
| `DebugSeeds` (`strings`) | 1 | **0** |
| `DebugLaunchOptions` (`nm` symbols) | 51 | **0** |
| `DebugSeeds` (`nm` symbols) | 78 | **0** |
| `-mxSeed`, `-mxRing`, `ringNoSnooze`, `alarm-states` (the pre-existing Debug arguments, for comparison) | 1 each | **0** |
| `toast.cannotEnable` (product string, negative control) | 3 | 6 |
| `settings.language` (product key, negative control) | 5 | 10 |

*Which file was searched.* In a Debug build with this toolchain the code is not in `Mornix` but in `Mornix.app/Mornix.debug.dylib` (5.5 MB; the `Mornix` next to it is a 40 KB stub, on which the same search returns 0 for everything, product strings included). The Debug column above is the dylib. The Release build has no dylib at all — one 6.3 MB `Mornix` — and that is the file the Release column counts. Both columns were read again from these two products after the last edit to the report, with the same results.

The new seed leaves Release exactly as the existing ones do. (51 and 0 are also the `DebugLaunchOptions` counts in the M6
report.) The same Release build carries `PrivacyInfo.xcprivacy` — 598 bytes, `plutil -lint` OK, byte-identical to the
source — so the manifest is confirmed in the Release product too, not only in Debug.

**Verification.** 4/4 on the SE in my final run and 4/4 on the 18 Pro in the coordinator's. The Chinese runs
the toast really renders (not just what the catalog says).

---

## Change 2 — `PrivacyInfo.xcprivacy`

**The file** (`Mornix/Resources/PrivacyInfo.xcprivacy`, XML plist, 598 bytes):

| Key | Value |
|---|---|
| `NSPrivacyTracking` | `false` |
| `NSPrivacyTrackingDomains` | `[]` |
| `NSPrivacyCollectedDataTypes` | `[]` |
| `NSPrivacyAccessedAPITypes` | `[{UserDefaults, [CA92.1]}]` |

**Why each value — checked against `Mornix/` and `MornixWidgets/` (not the test targets), not copied from a template.**

*Tracking, domains.* No analytics, advertising or attribution SDK: `grep -iE "Firebase|Analytics|AdMob|ATTrackingManager|
TrackingTransparency|AppCenter|Crashlytics|Sentry|Mixpanel|Amplitude|facebook|appsflyer|adjust"` → no match. The only
pasteboard use is `UIPasteboard.general.string` in `SharePreviewSheet.swift:143`, the user's own "Copy text" — not tracking.
Imports in the app targets are SwiftUI, Foundation, AlarmKit, Observation, UIKit, os/OSLog, WidgetKit, CoreTransferable,
AppIntents and nothing else; the four `PBXFrameworksBuildPhase`s in `project.pbxproj` are empty; there is no package
reference. → no tracking, no tracking domains.

*Collected data types.* No network at all: `grep -E "URLSession|URLRequest|import Network|NWConnection|dataTask|WCSession|
CKContainer|CloudKit"` → no match. The only URL is `MxLinks.appStore` (`ShareCard.swift:9`), handed to a `ShareLink`. There
is no account, no backend. → nothing is collected, the array is empty.

*Accessed API types* — Apple's list, per category, and what the app's source actually calls:

| Category | APIs Apple lists | Found in `Mornix/`, `MornixWidgets/` | Declared? |
|---|---|---|---|
| **UserDefaults** | `UserDefaults` | `AppSettings`, `WorldClockStore`, `Stopwatch` on `.standard`; three Debug-only `UserDefaults(suiteName: "mx-matrix-<UUID>")` in `MornixApp.swift:330/352/385`. No App Group (`application-groups` / `keychain-access-groups` appear nowhere), so nothing is shared with another app or the widget. | **Yes — `CA92.1`.** Apple: "read and write information that is only accessible to the app itself." `1C8F.1` (App Group) does not apply. |
| **File timestamp** | `creationDate`, `modificationDate`, `fileModificationDate`, `contentModificationDateKey`, `creationDateKey`, `getattrlist*`, `stat`, `fstat`, `fstatat`, `lstat`, `getattrlistat` | No match for any of them. The app's only file calls are `FileManager.urls(for:in:)` (`AlarmStore.swift:69`) and `createDirectory` (`:212`) — neither is on the list. | **No.** |
| **System boot time** | **`systemUptime`, `mach_absolute_time()` — that is the whole list** | `systemUptime`, `mach_absolute_time`, `CACurrentMediaTime`, `SuspendingClock`: **no match**. What the app does use is `ContinuousClock` (`Stopwatch.swift:23/28/41`, Debug `MornixApp.swift:646`). | **No — and it stays undeclared; this was decided, not left open.** `ContinuousClock`, `SuspendingClock`, `Clock` and `Duration` do not appear anywhere on Apple's `NSPrivacyAccessedAPIType` page; the category lists exactly two symbols and the stopwatch uses neither. The coordinator confirmed it on the built binaries, not only on the source: in all three products of the final tree (`Mornix`, `Mornix.debug.dylib`, `MornixWidgets`) `strings \| grep -x systemUptime` finds **0**, while `nm` reports 118 / 15662 / 118 symbols, so the binaries were non-empty and the 0 is a real absence. A `35F9.1` line would declare an API access the app does not make — a false declaration, not insurance. See "Known gaps". |
| **Disk space** | `volumeAvailableCapacity*`, `volumeTotalCapacityKey`, `systemFreeSize`, `systemSize`, `statfs`, `statvfs`, `fstatfs`, `fstatvfs`, `getattrlist*` | No match. | **No.** |
| **Active keyboards** | `activeInputModes` | No match (`UITextInputMode` is not used either). | **No.** |

Sources (read on 2026-12-20):
- `https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype` — the categories, their API lists and reason codes quoted above.
- `https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api` — "For each executable or dynamic library in an app that uses a required reason API, the bundle that includes the executable or dynamic library needs to include a privacy manifest file that reports the API."; and "Starting May 1, 2024, apps that don't describe their use of required reason API in their privacy manifest file aren't accepted by App Store Connect."
- `https://developer.apple.com/documentation/bundleresources/privacy-manifest-files` — the file name and that it must be in the target's resources.

**Does `MornixWidgets` need its own manifest? No.** By the rule quoted above a bundle needs a manifest only if its
executable *uses* a required-reason API. `MornixWidgets.swift` uses `Date.now`, `Text(timerInterval:)`, SF Symbols and
`MxColor`/`MxSpacing`; it never touches `UserDefaults` or any other listed API (the grep above covered `MornixWidgets/`).
So no `MornixWidgets/PrivacyInfo.xcprivacy` was added. **This is a decision, stated so it can be overturned**: a manifest
there would be harmless, and the coordinator may prefer one for uniformity or in case a widget change later adds a listed API.

**Wiring into the project.** `python3 scripts/gen-project.py` picks the file up on its own (`Mornix/Resources/**` → App
Resources). `git diff Mornix.xcodeproj/project.pbxproj` against `be82863`: **+8 lines, −0** — 4 for `PrivacyInfo.xcprivacy`
(PBXBuildFile, PBXFileReference, the Resources group, the Resources build phase) and 4 for `BlockedToggleUITests.swift`.
Nothing else in the file changed. The generator was run three times in a row on the final tree: `project.pbxproj` and
the shared scheme were byte-identical each time (`d16faa5ef76a…`); `git status` after the third run showed no new change.

**One thing to look at, not a defect.** `gen-project.py` has no `FILE_TYPES` entry for `.xcprivacy`, so the reference is
written as `lastKnownFileType = text`. Xcode still copies it into the bundle as a resource — proven below — so the
generator was left alone (changing it is outside the three items). Adding `".xcprivacy": "text.xml"` would be a
one-line follow-up if the coordinator wants the type to be exact.

**Proof it is in the product.** From the final SE build (`/tmp/m7a-dd-se-1797761291/Build/Products/Debug-iphonesimulator/Mornix.app`):

```
$ ls -la Mornix.app/PrivacyInfo.xcprivacy
-rw-r--r-- 1 chenkaiyuan  wheel  598 … Mornix.app/PrivacyInfo.xcprivacy
$ plutil -lint Mornix.app/PrivacyInfo.xcprivacy
Mornix.app/PrivacyInfo.xcprivacy: OK
$ plutil -p Mornix.app/PrivacyInfo.xcprivacy
{ "NSPrivacyAccessedAPITypes" => [ { "NSPrivacyAccessedAPIType" => "NSPrivacyAccessedAPICategoryUserDefaults"
                                     "NSPrivacyAccessedAPITypeReasons" => [ "CA92.1" ] } ]
  "NSPrivacyCollectedDataTypes" => [ ]  "NSPrivacyTracking" => false  "NSPrivacyTrackingDomains" => [ ] }
$ cmp Mornix.app/PrivacyInfo.xcprivacy Mornix/Resources/PrivacyInfo.xcprivacy && echo identical
identical
```

`Mornix.app/PlugIns/MornixWidgets.appex/` contains `Info.plist` and no manifest, as decided.

**Also in the Release product.** `xcodebuild build -configuration Release` from an empty directory
(`/tmp/m7a-dd-release-1797765670`): `** BUILD SUCCEEDED **`, and `Mornix.app/PrivacyInfo.xcprivacy` there is 598 bytes,
`plutil -lint` OK, byte-identical to the source. So the manifest is carried by both configurations. What was **not** run:
`xcodebuild archive` and any App Store Connect validation — see "What was not verified".

---

## Change 3 — Dubai: the "·" no longer starts the second line

**Before / after** (same seed `-mxSeed world-dubai`, same SE, English 12-hour, light):

| | Line 1 | Line 2 |
|---|---|---|
| M3 screenshot `m3-screenshots/m3-se-world-dubai-en12-light.png` | `United Arab Emirates` | `· Today` ← separator at the start of the line |
| This change `m7a-screenshots/m7a-se-world-dubai-en12-light.png` | `United Arab` | `Emirates · Today` |

**What changed** (`Mornix/Features/WorldClock/CityRowView.swift`). The description `Text` now calls one function:

```swift
Text(verbatim: CityRowView.description(row.city, day: row.dayText, in: env.language))
…
static func description(_ city: City, day: String, in language: MxAppLanguage) -> String {
    "\(city.country(in: language))\u{00A0}· \(day)"
}
```

A no-break space (U+00A0) binds the "·" to the country, so a line can break only **after** the separator. The space after
the "·" stays a breaking one, exactly as M3 §4.1 prescribes — the day is not glued to the separator. A helper rather than
an inline `"\u{00A0}"` so that the view and the unit tests build the string the same way and cannot drift apart.

**Kept small for the merge**, as asked: the edit is the one `Text(verbatim:)` line (was line 43), seven comment lines
above it, and the helper at the end of the struct. The city-name `Text`, its comment, `lineLimit(1)` and
`minimumScaleFactor` are untouched — that is the other engineer's change.

**Tests.**

- New, `MornixTests/WorldClockTests.swift:302` `separatorIsBoundToTheCountry`: for Dubai and Auckland, in both
  languages, the character before "·" is `\u{00A0}` and the character after it is a plain space.
- New, `:326` `descriptionShapeIsUniform`: all 40 cities × 2 languages — exactly one "·", `U+00A0` before, space after,
  and the two sides are exactly the country and the day; and no `U+00A0` anywhere else (the day text itself is untouched).
- Updated, `measure()` (`:427`): the width that decides "does this row wrap" is now measured on the string the product
  really builds — through `CityRowView.description` — instead of a re-typed `" · "` copy. The report label keeps the plain
  `" · "` so `wrappingRowsOn375` / `truncatedNamesOn375` read as before; those sets did not change and the tests that use
  them still pass, i.e. the NBSP has the same width as the space it replaced and the set of wrapping rows is the same 8.
- Updated, `MornixUITests/WorldClockUITests.swift:92` and `:192`: the `mx.clock.cityMeta` label assertions now expect
  `\u{00A0}` before the "·" (en and zh). This is the assertion following a changed product string, not product code changed
  to satisfy a test.

**Visual check** (asked for): SE, world clock, English, light — `docs/reports/m7a-screenshots/m7a-se-world-dubai-en12-light.png`,
taken from the final SE build with `-mxTab clock -mxLang en -mxHourCycle 12 -mxTheme light -mxNow 2026-12-19T02:00:00Z
-mxSeed world-dubai`. Dubai's description breaks after the separator; the other four rows are one line; every row is the
same height. The M3 screenshot next to it differs in the time's letter spacing and in having no share button — those are
M6's and M4's changes, not this one's.

**Out of this change's scope, recorded:** `ShareCards.swift:61` builds the same `"\(country) · \(day)"` for the share
card image with a plain space, and `AlarmSummaryCard` / `AlarmPresentation` use `" · "` for alarm meta lines. The brief
named the world-clock description row only, so these were not touched; the share card does not wrap, the alarm rows do.

---

## Builds and tests

Each run cold, from a **newly created, empty** DerivedData directory (`ls -la` shown empty before the run), with
`OTHER_SWIFT_FLAGS=-disable-sandbox`, `-parallel-testing-enabled NO`, full log kept. **The SE run is mine; the 18 Pro run of the
final tree is the coordinator's** — same command, same worktree, run from his session (why: "Test environment").

```zsh
DD="/tmp/m7a-dd-<name>-<epoch>"; mkdir "$DD"; ls -la "$DD"      # total 0, only . and ..
xcodebuild test -project Mornix.xcodeproj -scheme Mornix -configuration Debug \
  -destination "platform=iOS Simulator,id=<UDID>" -derivedDataPath "$DD" \
  OTHER_SWIFT_FLAGS=-disable-sandbox -parallel-testing-enabled NO > /tmp/m7a-<name>.log 2>&1
```

| Run | Device | DerivedData (empty before) | Unit | UI | Warnings | Restarts | Verdict |
|---|---|---|---|---|---|---|---|
| **Final tree** | SE | `/tmp/m7a-dd-se-1797761291`, 18:08:11, `total 0` | **257 / 257**, 24 suites | **77 / 77** | **0 / 0** | **0** | `** TEST SUCCEEDED **`, attempt 1 |
| **Final tree — the coordinator's run** | 18 Pro | `/tmp/m7a-lead-dd-18pro-final3`, 20:49, `total 0` | **257 / 257**, 24 suites | **77 / 77** | **0 / 0** source (+1 tool-chain notice, line 1672) | **0** | `** TEST SUCCEEDED **`, exit 0, 20:49:25 → 21:16:20; log `/tmp/m7a-18pro-final3-lead.log` |

**The logs the numbers come from.** SE: `/tmp/m7a-se.log` (my run; `.attempts` sidecar with the empty-directory listing). 18 Pro:
`/tmp/m7a-18pro-final3-lead.log` (the coordinator's run; `.attempts` sidecar `/tmp/m7a-18pro-final3-lead.log.attempts`, 11064 lines).
Results bundles under `/tmp/m7a-dd-se-1797761291/Logs/Test/*.xcresult` and `/tmp/m7a-lead-dd-18pro-final3/Logs/Test/*.xcresult`.

Not sources of any number here, kept as evidence of what happened: `/tmp/m7a-18pro.log` (17:40, 18:35, 19:03 — voided runs),
`/tmp/m7a-18pro-final.log` (20:18, killed) and `/tmp/m7a-18pro-final2.log` (20:46, killed after its unit tests).

The unit total is the Swift Testing line `✔ Test run with 257 tests in 24 suites passed` (baseline 255 + 2 new). The UI
total is XCTest's `Executed 77 tests, with 0 failures` (baseline 73 + 4 new). Warnings are `grep -cE '^[^ ]+:[0-9]+:
[0-9]+: warning:'` and `grep -cE 'macro expansion .*warning:'` over the whole log: **0 / 0 on both devices**.

**One line in each log contains the word `warning:` and is not a source warning — said here rather than hidden.** In both logs it is
the same notice from the same step: `ExtractAppIntentsMetadata (in target 'MornixUITests')` → `appintentsmetadataprocessor …
warning: Metadata extraction skipped, no AppIntents.framework dependency found` (SE log; 18 Pro log line 1672). The **UI-test
target** does not link AppIntents — only the app does, in `AlarmIntents.swift` — so the processor skips metadata extraction for
that target and prints this line. It comes from a build step, not from a source file, matches neither pattern, and has nothing to
do with this branch: none of the nine paths mentions AppIntents, and the notice is in my earlier logs of this tree as well.

*A claim withdrawn.* An earlier version of this paragraph said the notice "is in the baseline too" and pointed at the other
engineer's build log of `be82863`. That log does **not** contain the line (it is an `xcodebuild build`, which does not build
the test targets), so it proves nothing either way. I have no `test` log of the bare base commit to show the notice on; what is
established is its mechanism above, which does not involve any source change of this branch.

**What "final tree" means.** The last edit to any file in the build was `WorldClockTests.swift` (the `@MainActor` on the
two new tests), before the SE run above, and nothing in the build has changed since (no file under `Mornix`, `MornixWidgets`,
`MornixTests`, `MornixUITests`, `Mornix.xcodeproj`, `scripts` is newer than 18:08:11, when that run began). The 18 Pro runs that
preceded it (17:40, 77/77 before the `@MainActor` fix; 18:35 and 19:03, voided) are **not** counted, per the rule that a test must
have run on the code that is committed. Both final runs were made on that tree: no file under the build inputs is newer than 18:08:11 (the SE run's start), and none is newer than 20:49:25 (the 18 Pro run's start).

**New tests:** unit +2 (`WorldClockTests`), UI +4 (`BlockedToggleUITests`).

### Test environment — why there were nine runs, and which ones count

Two engineers shared these two simulators today, each with his own worktree but the **same bundle id** (`com.mornix.app`).
That produced two failure shapes, both environmental, both shown here with their evidence rather than waved off as
"flaky".

| Time | Device | What happened | How it is known |
|---|---|---|---|
| 17:25 | SE | Runner killed before connecting; **0 tests ran** | `Failed to send signal 19 to process …: 3`; xcresult `Test crashed with signal kill`. Another `xcodebuild` was running. |
| 17:27, 17:31 | SE | Cut short at `AccessibilityUITests.testSharePreviewDefault` / `…Ax1`, each after ~26 s at "Wait for com.mornix.app to idle" | xcresult `Test crashed with signal kill.`; **0** `Restarting after unexpected exit`; no assertion failed. Same tests pass in the final SE run (9.2 s, 11.4 s). |
| 17:40 | 18 Pro | Passed 77/77 — **on the tree before the `@MainActor` fix** | Counted for nothing; superseded. |
| 18:35 | 18 Pro | Ran against **a build of the base commit `be82863`** — neither my tree nor his: 7 UI failures out of 77 | *What I saw myself:* at 18:42:26 `com.mornix.app` on the 18 Pro had been replaced; that bundle **had no `PrivacyInfo.xcprivacy`**, which every build of this worktree carries; the 7 failures are in the `.attempts` sidecar verbatim. *What the coordinator established from the sandbox log and the other engineer's build log, not I:* the app installed at 18:42:25 was the other engineer's **baseline** build — a detached worktree at `be82863` (`/tmp/m7b-baseline-wt`, clean), built for his before-screenshots (`/tmp/m7b-baseline-build.log`, line 1175 `** BUILD SUCCEEDED **`), without a check that the 18 Pro was in use — **not** the tree with his fixes. I could verify the build log and the worktree's commit myself; which bundle stood on the simulator at that minute I cannot, it has been overwritten since. The 7 fall into two kinds. **Six are "the base lacks this branch's changes":** 4 × `mx.alarm.row did not appear` = `BlockedToggleUITests` (the base has no `blocked` seed, so the list is empty), and 2 × `WorldClockUITests` whose expected `\u{00A0}` came back as a plain space. **One has a different mechanism and is not one of the two trees' differences:** `mx.confirm.cancel did not appear` (`testConfirmDialogButtons…`) is an M6 test that passes on the base; it most likely failed because the app was being replaced by `simctl install` at that moment and the test ran against a half-installed or swapped app. The other 70 passed. 0 kills, 0 restarts. **Not a defect in this branch** — and not to be read as one. |
| 19:03 | 18 Pro | **Stopped by me at 19:16**, 4 failures in the first 22 UI tests | **A different case from 18:35.** He was running UI tests on the 18 Pro at the same time (`com.mornix.app` reinstalled 19:14:36 and 19:15:32, under a minute apart, without the manifest); per the coordinator that app was the tree **with his fixes**, not the base. Two suites on one simulator overwrite each other's app; I stopped mine so as not to void his run too. Not counted. |
| **18:08** | **SE** | **Final tree, 257 + 77, clean — counts** | Not assumed from the bundle, which was reinstalled afterwards for the screenshot: the simulator log shows the app installed at 18:08:36 from `/tmp/m7a-dd-se-1797761291/…/Mornix.app`; and the tests that can pass on no other build did pass — both NBSP label assertions and all four `BlockedToggleUITests`. |
| 20:18 | 18 Pro | **Killed 34 s after the start; 0 tests ran — not a test failure, and not caused by the other engineer** | Log `/tmp/m7a-18pro-final.log`, last line (1727) `** BUILD INTERRUPTED **` at 20:18:41; `grep -E 'Executed [0-9]+ test|Test run with|\*\* TEST'` → 0 hits. The build had compiled and signed. *Who killed it — established by the coordinator from the sandbox log, not by me:* the `xcodebuild` (pid 77838) was terminated at **20:18:42.092** by a `ProcessKill` (SIGTERM, exit code 143) issued under the **coordinator's own session** — a side effect when a message was delivered there, not a kill anyone ran on purpose, and not the other engineer's run (his install on the 18 Pro followed at 20:22:48, 3½ minutes later). What I could see myself was only the `** BUILD INTERRUPTED **` line and a task status of `killed` after 34 s. Not counted. The log and the DerivedData (`/tmp/m7a-dd-18pro-final-1797769079`, listed `total 0` before the run) are kept as they are. |
| 20:46 | 18 Pro | **Killed 48 s after the start; the 257 unit tests had run and passed, 0 UI tests ran — not a test failure** | Log `/tmp/m7a-18pro-final2.log` (started 20:46:10, fresh DerivedData `/tmp/m7a-dd-18pro-final2-1797770694`, listed `total 0`): line 2342 `✔ Test run with 257 tests in 24 suites passed after 4.929 seconds.`, line 1729 `Executed 0 tests` (the UI bundle, before its first test), last line 2343 `** BUILD INTERRUPTED **`. *Who killed it — established by the coordinator from the sandbox log, not by me:* terminated at 20:46:58 by a `ProcessKill` (SIGTERM, exit code 143) — the same pattern as the 20:18 run. What I saw myself: the task status `killed` after 47 s. **Not counted**, although the unit line is a pass: a run counts only when the whole suite finishes, and this one has no UI result. |
| — | — | **The 18 Pro numbers of this report are produced by the coordinator, not by me** | Log `/tmp/m7a-18pro-final3-lead.log`, started 20:49 from **this worktree** (`Mornix-wt-foundation`: `be82863` + the nine paths of this branch, no source file newer than the start), fresh DerivedData `/tmp/m7a-lead-dd-18pro-final3` (listed `total 0`). Reason: two of my own 18 Pro runs in a row (20:18, 20:46) were killed under my session while the same command under another session survived — under this host an agent of my kind could not carry a 25-minute command to its end. The coordinator sends me the `Executed` / `** TEST … **` lines with line numbers and the app-ownership fingerprint; I copy them below as his, with his evidence, and do not present them as a run I made. |
| **20:49–21:16** | **18 Pro** | **Final tree, 257 + 77, clean — counts. Run by the coordinator** | Log `/tmp/m7a-18pro-final3-lead.log` (11064 lines), built from this worktree, fresh DerivedData listed `total 0` (`.attempts`). Lines, grepped by me: 2342 `✔ Test run with 257 tests in 24 suites passed after 5.175 seconds.`; 11052 and 11054 `Executed 77 tests, with 0 failures (0 unexpected)`; 11062 `** TEST SUCCEEDED **`. The 11 per-suite `Executed` lines (3908, 4733, 5179, 5536, 9366, 9496, 9919, 10078, 10353, 10531, 11050) add up to 77. Line 1729 `Executed 0 tests` is the empty-bundle placeholder before the UI bundle's first suite, not a result. `Restarting after unexpected exit` 0, `Failed to send signal` 0, `: error:` 0. **The app under test was ours for the whole run:** I took the read-only fingerprint `zsh /tmp/m7b-whose-app.sh FFD01FF8…` *during* the run (20:51:47, UI tests in progress) and *after* it (21:17) — same container `D2229078…`, same install time 20:50:01, same `Mornix.debug.dylib` sha256 `fa051643ca749c94…`; the installed dylib is byte-identical to the one in the coordinator's DerivedData; `PrivacyInfo.xcprivacy` present, 598 bytes, byte-identical to the source; the other engineer's markers `no`. And in the tests themselves: the 4 `BlockedToggleUITests` (lines 5281, 5379, 5486, 5534) and the 2 new unit tests (2312, 2314) passed — they can pass on no other tree. |

The 18:35 row is the one to remember: a UI run on this machine can fail *because the app under test is someone else's*.
The runner script therefore now checks, after every run, that `com.mornix.app` on the simulator contains
`PrivacyInfo.xcprivacy`, and treats a run whose app is not ours as contaminated rather than as a result. That check is a
signal, not a proof (it sees the bundle as it stands at the end of the run); the stronger evidence is in the tests
themselves — the NBSP assertions and the `blocked`-seed tests can only pass on this worktree's build, so they act as a
probe of whose app was under test.

No `simctl shutdown`, no `killall`, no process of the other engineer's was touched. The retries followed the brief: 20 s
apart, at most 5, and only for runs cut short from outside or run against a foreign app — never for an assertion failure.

### The app-under-test check

**Why it exists.** Both worktrees build an app with the bundle id `com.mornix.app`. On one simulator there is only one app
with that id: whoever runs `xcodebuild test` second replaces the other's. A UI test run then launches **someone else's
app** and every assertion that depends on a difference between the two trees fails — and it fails exactly like a
regression would.

**Method.** Every build of this worktree contains `Mornix.app/PrivacyInfo.xcprivacy`; the other engineer's tree does not
have the file at all. So after every run the script reads the app's path on the simulator
(`xcrun simctl get_app_container <UDID> com.mornix.app`) and looks for the manifest inside that bundle:

```
BUNDLE="$(xcrun simctl get_app_container "${UDID}" com.mornix.app)"
[ -f "${BUNDLE}/PrivacyInfo.xcprivacy" ]      # present → this worktree's build; absent → his
```

A run whose bundle has no manifest is recorded as **contaminated**, not as a result, whatever the pass/fail count says
— a *pass* on anyone else's app would prove nothing about this tree either. A second, independent probe sits in the tests
themselves: the two `mx.clock.cityMeta` assertions expect `\u{00A0}` and the four `BlockedToggleUITests` need the
`blocked` seed, neither of which exists in the base commit or in his tree, so they can only pass on a build of this branch — be it his base build that replaced ours at 18:42, or the tree with his fixes at 19:14.

**What it caught.**

| # | When | What the bundle showed | What the run would have been read as without the check |
|---|---|---|---|
| 1 | 18:35 run, app reinstalled **18:42:26** | `com.mornix.app` on the 18 Pro had **no** `PrivacyInfo.xcprivacy` (the coordinator later identified the bundle as the `be82863` **base** build) | **7 failed UI tests out of 77** — would have read as "M7a broke the confirm dialog and the world clock". In truth 6 are tests that only this branch can pass (4 `BlockedToggleUITests`, 2 `WorldClockUITests` NBSP labels) and 1 (`testConfirmDialogButtons…`, an M6 test) most likely hit the app while it was being swapped. None is a defect of this branch. The other 70 passed. |
| 2 | 19:03 run, app reinstalled **19:14:36** and **19:15:32** | no `PrivacyInfo.xcprivacy`; his UI suite was running on the 18 Pro at the same time (the tree **with his fixes**, per the coordinator) | 4 failures in the first 22 UI tests, again read as a regression. I stopped my run at 19:16 so that mine would not void his. |

So the check fired **twice**, and without it **7 false failures would have been reported as a regression of this change**
(and, the other way round, one of his runs could have been judged against my app). It is a signal and not a proof: it reads
the bundle as it stands *after* the run, so it cannot see a replacement that happened and was itself replaced again — which is
why the identity of the 18:42 bundle above is the coordinator's finding, and my own evidence for it is only the absence of the
manifest. That is also why the final SE run is evidenced from the simulator's install log (18:08:36, from this run's
DerivedData) and from the in-test probes — see the 18:08 row above.

**What it does not do.** It never installs, uninstalls or relaunches anything, and it never touched his processes. The
only way to make the check unnecessary is one simulator per engineer, or different bundle ids per worktree.

---

## Decisions the brief did not prescribe

1. **A new seed, `-mxSeed blocked`.** No existing seed had a rang alarm or a weekday-less custom one. It follows the
   existing naming and fixed-UUID pattern (`AAAA…`, `BBBB…`, `CCCC…`), is listed in the launch-argument comment, and its
   rows are in time order so tests index them.
2. **The "rang" seed row's date is tomorrow.** So that the row is *not* expired, which makes the test a real proof that
   `.rang` takes precedence over `.expired`.
3. **A fourth UI test** (`testTheThreeReasonsAreToldApartOnOneLaunch`) beyond the three asked for, to show the three
   toasts are told apart on one screen rather than only one per launch.
4. **Each test asserts the switch is still `"0"` after the toast is gone** — the brief asked for the value right after the
   tap; this also rules out a late switch-on.
5. **The description string is built by a `static func` on `CityRowView`**, not an inline literal, so view and tests share
   one construction. It is `@MainActor`-isolated (it lives on a `View`), so the two unit tests carry `@MainActor` like the
   other rendering tests in that file. A free function would have avoided that; it was not chosen so that nothing is added
   outside `CityRowView`. **This does not keep the merge conflict-free — see the merge notes.**
6. **`measure()`'s label keeps the plain `" · "`.** Only the measured string goes through the helper. This keeps
   `wrappingRowsOn375` unchanged and the failure messages readable.
7. **No manifest for `MornixWidgets`** — reasoned in §Change 2, and easy to reverse.
8. **`lastKnownFileType = text` left as the generator writes it.** See §Change 2.
9. **The new UI tests are in a new file** (`BlockedToggleUITests.swift`) rather than appended to `AlarmFlowUITests.swift`,
   so the generator — not a hand edit — adds them to the project.
10. **The two `mx.clock.cityMeta` label assertions in `MornixUITests/WorldClockUITests.swift` were changed to expect
    `\u{00A0}`** (line 92, English; line 192, Chinese). The product string changed, so the expected value followed; this is
    not product code changed to satisfy a test. **Merge note:** the other engineer does not edit this file at all (his
    only UI-test change is `DynamicTypeUITests.swift`), so it merges as is. He *does* edit `MornixTests/WorldClockTests.swift`
    — see the merge notes below "Acceptance".
11. **A check that the app under test is ours, added to the run script.** See "The app-under-test check" under
    "Builds and tests". Without it the 7 failures of the 18:35 run would have read as a regression.
12. **The launch-argument doc comment above `rootContent` (`MornixApp.swift:69`) names the new seed.** That comment sits
    outside the `#if DEBUG` block, like the lines for `-mxNow` and `-mxSeed` already around it. It is a comment and
    compiles to nothing in any configuration; the seed's *code* is inside the block (shown under "Acceptance").

---

## Merge notes — this branch against `feat/m7-layout`

The two branches were trial-merged **from the two working trees as they stood at 19:24**, with `git merge-tree
--write-tree` on two temporary commit objects (made for the probe, on no branch; neither worktree, index or branch was
touched). Result: **one conflicted file, `CityRowView.swift`; everything else merges on its own.**

| File | Mine | His (m7-layout) | Trial merge |
|---|---|---|---|
| `Mornix/Features/WorldClock/CityRowView.swift` | description row: NBSP + helper `description(_:day:in:)` at the end of the struct | city name may wrap to 2 lines: `nameWraps(_:)` also added at the end of the struct | **Conflict, one hunk** — both appended a static function at the same place (after `body`) |
| `MornixTests/WorldClockTests.swift` | +2 tests after line 291, `measure()` at 427–438 | tests at 553–592 and 653–772; `measure()` untouched | Auto-merges cleanly; no overlapping lines. Both sides' tests are in the result (checked: mine `separatorIsBoundToTheCountry`, `descriptionShapeIsUniform`; his `longNameWrapsOntoASecondLine`, `nameWrapsOnlyWhereItCanBreak`, `shortIdeographicNameStaysOnOneLine` — all present, 0 markers). One test of his, `everyRowFits375`, reads a value my `measure()` produces — see below. |
| `MornixUITests/WorldClockUITests.swift` | 2 `cityMeta` assertions expect `\u{00A0}` | not edited by him | Clean (only one side changed it). He edits `DynamicTypeUITests.swift`, which I do not touch. |
| `Mornix.xcodeproj/project.pbxproj` | +8 lines (`PrivacyInfo.xcprivacy`, `BlockedToggleUITests.swift`) | not edited (he adds no file the generator would pick up) | Clean. **After merging, run `python3 scripts/gen-project.py` anyway** — it is the source of truth for this file, and the run must leave it unchanged. |
| `Mornix/App/MornixApp.swift`, `Mornix/Resources/PrivacyInfo.xcprivacy`, `MornixUITests/BlockedToggleUITests.swift`, `docs/reports/m7a-*` | mine only | — | Clean (his branch does not have them). His own files (`MxConfirmDialog`, `MxPageScaffold`, `AlarmEditorView`, `SharePreviewSheet`, `DesignTypeAndSpacingTests`, `DynamicTypeUITests`, `m7b-screenshots`, `capture-m7b-matrix.sh`) I do not touch — clean. |

**Resolving `CityRowView.swift` — keep both functions.** The conflict is only the shared closing brace. Take my
`description` function *and* his `nameWraps` function, one after the other, in either order. The resolved tail of
`struct CityRowView` is:

```swift
    }

    /// The description line of a row, "country · day", with the separator
    /// bound to the country: `country\u{00A0}· day`. A line can break after
    /// the "·" but not before it (see the note above).
    static func description(_ city: City, day: String, in language: MxAppLanguage) -> String {
        "\(city.country(in: language))\u{00A0}· \(day)"
    }

    /// Whether a city name may take a second line: only where the break
    /// … (his doc comment, unchanged)
    static nonisolated func nameWraps(_ name: String) -> Bool {
        if name.contains(" ") { return true }
        let scalars = Array(name.unicodeScalars)
        return scalars.count >= 3 && scalars.allSatisfy { $0.properties.isIdeographic }
    }
}
```

This resolution was checked against both working files: each function is byte-identical to the one its author wrote,
and the difference between the resolved file and mine is exactly his change. It was **not compiled** — his code is not in
this branch and the 18 Pro was in use; the two functions are independent (one takes a `City`, the other a `String`, and
neither calls the other), so the first build of the merged tree is the real check.

**What the merge means for the lines of a row.**

- The two changes act on **different `Text`s** and do not interact. His is the city *name* (the bold line, `Dubai`),
  gated by `nameWraps(row.city.name(in:))` — two lines only where the name has somewhere to break. Mine is the
  *description* (the "country · day" text under the name), built from `city.country(in:)` and `row.dayText`, breaking
  only after the "·". The two functions read **different fields** of the city and share no input; neither calls the
  other. So after the merge one `VStack` carries two wrapping policies on purpose, and `description` and `nameWraps`
  coexist without interacting.
- Dubai is unaffected by his half. In the screenshot above, `United Arab` / `Emirates · Today` are **both the
  description** — the name `Dubai` is its own line above them. So Dubai's row should look the same on the merged tree as
  in `m7a-se-world-dubai-en12-light.png`.
- *One place where the two changes meet, to re-check on the merged tree:* `everyRowFits375`. He rewrote it (it now
  asserts the set of names wider than the column is `wrappingNamesOn375`, one Buenos Aires row) and it reads both
  `Measured.name` and `Measured.description`; `Measured.description` is produced by `measure()`, which **only I
  changed** (his hunks in `WorldClockTests.swift` all start after base line 553; `measure()` is at 427–438) and which
  now measures the real string through `CityRowView.description`. Expected to pass unchanged — the no-break space is as
  wide as the space it replaced, so on the final tree `onlyDubaiInEnglishTwelveHourWraps` still finds exactly the 8
  rows of `wrappingRowsOn375` — but the merged tree was not run by me. If it fails, its message names the row and
  whether it is the name or the description that is too wide.
- *Nothing to re-key:* `Measured.label` keeps the plain `" · "`, so the strings in `wrappingRowsOn375` and in his
  `wrappingNamesOn375` contain no `U+00A0` and need no edit after the merge.
- The numbers on the merged tree are the coordinator's run, not mine.

---

## Follow-up: `scripts/whose-app.sh` checked in

> **This script is to be replaced at the merge by the other engineer's version of the same name.** The check-in was assigned to both
> engineers by mistake (the coordinator's scheduling error, as he says). His ruling: both versions passed, and his is the one to
> keep, because of one protection mine does not have: when `nm` returns no symbols, or fewer than 1000 lines, his script **refuses
> to answer** (exit 4, reason on stderr — `scripts/whose-app.sh:48-52` in his worktree) instead of printing `neither`. A silent
> wrong verdict is the most dangerous way this script can fail — it reads as a clean result — so that protection decides it. *What I
> know first-hand:* I read his file and that check is there. *What I did not do:* run his version — the "both passed" is his
> finding, not mine. My commits are not reverted; the replacement is made on the merge branch. **Everything measured below stays
> valid as the record of this script's first version.** Stated on 2026-12-20 at 22:02, when his version was still an untracked file
> in his worktree (`??`, not yet committed).

Added on 2026-12-20 after the review, on the coordinator's request, as a tool for the problem in "The app-under-test check":
both worktrees install the same bundle id, so before trusting a run one wants to know **whose build** stands on the simulator.
The other engineer wrote the script (`/tmp/m7b-whose-app.sh`, 2593 bytes, 48 lines, zsh); I checked it in without changing its
logic and fixed the two defects he named.

**What was changed, and nothing else.**

| | |
|---|---|
| Path | `scripts/whose-app.sh` |
| Source | `/tmp/m7b-whose-app.sh` **as it was when I read it, 21:44** — sha256 `1b543a83ec0b…`, 2593 bytes. That file has since been overwritten with the later version (3661 bytes, `15f7ba0af237…`), so the path no longer shows what this section describes; the hash does |
| (a) Executable bit | `chmod +x` → `-rwxr-xr-x`; git records mode `100755`, like the seven `capture-*.sh` scripts |
| (b) Interpreter guard | 10 lines inserted between the header comment and `set -u` — 5 comment lines, a 4-line `if`, a blank line |
| Logic | **Untouched.** `diff /tmp/m7b-whose-app.sh scripts/whose-app.sh` = `15a16,25`: 0 lines removed, 10 added; lines 1–15 and everything from `set -u` to the end are byte-identical to the source |

The guard, and why it tests more than `ZSH_VERSION`:

```zsh
if [ -z "${ZSH_VERSION:-}" ] || [ "$(print -r -- ok 2>/dev/null)" != ok ]; then
  echo "$0: must be run with zsh - it uses the zsh builtin print, and another shell would read every m7-layout marker as 'no'. Try: zsh scripts/whose-app.sh <udid> [app-bundle-id]" >&2
  exit 1
fi
```

`has()` in the script is `print -r -- "$syms" | /usr/bin/grep -q "$1"`. `print` is a zsh builtin; in bash it does not exist,
so `has()` answers `no` for **every** symbol and the `m7-layout` column reads `no` whatever is installed. A variable check alone
can be fooled by `ZSH_VERSION=5.9 bash scripts/whose-app.sh` (a caller copying a line from a zsh prompt), so the second test asks
for the capability itself. Both the plain `bash` call and that spoofed one were run against the checked-in script; both refused
(self-test below).

**How bad the unguarded script was — measured.** The coordinator described the defect as: under bash every device would be
judged `neither`. Measured, it is not every device — and the case that is wrong in the other direction is the one to know
before a merge. Only the `layout` column breaks; the `found` column (the manifest file) still works. So the verdict depends on
what is installed:

| What is really installed | Unguarded script under bash says | Verdict |
|---|---|---|
| the other engineer's build (`m7-layout`) | `neither (be82863, or an older build)` | **wrong** — seen on the SE, below |
| a **merged** tree (`BOTH`) | `m7-foundation` | **wrong, and the one that matters after a merge**: it is exactly what a build of this branch *alone* would say, so the answer cannot tell "the merged tree" from "my tree without his changes" — the very confusion the script exists to prevent |
| this branch's build (`m7-foundation`) | `m7-foundation` | right, by coincidence |
| the base commit (`neither`) | `neither` | right, by coincidence |

In every case the exit code is **0** and the seven output lines look perfectly normal; the only trace is three
`print: command not found` lines on **stderr**, which disappear as soon as anyone redirects `2>/dev/null` or reads only the
verdict line. The first row was reproduced on a real simulator (the SE held his build at that moment); the second row on a
synthetic bundle (his installed dylib plus an empty `PrivacyInfo.xcprivacy`, fed to the script through a stub `xcrun` on
`PATH`), because no merged build exists yet. No simulator was installed to, launched or changed for any of this.

**Self-test — the three invocations, on every booted simulator.** Run at 21:45 on 2026-12-20. Read-only: the script uses
`simctl list` and `simctl get_app_container` and `nm`/`stat`/`shasum` on the installed bundle; it installs, launches and
changes nothing. Outputs are pasted from the saved files, not retyped.

Three devices were booted: the 18 Pro `FFD01FF8-…`, the SE `2605EAC5-…`, and a `WorkBuddy iPhone 18 Pro` `1CE4DF64-…` that
was not used by this work and has no `com.mornix.app` — which exercised the script's "not installed" branch as well.

*Invocation 1 — `./scripts/whose-app.sh <udid>` (the executable bit at work; zsh via the shebang).*

```
$ ./scripts/whose-app.sh FFD01FF8-2717-4A8B-966B-54A687CC6B2B
iPhone 18 Pro (FFD01FF8-2717-4A8B-966B-54A687CC6B2B): com.mornix.app is m7-foundation
    installed (app dir mtime): 2026-12-20 20:50:01
    dylib built:               2026-12-20 20:49:59
    dylib sha256:              fa051643ca749c94…
    m7-layout markers:         no    (nameWraps / sheetBottomReserve / sheetBottomPadding)
    m7-foundation marker:      PrivacyInfo.xcprivacy PRESENT
    container:                 D2229078-A824-4306-8324-3906DC730C05
[exit 0]

$ ./scripts/whose-app.sh 2605EAC5-D586-46F7-B730-F7172AA397E5
iPhone SE (2605EAC5-D586-46F7-B730-F7172AA397E5): com.mornix.app is m7-layout
    installed (app dir mtime): 2026-12-20 21:42:48
    dylib built:               2026-12-20 21:42:42
    dylib sha256:              eba3b009f158c19c…
    m7-layout markers:         yes    (nameWraps / sheetBottomReserve / sheetBottomPadding)
    m7-foundation marker:      PrivacyInfo.xcprivacy absent
    container:                 DE4AC9F0-FAE2-47B0-A6D2-522F9EF24C40
[exit 0]

$ ./scripts/whose-app.sh 1CE4DF64-DCFC-411B-9715-BF269E820D30
WorkBuddy iPhone 18 Pro (1CE4DF64-DCFC-411B-9715-BF269E820D30): com.mornix.app is not installed
[exit 2]
```

*Invocation 2 — `zsh scripts/whose-app.sh <udid>`.*

```
$ zsh scripts/whose-app.sh FFD01FF8-2717-4A8B-966B-54A687CC6B2B
iPhone 18 Pro (FFD01FF8-2717-4A8B-966B-54A687CC6B2B): com.mornix.app is m7-foundation
    installed (app dir mtime): 2026-12-20 20:50:01
    dylib built:               2026-12-20 20:49:59
    dylib sha256:              fa051643ca749c94…
    m7-layout markers:         no    (nameWraps / sheetBottomReserve / sheetBottomPadding)
    m7-foundation marker:      PrivacyInfo.xcprivacy PRESENT
    container:                 D2229078-A824-4306-8324-3906DC730C05
[exit 0]

$ zsh scripts/whose-app.sh 2605EAC5-D586-46F7-B730-F7172AA397E5
iPhone SE (2605EAC5-D586-46F7-B730-F7172AA397E5): com.mornix.app is m7-layout
    installed (app dir mtime): 2026-12-20 21:42:48
    dylib built:               2026-12-20 21:42:42
    dylib sha256:              eba3b009f158c19c…
    m7-layout markers:         yes    (nameWraps / sheetBottomReserve / sheetBottomPadding)
    m7-foundation marker:      PrivacyInfo.xcprivacy absent
    container:                 DE4AC9F0-FAE2-47B0-A6D2-522F9EF24C40
[exit 0]

$ zsh scripts/whose-app.sh 1CE4DF64-DCFC-411B-9715-BF269E820D30
WorkBuddy iPhone 18 Pro (1CE4DF64-DCFC-411B-9715-BF269E820D30): com.mornix.app is not installed
[exit 2]
```
Invocations 1 and 2 are byte-identical on all three devices (`cmp`), and their stderr is empty (0 bytes). Exit 2 on the
third device is the script's own "not installed" code, as designed.

*Invocation 3 — `bash scripts/whose-app.sh <udid>` — must refuse.*

```
$ bash scripts/whose-app.sh FFD01FF8-2717-4A8B-966B-54A687CC6B2B
scripts/whose-app.sh: must be run with zsh - it uses the zsh builtin print, and another shell would read every m7-layout marker as 'no'. Try: zsh scripts/whose-app.sh <udid> [app-bundle-id]
[exit 1]   stdout: empty (0 bytes)
```
The same on the other two devices: exit **1**, stdout **0 bytes**, exactly **one** line on stderr, the three stderr files
byte-identical. Also run with `sh`, `dash` and `ksh`: each refused with exit 1, stdout empty, the same line on stderr. (`tcsh`
also exits non-zero with no output, but with its own syntax error `Bad : modifier in $ '-'` rather than this line — csh is not
a POSIX shell and does not get past the guard's first line, 21; recorded so that no one takes it for the guard.) And the guard is not fooled by an
inherited variable:

```
$ ZSH_VERSION=5.9 bash scripts/whose-app.sh 2605EAC5-…
scripts/whose-app.sh: must be run with zsh - it uses the zsh builtin print, and another shell would read every m7-layout marker as 'no'. Try: zsh scripts/whose-app.sh <udid> [app-bundle-id]
[exit 1]
```

*What the unguarded original did on the SE at that moment* — his build was installed, so this is the wrong verdict of the
first row above, on a real device:

```
$ bash /tmp/m7b-whose-app.sh 2605EAC5-D586-46F7-B730-F7172AA397E5
iPhone SE (2605EAC5-D586-46F7-B730-F7172AA397E5): com.mornix.app is neither (be82863, or an older build)
    installed (app dir mtime): 2026-12-20 21:42:48
    dylib built:               2026-12-20 21:42:42
    dylib sha256:              eba3b009f158c19c…
    m7-layout markers:         no    (nameWraps / sheetBottomReserve / sheetBottomPadding)
    m7-foundation marker:      PrivacyInfo.xcprivacy absent
    container:                 DE4AC9F0-FAE2-47B0-A6D2-522F9EF24C40
[exit 0]
--- stderr (3 lines) ---
/tmp/m7b-whose-app.sh: line 32: print: command not found
/tmp/m7b-whose-app.sh: line 32: print: command not found
/tmp/m7b-whose-app.sh: line 32: print: command not found
```
The same device under zsh says `m7-layout` (invocation 2). The bash run says `neither (be82863, or an older build)` and
exits 0.

**Whose app each device held, read from the output above.**

| Device | Verdict | Install time | `Mornix.debug.dylib` | Reading |
|---|---|---|---|---|
| iPhone 18 Pro `FFD01FF8-…` | `m7-foundation` | 2026-12-20 20:50:01 | sha256 `fa051643ca749c94…` | **This branch's build, and the same one the coordinator tested**: container `D2229078-…`, install time and dylib hash equal the fingerprint I took during and after his 18 Pro run (the 20:49–21:16 row in "Test environment"). Nobody had replaced it since. |
| iPhone SE `2605EAC5-…` | `m7-layout` | 2026-12-20 21:42:48 | sha256 `eba3b009f158c19c…` | **The other engineer's build** — his three markers are in the dylib and there is no manifest. Installed at 21:42:48, about two minutes before this self-test (21:45); the SE was assigned to him, and this script had no part in putting that app there. Nothing of this branch is on the SE at this moment. |
| WorkBuddy iPhone 18 Pro `1CE4DF64-…` | not installed | — | — | Not one of the two devices this work used; no `com.mornix.app` on it. |

One consequence for this report: the SE numbers in "Builds and tests" come from the 18:08 run and its own evidence (the
simulator's install log and the in-test probes), not from the bundle — the bundle on the SE is not that of the 18:08 run: what
stands there now was installed at 21:42:48 by the other engineer's work.

**Generator — what `gen-project.py` does with `scripts/whose-app.sh`.** The coordinator's instruction was to "confirm that it
does not register `.sh` files under `scripts/`", with a note in the same message that at his rehearsal it *had* registered
`capture-m7b-matrix.sh`, and that `whose-app.sh` "will be registered too". Measured: it registers the file, and it does not put
it in a target. Both halves of that instruction are true, in those two senses:

- `gen-project.py` **registers** every non-hidden, non-image file under `scripts/` and `docs/` as a `PBXFileReference`
  and lists it in the `scripts` / `reports` group. `scan_files()` skips hidden files, `Info.plist`, `.gitkeep` and
  `.png/.jpg/.jpeg` — not `.sh`, not `.md` (`scripts/gen-project.py:159-184`, the `for extra in ("docs", "scripts", …)` at
  `:245`). Its own line says so each run: `122 file refs`.
- It puts them in **no target and no build phase**: the new object appears exactly twice in `project.pbxproj` — once as the
  `PBXFileReference` (line 269), once as a member of the `scripts` group (line 642). There is no `PBXBuildFile` for it, and it is
  in no `PBXSourcesBuildPhase` or `PBXResourcesBuildPhase`. So the header's `docs/, scripts/ -> not part of any target`
  (`gen-project.py:18`) holds: the file is listed for navigation in Xcode and never compiled, copied or signed.

*First run*, on the tree with `scripts/whose-app.sh` present but not yet committed:

```
$ python3 scripts/gen-project.py
wrote Mornix.xcodeproj/project.pbxproj: 122 file refs, 97 build files, 4 targets
wrote Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme

$ git status --short
 M Mornix.xcodeproj/project.pbxproj
?? scripts/whose-app.sh

$ git diff --stat Mornix.xcodeproj/project.pbxproj
 Mornix.xcodeproj/project.pbxproj | 4 ++++
 1 file changed, 4 insertions(+)
```

`project.pbxproj` went from 1312 to 1316 lines, sha256 `d16faa5ef76a…` → `b924627b4fc6…`. The shared scheme was rewritten to
the same bytes (`a887eb28…` before and after). The four lines are two pairs, and they have **two different origins**:

| Lines | What | Why it appears now |
|---|---|---|
| +`DD9531534585798AB2EB8D50 /* whose-app.sh */` (PBXFileReference, `lastKnownFileType = text`) and its line in the `scripts` group | this task | the file was just added |
| +`5DB83EE77EBA106D427D16B2 /* m7a-report.md */` (PBXFileReference, `net.daringfireball.markdown`) and its line in the `reports` group | **not this task** | **an omission of mine in `1ed41d2`**: that commit added `docs/reports/m7a-report.md` and I did not re-run the generator afterwards, so its pbxproj never listed the report. Of the eight generator-visible files under `docs/reports/`, it was the only unregistered one. Harmless to the build (the group is not in any target), but the committed pbxproj was not what the generator produces. This is the `m7a-report.md` the coordinator saw at his rehearsal. |

The four lines go into the generator commit together, as "generator output on this tree", not only the two that belong to this
task: picking lines would leave `project.pbxproj` again different from what the generator produces, which is the state that
caused this. The coordinator's condition for that commit — the pbxproj change on its own, not mixed with the script — is kept:
the script and this report are one commit, the four pbxproj lines the next.

*Second run*, immediately after:

```
$ python3 scripts/gen-project.py
wrote Mornix.xcodeproj/project.pbxproj: 122 file refs, 97 build files, 4 targets
wrote Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme

$ git status --short
 M Mornix.xcodeproj/project.pbxproj
?? scripts/whose-app.sh
```

Identical to the first run: `project.pbxproj` sha256 `b924627b4fc6…` before and after the second run (byte-identical), no new
path in `git status`. "Zero change" here is against the first run's output — the four lines are still uncommitted at that point.
A third run after the commit, where `git status --short` must print nothing, is recorded under "Follow-up commits".

---

## Known gaps and limits

- **Archive and App Store Connect not exercised.** The manifest is verified in the Debug and the Release simulator
  products. Whether an archive (`xcodebuild archive`) copies it the same way, and whether App Store Connect accepts the
  file, were not checked.
- **`gen-project.py` has no `.xcprivacy` file type** (`text` is written). Works; not exact.
- **`ShareCards.swift:61` still uses a plain space** before its "·". Not in scope; the share card does not wrap.
- **The visual check is one screenshot** (SE, English, light, Dubai). Auckland's row was not screenshotted — its fix is
  pinned by the unit test and by `measure()`, not by an image. Chinese was not screenshotted: "阿联酋 · 今天" is short
  enough never to wrap, so there is nothing to see there.
- **VoiceOver pronunciation of U+00A0 was not checked.** The label XCUITest reads contains the no-break space; whether
  VoiceOver pauses differently at it was not listened to (the simulator cannot run VoiceOver).
- **The 18 Pro result depends on the simulators not being shared mid-run.** If the other engineer installs to the 18 Pro
  while a suite runs, that run is void — see "Test environment".
- **The two privacy manifest limits that matter for shipping.** (1) `NSPrivacyCollectedDataTypes` is `[]` on the
  grounds that the app has no network and no backend; if a later change adds either, this key and the App Store
  "App Privacy" answers must be revisited together. (2) `ContinuousClock` is left undeclared on the strength of Apple's
  current `NSPrivacyAccessedAPICategorySystemBootTime` page, which lists two symbols and neither is used. **Decided by the
  coordinator on 2026-12-20: `35F9.1` is not declared, not even "just in case".** His reasons: `ContinuousClock` is not on
  Apple's `NSPrivacyAccessedAPIType` list; neither the app nor the widget binary references either of the two symbols the
  category names; and a line added "to be safe" would tell the App Store about an API access the app does not perform —
  a false declaration, not insurance. *His evidence, which I did not reproduce myself:* source grep for
  `systemUptime\|mach_absolute_time\|CACurrentMediaTime` over app, widget and tests → 0 hits, with the object shown to
  exist (`ContinuousClock` at `Stopwatch.swift:23/28/41`); the three products `Mornix`, `Mornix.debug.dylib` and
  `MornixWidgets` each give `strings \| grep -x systemUptime` → 0, and `nm` symbol counts 118 / 15662 / 118 show the
  binaries were not empty. What remains open is only the future: Apple can extend the list, and the manifest does not
  update itself — if it does, `35F9.1` becomes a follow-up.

---

## What was not verified

- No `xcodebuild archive`, no upload to App Store Connect (a plain Release *build* for the simulator was done — §Change 1
  and §Change 2).
- `gen-strings.py` was not re-run: no string was added or changed (`Localizable.xcstrings` is untouched).
- No Accessibility Inspector pass and no real-device run.
- The privacy manifest was not validated with `plutil -lint` inside an archive, nor with App Store Connect's "Privacy"
  section, which is filled in separately from the manifest.
- The merged tree was not built or tested by me: the other engineer's changes are not in this branch, and the 18 Pro was
  his to use during most of this work. Whether `CityRowView.description` and `CityRowView.nameWraps` compile side by
  side is therefore shown from a trial merge of the two working trees, not from a build — see the merge notes.

---

## Follow-up commits

Commits were added on `feat/m7-foundation` after `1ed41d2`, on the coordinator's instruction. None touches a source file, a test,
a resource or the generator; the tree that was built and tested for the three changes is not altered by them. The first two are
listed below; a later one that only edits this report is described under it.

| # | Parent | Paths | What |
|---|---|---|---|
| 1 | `1ed41d2` | `scripts/whose-app.sh` (new, mode `100755`), `docs/reports/m7a-report.md` | The script, checked in with the two fixes; this report, with the `35F9.1` decision and the whose-app section |
| 2 | commit 1 | `Mornix.xcodeproj/project.pbxproj` only | The generator's four lines — kept apart from the script so that the change can be read on its own at the merge |
| — | commit 2 | `docs/reports/m7a-report.md` only | The note at the head of the whose-app section: that script is to be replaced at the merge by the other engineer's version. A report edit, not a change to the tree |

This file is inside commit 1, so it cannot hold either hash. Both are in the message that announced them; and either can be
found without it: commit 1 is `git log --format=%H --diff-filter=A -- scripts/whose-app.sh`, and commit 2 is the commit whose
`--stat` is one path, `Mornix.xcodeproj/project.pbxproj`, `+4 −0`.

**On "re-run the generator a second time and confirm zero change".** The two runs recorded in the whose-app section were made
before either commit, so their `git status --short` still shows the pbxproj as modified and the script as untracked — the zero
change there is between the two runs. The check that matters for the merge is the run made **after** commit 2, where the tree is
clean and the generator must leave it so. That run can only postdate this file; its result is reported in the same message, not
here. If it had left any change, commit 2 would not have been announced as final.

**What the follow-up did not do.** No simulator was installed to, launched, shut down or erased; no `xcodebuild` was run; nothing
was pushed. The self-test read the installed bundles (`simctl get_app_container`, `nm`, `stat`, `shasum`) and nothing more.
