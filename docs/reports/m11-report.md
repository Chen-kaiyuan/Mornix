# M11 — the Google Mobile Ads SDK, with a real bottom banner (report)

Branch `feat/m11-admob`, based on `main` @ `20dc12d` (PR #19). The M5 placeholder strip is now a real `BannerView`
from the Google Mobile Ads SDK 13.13.0 (UMP 3.1.0), on the Alarms, World Clock and Stopwatch pages, and nowhere
else — the same three pages M5 named. **Bottom banner only**: no splash, no interstitial, no rewarded (AGENT-GUIDE §2,
decision 5). The same day fixed the release identity (Bundle ID `xyz.mornix.app`, App Store Connect record Apple ID
`6852063388`) and replaced the `MxLinks.appStore` placeholder with the real page.

Every number below is read with `xcrun xcresulttool get test-results summary` from the bundle named next to it, and
cross-checked against the summary lines of the log named next to it. Three full runs, each from an empty DerivedData
(`ls -la` captured in the `.meta` file): 18 Pro ads-on, SE ads-off (`MX_ADS=0`), SE ads-on. Logs `/tmp/m11v2-{18pro,noads,se}.log`,
results `/tmp/m11v2-{18pro,noads,se}.xcresult`, run notes `/tmp/m11v2-*.meta`.

The report is written in English like the ones before it. The summary for the user is in the PR.

## 0. Three things to know first

**The tests passed, but this report lists what was *not* verified as plainly as what was.** Three things are true
of the delivered build and the user should read them before shipping: (1) **the live ad units are not switched on**
(`MxAdUnit.useLive = false`) — Debug and Release both request Google's *sample* units, so the first submission
carries test ads; how App Review treats a build with test ads **was not checked against the guideline text**.
(2) AdMob's "add store" step searches the App Store for the app, so it cannot be done until the app is listed
(2026-12-25, searched by `6852063388`: 「找不到您的应用」). (3) In an `MX_ADS=0` build the two SDK frameworks are
still *embedded* (33 KB each, the package's wrapper layer) although no code in them is referenced.

**A process mistake, not hidden.** I told the user "from now until the three runs finish, not one character of
source changes", then edited `AGENT-GUIDE.md` at 21:07:48 — three minutes after run 1 started (21:04:43) — to add
the M11 section. It is not a compiled file (`project.pbxproj` has 0 references to it), so the three builds used
identical inputs; but the before/after fingerprint is **42 of 43 files identical**, not 43 of 43, and the
difference is that file. (It was edited again after the runs, 23:41, to fill in the acceptance numbers.) The
"source" in that promise was in fact kept — every compiled file is byte-identical — but the sentence I said was
wider than that, so it is stated here rather than in a footnote.

**Two wrong explanations I gave along the way, both corrected by a control.** (1) To prove "0 SDK references in the
ads-off binary" I first searched symbol names (`_GAD*`, `OBJC_CLASS_$_GAD`) and got 0 — for the ads-**on** binary
too. A control that returns the same number as the experiment proves nothing; the query was wrong (the SDK's name
does not survive in the app's symbol table or its `LC_LOAD_DYLIB` list). The evidence in §4 is string-based, with
the ads-on binary as the control. (2) I then wrote into AGENT-GUIDE that the SDK was "statically linked into
`Mornix.debug.dylib`". That was an explanation, not an observation: the package contains **0** `.a` files, so it
cannot be static. The sentence is removed; what is left in §4 is only what was measured.

**Read §9 before acting on this report.** Sections 1–8 describe the tree as delivered on 2026-12-25. On 2026-12-26
the gap they report (mutation D, "no ad request without consent" held by no test — §2, §3, §6, §8) **was closed**:
a test seam and `AdBannerTests.consentGate` were added, D now fails, and the three from-scratch runs were repeated
on the new tree (523 / 523 / 521, all passing, fingerprint 1033 of 1033 identical). §9 has the numbers. Where a
section below is superseded it says so in one line.

## 1. Summary — from scratch, on the delivered tree

| Run | Device | Build | Total | Passed | Failed | Skipped | Expected failures | Compile diagnostics |
|---|---|---|---|---|---|---|---|---|
| 1 | iPhone 18 Pro | ads on | **522** | 521 | 0 | 0 | 1 | 1 warning, 0 errors |
| 2 | iPhone SE (3rd gen) | `MX_ADS=0` | **520** | 516 | 0 | 2 | 2 | **0 warnings, 0 errors** |
| 3 | iPhone SE (3rd gen) | ads on | **522** | 520 | 0 | 0 | 2 | 1 warning, 0 errors |

Breakdown, read from each log's summary lines:

- **Run 1 (18 Pro, ads on)** — `/tmp/m11v2-18pro.log`, 21:04:43–21:50:20. Swift Testing: `Test run with 397 tests in
  33 suites passed` (L3091). XCTest: `Executed 125 tests, with 0 failures` (L16164). 522 = 397 + 125.
- **Run 2 (SE, `MX_ADS=0`)** — `/tmp/m11v2-noads.log`, 21:51:37–22:35:11. Swift Testing: `Test run with 397 tests in
  33 suites passed` (L3020), of which **2 skipped** (L2396, L2402). XCTest: `Executed 123 tests, with 0 failures`
  (L16082). 520 = (397 − 2) + 123 + 2 = 516 + 2 + 2. 520 = 397 + 123, the two skipped counted in the total.
- **Run 3 (SE, ads on)** — `/tmp/m11v2-se.log`, 22:36:03–23:20:54. Swift Testing: `Test run with 397 tests in 33
  suites passed` (L3113). XCTest: `Executed 125 tests, with 0 failures` (L16824). 522 = 397 + 125.

**Why the ads-off run has 2 fewer UI tests.** `MornixUITests/AdBannerUITests.swift` as a whole is inside
`#if ENABLE_ADS` (L248; the file header at L11 says it uses the same flag as the app). With `MX_ADS=0` the two
tests are not compiled — not "selected but not run". 123 + 2 = 125, the ads-on count.

**Why the SE runs have 2 expected failures and the 18 Pro run 1.** Both are `XCTExpectFailure` blocks that are on
`main` and were not touched by this branch:
- `LiveAlarmKitUITests.swift:81` — the simulator's AlarmKit `requestAuthorization` does not show a prompt and
  returns `denied`; only a device can verify (both devices, both builds).
- `DynamicTypeUITests.swift:682` — 375pt phone, zh 12h, `.accessibility1`: 「布宜诺斯艾利斯」 is 18.5pt wide,
  one character a line. The M7 report's known defect 1. The 18 Pro is wide enough not to trip it. The file is
  byte-identical to `main` (`git diff --stat` empty).

**Crashes, restarts, sandbox errors — all three runs:** `Restarting after unexpected exit` 0, `Early unexpected
exit` 0, `.ips` 0, `sandbox_apply` 0, `Fatal error` 0, `Terminating app` 0, `EXC_` 0.

**System diagnostics (three keywords, with a control).** `UI unresponsiveness` **3** in every run, all three in
`AlarmSoundUITests` (`testATapPreviewsAndThePreviewEnds`, `testPickingASoundAndSavingSticks`,
`testTheSoundNamesInChineseBothScripts`), the XCTest note about calling `activate()` on the main thread. **These
are `main`'s own** (the M10-B full-run notes record the same three). `Hang Risk` 0, `SessionCore` 0. Control: the
same grep finds the `UI unresponsiveness` lines, so it does read this log; the M10-B defect those words describe
(`[AVAudioSession Hang Risk] … UI unresponsiveness`, the 12-24 notes, L105) has been 0 in every full run since it
was fixed.

**The one compile warning** (ads-on builds only): `AdBannerView.swift:201:25: 'currentOrientationAnchoredAdaptiveBanner(width:)'`
is deprecated. The user knows and chose it (AGENT-GUIDE M11, "known not done"). The ads-off build compiles the file
without `ENABLE_ADS`, so the line is not compiled and the warning is absent.

**Before/after fingerprint.** 43 files (41 tracked-modified + 2 untracked), md5 per file, taken 21:03:33 and again
after the runs: `/tmp/m11v2-fingerprint-{before,after}.txt`. **42 identical.** The one that differs is
`AGENT-GUIDE.md` (§0). Everything a build reads — source, tests, `project.pbxproj`, `Package.resolved`, `Info.plist`,
`Localizable.xcstrings`, `gen-project.py` — is byte-identical.

## 2. The change — what the branch does

The tasks are in AGENT-GUIDE §5, "M11", and are not repeated here. What this section holds is the mapping from each
rule to the test that holds it, so the next person can find the evidence without reading the diff.

| Rule | Where | Held by |
|---|---|---|
| **No ad request without consent** | `AdBannerView.swift:187` — `guard width > 0, canRequestAds else { return }`; `canRequestAds` from `MxAdClient` | **No test** on 2026-12-25. The one rule in this table with nothing holding it — §6. **Held since 2026-12-26 by `AdBannerTests.consentGate` (§9).** |
| No banner → height 0, nothing reserved | `AdBannerView.adHeightToShow`, `gapToTabBar` | `page reserves 0 without an ad and exactly ad + 8 with one`; `bannerIsShowing` |
| The banner sits above the tab bar; the scroll area ends at its top | `MxPageScaffold` — banner is a sibling *below* the scroll view, not a `safeAreaInset` | `testAdBannerBlockOnAdPagesAndNoneOnSettings`, `AlarmListLayoutTests` |
| Three pages and no others | `MxAdUnit.Page` — a page names itself; there is no default | `testBannerIsOnThreeTabsAndNowhereElse` |
| Ads off → no SDK code | `MX_ADS` → `SWIFT_ACTIVE_COMPILATION_CONDITIONS` (`ENABLE_ADS`) | §4 of this report |
| Tests and screenshots never show the consent form | `MornixApp.noAds(in:)`: any `-mx*` argument in a Debug build | unit tests on the pure function |
| One more key | `settings.privacyOptions`, 152 → 153 | `LocalizationTests.swift:420–425` |

`git diff --stat main`: **41 files, 1270 insertions, 483 deletations**, plus 2 untracked (`MxAdClient.swift`,
`Package.resolved`).

## 3. Mutations — on the delivered code

The three of 2026-12-24 (M11, before the test-file fixes of 12-25), re-run on the final tree because the rule is:
*code changed → old mutations run again*. Each: back up to `/tmp/mx-mut-backup/` and record md5 → apply → run the
13 → restore with `cp` → md5 against the baseline. SE, `-only-testing` the three suites, DerivedData reused from run 3.

| Mutation | The change | Result | Caught by |
|---|---|---|---|
| **A** | `MxPageScaffold.swift` — `.padding(.bottom, 8)` added on `AdBannerView(page: adPage)` (L126; the inserted line is L127 while the mutation is in place): 8pt outside the banner, always reserved | **Failed**, 9 / 13 | 4 — `page reserves 0 without an ad…` (scroll view 560, expected 568: "a hole is reserved for an ad that is not there"); `testAdBannerBlockOnAdPagesAndNoneOnSettings` (gap 16, expected 8); `testFramesForTheReportTable` (block 76, expected 68); `testNoAdReservesNothingOnEveryTab` (scroll area ends at 576, expected 667) |
| **B** | `AdBannerView.swift:110` — `isLoaded ? adHeight : 0` → `: 60` | **Failed**, 9 / 13 | 4 — `banner alone asks for 0…` (68pt with no ad); `the banner reserves nothing…` (list 500, expected 568); `page reserves 0…` (500, expected 568); `testNoAdReservesNothingOnEveryTab`: **`an ad banner is showing ((16.0, 516.0, 343.0, 60.0))`** |
| **C** | `AdBannerView.swift:135` — `.frame(height: adHeightToShow)` → `.frame(height: isLoaded ? adHeight : 0)` | **Failed**, 7 / 13 | 6 — three unit tests (banner 8pt, expected ad + 8); `testAdBannerBlockOnAdPagesAndNoneOnSettings`, `testBannerIsOnThreeTabsAndNowhereElse`, `testFramesForTheReportTable`: **`the ad banner is not hittable`** |

Results `/tmp/m11v2-mut{A,B,C}.xcresult`, logs `/tmp/m11v2-mut{A,B,C}.log`.

**A fourth mutation, run later the same night, survived — it was the finding of this report. (Killed on 2026-12-26 — §9.)**

| Mutation | The change | Result | Caught by |
|---|---|---|---|
| **D** | `AdBannerView.swift:187` — `guard width > 0, canRequestAds` → `guard width > 0`: no consent gate | **Passed, 15 / 15 — SURVIVED** on 2026-12-25. **Fails since 2026-12-26** (`consentGate`, 1 run / 0 passed / 1 failed — §9) | nothing on 12-25. `consentGate` since 12-26 |

**B is the one that matters for a rule.** M11 changed the ads-off shape from "no element" to "an element 0pt
tall", and the UI test's notion of "a banner is showing" with it: `.exists` → `exists && frame.height > 0.5`
(`bannerIsShowing`, `AdBannerUITests.swift:91`). A change to a test's *condition* can weaken it. B shows it did
not: with 60pt reserved and no ad, the new condition is exactly what fails.

**After the restore:** both files md5-identical to the 21:03 fingerprint (`MxPageScaffold.swift`
`8ef8405b…`, `AdBannerView.swift` `d526fc21…`), 0 `MUTATION` markers in the repo, and the 13 **re-run on the
restored code: 13 / 13 passed** (`/tmp/m11v2-aftermut.xcresult`) — the last thing compiled before that re-run
was mutation C, so without it "all passed" would have described a mutated product.

## 4. The ads-off binary — what was measured, and what was not

The claim to check: with `MX_ADS=0`, the app's code makes no use of the SDK.

**What does not work, and why it is recorded.** `nm -u` and `otool -L` on `Mornix.debug.dylib`, searched for
`_GAD`, `_UMP`, `_OMP`, `OBJC_CLASS_$_GAD`, `GoogleMobileAds`, `UserMessagingPlatform`: **0 in both builds.** The
ads-on binary has 59 `LC_LOAD_DYLIB` entries, none naming either framework; the ads-off has 56. The three that
drop are Apple frameworks the SDK pulls in (`WebKit`, `AdSupport`, …). The SDK's name does not appear where I
looked for it; the query cannot tell the builds apart, so it is not used as evidence. (The three entries the ads-on
binary has and the ads-off does not are `CoreMotion`, `CoreServices` and `libcompression` — system libraries the SDK
brings in. `WebKit` and `AdSupport` are in both.)

**What does work.** Strings. From the SDK's own binary (`GoogleMobileAds.xcframework/ios-arm64_x86_64-simulator/
GoogleMobileAds.framework/GoogleMobileAds`, 25.0 MB, 405 exported `GAD` classes) take every line of ≥12
characters starting `GAD` / `google` / `Google` / `pub-` / `ca-app` / `https://…google` / `/…admob`: 400 candidates,
minus those also present in the ads-off app binary → **400 SDK-only strings** (`/tmp/gma-fp.txt`, e.g.
`GADActiveViewContext`, `GADActionURLHandler`). Then count how many appear in each app binary:

| Binary | Size | SDK-only strings found |
|---|---|---|
| ads-on `Mornix.debug.dylib` (run 3) | 10,288,304 bytes | **395 / 400** |
| ads-off `Mornix.debug.dylib` (run 2) | 6,330,496 bytes | **0 / 400** |

The 395 is the control: the same method finds the SDK when it is there. The widgets extension: 0 in both.

**Not verified.** (1) **UMP** (the consent SDK) was not fingerprinted separately — the path to its simulator slice
was not found on the first try and the check was not repeated; the strings above are GMA's only. (2) The
**33 KB `GoogleMobileAds.framework` embedded in the ads-off `.app`** (`Frameworks/`, both frameworks, in both
builds) is the package's wrapper layer; it is still copied because the pbxproj's Frameworks / Embed entries do
not depend on `MX_ADS`. Nothing in the ads-off app references it, but it ships in the bundle. Known, recorded,
not fixed (AGENT-GUIDE M11, "known not done").

## 5. Generators, project file

**Re-verified after the runs, in the isolated copy only** (`/tmp/genprobe3`; its `gen-project.py` is md5-identical
to the tree's, `010ece2f…`). The generator was run there and its three outputs compared with the tree's:

| Output | Isolated copy | Working tree | |
|---|---|---|---|
| `project.pbxproj` | `2a1164dc…` | `2a1164dc…` | identical |
| `Package.resolved` | `87090819…` | `87090819…` | identical |
| `Mornix.xcscheme` | `1d201425…` | `1d201425…` | identical |

So the project file in the tree is the generator's output, byte for byte. The working tree's `project.pbxproj` was
not touched by this (mtime 17:39:50, before and after). Earlier in the day the same copy was diffed against `main`'s
project file and the difference was recorded as 8 lines, all `PRODUCT_BUNDLE_IDENTIFIER` (the Bundle ID change);
that diff was not re-made for this report and is not relied on here.

`gen-project.py` rewrites the project file on *every* invocation, so it was not run in the main working tree during
the three runs or the mutations.

## 6. Not verified

- **Live ad units.** `useLive = false`. No ad from the user's own units has ever been requested.
- **App Review and test ads.** Not checked against the guideline text. Before the first submission.
- **AdMob "add store".** Needs the app listed on the App Store.
- **The consent form on a device in the EEA / UK / Switzerland.** No European regulation message exists yet (the
  user chose "not now"); `canRequestAds` was exercised only through the simulator, where UMP has nothing to show.
- **UMP in the ads-off binary** (§4).
- **"No ad request without consent" has no test — shown by a mutation that survived.** *(Closed 2026-12-26 — §9. Two
  things in this item are superseded there: the gap itself, and the explanation "the consent update fails closed" —
  on a simulator the gate opens, observed the next day.)* The gate is one line,
  `AdBannerView.swift:187` (`guard width > 0, canRequestAds else { return }`). **Mutation D**: the `canRequestAds`
  clause deleted. The 15 tests that touch the banner (the 13 of §3 plus `MornixUITests`' 2) — **15 / 15 passed**
  (`/tmp/m11v2-mutD.xcresult`). File restored, md5 against the baseline, 0 markers. Why nothing turns red: the two
  layout suites host the banner with `canRequestAds == false` — `AdBannerTests` starts the shared client and the
  consent update fails closed (file comment L97–101), `AlarmListLayoutTests` leaves it unstarted (L72–73) — and both
  read the *layout*, never whether a request went out; the UI tests launch with `-mx*`, so the SDK does not start at
  all. The gate is a Google policy requirement (UMP: `canRequestAds` before any request) and the only product rule of
  M11 that nothing holds. Found while checking this report's rule-to-test table, which had first listed it as held —
  wrongly. **Not fixed in this branch**; it needs a test seam (a count of requests the banner sends), which is a code
  change the user has not asked for.
- **Real device.** All three runs are simulators. The M10-B item "does it make a sound on the speaker" is still
  open and is not an M11 item.

## 7. Open — for the user

1. **`Package.resolved`: commit it or not?** It is **not ignored** (`git check-ignore` exits 1; `.gitignore` only
   excludes `IDEWorkspaceChecks.plist` under `project.xcworkspace/`) and is currently untracked. The generator's
   header (L98–100) says it writes the file "so a checkout pins the same versions on every machine" — which only
   holds if the file is in the repository. AGENT-GUIDE M11 task 1 calls the folder "不入仓". **The two statements
   disagree; I did not resolve it.** My reading: commit it. It is a decision for the user.
2. **`useLive = false` for the first submission** — the user's decision already; listed so it is not forgotten.
3. **`IDEPackageSupportDisableManifestSandbox = 1`** (Xcode setting, made persistent on 12-24 so the package
   manifest could build). Whether to undo it is the user's call; the command is in the 12-24 notes.
4. The Xcode organizer shows the developer name and e-mail as still to be filled (from the 12-24 list).

## 8. Coordinator review

- All six acceptance items of AGENT-GUIDE M11 are checked, each with the test or measurement named next to it.
  The ringing-page item is worded as what the test asserts — **not hittable** — not as "no banner exists", because
  XCUITest sees through a full-screen cover and the element tree is not evidence either way.
- Three full runs from empty directories; every count read from the xcresult and cross-checked against the log's
  own summary line; the two count differences from the expected shape (123 vs 125 UI; 2 vs 1 expected failure) are
  traced to their source lines in §1.
- Three mutations on the final tree (A, B, C), all killed; restore verified by md5 against the pre-run fingerprint;
  the 13 re-run on the restored code. **A fourth (D, the consent gate) survived, 15 / 15 green — §6.** *(Superseded
  2026-12-26: killed by `consentGate`, and A / B / C re-run on the new tree with the same counts — §9.)* The rule
  "mutation survives = the test data does not cover that branch" applies: M11 ships with one product rule unheld.
  After D the 15 were re-run on the restored code: 15 / 15 (`/tmp/m11v2-aftermutD.xcresult`), the gate back at L187.
- The fingerprint is 42 / 43, not 43 / 43. Stated in §0, not hidden.
- Two wrong claims made and withdrawn during the work are in §0 so they are not repeated.
- Not done by the coordinator, pending the user: the commit (code and documentation split), the PR, the merge.

## 9. Addendum — 2026-12-26: the gap closed, runs repeated

The user decided on 12-26 00:41: add the test seam (yes), commit `Package.resolved` (**no** — the generator header's
"so a checkout pins the same versions on every machine" is therefore a wrong description of an uncommitted file and
is to be reworded), the report-an-ad entry point (**next milestone**), `ITSAppUsesNonExemptEncryption` (**not set**).

### 9.1 The seam (3 files; every change inside `#if DEBUG` or `#if ENABLE_ADS`, so the Release binary is unchanged)

| Where | What | Why |
|---|---|---|
| `MxAdClient.swift:170` | `#if DEBUG func debugSetCanRequestAds(_:)` | The shared client's gate is whatever the SDK makes it. **On a simulator it opens**: a launch with no `-mx*` argument (SE and 18 Pro, 00:32–00:35) logged `consent info update failed: … no form(s) configured for the input app ID` and *then showed a sample banner*. So "the consent update fails closed in the test host" — written in §6 above and in two test-file comments — was wrong; the comments now say what was observed. |
| `AdBannerView.swift:164` | `MxBannerRepresentable` `private` → internal | Its `Coordinator` is what the test reads, via the SDK view's `delegate`. |
| `AdBannerView.swift:227` | `Coordinator.hasRequested` (`requestedEpoch >= 0`) | The observable form of "did a request go out". `requestedEpoch` already existed as bookkeeping. |
| `AdBannerTests.swift:260` | `hostedBanner(containerWidth:canRequestAds:_:)` | Hosts a banner, sets the gate, one run-loop turn, finds the SDK `BannerView`, hands its coordinator to the assertion. Gate put back to `false` on exit (`defer`). |
| `AdBannerTests.swift:317` | `consentGate` | Gate shut: 320 / 375 / 440 → `hasRequested == false`. Gate open: same widths → `hasRequested == true` and `requestedEpoch == 0` (the first foreground stay, once). A `.disabled` twin for `MX_ADS=0`. |

**Not covered, and not claimed** (in the test's doc comment): the two other guards of `updateUIView` — "no width,
no request" and "no second request in the same foreground stay". A hosted banner always has a width and its
`scenePhase` never changes.

### 9.2 Mutations on the new tree (SE, DerivedData `/tmp/dd-m11-banner-probe`)

| Mutation | Tests | Result | 12-25 |
|---|---|---|---|
| **D** — `canRequestAds` clause deleted (`AdBannerView.swift:192`) | `consentGate` | **1 run / 0 passed / 1 failed, 3 issues** — `Expectation failed: !coordinator.hasRequested` at `AdBannerTests.swift:323`, one per width. `/tmp/mutD-D.{log,xcresult}` | survived, 15 / 15 |
| **A** — 8pt padding outside the banner | 13 | 9 passed / 4 failed | 9 / 4 |
| **B** — no ad → 60pt | 13 | 9 / 4 | 9 / 4 |
| **C** — frame ignores the debug height | 13 | 7 / 6 | 7 / 6 |

Each restore verified by md5 against the final version (`AdBannerView` `22e46fd9…`, `MxPageScaffold` `8ef8405b…`),
0 `MUTATION` markers left. `consentGate` is outside A / B / C's reach by design (it reads the request, not the
height) and passed under all three. Logs `/tmp/mutD2-{A,B,C}.{log,xcresult}`, script `/tmp/mutD-abc.sh`.

**Three process mistakes while doing this, each caught by a check, none reached the tree:** (1) the restore of B and C
copied a *pre-seam* backup and then tried to re-apply the seam by string replacement — the file silently went back to
the old version (md5 `d526fc21…`); caught by the md5 line, rebuilt byte-for-byte, and a "final version" directory
(`/tmp/mx-mutD-final/`) now exists so restores are file copies. (2) The anchor for A was typed from memory with 8-space
indent; the file has 12 — the script asserted `matched 0 times` and A ran on *unmutated* code. Anchors are now read
from the file. (3) `-only-testing` identifiers: without `()` after the function name — or at suite level — **zero tests
run**, and xcodebuild still prints `** TEST SUCCEEDED **` with exit 0; only the xcresult `totalTestCount` shows 0.
The same suite-level command had selected 9 tests on 12-25 (in `/tmp/dd-m11v2-se`) and selected 0 today (in
`/tmp/dd-m11-banner-probe`); the cause of the difference was **not** established. Per-function identifiers with `()`
worked in both.

### 9.3 Three from-scratch runs on the new tree (`/tmp/mutD-full.sh`, 01:01–03:14)

| Run | Device | Build | Total | Passed | Failed | Skipped | Expected failures | Compile diagnostics |
|---|---|---|---|---|---|---|---|---|
| 1 | iPhone 18 Pro | ads on | **523** | 522 | 0 | 0 | 1 | 1 warning, 0 errors |
| 2 | iPhone SE (3rd gen) | ads on | **523** | 521 | 0 | 0 | 2 | 1 warning, 0 errors |
| 3 | iPhone SE (3rd gen) | `MX_ADS=0` | **521** | 516 | 0 | 3 | 2 | 0 warnings, 0 errors |

- Each run is one more test than 12-25: `consentGate` (passed in runs 1–2, skipped with its reason in run 3).
- xcresult test trees walked, only `Test Case` nodes counted: **no leaf is anything but Passed, Skipped or Expected
  Failure.** The expected failures are the same as 12-25 (`testGrantScheduleEditAndDeleteThroughRealAlarmKit` —
  simulator AlarmKit; on the SE also `testLongCityNameWrapsInsteadOfTruncating` — M7 defect 1). 3 `Runtime Warning`
  nodes per run = the known M10-B `Hang Risk` lines, all `AlarmSoundUITests`.
- `Restarting` 0, `.ips` 0, `sandbox_apply` 0, `EXC_` 0, `Fatal error` 0 — every run.
- **Runtime log, not compile: 2 ` error: ` lines in each ads-on run, 0 in the ads-off run** —
  `Synchronous remote object proxy returned error: … com.apple.commcenter.coretelephony.xpc … No such process`.
  The Google SDK looking for the telephony service, which a simulator does not have. The 12-25 logs carry the same
  2 lines (unfiltered grep: `/tmp/m11v2-se.log` L2112, L2114); §1 of this report counted *compile* diagnostics only
  and did not mention them. They are listed here so the next reader does not take them for a regression.
- The one compile warning moved from `:201` to `:206` (comments added above it). Same warning, still known to the user.
- **Fingerprint before / after: 1033 files, 1033 identical, 0 changed, 0 missing, 0 new**
  (`/tmp/mutD-fingerprint-{before,after}.txt`, taken 01:00:35 and after the runs). Unlike 12-25, no file was touched
  while the runs were going.
- Logs `/tmp/mutD-{18pro,se,noads}.{log,xcresult,meta}`; fresh DerivedData `/tmp/dd-mutD-{18pro,se,noads}`, each
  recorded as 0 items before its run.

### 9.4 Follow-up to §0 item (1) — the guideline text was read, and the banner was looked at

- Apple guideline **2.5.18** (Simplified Chinese page, `developer.apple.com/cn/app-store/review/guidelines/`), verbatim:
  「应允许用户查看用于将他们定向至这个广告的所有信息 (不要求用户离开 App)」and 「包含广告的 App 还必须提供让用户能够
  报告任何不当广告或与 App 年龄分级不符的广告的功能」. The app has **0** report / AdChoices code paths
  (`grep -ri 'report.?ad|adChoices|badad|contextMenu'` over `Mornix/` — the only `onTapGesture` is on
  `MxConfirmDialog.swift:36`, unrelated); the banner is the bare SDK `BannerView`.
- **The sample banners were rendered and screenshotted** (no `-mx*` argument, 00:32–00:35): SE card 42.0pt tall, 18 Pro
  card 58.7 × 370pt. **Neither carried an AdChoices icon, a report icon or a close button** — top-right and
  bottom-right corners are empty white (pixel scan: the only non-white objects on the right of the 18 Pro card are
  the `Test mode` label and the `Open` button). An「广告」badge was present on the 18 Pro creative and absent on the
  SE one. Whether *live* creatives carry an entry is **not verified**; sample creatives do not, so the app has to
  provide the entry itself before external testing / submission. Scheduled by the user for the next milestone.
- **TestFlight**, from Apple's pages (verbatim): external — "have your first build already approved by App Review for
  TestFlight. Your builds are automatically sent for review once they're added to a group"; internal — "up to 100
  members of your development team who hold the Account Holder, Admin, App Manager, Developer, or Marketing role".
- **AdMob consent message**: the app ID has **no form configured** (the SDK error above). Does not stop ads outside
  the EEA / UK / CH (the banner loaded); a European launch needs it.
- **Release / Archive cannot be built in the coordinator's sandbox** — three attempts (Release; Release with
  `-Onone`; Debug with `DEBUG` removed from `SWIFT_ACTIVE_COMPILATION_CONDITIONS`, in an isolated copy) all fail on
  `sandbox-exec: sandbox_apply: Operation not permitted` raised by `swift-plugin-server` for `#Preview`. The same
  Debug build from the main repository directory succeeds (47 s, 0 errors, 0 sandbox lines). Cause not established
  beyond "source path and preview build"; the Archive step is the user's, in Xcode. **The Release branches of the 23
  `#if DEBUG` blocks have never been compiled.**
