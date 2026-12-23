# M9-C3 — swipe-to-delete on the Alarms page (report)

Branch `feat/m9-c3-swipe-delete`, from `main` = `21d71f9`. Device: the iPhone SE (3rd generation)
simulator, `2605EAC5-D586-46F7-B730-F7172AA397E5`. The numbers in §1 are of commit `c97cbb4`; the
branch tip adds this report and its two pbxproj lines and nothing else (§9) — the report in two
commits, the second of them this file's own hash (§1.1).

## 1. Summary — SE full run

**459 = 343 unit + 116 UI — 457 passed / 0 failed / 2 expected failures / 0 skipped.** It is the number the
brief expects, to the unit: the baseline's 450 plus this PR's 9 (T1, T2; U1–U7). The two expected failures
are the brief's two gates and no third one (§1.4). Warnings: none (§1.2). Restarts: 0 (§1.3).

### 1.1 The run

| | |
|---|---|
| Commit under test | `c97cbb4cd82b1d2446cd27462c0e7c7ed3a057d6` — the tree of §1 and §5. The report and its two pbxproj lines were committed after it, as `a34399b`, and one commit more changes this file only — the cell that held this hash; see §9 |
| Command | `xcodebuild test -project Mornix.xcodeproj -scheme Mornix -destination "id=2605EAC5-D586-46F7-B730-F7172AA397E5" -derivedDataPath /tmp/m9c3-dd -resultBundlePath /tmp/m9c3-se.xcresult -parallel-testing-enabled NO` |
| DerivedData | `/tmp/m9c3-dd`, made new for this run: `mkdir /tmp/m9c3-dd && ls -la /tmp/m9c3-dd` showed `total 0` and `ls -A` counted 0 entries |
| `pgrep -x xcodebuild` before the run | empty |
| `-quiet` | not used; the log is `/tmp/m9c3-se.log` |
| Where the numbers come from | `xcrun xcresulttool get test-results summary --path /tmp/m9c3-se.xcresult` only |

| | Expected (brief §6-3) | **SE, this run** | |
|---|---|---|---|
| total | 459 | **459** | |
| unit | 343 | **343** | `Test run with 343 tests in 31 suites passed after 7.940 seconds` |
| UI | 116 | **116** | `Executed 116 tests, with 0 failures (0 unexpected) in 2505.102 (2505.347) seconds` |
| passed | 457 | **457** | |
| failed | 0 | **0** | |
| expected failures | 2 | **2** | §1.4 |
| skipped | — | 0 | |
| `xcodebuild` exit | 0 | 0 | read by its `total`, not by its exit status — §5.1 |

The run took 2565.9s — 42m 46s — by the `startTime` and `finishTime` of the `xcresulttool` summary
(1797976053.424 → 1797978619.367). (The shell that launched `xcodebuild` reported about 42m 51s
for the whole command; that figure was not kept, and the one above is the one that can be read
again.)

The brief's expectation is **459 = 343 unit + 116 UI, 457 passed / 0 failed / 2 expected failures**
(baseline on `21d71f9`: 450 = 341 + 109, 448 / 0 / 2; this PR adds 2 unit tests and 7 UI tests).

### 1.2 Warnings

The brief's grep —

```
grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:" /tmp/m9c3-se.log | grep -v '| ' | grep -v 'M8C1ZHTests.swift:152'
```

— prints **nothing** (no match). Listed on its own, as the brief asks:

```
MornixUITests/M8C1ZHTests.swift:152:9: warning: result of call to 'openLanguageMenu' is unused
```

— the one the brief allows; the file is not touched by this PR: outside `docs/`, the branch changes
nine files — the pbxproj and eight Swift files (`MornixApp`, `MxPageScaffold`, `MxPageTitleRow`,
`AlarmListView`, `AlarmListLayoutTests`, `SwipeDeleteUITests`, `AdBannerUITests`,
`DynamicTypeUITests`) — and `M8C1ZHTests.swift` is not one of them.

One more line of the log carries the word `warning` and is not a Swift diagnostic, so the grep is not
meant to see it; it is listed so that nothing is left out:

```
appintentsmetadataprocessor[67054:14227321] warning: Metadata extraction skipped, no AppIntents.framework dependency found
```

— the build tool saying the app has no AppIntents dependency. It is not from this PR: `AppIntents`
is in the pbxproj 0 times on `21d71f9` and 0 times on the branch, and the pbxproj diff has no line
that touches a framework, a dependency or a build setting. What is not claimed: that the baseline's
own log was looked at for it — it was not.

### 1.3 Restarts

0. `grep -icE "restart|crashed|was terminated|exited abnormally|Early unexpected exit|test runner exited"` on
`/tmp/m9c3-se.log` counts 0.

### 1.4 The two expected failures — which two

`grep -c "Expected failure in" /tmp/m9c3-se.log` is 2, and they are the brief's two gates — the M7
city-name gate and the end-to-end AlarmKit gate — neither of them on a file or a path this PR changes:

```
DynamicTypeUITests.swift:682: XCTAssertGreaterThan failed: ("18.5") is not greater than ("26.0") - @ accessibility1: 布宜诺斯艾利斯 is 18.5pt wide — one character, so it is stacked
  in -[MornixUITests.DynamicTypeUITests testLongCityNameWrapsInsteadOfTruncating]
LiveAlarmKitUITests.swift:81: XCTAssertTrue failed - mx.alarm.row did not appear
  in -[MornixUITests.LiveAlarmKitUITests testGrantScheduleEditAndDeleteThroughRealAlarmKit]
  (模拟器 AlarmKit requestAuthorization 不弹窗、直接返回 denied；仅真机可验证)
```

The second one's message looks for `mx.alarm.row` — a row on the Alarms page, which is this PR's
page — so it was read in the log rather than taken on the gate's word. Its trace
(`/tmp/m9c3-se.log:11365` on):

```
t = 4.31s   mx.alarms.add        exists
t = 4.44s   mx.alarm.row         does not exist          (the list is empty)
t = 4.47s   mx.alarms.emptyCard  exists                  (the page's empty state)
t = 6.68s   Tap "mx.alarms.add"                          (the editor opens; mx.editor.save is found and tapped)
t = 8.88s   Waiting 2.0s for "Allow" Button to exist     (no system alert comes up on the simulator)
…           Waiting 15.0s for "mx.alarm.row" Any to exist → XCTAssertTrue failed - mx.alarm.row did not appear
```

What the log shows: the page does what it should at each step — the empty state is there, the "+"
opens the editor — and no system alert comes up after Save; there is then no row to find. Why there
is no alert, and so no row, is the gate's own account, not something this log shows: that on the
simulator AlarmKit's `requestAuthorization` answers `denied` without a prompt. That account is
`m2-report.md:58-63`, which the gate cites — and which marks the "denied at once" step as *not
re-established in that round* (its §2.1), so it is an older finding, carried forward. Nothing here
depends on it being so today: the gate is the brief's and the test is one of the two the baseline
expects to fail. What is not claimed: that the baseline's own failure message was compared with
this one — the baseline's log was not available to this agent; the count is (2 against 2). The row
look-up is one of the sixteen the brief lists as not to be changed (it says seventeen; §7.1),
and was not.

## 2. What changed — each change → file:line → test → evidence

| # | Change | Where | Held by | Evidence |
|---|---|---|---|---|
| 1 | `MxPageTitleRow` extracted from `MxPageScaffold` — the title row and its `sp-2` bottom padding, body unchanged | `Mornix/DesignSystem/MxPageTitleRow.swift:17` (body `:22`, the padding `:61`); the scaffold now calls it at `Mornix/DesignSystem/MxPageScaffold.swift:106` | `AdBannerUITests.testTabBarAndScrollAreaFramesOnEveryTab` (the title's frame on every tab); the three other pages' screenshots | §6.2: Clock, Stopwatch and Settings are 0 pixels different before and after the extraction |
| 2 | The Alarms page is a `List` | `Mornix/Features/Alarms/AlarmListView.swift:141` (`list(margin:)`), the page at `:97` | T1, T2, U1–U5; `AdBannerUITests`; `AlarmFlowUITests.testTitleRowStaysOnScreenWhenListOverflows` (unchanged, passes) | §6.1 (before/after), §5 (mutations) |
| 3 | The page margin is row insets, not padding on the `List` | `AlarmListView.swift:146` (the insets), `:152` (the title row's) | U1 assertions 5 and 6 | §5 M6; §6.3 |
| 4 | The delete confirmation of the page — `pendingDelete`, an `MxConfirmDialog` over the page | `AlarmListView.swift:25` (the state), `:47` (the dialog), `:76` (`delete`), `:79` (the scheduler call) | U2, U3, U6, U7 | §5 M3, M5; §6.4 |
| 5 | `.swipeActions` on each alarm row, `allowsFullSwipe: false`; the named accessibility action | `AlarmListView.swift:179` (the actions), `:185` (the identifier), `:189` (the action) | U1, U2, U4, U5 | §5 M1, M2, M4 |
| 6 | The dialog is a container for accessibility | `AlarmListView.swift:60` | U2, U3, U7 (they find `mx.confirm.ok` and the others) | §3.1 |
| 7 | Debug launch state `-mxEditor listConfirmDelete` | `AlarmListView.swift:213`; a doc comment at `Mornix/App/MornixApp.swift:261` | U6, U7 | — |
| 8 | New tests | `MornixUITests/SwipeDeleteUITests.swift` (U1–U7), `MornixTests/AlarmListLayoutTests.swift` (T1 `:101`, T2 `:139`) | — | §4 |
| 9 | Existing test infrastructure — it knows a second container | `MornixUITests/AdBannerUITests.swift:90`, `MornixUITests/DynamicTypeUITests.swift:122`, `:230`, `:294` | — | §7.1 |
| 10 | One existing test brought a row into the list before measuring it | `MornixUITests/DynamicTypeUITests.swift:406`, the helper at `:147` | — | §7.2 — **not in the brief; for the coordinator's review** |

Not changed, as the brief requires: `JianXing/`, `AlarmScheduler.delete`, the editor's
`-mxEditor confirmDelete`, C1/C2 code, `Localizable.xcstrings`, `gen-strings.py`, `MxConfirmDialog`.
`MxPageScaffold.swift` has the one approved change (the extraction: −49 lines, and +1 — the call
to `MxPageTitleRow` at `:106`); nothing else in it moved.

## 3. Two defects found on the way

### 3.1 The dialog's identifier folded its buttons away — fixed in `e2a7d3f`

`cf84ed6` put `.accessibilityIdentifier("mx.alarm.deleteDialog")` on the `MxConfirmDialog`.
On the first run of the new tests — 04:30, on a tree that had `cf84ed6`'s identifier and
`13c054b`'s row insets, before the fix — (`/tmp/m9c3-before/new-tests-run1.log`: 7 run, 3 failed),
U2, U3 and U7 failed, each after `mx.alarm.deleteDialog` had been found:

| Test | What it was doing when it failed | Not found |
|---|---|---|
| U2 `testDeleteAsksFirstAndCancelKeepsTheRow` (`:231` then) | reading the title | `mx.confirm.title` |
| U3 `testConfirmDeletesThatRow` (`:258` then) | tapping the confirm button | `mx.confirm.ok` |
| U7 `testDialogTextInThreeLanguages` (`:350` then) | reading the title | `mx.confirm.title` |

`mx.confirm.cancel` is not in the table: no test reached it. `MxConfirmDialog` has no
`accessibilityElement` modifier of its own, so an identifier on the whole view makes SwiftUI one
element out of the subtree. The editor's delete dialog never hit this because it carries no
container identifier.

The fix is `.accessibilityElement(children: .contain)` before the identifier
(`AlarmListView.swift:60`): the dialog is a container, and its title, message and two buttons
stay reachable under their own identifiers. This was an accessibility defect, not only a test
problem — with VoiceOver the dialog would have been one element with no buttons to activate.

What that costs is not verified: `.contain` adds a container element, and whether VoiceOver's
focus order now stops on the container before the title cannot be told from XCUITest. See §11.

### 3.2 A test waited for a row the `List` had not built — fixed in `44bb7f5`

`DynamicTypeUITests.testDisplayDigitsStayFixedAboveTheCap` failed on the first full run of the
three classes it belongs to (`/tmp/m9c3-before/stage5-dyntype-a11y-flow.log`:
`XCTAssertTrue failed - mx.alarm.time did not appear`, at `.accessibility5`).

The cause is this PR. The page used to be a `ScrollView` over a `VStack`, which lays its rows out
whether they are on screen or not; a `List` builds only the rows that are on screen. (That the
old page's rows were always in the tree follows from how the two containers lay out; it was not
measured on the baseline, whose log is not available to this agent.) At `.accessibility5` on the
SE the title and the summary card fill the screen above the ad banner, and no alarm row exists:

```
PROBE UICTContentSizeCategoryAccessibilityM:    before scroll time.count=1 … time[0]=(34.0, 329.0, 231.5, 103.5)
PROBE UICTContentSizeCategoryAccessibilityXXXL: before scroll time.count=0 | swipes=1 after time.count=2
```

The measurement is what the test is about — the time's height at `.accessibility1` against
`.accessibility5` — and it is unchanged; three assertions are untouched. What changed is how the
two things measured are found:

- the time is scrolled for and matched **by its text**, `6:15 AM`, the same alarm at both sizes.
  Position would not do: the seed's three times are not the same height (103.5pt and 92.5pt at
  `.accessibility5`, 12h), and one swipe more takes the first alarm out of the tree — `count` is
  still 2, but `6:15 AM` is no longer among them:
  ```
  … XXXL #1 after swipe: time.count=2 [0] '6:15 AM' (34.0, 80.0, 231.5, 103.5)  [1] '7:30 AM' (34.0, 417.5, 206.0, 92.5)
  … XXXL #2 after swipe: time.count=2 [0] '7:30 AM' (34.0, 11.0, 206.0, 92.5)   [1] '8:45 AM' (34.0, 294.5, 231.5, 103.5)
  ```
- the title is read **before** the scroll, into a value. It is the list's first row; the swipe
  scrolls it off the top and the `List` drops it. An `XCUIElement` is a query — a first attempt
  that only moved the `exists` assertion earlier still failed in the `print`, which asked for the
  title's frame once more after the swipe.

After the fix, on the SE (`/tmp/m9c3-before/fix-dtcap-u1-run3.log`):

```
MX-DTCAP UICTContentSizeCategoryAccessibilityM:    alarm time (34.0, 329.0, 231.5, 103.5) '6:15 AM' title (16.0, 28.0, 142.0, 63.0)
MX-DTCAP UICTContentSizeCategoryAccessibilityXXXL: alarm time (34.0, 86.0, 231.5, 103.5)  '6:15 AM' title (16.0, 28.0, 258.5, 115.0)
```

103.5 against 103.5 — the cap holds. The `.accessibility1` line is also what this test printed on its
first, failing run (`/tmp/m9c3-before/stage5-dyntype-a11y-flow.log:5843`: `alarm time (34.0, 329.0,
231.5, 103.5), title (16.0, 28.0, 142.0, 63.0)`) — the half of the test that did not need the fix
reads the same before and after it. What is not claimed: a line from the baseline itself, before
this PR; none was captured.

**The brief did not list this test.** §3 lists the infrastructure it expected to change; this is a
fourth place, and it is a `List` behaviour the brief did not foresee. It is written up separately
in §7.2 so that it is reviewed as what it is.

## 4. The new tests

### 4.1 Unit — `MornixTests/AlarmListLayoutTests.swift` (Swift Testing, the `UIHostingController` method of `AdBannerTests`)

| | Test | Asserts | Reading on the SE |
|---|---|---|---|
| T1 | `bannerReservesHeightAndListSpansTheWidth` (`:101`) | At 320×568, 375×667 and 440×956: with `ENABLE_ADS` the list is the container less 68pt; its `minX` is 0 and its `maxX` is the width; its `minY` is 0 (±0.5) | passes |
| T2 | `titleIsTheFirstRow` (`:139`) | Five cells; the first is `sp-2 + 44 + sp-2` = 60pt tall; every cell spans the width; the other four are more than 20pt from 60pt; neighbours meet end to end | `MX-C3-T2 list (0, 0, 375, 599) rows 0–60, 60–189.5, 189.5–327.5, 327.5–475.5, 475.5–623.5` |

T2 asserts on geometry, not on `mx.pageTitle`: a hosted `List` cell exposes its frame and nothing
else — the cell holds one `CellHostingView`, and the identifier is not on a UIKit view
(`/tmp/m9c3-before/probe-cell.log`). A first version asserted `containsIdentifier("mx.pageTitle")`
and was false on a correct page; it was rewritten, the identifier check removed, not loosened.

### 4.2 UI — `MornixUITests/SwipeDeleteUITests.swift`

| | Test | Asserts |
|---|---|---|
| U1 | `testSwipeRevealsACentredDeleteButton` (`:213`) | See below |
| U2 | `testDeleteAsksFirstAndCancelKeepsTheRow` (`:291`) | The dialog comes up with "Delete Alarm?"; cancel takes it down; 3 rows remain |
| U3 | `testConfirmDeletesThatRow` (`:315`) | The 07:00 row is deleted; `["09:30", "18:15"]` remain; still two after a round trip to the Stopwatch tab |
| U4 | `testSummaryCardHasNoSwipeAction` (`:353`) | Swiping the summary card reveals nothing hittable and no dialog |
| U5 | `testAFullSwipeDoesNotDelete` (`:374`) | A drag from `maxX − 4` to `minX − 240` puts up no dialog and deletes nothing |
| U6 | `testLaunchArgumentOpensTheListPageDialogWithoutTheEditor` (`:395`) | `-mxEditor listConfirmDelete` shows the dialog; `mx.editor.title`, `mx.editor.save`, `mx.editor.delete` are not in the tree |
| U7 | `testDialogTextInThreeLanguages` (`:408`) | en / zh / zh-Hant title, confirm and cancel |

**U1, in full.** On row 0:

1. the button exists, is hittable, and its frame is at least 44×44;
2. the circle lies inside the card;
3. the centre of the button's ink — circle *and* label — is within **2.5pt** of the card's centre;
4. the circle (red) and the label (grey) are both found in the screenshot, each by its own detector;
5. the reveal reaches the screen's right edge: the button's right edge is within 12pt of it;
6. the page keeps its margin: `mx.pageTitle`, `mx.alarms.summaryCard` and the first alarm card start
   at 16pt, and the summary card ends 16pt from the right edge (±0.5).

On row 1: its circle's centre is 15pt above its card's centre, ±2.

Readings on the SE, en, `.large` (`/tmp/m9c3-before/fix-dtcap-u1-run3.log`):

```
M9C3-U1 page margin 16.0 | title minX 16.0 | summary 16.0..359.0 | first card minX 16.0
M9C3-U1 row0 circle frame (315.0, 243.5, 50.0, 50.0) | circle ink 244.0..293.0 | label ink 300.5..310.0 | card 209.5..347.5 centre 278.5
M9C3-U1 row1 circle frame (315.0, 386.5, 50.0, 50.0) centre 411.5 | card 357.5..495.5 centre 426.5
```

Row 0's whole-button centre is 276.75 against the card's 278.5: **−1.75pt**.

**The frame XCUITest reports is the circle, not the button.** 50×50 — read by XCUITest in U1, at
`.large`, en, on rows 0 and 1 (the `M9C3-U1` lines above); and from the shot at `.accessibility1`
its width is 50 (§8.1). Not read at every text size, and in zh and zh-Hant only the circle's
*centre* was measured, from pixels (§8.1) — not its frame.
The label is drawn under it and is not part of the frame. So the circle's centre is 10pt above the card's while
the button as a whole is centred. The brief's first wording of U1 — the button's `midY` within 2pt
of the card's — fails on a correct implementation (−10.00), and that is why the label is measured
from pixels. Ruling 1 set the threshold at 2.5pt and required this to be said here.

**The circle is red and the label is grey.** The circle takes the destructive role's tint
(`MxDanger`, light, 169, 67, 26). The label is a neutral secondary-text grey — measured
136–150, 134–148, 135–148. It is not red. A detector for red alone finds the circle and misses the
label, and the "whole button" is then the circle, 10pt high. So `isCircleRed` (`:109`) and
`isLabelGrey` (`:118`) are two detectors, and each must find its part before the centre is
asserted. The label's column is the 24pt under the circle, so the red of a status pill or the tint
of a switch cannot be taken for it.

**Why the centre is measured at `.large`, and not at an accessibility size.** The system centres
the button on the cell, with a row height that rounds to whole pixels as the text size changes, so
the residual moves with the size — §8.1. At `.accessibility1` it is −2.00, 0.5pt inside the
threshold. The threshold is not widened to 3 to take that reading; the size the assertion is made
at is `.large`.

**5 and 6 together.** They tell two wrong layouts apart, and neither does it alone:

| Layout | 5 — reveal reaches the edge | 6 — cards keep their margin |
|---|---|---|
| padding on the `List` (`12b8951`, `cf84ed6`) | **fails** — the list's frame is `(16, 28, 343, 488)`; the button is at `(299, 243.5, 50, 50)`, 26pt from the edge | holds — the cards are at x 16 |
| row insets (`13c054b` on) | holds — the list is `(0, 0, 375, 516)`; the button is at `(315, 243.5, 50, 50)` | holds |
| row insets removed (M6) | holds — the cell is not moved by insets; the button stays at `(315, 243.5, 50, 50)` | **fails** — the cards run x 0–375 |

The two button frames are XCUITest's, read by a probe on each layout (`/tmp/m9c3-before/probe-swipe.log`
and `probe2-insets.log`), the same row, the same y and size, 16pt apart in x: the padding shrank the
`List`'s own frame, and the insets do not.

The 16 of assertion 6 is a local constant (`:223`). A UI test cannot import the app's
`MxPageLayout`, so the value is restated as `AdBannerUITests` restates the banner's 16. The first
alarm card is addressed through `mx.alarm.row`, its edit button, less the button's 18pt leading
inset (`AlarmRowView.swift:81`); the summary card's identifier is on the card's root
(`AlarmSummaryCard.swift:51`), so its frame is the card's.

## 5. Mutations

Each was made by an exact replacement (the script asserts it hits once), the whole of
`SwipeDeleteUITests` and `AlarmListLayoutTests` was run on the SE, and the file was restored and
its md5 checked (`069a3964bd33cae4f6c0abc3fc5bc7fb` after every one). The runs below are on the
tree `c97cbb4`; the driver is out of tree (`/tmp/m9c3-mutate.sh`), the outputs
are `/tmp/m9c3-before/mut-M{1..6}-final.out`.

| | Mutation (`AlarmListView.swift`) | Killed by | Run | The failing assertion |
|---|---|---|---|---|
| M1 | `.swipeActions { … }` removed | **U1, U2, U3** | 9 run, 6 passed, **3 failed** | `swiping row 0 did not reveal a delete button` |
| M2 | `allowsFullSwipe: false` → `true` | **U5** | 9 run, 8 passed, **1 failed** | `a full swipe put up the delete confirmation` |
| M3 | `pendingDelete = alarm` → `delete(alarm)` | **U2, U3** | 9 run, 7 passed, **2 failed** | `the delete confirmation did not appear` |
| M4 | `.swipeActions` added to the summary card too | **U4** | 9 run, 8 passed, **1 failed** | `swiping the summary card revealed a delete button` |
| M5 | the confirm does not call `scheduler.delete` | **U3** | 9 run, 8 passed, **1 failed** | `count == 2` not reached in 5s |
| M6 | the row insets → `EdgeInsets()` | **U1** | 9 run, 8 passed, **1 failed** | `("0.0") is not equal to ("16.0") +/- ("0.5") - the summary card starts at x 0.0, not at the page margin` |

All six are killed. M3 takes U3 as well as the U2 the brief asked for: with no dialog to find,
U3 fails the same way.

**M6 — automated and by screenshot.** The brief had it as a screenshot mutation with "T1 is not
affected", which holds: in the M6 run T1 and T2 both pass. What kills it is assertion 6 of U1,
added under ruling 4. Before that it **survived** — U1's edge assertion (5) and T1 both stayed
green with the insets gone, because the swipe actions are laid out on the cell and the insets
never moved the cell. Ruling 3 had expected both to go red; that expectation and the mechanism it
approved were at odds, and the coordinator withdrew it (ruling 4).

The mutant was shot at 04:54 and the real layout at 04:41, on the build of `13c054b`, the
mutation applied by hand between the two (`simctl` cannot swipe, so the row was swiped in a
probe test and the screen captured there):

- `m9c3-screenshots/m9c3-mutation-M6-side-by-side.png` — the two side by side, real on the left
- `m9c3-screenshots/m9c3-mutation-M6-row-insets-removed-swiped-en-light.png` — the mutant

Measured on the two committed shots (the row where each card is plain, 120pt and 470pt from the top;
the circle by its red fill):

| | Real (left) | M6 (right) |
|---|---|---|
| summary card, x | 16–359 | **0–375**, against both edges |
| 09:30 card, x | 16–359 | **0–375** |
| delete circle, (x, y, w, h) | (315, 243.5, 50, 50) | **(315, 243.5, 50, 50)** — the same |

### 5.1 Two earlier rounds of the mutations, and why the table is not drawn from them

The table above is the third round. The first two were read by their `SUMMARY total`, and each was
found to say less than it looked to:

| Round | Time | What `xcodebuild` was given | `SUMMARY total` | What was wrong with it |
|---|---|---|---|---|
| M1–M5, first (`mut-M{1..5}.out`) | 04:44–04:53 | one `-only-testing:` — `MornixUITests/SwipeDeleteUITests` | 7 | the two unit tests did not run: the second `-only-testing:` never reached `xcodebuild` |
| M6, first (`mut-M6.out`) | 04:53 | U1 alone, and `MornixTests/AlarmListLayoutTests` | 3 passed, 3 | nothing wrong with the run — it is M6 **surviving**: U1 then had no margin assertion, and T1, T2 do not see the insets |
| M6, rerun (`mut-M6-rerun.out`) | 05:31 | U1 alone, and `AlarmListLayoutTests` | 3 run, 2 passed, 1 failed | the margin assertion added; U1 fails (`:0.0` against `:16.0`) |
| M1–M6, final (`mut-M{1..6}-final.out`) | 05:36–05:47 | both, passed literally | 9 | — the table |

The first round's failures were real — M1's three, M2's one, M3's two, M4's one, M5's one are the
same tests that fail in the table — but each run was missing T1 and T2, so it could not have said
"the unit tests do not catch this", which is half of what the table says about M6.

The cause of the missing argument is in the driver's own comment (`/tmp/m9c3-mutate.sh`): the two
`-only-testing:` arguments were passed through an unquoted shell variable, and zsh does not split
one, so `xcodebuild` received a single argument. The driver now refuses a run in which no test ran
(`INVALID — no test ran`, exit 9); that guard has never fired — no run on record had `total 0` —
and every run in the table is read by its `total` being 9, never by `xcodebuild`'s exit status.
The same reading is applied to the full run in §1 (459).

**A correction.** The first draft of this section told a different story: that five runs had come
back in under two minutes with `exit=0` and `TEST SUCCEEDED` having run *no test at all*
(`total 0`), and that this was noticed because 1m 55s was too short. That is not what the files
show. The first-round logs have `Executed 7 tests` and, for M1–M5, `exit=65`; the five runs span
04:44:25–04:53:08, nine minutes; and no `total 0` line exists among them. The draft's account was
written from memory and was wrong; this one is read off `mut-M*.out`, `mut-M*.log` and their
timestamps.

## 6. Screenshots — SE, in `docs/reports/m9c3-screenshots/`

### 6.1 The Alarms page, before and after

Shot in the repository path, before any code was changed (on `21d71f9`) and after, with the same
launch arguments. Compared below the status bar with `PIL.ImageChops.difference` (the status bar's
clock differs between two shots).

| Shot | Pixels different |
|---|---|
| `m9c3-{before,after}-alarms-three-en.png` | 0 |
| `m9c3-{before,after}-alarms-three-zh.png` | 0 |
| `m9c3-{before,after}-alarms-three-en-dark.png` | 0 |
| `m9c3-{before,after}-alarms-states-en.png` | 0 |
| `m9c3-{before,after}-alarms-empty-en.png` | 0 |

The eight items the brief asks for, measured on `alarms-three-en` (`/tmp/m9c3-measure.py`, in
points):

| Item | Before | After |
|---|---|---|
| title | top 46.5, bottom 62.0, h 15.5; `minX` 16 | the same |
| summary card | y 81.0–184.5, h 103.5 | the same |
| card left / right margin | card x 16–359 (width 343): 16 and 16 | the same |
| gap between cards | 210.5 → 358.5: 12 | the same |
| summary card → first card | 184.5 → 210.5: 26 | the same |
| ad banner | `M5-FRAMES` `16.0, 516.0, 343.0x60.0` | the same |
| separators | none: in both gaps no row is a uniform colour other than the page background | the same |
| card corner radius | not measured on its own. The corner's anti-aliased pixels are what the 0-pixel difference is made of as much as any other pixel, and the two gaps above hold 40 and 21 distinct colours each (`184.5–210.5pt` and `346.5–358.5pt`) — before and after alike | the same |

The "before" readings are the "after" readings: the five pairs are 0 pixels different, which is
the stronger statement, and the table is what the difference is made of.

**The zh 0.5pt.** Three things, kept apart:

1. *The page.* With the margin as padding on the `List` (`12b8951`, `cf84ed6`) the zh page sat
   0.5pt lower than the baseline — every edge of the column, by the same measure on both shots
   (`/tmp/m9c3-after-list/measure-m9c3-alarms-three-zh.txt` against
   `/tmp/m9c3-before/measure-m9c3-before-alarms-three-zh.txt`):

   | | Baseline zh | Padding outside, zh | Row insets, zh |
   |---|---|---|---|
   | "+" button, top | 28.0 | 28.5 | — |
   | summary card, top | 80.0 | 80.5 | — |
   | first card, top | 209.5 | 210.0 | — |
   | second card, top | 357.5 | 358.0 | — |
   | pixels different from the baseline, below the status bar | — | 35,840 | **0** |

   The en page did not move under the padding (72 pixels different, all at the switches' right
   edge, x 359–362). With row insets the zh page is 0 pixels different from the baseline: the
   0.5pt is gone, not accepted. (The insets column has no measure of its own — a 0-pixel
   difference from the baseline makes the baseline's readings its readings.)
2. *The dialog shots.* There is no baseline to compare them with: the page's own delete
   confirmation did not exist before this PR. What was compared was the padding-outside build's
   zh and zh-Hant dialog shots with the row-insets build's: 21,854 and 23,240 pixels different,
   in both cases inside `(16, 28)–(358.5, 515.5)` — the list's content area, the page behind the
   dialog, which is what moved by 0.5pt; the dialog card itself is not in the difference.
3. *What is in the tree.* The four dialog shots committed in `bfef204` were from the
   padding-outside build; they were replaced in `265cf01` with shots from the row-insets build.

### 6.2 The other three pages, before and after the extraction

| Shot | Pixels different |
|---|---|
| `m9c3-{before,after}-clock-en.png` | 0 |
| `m9c3-{before,after}-stopwatch-en.png` | 0 |
| `m9c3-{before,after}-settings-en.png` | 0 |

Taken on the final code, not on an intermediate one. `MxPageTitleRow.swift` has two commits in
this branch — `375c2dc` (the extraction) and `13c054b` (its doc comment; the body is not touched) —
and `MxPageScaffold.swift` one, `375c2dc`; the "after" shots are from the build of `13c054b`.

### 6.3 `AdBannerUITests`, the whole class — `M5-FRAMES`

Tab bar \| scroll area \| title \| banner, in points. The Alarms page was `(16.0, 28.0, 343.0, 488.0)` for the
scroll area while the margin was padding on the `List`; it is now what the Clock and Stopwatch
pages have, column for column.

```
M5-FRAMES ads-on|alarms    |0.0,584.0,375.0x83.0|0.0,0.0,375.0x516.0|16.0,29.5,92.0x41.0  |16.0,516.0,343.0x60.0
M5-FRAMES ads-on|clock     |0.0,584.0,375.0x83.0|0.0,0.0,375.0x516.0|16.0,29.5,186.5x41.0|16.0,516.0,343.0x60.0
M5-FRAMES ads-on|stopwatch |0.0,584.0,375.0x83.0|0.0,0.0,375.0x516.0|16.0,29.5,168.0x41.0|16.0,516.0,343.0x60.0
M5-FRAMES ads-on|settings  |0.0,584.0,375.0x83.0|0.0,0.0,375.0x667.0|16.0,28.0,130.0x41.0|-
```

Three of three pass (`/tmp/m9c3-before/adbanner-class-insets.log`). Settings' title is at y 28
and the others at 29.5: Settings has no banner and is a column layout — so before this PR.

### 6.4 The swiped states, the dialogs, the empty state

Looked at one by one:

| Shot | What was looked for |
|---|---|
| `m9c3-swiped-en-light.png`, `-zh-light.png`, `-zhHant-light.png` | the circle and the label "Delete" / "删除" / "刪除" whole; the pill clear of the button; no separator, white block or cut edge |
| `m9c3-swiped-en-dark.png` | the same in the dark appearance |
| `m9c3-swiped-alarm-states-en-light.png` | the rows that carry status pills — the pills and the delete button do not overlap |
| `m9c3-swiped-en-light-ax1.png` | `.accessibility1`: the button is centred on the taller card — −2.00, §8.1. (The circle's width is 50pt in the shot; its height was not read at this size, and `isHittable` was not asserted there — U1 runs at `.large`.) |
| `m9c3-dialog-{en-light,en-dark,zh-light,zhHant-light}.png` | the page's own confirmation over the list, no editor sheet |
| `m9c3-after-alarms-empty-en.png` | the empty-state card in the `List`; `mx.alarms.emptyCard` is hittable — the full run's line, `/tmp/m9c3-se.log`, in part: `MX-SCROLLED alarms-empty: swipes=0 scroller=(0.0, 0.0, 375.0, 516.0) … mx.alarms.emptyCard (15.999999999998646, 99.0, 343.00000000000136, 128.0) hittable=true` |

## 7. Existing tests changed

### 7.1 The infrastructure — it knows one more container; no condition was loosened

The Alarms page is a `List`, which XCUITest reports as a `CollectionView`, so on that page
`scrollViews.firstMatch` is nothing. Four places looked for a scroll view there.

| Where | Was | Is | What it asks of the container |
|---|---|---|---|
| `AdBannerUITests.swift:90` `pageScrollView(in:)` | walked `app.scrollViews` | walks `app.scrollViews.allElementsBoundByIndex + app.collectionViews.allElementsBoundByIndex` (`:92`) | unchanged: `where scroll.isHittable` (`:93`) and `scroll.frame.contains(title.frame)` (`:94`); the return type and `settle()` are not touched |
| `DynamicTypeUITests.swift:135` (`reveal`) | `app.scrollViews.firstMatch.swipeUp(…)` | `scroller(in: app).swipeUp(…)` | the same swipe, at the same velocity, the same `tries` |
| `DynamicTypeUITests.swift:230` (`scrollToTheBottom`) | `let scroller = app.scrollViews.firstMatch` | `let page = scroller(in: app)` | the same loop, the same sentinel |
| `DynamicTypeUITests.swift:294` (`testCaptureScrolledToBottom`) | `app.scrollViews.firstMatch` | `let container = scroller(in:)` | used for a print |

`scroller(in:)` (`:122`) tries the scroll view first and returns it if it exists; only then the
collection view, whose existence it asserts. The pages that have a scroll view — Clock, Stopwatch,
Settings, the editor's sheet — are scrolled by it as before.

Not changed, as the brief says: `DynamicTypeUITests.swift`'s editor print (the sheet is still a
`ScrollView`), the `reveal` of `AlarmSoundUITests` and `SnoozeDurationUITests` (they scroll the
sheet), `AlarmFlowUITests.testTitleRowStaysOnScreenWhenListOverflows` (passes as it is), the
`mx.alarm.row` look-ups, and the M7 city-name gate. On the look-ups, counted rather than taken
from the brief: `"mx.alarm.row"` occurs 16 times in `MornixUITests` on `21d71f9` (2 + 3 + 4 + 4 +
1 + 2 across the six files the brief names) and the same 16 lines on the branch, byte for byte; the
branch has 11 more, all in the new `SwipeDeleteUITests.swift`. The brief says seventeen — its
`LiveAlarmKit` count of 5 includes a doc comment (`LiveAlarmKitUITests.swift:119`), which is not a
look-up (§10, item 7).

**`AccessibilityUITests` and `isHittable`** — the risk the brief flagged. The whole class was run
before anything was decided: 24 tests, 24 passed (`/tmp/m9c3-before/stage5-dyntype-a11y-flow.log`),
and the file is not touched by this branch — so neither suppression
(`matches: { !$0.isHittable }` / `{ $0.isHittable }`) could have been.

The three classes together (`DynamicTypeUITests`, `AccessibilityUITests`, `AlarmFlowUITests`) on
the tree before §3.2 was fixed: **49 run, 47 passed, 1 failed, 1 expected failure** — the same
counting as §1, where an expected failure is not a passed test (so `Executed 49 tests, with 1
failure`; by test case, 48 ended without an unexpected failure). The one failure is §3.2, the
expected one the M7 city-name gate. In the full run (§1) the three pass.

### 7.2 `testDisplayDigitsStayFixedAboveTheCap` — not in the brief

§3.2. The brief's rule for this PR was "the test infrastructure may come to know one more
container, and no assertion may be loosened". This change is not that: it is an existing test
that a `List` made fail, and it was changed to scroll for what it measures. It is offered for the
coordinator's review on its own terms:

- its three assertions are byte for byte what they were (`title.exists`; the two heights equal
  within 0.5; the title's height grows);
- the two things it measures are the same two things — the first alarm's time and the page title;
- its reading is 103.5 at both sizes, and the half that never needed the fix reads as it did on the
  failing run;
- the alternative — leaving it red — was not open: the full run would have been 456 / 1 / 2, which
  the brief says to stop on.

What it does not claim: that the page is right at `.accessibility5` because the first alarm is
below the fold. That is the `List` being a `List`; the row is one swipe away, and
`testAlarmsAtFiveSizes` and `testCaptureScrolledToBottom` hold that the last row's toggle is
reachable there.

## 8. Known — measured, and left as it is

### 8.1 On every row after the first, the delete button sits high

The system centres the button on the *cell*. Row 0's cell is its card. Every row after it carries
10pt of top padding — the gap between cards — so its cell is 10pt taller than its card and the
button sits 5pt high on top of the circle's 10pt.

| | circle centre | card centre | whole-button centre | whole − card | circle − card |
|---|---|---|---|---|---|
| row 0, en, `.large` | 268.50 | 278.50 | 276.75 | **−1.75** | −10.00 |
| row 0, zh, `.large` | 268.50 | 278.50 | 277.50 | **−1.00** | −10.00 |
| row 0, zh-Hant, `.large` | 268.50 | 278.50 | 277.50 | **−1.00** | −10.00 |
| row 0, en, `.accessibility1` | 347.00 | 359.00 | 357.00 | **−2.00** | −12.00 |
| row 1, en, `.large` | 411.50 | 426.50 | — | — | **−15.00** |

Row 0 and row 1 are XCUITest readings (the `M9C3-U1` lines above). The zh, zh-Hant and
`.accessibility1` rows are U1's pixel logic run on the committed swiped shots
(`/tmp/m9c3-u1-sim.py`, `/tmp/m9c3-u1-ax.py`); on the en `.large` shot it reproduces the test's
own numbers, which is what makes the others worth reading. Row 1's label was not measured.

Ruling 2: left as it is (option A). U1 asserts row 1 structurally — circle centre = card centre −
15, ±2 (`:283`) — so a change to the padding structure is caught, and nobody is asked to accept a
new magic number. Not taken: `.listRowInsets(top:)` on those rows, which would make the cell
taller by as much.

At `.accessibility1` the residual is −2.00 against a threshold of 2.5. U1 is asserted at
`.large` for that reason; the threshold stays at 2.5.

### 8.2 Under the dialog's scrim, the tab bar is dimmed about half as much as the page

When the page's delete confirmation is up, the tab bar is lighter than the page around it. Measured
on the two committed shots, `m9c3-dialog-en-light.png` against `m9c3-after-alarms-three-en.png` (the
same page with no dialog), as the mean brightness of each 1pt row, dialog ÷ plain:

| y (pt) | What is there | Dialog ÷ plain |
|---|---|---|
| 500–582 | the page: cards, the ad banner, the gap under it | 0.68 |
| 583 | the tab bar's top edge | 0.67 |
| **584–649** | **the floating tab bar** (`M5-FRAMES`: `0.0,584.0,375.0x83.0`) | **0.82–0.85** |
| 650–666 | below the tab bar, and beside its rounded ends | 0.68 |

So the scrim does reach the bottom of the screen — beside the tab bar's rounded ends (x ≤ 20 at
y 600) and under it, the ratio is 0.68, the same as on the page: the scrim is
`Color.black.opacity(0.32)` with `.ignoresSafeArea()` (`MxConfirmDialog.swift:33-34`), and it is
not stopped by the safe area. What is different is the tab bar itself: inside it the ratio is
0.82–0.89 (single samples at (40,592), (60,640), (300,590), (340,640)), so it is dimmed, by about
15–18% where the page is dimmed by 32%.

**This section first said the opposite, and it was wrong.** It said that the tab bar was not dimmed
at all — "at full brightness" — and explained it by `AlarmListView` not extending under the tab
bar, so that its overlay stopped where the page's content did. Neither was measured before it was
written; the row readings above are the measurement. The tab bar *is* dimmed, the scrim *does* go
under it, and the description the coordinator ruled on ("recorded, not fixed", in the message that
carried rulings 1 and 2) was this wrong one. The ruling's outcome is unchanged — nothing is fixed
here — but what is being recorded is a different fact, and the coordinator is told so (§12).

What is not established: *why* the tab bar takes about half the dimming. It is consistent with the
iOS 26 floating tab bar being a translucent material drawn over the page, which shows the scrim
behind it only in part — but no view hierarchy was read, and that is an account, not a finding.

The editor's confirm dialogs are inside a sheet, which covers the tab bar; they do not have this.

Not dealt with in this PR — recorded. To see it: `m9c3-screenshots/m9c3-dialog-en-light.png` (the
tab bar lighter than the page above and the strip below it).

## 9. Generators and the project file

| | |
|---|---|
| `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py`, twice | `project.pbxproj` md5 the same after the first and the second run; `Mornix.xcscheme` the same |
| `project.pbxproj`, `21d71f9` → the branch tip | 1425 → **1439**, **+14 lines, 0 removed**; on `c97cbb4`, before the report, 1437 (+12) |
| `Mornix.xcscheme` | no diff |
| `scripts/gen-strings.py`, `Localizable.xcstrings` | no diff |

The fourteen lines, each one — three source files × 4 (a `PBXBuildFile`, a `PBXFileReference`, a
group entry, a `Sources` entry), and the report × 2 (a `PBXFileReference`, a group entry):

```pbxproj
 1  59BE263BA9224D08A25C9DFA /* MxPageTitleRow.swift in Sources */ = {isa = PBXBuildFile; fileRef = EECB7DE94568A4ED2221DE35 /* MxPageTitleRow.swift */; };
 2  4764F618A5A928426F27B89C /* AlarmListLayoutTests.swift in Sources */ = {isa = PBXBuildFile; fileRef = 1A0D84DA49A35FDA1583E483 /* AlarmListLayoutTests.swift */; };
 3  EBE75A76AB2D8C8F4280B549 /* SwipeDeleteUITests.swift in Sources */ = {isa = PBXBuildFile; fileRef = AAB71841241EEEF5CAFDB43B /* SwipeDeleteUITests.swift */; };
 4  EECB7DE94568A4ED2221DE35 /* MxPageTitleRow.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = MxPageTitleRow.swift; … };
 5  1A0D84DA49A35FDA1583E483 /* AlarmListLayoutTests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = AlarmListLayoutTests.swift; … };
 6  AAB71841241EEEF5CAFDB43B /* SwipeDeleteUITests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = SwipeDeleteUITests.swift; … };
 7  FBFA7EFEA4E1D2A9815DB461 /* m9c3-report.md */ = {isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; path = m9c3-report.md; … };
 8      EECB7DE94568A4ED2221DE35 /* MxPageTitleRow.swift */,                         (group)
 9      1A0D84DA49A35FDA1583E483 /* AlarmListLayoutTests.swift */,                   (group)
10      AAB71841241EEEF5CAFDB43B /* SwipeDeleteUITests.swift */,                      (group)
11      FBFA7EFEA4E1D2A9815DB461 /* m9c3-report.md */,                               (group)
12      59BE263BA9224D08A25C9DFA /* MxPageTitleRow.swift in Sources */,               (Sources)
13      4764F618A5A928426F27B89C /* AlarmListLayoutTests.swift in Sources */,         (Sources)
14      EBE75A76AB2D8C8F4280B549 /* SwipeDeleteUITests.swift in Sources */,           (Sources)
```

(`…` marks the attributes cut for width; the lines are the generator's, unedited.)

- ① lines 1, 4, 8, 12 — `MxPageTitleRow.swift`
- ② lines 2, 5, 9, 13 and 3, 6, 10, 14 — the two test files
- ③ lines 7, 11 — this report, a `PBXFileReference` and a group entry, as `m9c1-report.md` and
  `m9c2-report.md` are. There is no `PBXBuildFile` for it: the report is in no build phase.

**The order of things, so that the two trees are not confused.** The full run (§1) and the six
mutations (§5) were made on `c97cbb4`, where the pbxproj is +12. This report's two lines were
added after, and they are the only difference between that tree and the branch tip: the report is
not built, so the two trees produce the same `Mornix.app`, `MornixTests` and `MornixUITests`.

The generator was run once more than the brief's two, with a file that is not in the tree: a
temporary probe test (§3.2) was added to the target, run, deleted, and the project generated
again. The pbxproj md5 after that was `5b53e3b5166a46aa55137f3d5163902d`, the one committed on
`c97cbb4` (+12); with the report registered it is `71b40b2c9c7976afcfdb0d0fdf175870` (+14), and
the same after each of the two runs above.
Screenshots are not registered — the pbxproj has no `.png`.

## 10. Where the brief was wrong

1. **§2, the code sample — margin as `.padding` on the `List`.** Corrected at 04:20; the sample
   now carries `.listRowInsets` on the rows. Measured on the SE with the padding on the `List`:
   the collection view was `(16, 28, 343, 488)` and the delete button sat at x 299–349, 26pt
   from the screen's right edge (16pt of list padding, then 10pt of the button's own margin);
   with insets the collection view is `(0, 0, 375, 516)`, the Clock and Stopwatch pages' frame,
   and the button at x 315–365, 10pt from the edge.
2. **§4, U1 — "the button's `midY` within 2pt of the card's".** The frame XCUITest reports is the
   50×50 circle; the label is outside it. On a correct implementation the circle's centre is
   10pt above the card's, so the assertion as written cannot pass. Not corrected in the brief's
   text — U1 at line 154 still reads so; superseded by ruling 1 (2.5pt, the whole button measured
   from pixels). The brief's own 03:40 erratum on this page is to the screenshot item (line 192:
   the button does not cover the whole row).
3. **§5, M6 — "a screenshot mutation; T1 is not affected".** The second half is right (T1 and T2
   pass under M6) and is the problem: no automated assertion caught it. Under ruling 4, U1's
   assertion 6 kills it.
4. **§7, first pitfall — "do not move the margin onto each row".** Withdrawn by the coordinator
   (ruling 3): it was an inference from spike 2, which had not tried the margin on the rows.
5. **§3 — the list of infrastructure that had to change was short by one.**
   `testDisplayDigitsStayFixedAboveTheCap` fails on a `List` for a reason the table does not
   have: a `List` builds only the rows on screen. §3.2, §7.2.
6. **§5, M3 — "U2 (the dialog does not appear)".** U3 fails too, for the same reason.
7. **§3 — "17 处 / 6 个文件" of `mx.alarm.row` look-ups, `LiveAlarmKit` 5.** There are 16: four
   in `LiveAlarmKitUITests.swift`. The fifth is a doc comment (`:119`: the one alarm this test
   creates is the one `mx.alarm.row` finds), not a look-up. No consequence — the count was
   there to say "change none of them", and none was changed.

## 11. Not verified

- **VoiceOver, the named action on a device.** `.accessibilityAction(named:)`
  (`AlarmListView.swift:189`) is the route by which VoiceOver reaches delete without a swipe.
  XCUITest has no API to enumerate custom actions; whether it is in the actions rotor, with the
  localised name, is not verified.
- **The swipe on a device.** How the gesture feels — the threshold, the spring-back, a full
  swipe that stops short of committing — is the system's and was seen on the simulator only.
- **VoiceOver's focus order in the page's delete confirmation.** Since `e2a7d3f` the dialog is an
  accessibility container (§3.1). Whether the container is a focus stop in its own right — so
  that VoiceOver lands on "Delete Alarm?" as a group before its title — is not verified; XCUITest
  cannot tell.
- **Persistence of a deletion across launches, at the UI level.** `-mxSeed` fills a store that is
  never written to disk, so this cannot be shown from a UI test. Deletion is held at the unit
  level (`AlarmStoreTests`, `AlarmSchedulerDeleteTests`), as the brief notes.
- **The 18 Pro.** Everything here is the SE; the larger device is the coordinator's run.

## 12. For the coordinator

- **Not in the brief, done:** §3.2 / §7.2 — one existing test changed so that it finds what it
  measures on a `List`. Its assertions are untouched.
- **Not done, deliberately:**
  - no centring assertion on rows 1+ beyond the structural −15 ± 2 (ruling 2);
  - the scrim and the tab bar (§8.2) — recorded, not fixed;
  - the accessibility sizes' residual (−2.00 at `.accessibility1`) — the threshold stays at 2.5;
  - the dark appearance's label is not measured by pixels: `isLabelGrey` is for the light
    appearance, and the test that uses it launches light.
- **Where I was wrong on the way, and what it cost:**
  - `cf84ed6` put the margin as padding on the `List` — the brief's sample as it first stood.
    Caught by `AdBannerUITests`, corrected in `13c054b`.
  - `cf84ed6` also gave the dialog a container identifier that folded its buttons away (§3.1).
    Caught by U2, U3, U7 on their first run; corrected in `e2a7d3f`.
  - The first round of M1–M5 ran without the two unit tests (§5.1) — the second `-only-testing:`
    argument was lost to an unquoted shell variable. Each run's `SUMMARY total` says 7; all six
    were run again as 9, and every number in §5's table is from that round — none from the first.
  - **The first draft of this report said that differently and wrongly** — "five runs that ran
    no test at all, `total 0`, noticed because they took 1m 55s". The files show `Executed 7
    tests` and nine minutes. Rewritten from the files (§5.1).
  - **The scrim (§8.2) was described wrongly, to the coordinator and in the first draft of this
    report**: "the tab bar is not dimmed". Measured on the committed shots it is dimmed, by about
    half as much as the page. The instruction "recorded, not fixed" was given on the wrong
    description; the fact now recorded is the measured one, and the outcome — nothing fixed —
    is the same.
  - **Other statements of the first draft, each checked against its evidence and changed.** The
    scrim is the one known to have reached the coordinator; whether any of these did was not
    checked against the messages. They are listed because the draft is where the report's facts
    come from:
    - the zh 0.5pt was said to be a difference "from the baseline" of the *dialog* shots
      (21,854 / 23,240). There is no baseline dialog shot; those counts are the padding-outside
      build's dialog shots against the row-insets build's. The 0.5pt is real and is the *page's*
      (two measure files), and it is gone with row insets (§6.1). The conclusion the coordinator
      asked to have written — the padding-outside layout is 0.5pt off, the row-insets layout 0
      pixels — is what the files show; only the draft's account of what was compared was wrong.
    - "seventeen `mx.alarm.row` look-ups" — sixteen (§7.1, §10 item 7).
    - "36 and 21 distinct colours" in the two gaps — 40 and 21 (§6.1).
    - the run's time, "42m 51s (… 2566s)" — the `xcresulttool` timestamps give 2565.9s, 42m 46s
      (§1.1).
    - `MxPageScaffold.swift` "−49 lines" — +1 and −49 (§2).
    - in §3.1, that `mx.confirm.cancel` was not found — no test reached it (§3.1).
    - the frame "read by XCUITest … three languages" — by XCUITest in en only; zh and zh-Hant
      are pixel readings of the centre (§4.2).
- **The zh dialog shots committed in `bfef204` were from the padding-outside build** and were
  replaced in `265cf01`.

## 13. Coordinator review

Made by the coordinator, independently of the agent's report and after the agent had finished.

### 13.1 What was re-read, and what it showed

- **The repository before the report.** `git status --porcelain` empty at `c97cbb4` and at `ce8341d`; the xcscheme untouched;
  `DEVELOPMENT_TEAM` 0 and `__pycache__` 0 in the tree; `c97cbb4..ce8341d` = this report and two pbxproj lines, nothing else.
  `origin/feat/m9-c3-swipe-delete` = `ce8341d`; `main` still `21d71f9`.
- **The source diff against `main`, every file.** `MxPageScaffold.swift` is the extraction and nothing else — the 49 removed
  lines (27 of comment, the 13 of `ViewThatFits`, the padding) and the 9 of `title` are in `MxPageTitleRow.swift` word for word,
  and the `+1` is the call. `AdBannerUITests.pageScrollView` walks one more container and its two conditions are unchanged.
  `MornixApp.swift` changes a doc comment only. `DynamicTypeUITests.scroller(in:)` is used at the three places the brief names,
  and the editor sheet's `ScrollView` is not touched. `AlarmListLayoutTests` and `SwipeDeleteUITests` were read in full.
- **The report's numbers against their files, not against the report.** `/tmp/m9c3-before/mut-M{1..6}-final.out`: six runs,
  each `SUMMARY total 9`, failures 3 / 1 / 2 / 1 / 1 / 1. The first round: `mut-M{1,5}.out` `total 7`, `mut-M6.out`
  `total 3 passed 3` — M6 surviving, as §5.1 says. `AlarmListView.swift` at `c97cbb4` is `069a3964bd33cae4f6c0abc3fc5bc7fb`.
  `/tmp/m9c3-se.xcresult`: 459 / 457 / 0 / 2 / 0.
- **The generator, in an isolated copy** (`git archive ce8341d` into `/tmp/m9c3-gen`, the generator run there, not in any
  checkout of the branch): `project.pbxproj` `71b40b2c9c7976afcfdb0d0fdf175870` before and after, `Mornix.xcscheme`
  `1d20142590146f026a684934fb45e2a9` before and after, 1439 lines, `__pycache__` 0. Run again on `45ac9b2` (§13.2): the same.
- **Two counts the report makes, counted again.** `"mx.alarm.row"` in `MornixUITests` on `21d71f9`: 16, in six files
  (2 + 3 + 4 + 4 + 1 + 2), and those 16 lines are byte for byte the same on the branch; `SwipeDeleteUITests.swift` has 11
  more. §7.1 is right and the brief's "seventeen" was wrong. `func test` in `MornixUITests`: 109 → 116; `@Test` in
  `MornixTests`: 341 → 343. Screenshots committed: 28.
- **Three screenshots looked at**: `m9c3-dialog-en-light.png`, `m9c3-swiped-en-light.png`,
  `m9c3-mutation-M6-side-by-side.png`. What they show is what §6.4 and §8.2 say: the tab bar under the dialog is darker
  than the plain page and lighter than the page around it; the swiped row has a red circle and a grey "Delete" under it;
  in the M6 pair the mutant's cards run to both edges and the real ones keep 16pt.
- **`testDisplayDigitsStayFixedAboveTheCap` (§3.2, §7.2) — ruled: accepted.** Its three assertions are not touched; what
  changed is how the two measured things are found, because a `List` does not build what is off screen. It is a real
  consequence of the ScrollView → List change and not a loosening.

### 13.2 The 18 Pro found a defect in a new test — fixed in `45ac9b2`

The first from-scratch full run on the 18 Pro (iPhone 18 Pro, 402 × 874 pt), on `c97cbb4`, 06:48 → 07:31, fresh DerivedData:

**459 — 457 passed / 1 failed / 1 expected failure**, `xcodebuild exit=65`. `/tmp/m9c3-18pro.log`, `/tmp/m9c3-18pro.xcresult`.

```
SwipeDeleteUITests.testSwipeRevealsACentredDeleteButton: XCTAssertEqualWithAccuracy failed:
  ("20.0") is not equal to ("16.0") +/- ("0.5") - the title starts at x 20.0, not at the page margin
```

**The test was wrong; the page was right.** U1 restated the page margin as the constant 16 — the compact margin. The rule is
`MxPageLayout.pageMargin(forWidth:)`: 16 up to 375pt wide (`MxSpacing.pageMarginNarrow`, `compactWidthLimit`), 20 on a wider
screen (`MxSpacing.pageMargin`). In the same run the other three pages' titles are at x **20.0** too (`M5-FRAMES` and the
`MX-DT` lines), and so are the Alarms page's title, summary card and first card: the page matches its siblings. The test's own
comment named the SE's 375pt as its reason — it restated one device's result, not the rule.

**The other five of U1's checks had never run on that device.** The margin check is the first; the `M9C3-U1` lines, printed
after it, are absent from that log. So the constant was not simply corrected and the test called green: it was run again.

The fix is in the test only (`45ac9b2`, `MornixUITests/SwipeDeleteUITests.swift`, no product file touched):

```swift
let margin: CGFloat = screen.width <= 375 ? 16 : 20
```

— the rule of `pageMargin(forWidth:)`, with its three sources named in the comment. No assertion is loosened: the expected
value is still one exact point, ± 0.5, on both devices. The doc comment's "x 16–359" and "x 0 to x 375" are now labelled as
the SE's readings.

| | SE (375pt, margin 16) | 18 Pro (402pt, margin 20) |
|---|---|---|
| title / summary card / first card, `minX` | 16.0 / 16.0 / 16.0 | 20.0 / 20.0 / 20.0 |
| summary card, right edge from the screen's | 16 | 20 |
| delete circle, frame | (315, 243.5, 50, 50) | (342, 285, 50, 50) |
| circle's right edge from the screen's | 10 | 10 |
| whole-button ink centre − card centre, row 0 (≤ 2.5) | −1.75 | **−1.50** |
| circle centre − card centre, row 1 (−15 ± 2) | −15.00 | **−14.83** |

The same geometry on both, moved by the wider screen; the 18 Pro's row-0 residual has 1.0pt to spare where the SE's has 0.75.

**Mutation M7 — the margin constant again, `20`.** Killed on the SE by U1: `SwipeDeleteUITests` 7 run, 6 passed, 1 failed —
`("16.0") is not equal to ("20.0") +/- ("0.5") - the title starts at x 16.0, not at the page margin`
(`/tmp/m9c3-se-mut7.xcresult`). The constant `16` is the failure this section opens with, on record in the 18 Pro run. The
expression is held from both sides. The file was restored after the mutation (md5 `8bf597ffe8ba167f3bc6d49eb105b82f`, the
bytes the 18 Pro ran).

**What this says about the review.** The coordinator read `SwipeDeleteUITests.swift` in full and had specified this very
check — "the summary card's `minX` is `MxPageLayout.pageMargin(forWidth:)`" — and did not see that it had landed as a
constant. When a UI test restates something from the app, what is restated has to be looked at on its own: a rule, or the
value the rule has on one device. A test green on the SE says nothing about the second device; §13.3 is why both are run.

### 13.3 Final runs — both devices, from scratch, on `45ac9b2`

`45ac9b2` is the tip: `ce8341d` plus the one test file. It is the commit that ships, so it is the commit both full runs were
made on. Each with a DerivedData directory made new and shown empty, `pgrep -x xcodebuild` empty, `git status --porcelain`
empty, `project.pbxproj` `71b40b2c…` printed in the call that launched the run.

**SE — iPhone SE (3rd generation) (`2605EAC5-D586-46F7-B730-F7172AA397E5`), 08:18:46 → 09:01:12.**

````
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "id=2605EAC5-D586-46F7-B730-F7172AA397E5" -derivedDataPath /tmp/m9c3-se-final-dd \
  -resultBundlePath /tmp/m9c3-se-final.xcresult -parallel-testing-enabled NO
````

`xcodebuild exit=0`, `** TEST SUCCEEDED **`. It compiled: `SwiftCompile` 142 step lines, `SwiftDriver` 47.
`/tmp/m9c3-se-final.log`, `/tmp/m9c3-se-final.xcresult`.

````
result: Passed
totalTestCount: 459
passedTests: 457
failedTests: 0
expectedFailures: 2
skippedTests: 0
````

**459 = 343 unit + 116 UI, 457 passed / 0 failed / 2 expected failures.** `✔ Test run with 343 tests in 31 suites passed after
5.350 seconds.` and `Executed 116 tests, with 0 failures (0 unexpected) in 2470.229 seconds`. The two are the brief's two gates
and no third: `DynamicTypeUITests.testLongCityNameWrapsInsteadOfTruncating` (`:682`, the M7 city-name gate) and
`LiveAlarmKitUITests.testGrantScheduleEditAndDeleteThroughRealAlarmKit` (`:81`). The same 457 / 0 / 2 as the agent's run on
`c97cbb4` (§1), and it could not have been otherwise: `45ac9b2` changes U1's expected margin from the constant 16 to a rule
that gives 16 on the SE, so on this device the expected value is what it was.

On the SE, the same checks: warnings by the brief's pattern **none** (`M8C1ZHTests.swift:152` once, excluded); restarts `0`;
`sandbox_apply` `0`; `Database is locked` `0`; `error:` `0`. U1's SE readings are those of §13.2's table, and the same to the
digit as the agent's run on `c97cbb4` (`M9C3-U1 page margin 16.0 | … | row0 circle frame (315.0, 243.5, 50.0, 50.0) … centre
278.5`). The bundle's test nodes: 459 — 343 unit, 116 UI; 457 `Passed`, 2 `Expected Failure`.

**18 Pro — iPhone 18 Pro (`FFD01FF8-2717-4A8B-966B-54A687CC6B2B`), 07:36:57 → 08:18:17.**

````
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B" -derivedDataPath /tmp/m9c3-18pro-dd2 \
  -resultBundlePath /tmp/m9c3-18pro-final.xcresult -parallel-testing-enabled NO
````

`xcodebuild exit=0`, `** TEST SUCCEEDED **`. This one compiled: `SwiftCompile` 142 step lines, `SwiftDriver` 47.
`/tmp/m9c3-18pro-final.log`, `/tmp/m9c3-18pro-final.xcresult`.

````
result: Passed
totalTestCount: 459
passedTests: 458
failedTests: 0
expectedFailures: 1
skippedTests: 0
````

**459 = 343 unit + 116 UI, 458 passed / 0 failed / 1 expected failure.** `✔ Test run with 343 tests in 31 suites passed after
5.878 seconds.` and `Executed 116 tests, with 0 failures (0 unexpected) in 2425.260 seconds`. The one non-pass is
`LiveAlarmKitUITests.testGrantScheduleEditAndDeleteThroughRealAlarmKit()` — the end-to-end gate, as on `main`. The SE's second
gate, the M7 city-name test, **passes** here, as on `main`.

The nine new tests, each read from the two bundles' own test nodes (`xcresulttool get test-results tests` — on both devices
459 test cases, 343 in `MornixTests` and 116 in `MornixUITests`; on the 18 Pro 458 `Passed` and 1 `Expected Failure`, on the SE
457 and 2):

| Test | 18 Pro | SE |
|---|---|---|
| `AlarmListLayoutTests` — the banner reserves exactly 68pt … (T1) | Passed | Passed |
| `AlarmListLayoutTests` — the title is the list's first row … (T2) | Passed | Passed |
| U1 `testSwipeRevealsACentredDeleteButton` | Passed | Passed |
| U2 `testDeleteAsksFirstAndCancelKeepsTheRow` | Passed | Passed |
| U3 `testConfirmDeletesThatRow` | Passed | Passed |
| U4 `testSummaryCardHasNoSwipeAction` | Passed | Passed |
| U5 `testAFullSwipeDoesNotDelete` | Passed | Passed |
| U6 `testLaunchArgumentOpensTheListPageDialogWithoutTheEditor` | Passed | Passed |
| U7 `testDialogTextInThreeLanguages` | Passed | Passed |

U1's readings on the 18 Pro in this run are the ones in §13.2's table, digit for digit — the same as in the single-class run
after the fix, so not a one-off. `testDisplayDigitsStayFixedAboveTheCap` runs the branch §3.2 changed here too: at
`.accessibilityXXXL` the time is at `(38.0, 648.0, …)` — scrolled for, on a taller screen than the SE's — and its height is
103.67 at both sizes against 103.5 on the SE; the cap holds on both devices. `testTitleRowStaysOnScreenWhenListOverflows` and
`testTabBarAndScrollAreaFramesOnEveryTab` pass.

Warnings, by the brief's pattern, excluding `main`'s `M8C1ZHTests.swift:152`: **none**; that one occurs once, as it must in a
run that recompiles the file. Restarts `0`; `sandbox_apply` `0`; `Database is locked` `0`; `error:` `0`.

### 13.4 Two corrections to what the coordinator had passed on

- **The tab bar under the dialog is dimmed.** Before the agent's correction (§8.2) the coordinator told the user it was not,
  and asked whether it should be a fix of its own. It should not: the scrim reaches the bottom of the screen and the tab bar
  takes about half the dimming the page does (0.82–0.85 against 0.68). Nothing to fix; the question is withdrawn.
- **The delete button's label is grey.** What was passed on was "a red circle with a label under it"; the label is the
  system's secondary-text grey, not red. §4.2 and §8.1 have it right.

### 13.5 For the device

Added to the device acceptance list, none of it visible from a simulator: the swipe's feel; the named accessibility action
in VoiceOver's actions rotor; whether the dialog's `.contain` container is a focus stop of its own; and whether the delete
button sitting 5pt high on every row after the first (§8.1) is acceptable to the eye — on the device, where it will be used.

Released to merge on the two runs of §13.3.
