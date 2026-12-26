# M12 — the report-an-ad entry point, the ad-information panel, and ads capped at parental guidance (report)

Branch `feat/m12-ad-report`, based on `main` @ `1111db2`. Two independent changes. (1) **One line** in
`MxAdClient.start()` caps every ad request at parental guidance (`maxAdContentRating = .parentalGuidance`), because
the SDK's default is no cap and the app will be rated 4+. (2) **A 44pt ⓘ on the banner's top-right corner** opens an
in-app sheet (`AdInfoPanel`) with three sections — about this ad, manage ad preferences, report this ad — and a
confirmed report hides the banner *on that page* until the app is relaunched. A Settings row "About ads" opens the
same panel without a banner. The SDK offers nothing for a banner (no report, mute or AdChoices API), so the app
provides the entry itself; Apple 2.5.18 asks for it and does not say where.

Every number below is read with `xcrun xcresulttool get test-results summary` from the bundle named next to it and
cross-checked against the summary lines of the log named next to it. Three full runs, each from an empty DerivedData
directory shown empty with `ls -la` before the run. Logs `/tmp/m12-final-{se,18pro,noads}.{log,xcresult}`, copies and
run notes in `scratch/m12/logs/`. The report is in English like the ones before it; the summary for the user is in
the PR. The frames and images under the second "process note" in "Deviations" come from four later probe runs, and
the paragraph after it from a fifth run, that are **not** part of the three cold runs; the probes are not in the
delivered tree, the fifth run is the delivered tree, and both logs are named there.

## 0. Three things to know first

**The ⓘ is offset upward by its full height, not "about half".** Brief §2.2.1 says two things that disagree: "offset
upward by about half its own height, so that its bottom edge meets the ad's top edge". For the bottom edge to meet
the ad's top edge the offset must be the full height (44pt); half would put the button *on* the ad, which the same
paragraph forbids ("never covers one pixel of the ad rectangle") and which rule R3 asserts. The R5 bound
(`info.maxY <= ad.minY + 0.5`) won. Measured: on both devices the ⓘ's `maxY` equals the ad's `minY` exactly — see
"Placement".

**One existing UI test was adjusted, and it gives up a guarantee from `.accessibility1` up.** `DynamicTypeUITests`
lists `mx.settings.language` under `primary` (reachable without a scroll at every size). With the new "About ads"
row it is not, on the SE, at `.accessibility1` and above. It now sits under `atBottom` (scrolled to first). The
measured numbers and the alternative are under "Existing tests changed" — **this is a product decision the owner
has not made yet** (the coordinator is asking), not a settled one.

**Two mutations of the first draft were ineffective, and are reported as such.** R10 and R12 first "survived" 5 / 5 —
not because the tests are weak, but because the mutations I wrote changed nothing observable (details under
"Mutations"). They were rewritten to do what the brief's rule says and then both failed. Both runs are listed; the
first pair is kept so the record shows what happened, not only what worked.

## Acceptance

The rules are brief §3.1. "Where" is the code on the delivered tree; "Held by" is the test. Test counts are from the
SE ads-on cold run (`/tmp/m12-final-se.xcresult`); all 17 passed in all three cold runs where they are compiled.

| # | Rule | Where | Held by | Result |
|---|---|---|---|---|
| **R1** | `maxAdContentRating == .parentalGuidance` after `start()` ran | `MxAdClient.swift:125`, first line of `start()` (`:122`), before `MobileAds.shared.start()` | `AdBannerTests` · "ads are capped at parental guidance" (`AdBannerTests.swift:363`) | passed; skipped (`.disabled`) with `MX_ADS=0` |
| **R2** | ⓘ exists only while an ad shows | `AdBannerView.swift:190` — `if adHeightToShow > 0` | `AdBannerUITests.testInfoButtonAbsentWithoutAd` | passed |
| **R3** | ⓘ frame and `mx.adBanner` frame do not intersect | `AdBannerView.swift:189–192` — `.overlay(alignment: .topTrailing)` + `.offset(y: -infoButtonSize)` | `AdBannerUITests.testInfoButtonNeverOverlapsAd` | passed, both devices |
| **R4** | ⓘ hit area ≥ 44 × 44 | `AdBannerView.swift:216` (`infoButtonSize = 44`), `:232` | `AdBannerUITests.testInfoButtonHitArea` | passed, both devices |
| **R5** | ⓘ at top-right: right edges within 1pt; `info.maxY <= ad.minY + 0.5` | same | `AdBannerUITests.testInfoButtonIsTopRight` | passed, both devices |
| **R6** | tapping ⓘ presents a sheet in the app | `AdBannerView.swift:210` — `.sheet` on the banner view itself | `AdBannerUITests.testInfoOpensPanelInApp` | passed |
| **R7** | panel shows ① ② ③; ⓘ reachable by its label in en / zh / zh-Hant | `AdInfoPanel.swift`; strings `ad.info.button`, `ad.panel.*` | `AdBannerUITests.testPanelHasThreeSections` | passed |
| **R8** | confirm → that page's banner 0pt, others untouched, back on relaunch | `AdReportStore.hide` (`:163`), `AdBannerView.adHeightToShow` first clause (`:144`) | `AdBannerUITests.testReportHidesOnlyThatPageUntilRelaunch` | passed, both devices |
| **R9** | a record is appended with page / reason / network / timestamp and survives a new store | `AdReportStore.record` (`:148`), `persist` (`:175`) | `AdReportTests` · "a report is recorded and read back" | passed |
| **R10** | the record carries no identifier — exactly four keys in the JSON | `AdReportRecord.encode` (`:48–54`) | `AdReportTests` · "the record has exactly four fields" | passed |
| **R11** | the store makes no network call | — | source rule: `grep -nE 'URLSession\|URLRequest\|NWConnection\|CKContainer\|WebKit' Mornix/Core/Persistence/AdReportStore.swift` → **0** | 0 |
| **R12** | a fresh store has `hiddenPages.isEmpty` even with a non-empty log | `AdReportStore.init` (`:131–138`) — nothing restores the hide | `AdReportTests` · "a relaunch forgets the hide but keeps the log" | passed |
| **R13** | the log is capped at 20, oldest dropped | `AdReportStore.capacity` (`:110`), `record` (`:156–158`) | `AdReportTests` · "the log keeps the newest twenty" | passed |
| **R14** | a hidden page sends no new request | `AdBannerView.swift:292` — `guard width > 0, canRequestAds, !isHidden` | `AdBannerTests` · "a reported page sends no request" (`:378`) | passed; skipped with `MX_ADS=0` |
| **R15** | all 17 new keys exist and are non-empty in three languages | `scripts/gen-strings.py:229–246` | `LocalizationTests` — `keys.count == 170` and the 17 keys named | passed |
| **R16** | with `MX_ADS=0`: no ⓘ, no panel, no Settings row | `AdInfoPanel`, the ⓘ and the row are inside `#if ENABLE_ADS` | **cannot be asserted in the ads-off build** — see the note | see the note |
| **R17** | Settings "About ads" opens the same panel; confirm from there hides nothing | `SettingsView.swift:239–259`, `AdInfoPanel(page: nil, adNetwork: nil)` | `AdBannerUITests.testSettingsAboutAdsOpensPanelWithoutHiding` | passed |

**R16, stated plainly.** The M12 tests of `AdBannerUITests.swift` are inside `#if ENABLE_ADS` (as is all of that file
but one M11 `#else` twin — Deviation 7), and the two identifiers `mx.adInfo` / `mx.settings.aboutAds` do not exist in
an ads-off binary, so there is nothing to compile the assertions against. The brief allows this outcome ("or state in
the report that they cannot be asserted in the ads-off build"). What *is* shown: in the `MX_ADS=0` cold run the only
`AdBannerUITests` test compiled is the `#else` twin of `testFramesForTheReportTable` (M11's), and on the Release
binaries `mx.settings.aboutAds` reads 2 with ads on and **0** with ads off, `mx.adPanel` 20 and **0** (the table under
"Release").

### The three cold runs

| Run | Device | Build | Total | Passed | Failed | Expected failures | Skipped | Source compile diagnostics |
|---|---|---|---|---|---|---|---|---|
| 1 | iPhone SE (3rd gen) | ads on | **540** | 538 | 0 | 2 | 0 | 1 warning, 0 errors |
| 2 | iPhone 18 Pro | ads on | **540** | 539 | 0 | 1 | 0 | 1 warning, 0 errors |
| 3 | iPhone SE (3rd gen) | `MX_ADS=0` | **528** | 521 | 0 | 2 | 5 | **0 warnings, 0 errors** |

**Expected and observed.** Baseline 523 + 17 new = **540** on both ads-on runs; observed 540 / 540. The 17: 5 in
`AdReportTests`, 2 in `AdBannerTests` (`contentRating`, `reportedPageSendsNoRequest`), 10 in `AdBannerUITests`.
Ads off, baseline 521 + **7** = **528**; observed 528. The 7: the 5 `AdReportTests` (the store is compiled in every
configuration) plus the two `#if !ENABLE_ADS` `.disabled` twins of `contentRating` and `reportedPageSendsNoRequest`,
which are counted in the total and reported as skipped. So **528 = 521 passed + 0 failed + 2 expected failures + 5
skipped**. The 5 skipped are those two and the 3 of M11 (`constants`, `banner alone asks for 0…`, `no request without
consent…`), each logged with its reason (`/tmp/m12-final-noads.log` L2298–2315). The 10 UI tests of M12 are not
compiled with ads off, and `AdBannerUITests` goes from 14 tests to 1 — its `#else` twin of
`testFramesForTheReportTable`, which is M11's — so XCTest runs 123 and not 135.

Breakdown, read from each log's summary lines:

- **Run 1 (SE, ads on)** — `/tmp/m12-final-se.log`, 08:40–09:33. Swift Testing `Test run with 405 tests in 34
  suites passed` (L3155). XCTest `Executed 135 tests, with 0 failures` (L19605). 540 = 405 + 135.
- **Run 2 (18 Pro, ads on)** — `/tmp/m12-final-18pro.log`, 09:34–10:25. `Test run with 405 tests in 34 suites
  passed` (L3156). `Executed 135 tests, with 0 failures` (L18943). 540 = 405 + 135.
- **Run 3 (SE, `MX_ADS=0`)** — `/tmp/m12-final-noads.log`, 10:25–11:08. `Test run with 405 tests in 34 suites
  passed` (L3045), of which **5 skipped**. `Executed 123 tests, with 0 failures` (L16117). 528 = 405 + 123.

**The xcresult test trees** were walked and only `Test Case` nodes counted: 540 / 540 / 528 nodes, and **no leaf is
anything but Passed, Skipped or Expected Failure**. The expected failures are `main`'s own, untouched by this branch:
`testGrantScheduleEditAndDeleteThroughRealAlarmKit` (simulator AlarmKit; both devices) and, on the SE,
`testLongCityNameWrapsInsteadOfTruncating` (the M7 report's known defect 1).

**Crashes, restarts, sandbox errors — all three runs:** `TEST FAILED` 0, `Restarting after unexpected exit` 0,
`Early unexpected exit` 0, `.ips` 0, `sandbox_apply` 0, `Fatal error` 0, `EXC_` 0.

**Warnings, unfiltered (`grep -c 'warning:'`): 6 / 6 / 4.** Listed:
1–2. `AdBannerView.swift:306:25: 'currentOrientationAnchoredAdaptiveBanner(width:)' is deprecated` — the known M11
line (it moved from `:206` to `:306` because M12 added code above it; the warning is the same one, and the user knows
it). Counted twice because the compiler prints the diagnostic and its caret line.
3. `appintentsmetadataprocessor … Metadata extraction skipped` — a build-tool note, `main`'s.
4–6. `AlarmSoundUITests` × 3 — "This method can lead to UI unresponsiveness if called on the main thread", the
M10-B lines the M11 report records as `main`'s own.
Run 3 has only 2–6's subset (4): no SDK is compiled, so line 1 does not exist. **None of the warnings comes from
M12 code.**

**Runtime `error:` lines, not compile errors: 2 / 2 / 0** — `Synchronous remote object proxy returned error: …
com.apple.commcenter.coretelephony.xpc … No such process`. The Google SDK looking for the telephony service a
simulator does not have; the M11 report §9.3 records the same 2 lines. Zero in the ads-off run because the SDK is not
compiled. Listed so the next reader does not take them for a regression.

### Release, both configurations (brief §4.5)

Fourth and fifth fresh DerivedData directories (`/tmp/dd-m12-rel-{on,off}`, shown empty 11:09:34),
`-configuration Release`, signing off. Notes `scratch/m12/logs/release.meta`, logs `release-ads-{on,off}.log`.

| Configuration | Result | `warning:` / `error:` (unfiltered) | What the `warning:` lines are |
|---|---|---|---|
| default (ads on) | **BUILD SUCCEEDED**, exit 0 | 4 / 0 | one diagnostic — the M11 deprecation at `AdBannerView.swift:306` — compiled once per slice, **x86_64 and arm64**, each with its caret line. The same line the Debug runs report; none from M12 code. |
| `MX_ADS=0` | **BUILD SUCCEEDED**, exit 0 | **0 / 0** | — |

**No Debug seam in the Release binary.** The brief's check, as specified — `strings -a <app>/Mornix | grep -c` for
`mxAdBannerHeight`, `mxSeed`, `mxTab`, `debugSetCanRequestAds`: **0 / 0 / 0 / 0** in both binaries. **But a 0 from
`strings` is not always proof, and I checked where it is before leaning on it** (`scratch/m12/logs/release-short-ids.txt`,
`release-bytesearch.txt`): a Swift string of at most 15 bytes *can* be stored inline, in which case it never occurs as
bytes in the file and `strings` and a raw byte search both read **0 whether or not it exists**. `mxSeed` (6), `mxTab`
(5), `mx.adInfo` (9) and M11's own `mx.adBanner` (11) are in that size range and all read 0 in a binary that uses them.
So **for `mxSeed` and `mxTab` the `strings` 0 carries no weight of its own**; what carries weight is the source: every
line that reads `-mxTab` / `-mxSeed` is inside `#if DEBUG` (`MornixApp.swift:349, 388, 408, 411, 446, 479`), as are
`mxDebugAdBannerHeight` (`MxEnvironment.swift:124–148`), `debugSetCanRequestAds` (`MxAdClient.swift`, `#if ENABLE_ADS`
then `#if DEBUG` at `:176`) and the view's `debugHeight` (`AdBannerView.swift:123`). The two long names,
`mxAdBannerHeight` (16) and `debugSetCanRequestAds` (21), cannot be inlined, so for those two the 0 *is* a real
absence. In the next table three of the four `strings` rows (`mx.settings.aboutAds` 20 bytes,
`myadcenter.google.com` 20, `maxAdContentRating` 18) are long enough that their 0 is a real 0. `mx.adPanel` is only 10
bytes and is kept on a different footing: it *is* found — 20 lines — in the ads-on binary, so it is not inlined, and
its 0 with ads off goes with the source, the whole panel being inside `#if ENABLE_ADS` (`AdInfoPanel.swift:2`).

| `strings -a` count (lines) | ads on | `MX_ADS=0` |
|---|---|---|
| `mx.adPanel` | 20 | **0** |
| `mx.settings.aboutAds` | 2 | **0** |
| `myadcenter.google.com` | 2 | **0** |
| `maxAdContentRating` | 8 | **0** |
| `nm` symbols matching `adreport` (case-insensitive) | 388 | 240 |

The 240 with ads off are `AdReportStore`'s own, as intended — the store is compiled in every configuration and only
the panel (inside `#if ENABLE_ADS`) is gone. **What this build adds over the baseline:** the `#else` branches and the
`#if DEBUG` blocks M12 touched all compile in Release; the coordinator had built `1111db2` in Release but nothing of
M12's had been compiled there before these two runs. **One method note for whoever writes the next brief:** §4.5 asks
for `strings` on four names, two of which it cannot see; the Release check that actually bites is that the build
succeeds and that the source guards are where they are.

## Placement

Frames in points, screen coordinates, read by `testFramesForTheReportTable` (`M12-PLACE` lines) under a
`-mxAdBannerHeight 60` launch — the UI tests never get a real ad. "Intersection" is the test's own geometric check.

| Device | Page | Ad frame (`mx.adBanner`) | ⓘ frame (`mx.adInfo`) | Intersection | Hit area | Right edges |
|---|---|---|---|---|---|---|
| SE (2×, 375pt) | alarms | `(16, 516, 343 × 60)` | `(315, 472, 44 × 44)` | none | 44 × 44 | 359 / 359 |
| SE | world clock | `(16, 516, 343 × 60)` | `(315, 472, 44 × 44)` | none | 44 × 44 | 359 / 359 |
| SE | stopwatch | `(16, 516, 343 × 60)` | `(315, 472, 44 × 44)` | none | 44 × 44 | 359 / 359 |
| 18 Pro (3×, 402pt) | alarms | `(16, 723, 370 × 60)` | `(342, 679, 44 × 44)` | none | 44 × 44 | 386 / 386 |
| 18 Pro | world clock | `(16, 723, 370 × 60)` | `(342, 679, 44 × 44)` | none | 44 × 44 | 386 / 386 |
| 18 Pro | stopwatch | `(16, 723, 370 × 60)` | `(342, 679, 44 × 44)` | none | 44 × 44 | 386 / 386 |

The ⓘ's bottom edge is the ad's top edge on both devices (SE 472 + 44 = 516; 18 Pro 679 + 44 = 723) and its right
edge is the ad's — the full-height offset of §0. On the 3× screen the 44pt views read back `44.0` here, so the
`>= 44 − 0.5` allowance was not needed this time; the assertions keep it (AGENT-GUIDE §3.3).

**After a report (R8), SE:** banner frame `(16, 584, 343, 60)` — its origin is now the tab bar's top, i.e. it is laid
out at 0pt — scroll area `(0, 0, 375, 667)` fills the screen, ⓘ `exists == false` (`MX-M12-HIDE` line). 18 Pro: banner
`(16, 791, 370, 60)`, scroll `(0, 0, 402, 874)`, ⓘ `false`. *A caveat on that frame, learned here:* XCUITest reports the
height of the UIKit `BannerView`, which keeps its intrinsic height after the SwiftUI view collapses to 0, so
`bannerIsShowing` (M11's `exists && frame.height > 0.5`) cannot tell "hidden" from "showing" in this one
state. R8 therefore asserts on the scroll area's frame and the ⓘ's absence, not on `bannerIsShowing` — the file
comment says so.

**With a real ad** (no `-mx*` argument, SDK started, Google's sample unit; nothing was tapped): the same geometry —
ⓘ clear of the ad rectangle, above its top-right corner, on the SE and the 18 Pro. `docs/reports/m12-screenshots/
m12-{se,18pro}-realad-*.png`.

## Contrast

The ⓘ glyph is `Color.mxInk2` on `Color.mxBackground` (`AdBannerView.swift:231`); both are design tokens, no literal
colour. Relative luminance per WCAG 2.x, sRGB components read from the asset catalog's `Contents.json` (three
decimals, not rounded to 8-bit first):

| Token | Appearance | RGB | Ratio on `MxBackground` |
|---|---|---|---|
| `MxInk2` | light | 0.400, 0.376, 0.353 on 0.969, 0.953, 0.925 | **5.616 : 1** |
| `MxInk2` | dark | 0.671, 0.647, 0.604 on 0.071, 0.086, 0.125 | **7.392 : 1** |
| `MxInk3` (not chosen) | light | 0.459, 0.431, 0.400 | 4.548 : 1 |
| `MxInk3` (not chosen) | dark | 0.580, 0.553, 0.514 | 5.510 : 1 |

Both tokens clear 4.5 : 1 in both appearances; `MxInk2` was chosen for the larger margin. (Rounding the components to
8-bit first gives 5.608 / 7.388 — the same conclusion; the unrounded figures are the ones reported.)

## Mutations

On the final tree. Pristine copies in `scratch/m12/final/` (taken after the last code edit, md5 in
`scratch/m12/final-md5.txt`); each anchor was read from the file and **asserted to match exactly once** before
anything was written. Serial, one `xcodebuild` at a time, SE, one DerivedData (`/tmp/dd-m12-mut`). The named test
plus its whole suite were run; every restore copied the pristine file back and was verified by md5. Logs
`scratch/m12/mut/`, results `/tmp/m12-mut-<id>.xcresult`.

| # | Rule | Mutation (file) | Tests run | Result | Caught by | md5 before → mutated → restored |
|---|---|---|---|---|---|---|
| 1 | R1 | delete the `maxAdContentRating` line (`MxAdClient.swift`) | 10 | **failed**, 9 / 1 | `ads are capped at parental guidance` | `d427b5bb` → `634dac5e` → `d427b5bb` |
| 2 | R1 | `.parentalGuidance` → `.teen` (`MxAdClient.swift`) | 10 | **failed**, 9 / 1 | `ads are capped at parental guidance` | `d427b5bb` → `946e5224` → `d427b5bb` |
| 3 | R2 | draw the overlay regardless of `adHeightToShow` (`AdBannerView.swift`) | 14 | **failed**, 11 / 3 | `testInfoButtonAbsentWithoutAd`, `testNoAdReservesNothingOnEveryTab`, `testReportHidesOnlyThatPageUntilRelaunch` | `b0d794e7` → `4b371f74` → `b0d794e7` |
| 4 | R3 | offset 0 — the button sits on the ad (`AdBannerView.swift`) | 14 | **failed**, 12 / 2 | `testInfoButtonNeverOverlapsAd`, `testInfoButtonIsTopRight` | `b0d794e7` → `de10b6a1` → `b0d794e7` |
| 5 | R4 | frame 44 × 44 → 24 × 24 (`AdBannerView.swift`) | 14 | **failed**, 12 / 2 | `testInfoButtonHitArea`, `testInfoButtonIsTopRight` | `b0d794e7` → `82d5b24d` → `b0d794e7` |
| 6 | R5 | `alignment: .topTrailing` → `.topLeading` (`AdBannerView.swift`) | 14 | **failed**, 13 / 1 | `testInfoButtonIsTopRight` | `b0d794e7` → `8a3c6a1a` → `b0d794e7` |
| 7 | R8 | skip the `hiddenPages.insert` (`AdReportStore.swift`) | 19 | **failed**, 17 / 2 | `a relaunch forgets the hide but keeps the log`, `testReportHidesOnlyThatPageUntilRelaunch` | `389d79ba` → `01e61979` → `389d79ba` |
| 8 | R9 | `record` does not call `persist()` (`AdReportStore.swift`) | 5 | **failed**, 1 / 4 | 4 of `AdReportTests` | `389d79ba` → `d4fc5b12` → `389d79ba` |
| 9 | R9 | `persist()` writes nothing (`AdReportStore.swift`) | 5 | **failed**, 1 / 4 | 4 of `AdReportTests` | `389d79ba` → `d3f77c25` → `389d79ba` |
| 10 | R10 | add an identifier field, **encoded** (`AdReportStore.swift`) | 5 | **failed**, 4 / 1 | `the record has exactly four fields` | `389d79ba` → `360df5d0` → `389d79ba` |
| 11 | R12 | persist `hiddenPages`: written on hide **and** read back in `init` (`AdReportStore.swift`) | 5 | **failed**, 4 / 1 | `a relaunch forgets the hide but keeps the log` | `389d79ba` → `0fcbb6e8` → `389d79ba` |
| 12 | R13 | `capacity` 20 → 50 (`AdReportStore.swift`) | 5 | **failed**, 4 / 1 | `the log keeps the newest twenty` | `389d79ba` → `d2334cc8` → `389d79ba` |
| 13 | R14 | drop `!isHidden` from the first guard (`AdBannerView.swift`) | 10 | **failed**, 9 / 1 | `a reported page sends no request` | `b0d794e7` → `40f0a3b1` → `b0d794e7` |
| 14 | §4.9 | the buttons side by side at accessibility sizes too (`AdInfoPanel.swift`) | 14 | **failed**, 13 / 1 | `testPanelAtLargestDynamicType` | `936e733e` → `ef8c4576` → `936e733e` |

**14 of 14 killed.** Every md5 is the first 8 hex digits; the full values are in `scratch/m12/mut/mutations.tsv`,
and every "before" and "restored" equals the pristine copy of its file (`scratch/m12/final-md5.txt`).

**Mutation 14 is the one worth reading.** With the buttons put back in an `HStack`, the test failed at
`AdBannerUITests.swift:747`: `("584.0") is less than ("632.5") — at ax5 the buttons are side by side (cancel (16.0,
579.0, 165.5, 54.0), confirm (193.5, 584.0, 165.5, …))`. Each button was 165.5pt wide — half the panel. That is the
layout that drew "Hide thi…" in the first screenshots. The assertion that replaced a `label == "Hide this ad"` check
is the one that turns red; the label check passed on the same broken layout (an accessibility label is always the
whole string, whatever is drawn), which is why it was replaced.

**The two ineffective mutations, kept in the record.** My first R10 added a bare `let deviceIdentifier` to
`AdReportRecord` and my first R12 only *wrote* `hiddenPages` to defaults without reading it back. Both ran 5 tests,
both passed 5 / 5, and both "survived" (`389d79ba` → `aa45d5d3` → `389d79ba` and `389d79ba` → `701238c3` →
`389d79ba`, the same three rows in `mutations.tsv` as every other). Neither changed anything a test could see:
`AdReportRecord` has a hand-written `encode(to:)` (so that `nil` is an explicit `null`), which encodes only the four
keys it names, and a store that writes a key nobody reads behaves exactly as before. Those two survivors say nothing
about the tests; they say the mutations were wrong. Rewritten to do what the rule forbids — the fifth key *encoded*,
the hide *restored* on init — both failed on exactly the test that holds the rule (rows 10 and 11). One intermediate
R10 did not compile (`ExtraKeys` is not a `CodingKeys`; `389d79ba` → `61f62ec7` → `389d79ba`, 0 tests ran); it is
recorded as INVALID, not as a kill.

**After the restore:** all five product files md5-identical to the pristine copies; no mutation text left in `Mornix/`
(`adReport.hidden`, `ExtraKeys`, `deviceIdentifier`: 0). **The three suites re-run on the restored code: 29 / 29
passed** (`AdReportTests` 5 + `AdBannerTests` 10 + `AdBannerUITests` 14, `/tmp/m12-aftermut.xcresult`,
`scratch/m12/mut/after-mutation-rerun.log`) — the last thing compiled before that re-run was a mutation, so without
it "all passed" would have described a mutated product.

## Existing tests changed

Brief §3.4 allows a change only where a failure has a reason stateable in one sentence, and only the assertion. Each
line:

| Test / helper | Change | The one-sentence reason |
|---|---|---|
| `AdBannerTests.hosted(_:debugAdHeight:reports:)` | new optional `reports:` parameter, and the environment now always carries an `AdReportStore` | `AdBannerView` reads `AdReportStore` from the environment; a hosted banner without one traps. |
| `AdBannerTests.hostedBanner(…, reports:)` | new optional `reports:` parameter, passed through | the R14 test needs to hand the banner a store whose page is hidden. |
| `AlarmListLayoutTests.page(...)` | one line: `.environment(AdReportStore(...))` | the Alarms page hosts a banner, same reason as above. |
| `LocalizationTests` key count | `153` → `170`, arithmetic comment extended; plus an explicit assertion that the 17 M12 keys are non-empty in each language (R15) | the branch adds 17 keys. |
| `LocalizationTests` glyph lists | `simplifiedOnlyGlyphs` loses 保 配 置; `traditionalOnlyGlyphs` loses 符; comments say why | these four characters are the same in both scripts (the system `Hans-Hant` transform leaves them unchanged while it rewrites 钟/设/时/闹), so they cannot mark a string as belonging to one script; the owner-approved zh-Hant `ad.panel.about` uses 保持 and 位置, and the test failed on them. |
| `AdBannerUITests.launch(tab:seed:extra:lang:ad:theme:)` | `theme:` parameter added; `zh-Hant` accepted as a `-mxLang` value | the panel has to be captured in both themes and all three languages (§4.8). |
| `AdBannerUITests.testNoAdReservesNothingOnEveryTab` | extended per R16 (ads-on build only) | the brief asks for it. |
| `DynamicTypeUITests` — the `settings` page | `mx.settings.language` moved from `primary` to `atBottom` | at `.accessibility1` on the SE it is under the floating tab bar once the "About ads" row is in. |

**The `DynamicTypeUITests` change is a trade-off, with the numbers.** On the SE at `.accessibility1`, on the baseline
(without "About ads"), the Language row already sat **0.5pt** above the tab bar: frame `(16.0, 531.5, 343.0, 52.0)`,
tab bar top 584.0 — measured with the row temporarily removed and the probe then reverted (both md5-verified). The
new row is 52.5pt with its divider, so the Language row now starts at y = 584.0: **it needs one scroll at
`.accessibility1` and above.** At the four sizes below, it is still reachable without a scroll, with 68.5–106pt to
spare. So the `primary` guarantee for `mx.settings.language` is **given up from `.accessibility1` up** on a 375pt
phone. The test did not lie before and does not now; it asserts less. **The alternative the owner can choose
instead:** move "About ads" below the general group — under the language / hour-cycle / appearance rows — which
restores `primary`. That is a product decision; the coordinator has put it to the owner. If the answer is "move it",
it is a small follow-up with its own re-runs.

## Deviations from the brief

The table is every place the delivered tree does not do what the brief says. What follows the table is **not**
deviation: three notes on how the verification went — kept here, under the last heading that fits, because the brief
fixes the report's headings.

| # | The brief | What was done | Why |
|---|---|---|---|
| 1 | §2.2.1 "offset upward by about half its own height, so that its bottom edge meets the ad's top edge" | offset by the **full** height (44pt) | the two halves of the sentence contradict each other; half puts the ⓘ on the ad, which the next paragraph and R3 forbid, and R5's bound `info.maxY <= ad.minY + 0.5` requires the full offset. |
| 2 | §2.2.2 (c) dismiss, (d) "show the toast" | **no toast**; section ③ is replaced in place by the confirmation block | §2.2.4 overrides §2.2.2's (d) in the same brief ("the sheet does **not** dismiss into a toast"); a toast is one key and cannot carry a `Link`. `ToastCenter` is untouched. |
| 3 | §2.2.3 `MxAdUnit.Page` used as a raw value | `enum Page: String, CaseIterable` (was `CaseIterable` without a raw value) | the record stores the page's raw value. |
| 4 | §2.2.3 "a JSON array … `Codable`" | `AdReportRecord` has a hand-written `init(from:)` / `encode(to:)` and a private `NullEncodable` | the synthesised `Codable` drops a `nil` optional, so the key set of a record would depend on its values; "exactly four fields" (R10) is asserted on the JSON. |
| 5 | §2.2.5 `if store.hiddenPages.contains(page) { return 0 }` | `if isHidden { return 0 }`, with `isHidden` a computed property | same clause, same position (the very first); the property is also what is passed to the representable. |
| 6 | §3.1 R16: extend `testNoAdReservesNothingOnEveryTab` with two `exists == false` assertions | done in the ads-on branch; **not assertable** with `MX_ADS=0` | the identifiers do not exist in that binary; the brief's own alternative is taken (see Acceptance). |
| 7 | §3.1 R16 and §4.4: "`AdBannerUITests` … the whole file is inside `#if ENABLE_ADS`; with ads off it is not compiled" | with ads off **one** test of the file is compiled: the `#else` twin of `testFramesForTheReportTable` | that twin is M11's (it prints the report's no-ad lines) and is on `main`. The brief's statement is not true of the file as it is, so the ads-off run has 123 UI tests, not 121. |
| 8 | §3.1 R8: "assert `bannerIsShowing` is `true` on the reported page" after relaunch | asserted on the ⓘ's presence and the scroll area's frame instead | `bannerIsShowing` reads `mx.adBanner`'s height, and XCUITest reports the UIKit view's intrinsic height even after the SwiftUI view is 0pt — it stays true when the banner is hidden, so it cannot be the signal (file comment, and Placement). |
| 9 | §3.4: "a new row … may shift `mx.settings.share` down … `atBottom`" | the row that actually crossed the tab bar was **`mx.settings.language`** (`primary`), not `share` | measured: `share` was already `atBottom`; `language` was the one at 0.5pt. Changed accordingly. |
| 10 | §4.9 "no truncation, the sheet scrolls, every button stays ≥ 44pt … a frame assertion on `mx.adPanel.confirm`" | the two bottom buttons **stack vertically** from `.accessibility1` up (`dynamicTypeSize.isAccessibilitySize`); the frame assertion is on their *shape* | `MxDialogButton` is single-line by design; two of them side by side leave each half the panel, and at ax5 "Hide this ad" drew as "Hide thi…". §2.2.4 says fix the layout, not the words. The first assertion (`label == "Hide this ad"`) passed on the broken layout and was replaced (Mutations, row 14). |
| 11 | — | the ⓘ glyph is `MxInk2` (the brief offered `MxInk2` or `MxInk3`) | both clear 4.5 : 1; `MxInk2` has the larger margin (Contrast). |

**A process note on the screenshots, not a deviation.** §4.8 says look at every one. On the first pass I looked at the
SE ax5 image and did not see that "Hide this ad" was drawn as "Hide thi…"; the truncation was found on a second,
word-by-word pass, after the test had been written to assert the *label* (which is always complete). The buttons
were then stacked and the assertion replaced with the shape check that fails on the old layout. All 17 images per
device were looked at again on the final tree; both ax5 images show the title complete.

**A second process note — the ax5 check was too narrow, and was widened.** §4.9 names one image,
`m12-se-panel-en-ax5.png`, and that was all that had been looked at at that size. The reason given for stopping
there — that the English title is the longest, so it is the worst case — **was wrong**: `隐藏这条广告` is six
full-width characters and is the *wider* title, not eleven Latin ones. So the reason list was captured at ax5 in zh
and zh-Hant as well, with a temporary probe (the steps of `testPanelAtLargestDynamicType` with the language as a
parameter; the UI-test file was restored afterwards and is md5-identical to the delivered one, `8734edb6…`, with
0 probe markers left). Then the **confirmation block** at ax5 in **dark**, which nothing had looked at either. All
**looked at, not inferred** — 9 probe images looked at one by one, 7 of them in `docs/reports/m12-screenshots/`;
`scratch/m12/probe-ax5-zh/` holds the images, the four logs and the frames:

| At ax5 | SE (panel 343pt wide) | 18 Pro (panel 370pt wide) |
|---|---|---|
| Reason list, zh / zh-Hant, light | `隐藏这条广告` / `隱藏這則廣告` complete; 4 reasons one line each; confirm `(16, 579, 343, 54)` | same, complete; confirm `(16, 752, 370, 54)` |
| Confirmation block, zh / zh-Hant / en, dark | note complete, link row wraps to 2 lines, `Done` / `完成` complete `(16, 579, 343, 54)` | note complete, link 1 line (zh / zh-Hant) or 2 (en), `Done` complete `(16, 752, 370, 54)` |

Images `m12-{se,18pro}-panel-{zh,zh-Hant}-ax5.png` and `m12-se-confirmed-{en,zh-Hant}-ax5-dark.png`,
`m12-18pro-confirmed-zh-ax5-dark.png`. **Nothing is truncated.** One thing seen and left alone: where the link row
wraps to two lines, its `↗` icon stays centred against the whole row and so sits beside the second line, not the
first. It does not overlap or clip anything and the row is one 44pt+ target; it is the row's existing
`HStack(alignment: .center)` behaviour, not something M12 introduced — recorded, not changed.

**And the last thing compiled is the delivered tree.** The probes above were built into the same DerivedData the
mutations had used, so afterwards the three M12 suites were run once more on the delivered tree from a **fresh**
directory (`/tmp/dd-m12-final-check`, shown empty 12:49; SE): **29 = 29 passed / 0 failed / 0 skipped** — Swift
Testing `15 tests in 2 suites passed` (`AdReportTests` 5 + `AdBannerTests` 10), XCTest `Executed 14 tests, with 0
failures` (`AdBannerUITests`), 0 probe tests in the run. The five product files and the UI-test file were md5-identical
to the pristine copies at run time (`scratch/m12/logs/final-check-se.{log,meta}`,
`scratch/m12/xcresults/final-check-se.xcresult`). `warning:` 3 (the M11 deprecation and its caret line,
`appintentsmetadataprocessor`) and `error:` 2 (coretelephony), all listed above as pre-existing; `TEST FAILED`,
`Restarting`, `.ips`: 0.

## What was not verified

- **Live ad units.** `MxAdUnit.useLive = false` (M11). Every ad ever rendered by this app is Google's *sample*
  creative. **Whether a live creative carries its own AdChoices / report entry — and so whether the app's ⓘ sits
  next to one — is not verified.** The sample banners have none.
- **The content rating in effect on a live request.** R1 reads `requestConfiguration.maxAdContentRating` back; it
  does not and cannot show that Google served only PG creatives. That is the SDK's and the network's behaviour.
- **Real device.** All runs are simulators. The ⓘ's 44pt hit area, the sheet and the hide were not tried with a finger.
- **VoiceOver.** The ⓘ is a real `Button` with a localised label and the panel's rows carry identifiers, but the
  panel was **not** walked with VoiceOver on; `AccessibilityUITests` (M6) does not cover the sheet.
- **`privacyOptionsRequired == true`.** On a simulator outside the EEA the UMP form is not required, so the
  panel's "Manage ad preferences" row always took the `Link` branch. **The `presentPrivacyOptions()` branch was never
  executed** by any test or screenshot.
- **The hide across a real relaunch on a device** — R8's relaunch is `app.terminate()` + launch in XCUITest, and R12
  is a second store on the same defaults; both are faithful models, neither is the app's own relaunch on hardware.
- **`ageRestrictedTreatment`** was deliberately not set (the app is not child-directed); nothing asserts its absence
  beyond reading the file.
- **At ax5 only English is guarded by a test.** `testPanelAtLargestDynamicType` asserts its frames in English only.
  The zh / zh-Hant / dark / confirmation-block states at ax5 were **looked at** (the second process note under
  "Deviations") through a temporary probe that is **not in the delivered tree**, so nothing turns red if a future
  string change breaks them. What does guard them is the shape assertion — stacked, as wide as the panel — which is
  language-independent.
- **The 28 mis-listed glyphs** in `LocalizationTests` (next section) were left as they are; the test is green with
  them, and it will fail wrongly on the first string that uses one of them.

## For the project owner

**Privacy policy — a sentence to add** (the policy lives in `mornix-privacy`, not here): *Report records stay on the
device and contain no identifier.* In full: when a user reports an ad, Mornix stores one record in the app's own
defaults — a timestamp, which page the ad was on, the reason chosen, and the ad network's name — at most twenty of
them; it is never sent anywhere, and it contains no advertising identifier, no device identifier, no IP address and
no ad text.

**The "About ads" row and the Language row at large text sizes — a decision.** As built, "About ads" is the last
row of the permission card (brief §2.2.6). The cost, on a 375pt phone: from `.accessibility1` up, the Language row
needs one scroll ("Existing tests changed"). The alternative — "About ads" below the language / hour-cycle /
appearance rows — keeps every row reachable without a scroll at every size. Say which; if it is the alternative it
is a small follow-up change with its own re-runs.

**A pre-existing limit the same measurement exposes (M11, not M12 — recorded, not fixed).** The 0.5pt baseline margin
means that in the EEA, where the consent form makes `privacyOptionsRequired` true and the "Privacy options" row is
shown, **the Language row needs a scroll at `.accessibility1` even on the baseline.** Measured without that row
(simulator, no EEA consent form); the inference from the margin is arithmetic, not a measurement.

**`LocalizationTests` — 28 characters listed in the wrong table.** The two glyph lists name characters that are
supposed to occur in only one script; 28 of them are the same in both (confirmed with the system ICU transforms,
both directions, by me and independently by the coordinator). M12 removed the four its own strings tripped over;
**these 28 are untouched and are a separate task's input**:
- `simplifiedOnlyGlyphs` (the zh-Hant leak list), 13: 去周度建撤流添睡索累通里默
- `traditionalOnlyGlyphs` (the zh-Hans leak list), 15: 前原只合始字平往末格段版甚般部

**AdMob.** Nothing to configure there for the rating: the SDK setting "overrides any settings configured using the
AdMob UI". When live units are switched on (`useLive = true`), the cap travels with the request.

**App Store Connect.** Nothing new to declare for M12 itself. Still open from M11: the App Privacy labels are
unfilled, and the "Data Not Linked to You" question should be answered with the report records in mind — they are
stored in `UserDefaults` (reason CA92.1, already declared in `PrivacyInfo.xcprivacy`, which M12 did not change:
`NSPrivacyTracking` false, no collected data types, no tracking domains).
