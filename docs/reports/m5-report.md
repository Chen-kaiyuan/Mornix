# M5 report — Ad placeholder

> Branch `feat/m5-ad-placeholder` from `main` (`4da9204`). **Local commit only — not pushed, no PR, not merged.**
> Written by the implementation agent. Every number below was read off a log or a pixel in this run; nothing is carried over from an earlier report.
> SE simulator `2605EAC5-D586-46F7-B730-F7172AA397E5` only.

## 0. Summary

| Item | Result | Evidence |
|---|---|---|
| Tab bar, ads on vs off | **Identical to the point**: `0, 584, 375×83` in both builds, on all four tabs | §Tab bar coordinates |
| Content area | Ads on **516pt** tall, ads off **667pt**; the banner block takes **68pt** above the tab bar | §Tab bar coordinates |
| Contrast, `MxAdInk` on `MxAd` | **8.16:1** light, **11.51:1** dark (≥ 4.5 required) | §Contrast |
| Unit tests, ads on | **230 tests / 21 suites: 229 passed, 1 failed** — a pre-existing test that fails identically on untouched `main` | §Builds and tests |
| UI tests, ads on | **25 / 25** | §Builds and tests |
| Unit tests, ads off | **230 / 21: 229 passed, 1 failed** — the same test | §Builds and tests |
| UI tests, ads off | **24 / 24** | §Builds and tests |
| Warnings | **0 / 0** (both patterns, both test logs and both Release logs) | §Builds and tests |
| Release builds | `MX_ADS=1` and `MX_ADS=0`: **BUILD SUCCEEDED**; debug markers 0 / 0 / 0 in both binaries, after confirming the `.app` was produced | §Builds and tests |
| Screenshots | **6**, pixel check **6 / 6**, 3 on/off pairs compared | §Screenshots |

**The one thing to know**: the `MX_ADS` acceptance holds and is measured. The test suite is not fully green — one M1 unit test, `AlarmAuthorizationTests.streamUpdates()`, fails in a cold full run **on `main` too** (control run below). It is not caused by M5 and was not fixed (out of scope). See "Deviations from the brief" §1.

---

## Acceptance

One row per AGENT-GUIDE §5 M5 bullet.

| # | Acceptance | Result | Evidence |
|---|---|---|---|
| 1 | 开/关两种构建下，三页底部内容与标签栏坐标一致（标签栏贴底不变） | **Pass** | Both builds launched on the SE from one commit; the tab bar frame is `0, 584, 375×83` in each, on every tab; its bottom edge is the screen's bottom edge (667). The scroll area ends 68pt above the tab bar's top with ads on and at the screen's bottom with ads off. Numbers in "Tab bar coordinates, ads on vs off"; pixel half in §Screenshots (capsule rim on rows 583.5 / 646.0pt in all six shots). |
| 2 | 设置页、编辑器、响铃页在任何状态下都不出现广告位 | **Pass** (one limit, stated) | Settings: `AdBannerUITests.testTabBarAndScrollAreaFramesOnEveryTab` — no `mx.adBanner`, scroll area runs the full 667pt (ads on). Permission flow: `testBannerIsOnThreeTabsAndNowhereElse` in the `notDetermined` and `denied` states — no banner. Editor: the sheet adds no second banner, and the page's banner is not hittable behind it. Ringing page: no banner is *hittable*. **Limit**: an XCUITest query sees through a `fullScreenCover`, so the tree cannot prove absence on the ringing page; M2's pixel checker is what proves the cover. |
| 3 | 广告标识文字对比度 ≥ 4.5:1 | **Pass** | 8.16:1 light, 11.51:1 dark — §Contrast. Asserted by `AdBannerTests.labelContrast` in both configurations. |
| 4 | `docs/reports/m5-report.md` | **Pass** | This file. |

**Task 1** (banner on exactly three pages) — `MxPageScaffold(showsAd:)` is `true` on the three tab roots and `false` on Settings; the editor, permission flow and ringing page do not use `MxPageScaffold`. Unchanged by M5; asserted by the UI tests above and by the existing `AdBannerTests."real tab roots: ad fill appears on three tabs and never on Settings"`.

**How acceptance 1 is read.** "三页底部内容与标签栏坐标一致" is taken as: the *tab bar's coordinates* are identical in the two builds (they are, to the point), and the three pages' content differs by exactly the banner's block, 68pt measured from the tab bar's top edge, with everything above it unchanged. The bottom content cannot be literally identical across the switch — one build has a banner there and the other does not — which is what the switch is for. If the coordinator meant a stricter reading, the numbers to decide it are all in the next section.

**Task 2** ("广告 / Ad" label, `MxAd` fill) — unchanged by M5. `ad.label` is `Ad` / `广告` in the string table; the fill is `Color.mxAd`. Asserted by the existing `AdBannerTests."the ad label is 广告 / Ad"`.

**Task 4** (single entry point, interface documented) — §SDK seam.

---

## Tab bar coordinates, ads on vs off

SE (375×667pt), light, English, frozen clock. Frames read through the accessibility tree by `AdBannerUITests.testFramesForTheReportTable`, compiled into both builds, each line logged as `M5-FRAMES`. `x,y,w×h`.

| | `MX_ADS=1` (default) | `MX_ADS=0` |
|---|---|---|
| **Tab bar frame**, alarms / clock / stopwatch / settings | `0.0,584.0,375.0×83.0` — identical on all four | `0.0,584.0,375.0×83.0` — identical on all four |
| **Tab bar minY** | 584.0 | 584.0 |
| **Tab bar maxY** | 667.0 (= screen bottom) | 667.0 (= screen bottom) |
| **Tab bar height** | 83.0 | 83.0 |
| **Scroll area**, each ad page | `0.0,0.0,375.0×516.0` | `0.0,0.0,375.0×667.0` |
| **Scroll area maxY**, each ad page | 516.0 | 667.0 |
| **Scroll area height** | 516.0 | 667.0 |
| **Banner** | `16.0,516.0,343.0×60.0` | — (not in the tree) |
| **Tab bar top − scroll maxY** | **68.0** | 584 − 667 = **−83.0** (the area carries on *under* the floating bar) |
| **Page title**, alarms | `16.0,29.5,92.0×41.0` | `16.0,29.5,92.0×41.0` |
| **Page title**, clock | `16.0,29.5,186.5×41.0` | `16.0,29.5,186.5×41.0` |
| **Page title**, stopwatch | `16.0,28.0,168.0×41.0` | `16.0,28.0,168.0×41.0` |

**The tab bar did not move by a single point**, and the content above the banner did not either: the three titles are identical in the two builds, and the pixel check finds the top 516pt identical in each on/off pair (bar the status-bar clock). Nothing had to be fixed in `MxPageScaffold`.

**Where the 68pt is — and where it is not.** The brief expected the scroll view's *height* to be 68pt larger with `MX_ADS=0`. It is **151pt** larger (667 − 516) = the banner block (68) **plus the tab bar's own height (83)**. The reason is that on iOS 26 the tab bar floats and every page is laid out *under* it: a page without a banner does not stop at the tab bar's top edge, it runs to the bottom of the screen. Settings shows the same thing inside a single build — no banner, scroll area `375×667` while the ad pages have `375×516`. The 68pt is therefore measured from the tab bar's top edge: with ads on the scroll area stops exactly 68pt short of it (584 − 516), which is the banner (60) plus its gap (8). Both numbers are asserted in `testTabBarAndScrollAreaFramesOnEveryTab`. The measurement is reported as taken; the brief's "68pt larger scroll view" does not describe this layout.

---

## Contrast

`MxAdInk` on `MxAd`, WCAG 2.x relative luminance / contrast ratio, from the asset catalogue:

| Appearance | `MxAdInk` | `MxAd` | Ratio | AA ≥ 4.5 | AAA ≥ 7 |
|---|---|---|---|---|---|
| Light | (74, 68, 59) | (241, 236, 226) | **8.16 : 1** | yes | yes |
| Dark | (228, 220, 203) | (38, 35, 28) | **11.51 : 1** | yes | yes |

Computed twice, independently: by the unit test through `TestColor.rgba` / `TestColor.contrast` (`MornixTests/TestSupport.swift`, resolving `UIColor(named:)` in the test host), and by re-implementing the same formula on the `Contents.json` of the two colour sets (8.1647 / 11.5054). Not a design-token defect — the assets were not touched and the test asserts normally, with no `withKnownIssue`.

For reference, `MxAdInk` on `MxAdBadge`: 7.18 light / 9.37 dark (not required; the label sits on `MxAd`).

The test, `AdBannerTests.labelContrast` — "the ad label reaches 4.5:1 on the ad fill in both appearances" — does not touch `AdBannerView`, so it is the same test in both configurations: 1 of the 230 unit tests in each run.

---

## SDK seam

`AdBannerView` is still a static placeholder; no SDK, no dependency, no stub protocol. M5 changed its structure and its documentation, not what it draws.

**What an integration replaces: `PlaceholderLabel`, and nothing else.** It is a nested `private struct` that today draws `Text("ad.label")` in `mxMicroInk3` / `Color.mxAdInk`. Swapping that one view for the SDK's banner view is the whole integration point.

**What must not change** (all still in `body`, around the replacement point):

| Piece | Value | Why |
|---|---|---|
| outer `frame(height: Self.height)` | 60pt | a banner is fixed at the bottom and never grows with its creative |
| `padding(.horizontal, Self.horizontalInset)` | 16pt | DESIGN.md §5 |
| `spacingToTabBar` | 8pt, applied by `MxPageScaffold` *below* the view | the banner never moves the tab bar |
| `#if ENABLE_ADS` around the whole type | — | `MX_ADS=0` must compile without the SDK's types |
| `accessibilityIdentifier("mx.adBanner")`, `accessibilityLabel(Text("ad.label"))` | — | the UI tests and the screenshot checkers find the banner by them |

**Product rules recorded in the file**, binding any integration (AGENT-GUIDE §2, DESIGN.md §7): fixed bottom banner only — no splash, no interstitial, no rewarded; the three pages and no others (never Settings, the editor, the permission flow or the ringing flow); hide on load failure without affecting any core function; no tracking identifier without a consent gate (noted, deliberately not implemented); and the "广告 / Ad" label stays visible for a real ad — advertisements must be recognisable as such.

One thing to flag for whoever integrates: today "hide on load failure" is a rule in a comment. The current code cannot fail to load (it draws a label), so there is no failure path to test. The rule becomes testable only with a real SDK behind `PlaceholderLabel`.

**No behaviour change** from the extraction: the views are the same modifiers in the same order, and every M0 `AdBannerTests` constant/geometry test still passes unmodified.

---

## Builds and tests

All from the final compiled sources — no `.swift` file, asset or project file changed after these runs. (Edits made later were to this report and to comments in the Python checker, neither of which Xcode builds.)

### Cold full test runs

Each into a directory created empty immediately before the run (`mkdir`, `ls -la` → `total 0`).

```
$ xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination 'platform=iOS Simulator,id=2605EAC5-D586-46F7-B730-F7172AA397E5' \
    -derivedDataPath <fresh>            # run 2 adds: MX_ADS=0
```

| | `MX_ADS=1` (default) | `MX_ADS=0` |
|---|---|---|
| Unit tests | **230 tests / 21 suites: 229 passed, 1 failed** | **230 / 21: 229 passed, 1 failed** |
| Failed unit test | `AlarmAuthorizationTests.streamUpdates()` | `AlarmAuthorizationTests.streamUpdates()` |
| UI tests | **25 executed, 25 passed, 0 failures** | **24 executed, 24 passed, 0 failures** |
| `Restarting after unexpected exit` | 0 | 0 |
| Crash reports for Mornix | 0 | 0 |
| `** TEST SUCCEEDED **` | **No — `** TEST FAILED **`, exit 65** | **No — `** TEST FAILED **`, exit 65** |

The recorded runs are the ones started under a normal machine load (1-min load average 5.8 and 7.8 on 8 cores). Two earlier ads-on cold runs taken while the host was at 1.5–2× overload (load average 12–17; another agent's simulator builds run on this machine) failed the same way **plus** one more: run 2 failed `StopwatchUITests.testLapsAreListedNewestFirstWithSplitAndTotal` (second split 1.63s against an upper bound of 1.50s — a `Thread.sleep(1.0)` plus a tolerance, overrun by 130ms). All three logs are kept.

**Counts.** Unit 230 = M3's 229 + `labelContrast`. Static `@Test` count per file matches: 230, 21 `@Suite`s. UI 25 = M3's 22 + `AdBannerUITests` 3; with `MX_ADS=0` it is 24 because `testBannerIsOnThreeTabsAndNowhereElse` is under `#if ENABLE_ADS` (there is no banner to be "nowhere else"). The other two `AdBannerUITests` compile in both configurations with their banner assertions under `#if` — this is the brief's first option.

**M5's own tests, in every cold run**: `labelContrast` ✔; `testTabBarAndScrollAreaFramesOnEveryTab` ✔; `testFramesForTheReportTable` ✔; `testBannerIsOnThreeTabsAndNowhereElse` ✔ (ads on); and the modified `MornixUITests.testFourTabsSwitchAndShowTheirTitle` ✔ — 3/3 ads-on runs and 1/1 ads-off.

### Warnings

| Log | `\.swift:[0-9]+:[0-9]+: warning:` | `macro expansion .* warning:` |
|---|---|---|
| test, `MX_ADS=1` | 0 | 0 |
| test, `MX_ADS=0` | 0 | 0 |
| Release, `MX_ADS=1` | 0 | 0 |
| Release, `MX_ADS=0` | 0 | 0 |

One other `warning:` line is in each test log and matches neither pattern; listed as it appears: `appintentsmetadataprocessor … warning: Metadata extraction skipped, no AppIntents.framework dependency found` — the build tool on the `MornixUITests` target, the same line M3's report §3.1 notes. Not a compiler warning.

### Release builds

```
$ xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
    -destination 'platform=iOS Simulator,id=2605EAC5-…' -derivedDataPath <fresh> \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' MX_ADS=<1|0>
```

| | `MX_ADS=1` | `MX_ADS=0` |
|---|---|---|
| Result | `** BUILD SUCCEEDED **`, exit 0 | `** BUILD SUCCEEDED **`, exit 0 |
| `.app` produced | `Mornix.app` + `PlugIns/MornixWidgets.appex` — checked before reading any count | same |
| `Mornix` binary | 4,960,384 bytes | 4,909,952 bytes |
| `strings Mornix \| grep -c` `-mxSeed` / `-mxNow` / `mx-matrix-` | 0 / 0 / 0 | 0 / 0 / 0 |
| same, `MornixWidgets` | 0 / 0 / 0 | 0 / 0 / 0 |

The app binary is **50,432 bytes smaller** with `MX_ADS=0`: `AdBannerView` is compiled out whole. That is the Release-side evidence that the switch works there, where there is no UI test to read a frame.

---

## Screenshots

`docs/reports/m5-screenshots/`, 6 images, `m5-se-<page>-<ads-on|ads-off>.png`, page ∈ alarms, clock, stopwatch. SE, light, English, 24h, frozen clock 2026-12-19 10:00 (+08). Captured **after the last edit** by `scripts/capture-m5-matrix.sh`: two Debug builds into separate DerivedData directories, each `.app` confirmed and installed with `xcrun simctl install` before its captures. No frame needed retaking.

`scripts/check-m5-screenshots.py` — the colour helpers are `check-m3-screenshots.py`'s, loaded by path. Result on the final set:

```
6/6 screenshots pass (3 on/off pair(s) compared)      exit=0
```

**The two rules, as checked.**

*Ads on* — a 60pt band of `MxAd` sits directly above the tab bar: the band is found (≥ 80% of the strip between the 16pt margins is `MxAd`, within 2 counts), is 60 ± 1.5pt tall, and the gap to the tab bar's top edge is 8 ± 1pt of bare page background (measured 7.5 — the visual edge is half a point above the layout frame). No card fill on the banner.

*Ads off* — no `MxAd` band anywhere and no pixel of `MxAd`'s exact colour in the 68pt above the tab bar; the capsule's rim is on the same two rows as with ads on; and nothing *other* than page background or card surface is painted in those 68pt.

*Across a pair* — the top 516pt are identical (the status-bar clock masked); and on Alarms the third card, cut off at 516pt by the banner with ads on, is showing with ads off (88% of the handed-back area is card surface).

**Finding the tab bar.** It is located by its **rim**, a one-pixel darker hairline on the capsule's top and bottom edge, at 583.5pt and 646.0pt — on all six M5 shots and on all 31 light tab-page shots of the M3 SE matrix (76 in total; the other 45 are sheet pages, where the tab bar is covered, and dark shots, which the rim thresholds are not tuned for). Locating it as "the first row that is not background" does not work: with ads off the Alarms page's third card runs down behind the capsule, and that scan finds the card. (The first version of this checker did exactly that and failed the three ads-off shots. Fixed before any result was reported.)

**One limit, stated plainly.** On World Clock and Stopwatch the content is shorter than the screen, so the handed-back 68pt is bare page background — indistinguishable, in pixels, from a banner that collapsed into a *blank reserved strip*. The checker cannot tell those apart on those two pages, and its header says so. What does tell them apart is the layout: the UI test reads the scroll area at 667pt with ads off against 516pt with ads on, and a reserved strip would leave it at 516. The checker was tested against counter-examples: an ads-on shot passed off as ads-off fails; a 20pt stub fails; a banner 10pt too high fails; a tab bar moved 1pt fails; a blank strip on Alarms fails; a shifted title fails.

---

## Deviations from the brief

**1. The test suite is not fully green, and the failing test is not M5's.** `AlarmAuthorizationTests.streamUpdates()` fails in a cold full run — 3/3 ads-on runs, 1/1 ads-off. It asserts, within a 2-second wall-clock budget, that a value yielded into an `AsyncStream` reaches `@MainActor` state. It passes in isolation (11/11 in its suite, 0.011s). It fails only in the full parallel run, and the logs show why: every `@MainActor` test in the unit phase reports the whole phase's duration (5.9–7.1s) because they queue on one actor while a layout-measuring test holds it; this test's polling loop does not get scheduled inside its 2 seconds.

   **Control run.** An untouched `main` (`4da9204`, a detached checkout in scratch, removed afterwards; M5's branch was not switched or touched) was cold-run the same way on the same simulator: **229 tests / 21 suites, 228 passed, 1 failed — the same test, the same line (`AlarmAuthorizationTests.swift:84:9`), 22/22 UI.** The failure predates M5. M5 does not touch that file, `AlarmAuthorization`, or `AlarmUpdateListener`.

   Not fixed — out of scope ("record in the report, do not fix"). Suggested fix for whoever owns it: replace the 2s wall-clock poll with an expectation on the stream's delivery (e.g. a `withCheckedContinuation` the fake resumes), which does not depend on main-actor scheduling. M3's report records 229/229 for this suite on `main`; tonight, on this machine, the same tree gives 228/229.

   **Consequence for this report**: "Keep all existing tests green" (§3) is **not met**, by one pre-existing test. The acceptance items are met; the suite is not clean.

**2. The scroll area is 151pt taller with ads off, not 68pt.** The brief's expected number (§2.1) assumes pages end at the tab bar's top. They do not — the floating tab bar overlays the page, and a page without a banner runs to the screen's bottom. The 68pt is real and exact, measured from the tab bar's top edge (584 − 516). Reported as measured; see "Tab bar coordinates".

**3. A second pre-existing test is load-sensitive.** `StopwatchUITests.testLapsAreListedNewestFirstWithSplitAndTotal` failed once (ads-on run 2, machine at 1.5–2× overload): second split 1.63s against a 1.50s bound, around a `Thread.sleep(1.0)`. Passed in the other three cold runs. M3's test; not touched; not fixed. A load gate (`run-when-quiet.sh`, in scratch, not committed) was used to start the recorded runs below full load.

**4. `project.pbxproj` carries two corrections that are not M5's.** The brief requires regenerating with `scripts/gen-project.py`; the regenerated file also (a) drops a reference to `scripts/__pycache__/check-m3-screenshots.cpython-313.pyc`, a file that does not exist in the tree, and (b) adds the missing reference to `docs/reports/m3-report.md`. Both are `main`'s generator being out of date with `main`'s tree. Kept, because hand-editing the pbxproj is forbidden and a partial regeneration is not possible. `gen-project.py` run twice → byte-identical (`cmp`). The new `m5-report.md` reference is in the same regeneration.

**5. Debug builds on this machine need a git-ignored xcconfig.** `Mornix.xcodeproj/xcuserdata/Local.xcconfig` (`OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`) was created per the documented mechanism (`Config/Local.xcconfig.example`, pulled in by `Config/Debug.xcconfig`'s `#include?`) because the worktree had none and `#Preview` macro plugins are refused by the sandbox. Not tracked (`git status` clean of it); affects Debug on this machine only. Release has no base configuration and was given the flag on the command line as the brief says.

**6. Visual edge vs layout frame: half a point.** The capsule's rim is at 583.5pt, the layout frame's top at 584; the banner-to-bar gap is 7.5pt in pixels, 8pt in layout. The same half point M0's report measured. Both numbers are given; neither is rounded into the other.

**7. The ringing page: "no banner" is asserted as "nothing hittable".** XCUITest sees through a `fullScreenCover`; the page behind, with its banner, is still in the element tree. The test asserts no banner is hittable on the ringing page and documents why it cannot assert absence from the tree.

---

## What was not verified

- **A green cold full run.** Not observed, in either configuration, on this machine tonight — because of the pre-existing `streamUpdates()` failure (Deviations §1). Verified instead: the failure is identical on untouched `main`; M5's own tests pass in every run; everything else passes. To verify green: fix `streamUpdates()` as suggested, then repeat the two cold runs.
- **`MX_ADS=0` on a device or on a device other than the SE.** All coordinates, screenshots and both builds are SE-only, as the brief directs. 18 Pro / 18 Pro Max belong to another agent and were not used.
- **Dark appearance, Chinese, 12-hour clock for the ad states.** The six screenshots are light / English / 24h only. The contrast numbers cover dark; the layout does not depend on appearance, but that was not measured.
- **That World Clock and Stopwatch really hand the 68pt back rather than reserve a blank strip — from pixels.** Not distinguishable on those two pages (§Screenshots). It is established by the UI test's scroll frame (667 vs 516), not by the checker.
- **"Hide on load failure" and "no tracking identifier without consent".** Documented rules; nothing to exercise until an SDK exists. No consent UI was built, by instruction.
- **The banner's absence from the ringing page from pixels.** Only hittability was asserted (Deviations §7). A pixel rule for an M5 seed of the ringing page would verify it.
- **`-disable-sandbox` in Release is a property of this machine, not of the project.** Stated from M3's report; the failure without the flag was not re-triggered here for Release. For Debug it was observed (the worktree's first build-for-testing failed until the xcconfig existed).
- **Generator determinism of `gen-strings.py`** — not re-run; M5 adds no localisation keys (`ad.label` existed).

---

## How to reproduce

```bash
cd /Users/chenkaiyuan/code/github/Mornix-m5
SE=2605EAC5-D586-46F7-B730-F7172AA397E5

# cold full test runs (expect the one pre-existing streamUpdates() failure — Deviations §1)
DD=$(mktemp -d); ls -la "$DD"
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination "platform=iOS Simulator,id=$SE" -derivedDataPath "$DD"
DD=$(mktemp -d)
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
    -destination "platform=iOS Simulator,id=$SE" -derivedDataPath "$DD" MX_ADS=0

# Release, both switches
for v in 1 0; do DDR=$(mktemp -d)
  xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
      -destination "platform=iOS Simulator,id=$SE" -derivedDataPath "$DDR" \
      CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' MX_ADS=$v
done

# screenshots + pixel check
scripts/capture-m5-matrix.sh <derived-data-dir>
python3 scripts/check-m5-screenshots.py
```
