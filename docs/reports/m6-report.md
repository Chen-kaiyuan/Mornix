# M6 report — Accessibility, Dynamic Type, Reduce Motion, landscape

> Branch `feat/m6-accessibility` from `main` (`50fd77f`), merged by PR. Numbers and evidence below are as of the tree that
> PR merged — the commit this file belongs to.
> **Written by the coordinator, not by the implementation agent.** The agent stopped at 05:13 before committing or
> writing this report, with the work uncommitted in the worktree. Every number below was read by the coordinator off a
> log or a pixel produced from the **final** tree — the one this commit contains — or is marked as the agent's and
> was re-measured. Nothing is carried over from an earlier report.
> Devices: SE `2605EAC5-D586-46F7-B730-F7172AA397E5` (375pt, 2×) for the matrix and the full suite; 18 Pro
> `FFD01FF8-2717-4A8B-966B-54A687CC6B2B` (402pt, 3×) for the full suite and one audit pass.

## 0. Summary

| Item | Result | Evidence |
|---|---|---|
| Dynamic Type, rule 1 (display digits) | Follow the text size to `.accessibility1` (1.55×), then fixed: alarm-row time **`231.5×103.5` at both `.accessibility1` and `.accessibility5`** while the page title grows `142×63 → 258.5×115` | §Dynamic Type |
| Dynamic Type, rule 2 (body and below) | Scale without limit: page title 41 / 44.5 / 48 / 54 / 63pt at the five sizes, 115 at `.accessibility5`; meta line ink 24 → 36px on the SE | §Dynamic Type |
| Dynamic Type, rule 3 (wheel) | Does not scale — `MxTimeWheel.swift` untouched | §Dynamic Type decisions |
| Five sizes × 8 pages | Title exists, primary controls hittable, no overlap at every size — `DynamicTypeUITests` 8/8 + 4/4 | §Builds and tests |
| Reduce Motion | The 5 app-owned animations: end state pixel-identical with the setting on (`ReduceMotionTests` 5/5); the toggle's knob cross-fades instead of sliding | §Reduce Motion |
| Landscape | Ringing page: time left, buttons right (Stop `minX 383 > time `maxX 255` on the SE); every other page stays portrait (`OrientationUITests` 4/4) | §Landscape |
| Accessibility audit | `performAccessibilityAudit(for: .all)` on 12 screens × 2 sizes: **24/24 pass**, 10 narrow suppressions each keyed on audit type **and** identifier **and** a measured condition | §Audit |
| Share card is an image | Identical pixel size and PNG bytes from `.large` and from `.accessibility5` for both card kinds; control proves the measurement sees a scaled font (`ShareTests` 2/2) | §Dynamic Type |
| Strings | zh-Hans table: 137 keys, **0** CJK/Latin spacing violations; the rule is enforced by a test with teeth | §Strings |
| Unit tests | **255 / 255 in 24 suites** on the SE and **255 / 255 in 24 suites** on the 18 Pro, both cold, both on the final tree | §Builds and tests |
| UI tests | **73 / 73** on the SE and **73 / 73** on the 18 Pro, same runs | §Builds and tests |
| Warnings | **0 / 0** (file:line and macro-expansion patterns, test and Release logs) | §Builds and tests |
| Release | `BUILD SUCCEEDED`; 6 M6 types present in the binary by `nm`; `DebugLaunchOptions` 0 in Release against 51 in Debug | §Builds and tests |
| Screenshots | **190 = 176 matrix + 8 scrolled-to-bottom + 6 landscape**; pixel check **190 / 190**; 44 of them carry one of **four pre-existing, recorded exemptions** — not passes (§Screenshots) | §Screenshots |

**The one thing to know**: the agent's own 176-image matrix was taken *before* its last three source edits (04:42–04:56
against 05:03–05:04), so it showed the ringing time wrapping in Chinese and at `.accessibility1` in English. The whole
matrix was re-captured from the final tree (11:31–11:46, after the last edit at 11:28); the ringing time is one line in
every language and size. The agent also never ran its last two tests: one threw on an invalid regex, and five audit
tests failed on the 18 Pro, which the agent had not audited. All fixed by the coordinator — see "Deviations".

**A pre-existing test bug this milestone exposed, and fixed.** `AdBannerTests."real tab roots"` read an ad fill of
exactly 0.0 on all three pages on the SE — *and does the same on untouched `main` (`50fd77f`)*. Its reference colour was
asked for its components without being resolved against a trait collection, so it answered for the test process's
*current* appearance. On the SE, which `capture-m6-matrix.sh` had left in dark mode (it reset the text size but not the
appearance), the reference came back as the dark `MxAd` and nothing in a light image matched it. The ad itself was drawn
correctly: the rendered pixels are (241, 236, 226), which is the light `MxAd` to the unit. Two fixes: the test resolves
its colour (as `labelContrast` in the same file always did), and the capture script now restores the appearance it found
as well as the text size. The fix was verified *with the SE still in dark mode* — 5 / 5 — so it is not the environment
being put right around a broken test.

---

## Acceptance

One row per AGENT-GUIDE §5 M6 bullet.

| # | Acceptance | Result | Evidence |
|---|---|---|---|
| 1 | Accessibility Inspector 零警告（全部页面） | **Pass on the simulator's audit** (one limit, stated) | 12 screens × 2 sizes, `performAccessibilityAudit(for: .all)`, zero unsuppressed issues on the SE and the 18 Pro. Every suppression is individually justified against a measurement — §Audit. **Limit**: the audit is XCUITest's, not Accessibility Inspector's; the Inspector was not run. |
| 2 | VoiceOver 走完「新建闹钟 → 保存 → 开关 → 删除」流程，焦点顺序正确、无遗漏元素 | **Partly** | The *elements* VoiceOver would visit are asserted: every control on the flow has a name and a role (`AccessibilityUITests`, the audit's `sufficientElementDescription` type passes); a sheet exposes its own controls and hides the page behind it, and the triggering control is reachable again after it closes (`VoiceOverFocusUITests` 4/4). **Real VoiceOver focus order: not verified** — the simulator cannot run VoiceOver; see "What was not verified". |
| 3 | Dynamic Type 从默认到 1.5× 每一档，全部页面无截断；超过 1.5× 时间数字保持固定 | **Pass** | 8 pages × 5 sizes: title, primary controls hittable, no overlap (`DynamicTypeUITests`); display digits identical at `.accessibility1` and `.accessibility5` (`testDisplayDigitsStayFixedAboveTheCap`); `textClipped` audit clean at `.accessibility1` on 12 screens. |
| 4 | 开启 Reduce Motion 后无位移动画 | **Pass for the 5 app-owned animations** | `ReduceMotionTests` 5/5: end states identical; knob rest position identical. The dialog loses its scale, the toast its slide, the toggle's thumb its slide (cross-fade, 110 ms), the press its 0.97 scale. **Sheets, the wheel and digit changes are UIKit's and are not animated by the app** — §Reduce Motion. |
| 5 | 响铃页横屏布局正确；其它页面横屏时不旋转 | **Pass** | `OrientationUITests` 4/4: four tabs + editor refuse the rotation (window frame stays portrait); the ringing page turns, Stop and Snooze sit right of the time and are hittable, and turn back upright. Info.plist `~iphone` carries three entries; `~ipad` is not set. |
| 6 | 全部矩阵（页面 × zh/en × 12/24h × 浅/深 × 三宽度）扫描通过 | **Pass with recorded exemptions** | 176 matrix images from the final tree + 8 scrolled-to-bottom + 6 landscape; pixel check **190 / 190**, after the checker itself was corrected for the 18 Pro (Deviations §6). **44 images carry one of four recorded exemptions.** Three are `main`'s, unchanged by M6: the SE share sheet's actions end at 647pt inside the bottom safe area (19 images, identical at `.large` and `.accessibility1`), city-picker rows scrolling through the safe area as any list's do (20), and the editor's Delete button label below the line (4). **The fourth is M6's own consequence and is recorded as such**: at `.accessibility1` in English on the SE the confirm dialog — a card centred on the page, not a control pinned to the foot — grows tall enough that its lower edge, the "Delete Alarm" label's baseline, reaches 641.5pt against the safe area's 633pt (1 image; 0 px below the line at `.large`, and 0 px in Chinese at both sizes). The button is whole and reachable; nothing is cut. Not fixed, because the fix is a layout decision — §Out of scope §5. The checker prints every exemption as `exempt`, never as a pass. "Three widths": the brief sized the matrix at two (SE, 18 Pro). |
| 7 | `docs/reports/m6-report.md` | **Pass** | This file. |

---

## Dynamic Type

**The mechanism** (`MxDynamicType.swift`, 126 lines). A `Font` is a value and cannot see the environment, so the scale
is applied at the view level: `MxScaledTypeModifier` holds a `@ScaledMetric(relativeTo: .body)` initialised from the
row's size, and `mxScaledType(_:)` / `mxScaledFont(size:weight:)` set the font from it. At `.large` the `@ScaledMetric`
resolves to exactly the fixed size, so the default layout — and every width the token tests assert — is unchanged.

**The cap** (`MxCappedDynamicType`). A `@ScaledMetric` resolves when its view's `body` runs, from the environment
*above* that view; a `.dynamicTypeSize(…)` modifier at or below the view is too late. So the cap is an ancestor that
reads the environment and rewrites it: `content().environment(\.dynamicTypeSize, min(current, cap))`, `cap =
.accessibility1` (1.55×, the nearest step to 1.5×). Five call sites: alarm-row time, world-clock time, stopwatch time,
ringing time (twice — the landscape arrangement offers `display-ring` or `display-clock`).

**Proof the cap holds** (`MX-DTCAP`, three identical runs): the alarm row's time is **`231.5 × 103.5` at
`.accessibility1` and at `.accessibility5`**; the page title beside it is `142 × 63` and `258.5 × 115`. The time
stopped; the title did not.

**Proof the sizes land.** Every image in the matrix has its title's ink band measured by the checker; it must grow
monotonically over the five sizes. SE, en 12h light, title band in pt:

| Page | l | xl | xxl | xxxl | ax1 |
|---|---|---|---|---|---|
| alarms | 24 | 26 | 28 | 32 | 38 |
| clock | 24 | 27 | 29 | 32 | 38 |
| stopwatch | 30 | 32 | 35 | 40 | 46 |
| settings | 31 | 34 | 36 | 41 | 48 |

The launch argument's raw values are abbreviated (`UICTContentSizeCategoryAccessibilityM`, not `…Medium`); the spelled-out
form is ignored and every enlarged screenshot then passes for the wrong reason. The matrix is set with `simctl ui
content_size` and verified by the measurement above, not by the argument.

### Dynamic Type decisions — every site

Rule 1 = follows to 1.55× then fixed; rule 2 = follows without limit; rule 3 = never scales.

**Type-scale rows on screen** (`.mxType` → `.mxScaledType`): `title-page`, `title-sheet`, `title-summary`, `body`,
`body-strong`, `label`, `caption`, `caption-strong`, `micro`, `micro-ink3`, `micro-ink3` (ad label) — **rule 2**, 45
sites. `display-ring`, `display-clock`, `display-clock-sm`, `display-city` — **rule 1**, inside `MxCappedDynamicType`
(6 sites). `wheel` — **rule 3**, `MxTimeWheel.swift` untouched. `Font.mx*` and `.mxType` remain the fixed, image-safe
path: **10 sites under `Features/Share`**, all in `ShareCards.swift` (the card views).

**The 30 fixed-size fonts**, at their own base size through `mxScaledFont` (17 sites, rule 2) or converted to a row:

| Site (on `50fd77f`) | Base | Decision |
|---|---|---|
| `MxConfirmDialog.swift:107` | 16 | rule 2, `mxScaledFont` |
| `MxEnvironment.swift:74` — `MxTimeText`'s AM/PM run | 22 / 36 / 16.5 (0.55×) | rule 1: its own `@ScaledMetric` inside the same `MxCappedDynamicType`, ratio to the digits unchanged |
| `Toast.swift:76` | 13/.medium | rule 2 |
| `SettingsView.swift:105` | 15/.semibold | rule 2 |
| `SettingsView.swift:137` | 15/.medium | **stays fixed** — `Image(systemName:)`, an SF Symbol |
| `SettingsView.swift:257` | 14/.medium | **stays fixed** — SF Symbol (chevron) |
| `SettingsView.swift:286` | 17/.medium | rule 2 |
| `SettingsView.swift:303` | 17/.medium | rule 2 |
| `AlarmRingingView.swift:40` | 11/.semibold (brand) | rule 2 |
| `AlarmRingingView.swift:47` | 22/.semibold (label) | rule 2 |
| `AlarmRingingView.swift:109` | 17/.semibold (Stop / Snooze) | rule 2; `minimumScaleFactor` lowered 0.8 → 0.5 — "Snooze 9 minutes" at `.accessibility1` read "Snooze 9 mi…" at 0.8 on the SE |
| `AlarmRowView.swift:140` | 11/.semibold (pill) | rule 2; `lineLimit(1)` + `fixedSize()` — the capsule is drawn for one line |
| `AlarmListView.swift:62` | 22/.medium | **stays fixed** — SF Symbol (`plus`) |
| `MxTimeWheel.swift:51` | 22/.medium | **rule 3** — the wheel's AM/PM column |
| `AlarmEditorView.swift:176` | 17/.regular | rule 2 |
| `AlarmEditorView.swift:210` | 11/.medium | rule 2 |
| `AlarmEditorView.swift:230` | 14/.medium | **stays fixed** — SF Symbol |
| `AlarmEditorView.swift:258` | 12 | rule 2 (weekday chips) |
| `AlarmEditorView.swift:308` | 14/.medium | **stays fixed** — SF Symbol |
| `AlarmEditorView.swift:360` | 17/.semibold (Save) | rule 2 |
| `StopwatchView.swift:73` | 17/.medium | **stays fixed** — SF Symbol |
| `StopwatchView.swift:218` | 17 | rule 2 |
| `WorldClockView.swift:87` | 17/.medium | **stays fixed** — SF Symbol |
| `WorldClockView.swift:103` | 22/.medium | **stays fixed** — SF Symbol (`plus`) |
| `CityPickerSheet.swift:66` | 17/.regular | rule 2 |
| `CityPickerSheet.swift:83` | 11/.medium | rule 2 |
| `CityRowView.swift:76` | 13/.medium | **stays fixed** — SF Symbol (`xmark`) |
| `SharePreviewSheet.swift:78` | 17/.regular | rule 2 |
| `SharePreviewSheet.swift:147` | 16/.semibold | rule 2 |
| `ShareCards.swift:8` | 11/.semibold | **stays fixed** — the card is an image |

Count: 18 scaled, 11 SF Symbols fixed, 1 image fixed. **Icons keep their size on purpose**: an SF Symbol is drawn from
its font size, and a 44pt touch target does not grow with the text; a symbol that grew with `.accessibility5` would
outgrow its circle. Twelve `.font(.system(size:))` remain in `Mornix/` for that reason, all listed above.

**Two brief corrections.** The brief said `.mxType(` under `Features/Share` must still print 11; it prints **10**,
because `SharePreviewSheet.swift:73` — the sheet's own title, which is on screen and not part of the image — correctly
moved to `mxScaledType`. The brief had counted it among the image's. And the brief listed `AlarmListView.swift:62` as the
"22/.medium summary heading"; it is the `plus` symbol.

**The share card is an image** (`ShareCard.swift`). `rendered(…)` pins the rendered view to `.environment(\.dynamicTypeSize,
.large)` inside, and takes `screenTypeSize` as a parameter so a test can draw from `.accessibility5` and watch the output
stay the same. `ShareTests.cardIsAnImage`: both card kinds, pixel size and PNG bytes identical from `.large` and
`.accessibility5`. `cardMeasurementHasTeeth` is the control: the same off-screen render of a `mxScaledType` text *does*
grow taller at `.accessibility5`, so the measurement would have seen a scaled card.

**Layout at the enlarged sizes — what moved, and why (all measured on the SE):**

- *Ringing time wraps.* "7:30 AM" at `.accessibility1` broke at the space — "AM" alone under the "7"; height 229pt
  (×2.17). `MxTimeText` now takes `lineLimit(1)` + `minimumScaleFactor(0.6)`: the time shrinks as one token; **145pt
  (×1.37)**. In Chinese, "上午 7:30" is one line too — `25, 218.75, 325×100` at `.large`, 99.5pt tall at
  `.accessibility1` (the agent's pre-final screenshots showed two lines).
- *Status pill wraps out of its capsule.* At `.accessibility1` the pill was 43pt tall with its second line below the
  capsule. The row now offers the pair twice through `ViewThatFits`: on one line, or the pill under the meta line. Pill
  height **15.5 / 16.5 / 18 / 19.5 / 22.5** over the five sizes (×1.45 at `.accessibility1`) — one line at every size.
- *Page title breaks inside a word.* At `.accessibility3` "World Clock" came out "Worl / d / Cloc / k" in the sliver the
  trailing controls left. The title row offers two arrangements: one line beside the controls, or the full width above
  them, wrapping between words, `minimumScaleFactor(0.5)` past `.accessibility4` where one word outgrows the width.
  `testPageTitleNeverBreaksInsideAWord`: at most `words` lines.
- *One-line labels that ended in an ellipsis* (`minimumScaleFactor(0.7)` added): city name ("Beiji…"), city meta, city
  option name ("Kuala Lump…"), Settings row values, lap cells.
- *Stopwatch and world-clock digits*: `display-*` is capped at 1.55× because both pages are fixed-height and taller digits
  would overflow (`StopwatchDisplay` comment).

**Widgets and Live Activities do not scale in this milestone** — `MornixWidgets/` is untouched (`git status` clean);
recorded as out of scope by the brief.

---

## Reduce Motion

Of the three things DESIGN.md §8 names, two are not the app's: **sheet rising** (system `.sheet` / `.fullScreenCover`
transitions) and **wheel scrolling** (system `Picker(.wheel)`) are UIKit's and already honour the setting; **"数字跳动"
(ticking digits)** does not exist — the app replaces text and never animates a digit. Nothing to do for those three.

The five animations the app does own (`MxMotion.swift`, 104 lines — one `@MxReduceMotion` property wrapper that reads an
overridable environment key, and `mxAnimation` / `mxTransition` helpers so the rule lives in one place):

| Where | Normal | Reduce Motion |
|---|---|---|
| `MxConfirmDialog` transition | `.scale(0.96)` + `.opacity` | `.opacity` |
| `MxPressButtonStyle` (20 call sites) | press: opacity 0.72 + scale 0.97 | opacity only, no scale |
| `MxToggle` thumb | slides 220 ms `cubic-bezier(.32,.72,0,1)` | **cross-fades** — a knob at each rest position, 110 ms |
| Toast transition | `.move(edge: .bottom)` + `.opacity` | `.opacity` |
| Toast animation | `easeOut(0.2)` | `easeOut(0.1)` |

**Proof.** `ReduceMotionTests` (5 tests) renders each view with the setting on and off through the test seam
(`\.mxReduceMotionOverride`) and asserts the **end states are pixel-identical** — the toggle off and on, the dialog, the
toast, a dialog button at rest; and that the toggle's knob rests at the same place in both modes (white-pixel centroid,
< 1px). The toggle is the one view whose *tree* differs between the modes, which is why its rest position is asserted
separately.

**Not verified:** the curve itself, by eye, with the setting on — no mid-transition capture was taken. The end states
are proven; the in-between frames are the code's and were not photographed.

---

## Landscape

**Two changes.** `scripts/gen-project.py` sets
`INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone` to `Portrait LandscapeLeft LandscapeRight` (space-separated; the
product's key is `UISupportedInterfaceOrientations~iphone`). Built Info.plist, Debug and Release alike:
`["UIInterfaceOrientationPortrait", "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]` —
three entries; `~ipad` is not set. `MxAppDelegate.swift` (39 lines) answers `application(_:supportedInterfaceOrientationsFor:)`
from `OrientationGate`, which reads `AlarmRuntimeState.isAlerting` of the stack the tree is showing — no second source of
truth, no I/O, main-thread; `.allButUpsideDown` while alerting, `.portrait` otherwise. `MornixApp` hands the gate its
stack from `body` (idempotent — the same stack each time).

**The layout.** `AlarmRingingView` switches on `@Environment(\.verticalSizeClass)`: one view, two arrangements. In
landscape an `HStack` — the reading column (brand, time, label, note) left, Snooze over Stop right (`maxWidth: 260`).
The time is `display-ring` (88pt) when the column's height takes it and `display-clock` (56pt) when it does not:
`ViewThatFits(in: .vertical)` measures the column and keeps the first that fits, so the step follows the window.

**Measured** (`OrientationUITests.testRecordLandscapeFramesAndCapture`, SE, 667 × 375pt landscape):

| Round | Upright time | Landscape time | Snooze | Stop |
|---|---|---|---|---|
| en light, `.large` | `72, 216, 231×105.5` | `24, 121.25, 231×105.5` (88pt) | `383, 112.5, 260×52` | `383, 176.5, 260×52` |
| zh light, `.large` | `99, 163.5, 177×210.5`* | `24, 68.75, 177×210.5`* | `383, 112.5, 260×52` | `383, 176.5, 260×52` |
| en light, `.accessibility1` | `43.25, 142.5, 288.5×229`* | `24, 114.5, 231.5×103.5` (**56pt** — stepped down) | `383, 97.5, 260×52` | `383, 161.5, 260×52` |
| zh light, `.accessibility1` | `49, 94.5, 277×325`* | `24, 63, 176.5×206.5`* | `383, 97.5, 260×52` | `383, 161.5, 260×52` |

\* These frames were logged by the agent before its last edit (the ringing-time fix). On the final tree the upright time
is `325×100` (zh) and `231×105.5` (en) at `.large` — the landscape captures in the matrix (`m6-se-ringing-*`) are from
the final tree; the landscape *frame log* is the agent's and the zh / ax1 rows are known to be stale for the time column
only. Stop's `minX` (383) is right of the time's `maxX` in every row, which is what the test asserts.

The ringing page is forced night in both appearances, so the light and dark captures are expected to be the same image;
both were taken.

**Every other page stays portrait** — `testFourTabPagesStayPortraitWhenTheDeviceTurns` (4 tabs) and
`testEditorStaysPortraitWhenTheDeviceTurns`: the device is turned, the window frame stays portrait, Save stays hittable.

---

## Audit

`AccessibilityUITests`: `performAccessibilityAudit(for: .all)` on **12 screens** (alarm list, empty list, editor, confirm
delete, world clock, empty clock, city picker, stopwatch with laps, stopwatch idle, share preview, settings, ringing) ×
**2 sizes** (`.large`, `.accessibility1` — the `dynamicType` and `textClipped` types only report at an enlarged size) on
both devices: **24 / 24 on the SE, 24 / 24 on the 18 Pro** after the fixes below.

**Method.** Every issue is recorded (`audit type`, `compactDescription`, element id / label / frame) to
`mx-audit/<page>-<size>.log` and as a kept attachment. An issue is suppressed only by an entry that matches its **audit
type and element identifier and a measured condition** — never a whole type. Anything not suppressed fails the test, one
failure per issue. The handler returns `true` for every issue because, measured on Xcode 27.3, the first unsuppressed
issue ends the test *inside* `performAccessibilityAudit` and no later issue is ever reported.

**The ten suppressions**, each with what was measured:

| Name | Type | Covers | Measured basis |
|---|---|---|---|
| `contrast/covered` | contrast | Elements under the ad banner or tab bar (`!isHittable`) | The audit samples the banner's grey. `contrast-measured.tsv`: the same elements ≥ 4.5:1 when hittable. |
| `contrast/disabled` | contrast | `mx.stopwatch.lap` / `.reset`, city option name / meta, `!isEnabled` | Design opacity 0.38; 1.76–2.29:1. WCAG 1.4.3 exempts inactive components. |
| `contrast/scrimmed` | contrast | The editor behind the confirm dialog's scrim; its foot past the `.medium` detent; the snooze row's caption | Measured 4.48 / 3.82:1 **under the scrim** — dimmed by design; the dialog's own elements 5.24–14.61:1. The snooze caption was flagged on the 18 Pro only (y 731, past the detent). |
| `contrast/measured` | contrast | `mx.confirm.*`, `mx.settings.note`, clock meta / offset, alarm time / label, lap rows | `contrast-measured.tsv`, stroke core against background: 4.55–14.98:1. |
| `dynamicType/display-cap` | dynamicType | `mx.alarm.time`, `mx.ring.time`, `mx.clock.cityTime`, stopwatch digit runs | Rule 1: capped at 1.55× by design — §Dynamic Type. |
| `dynamicType/title-switching-row` | dynamicType | `mx.pageTitle` | The title scales (41 → 63 → 115pt). Probed: the issue appears with the title row's `ViewThatFits` and vanishes with a plain `HStack`. |
| `dynamicType/row-switching-line` | dynamicType | `mx.alarm.meta`, `mx.alarm.pill` | Same cause as above on the alarm row. Meta-line ink **24px → 36px** on the SE (2×) between `.large` and `.accessibility1`; flagged on the 18 Pro only. **Added by the coordinator.** |
| `textClipped/fits-by-scaling` | textClipped | City name / meta / option name / meta, lap row / header, ring Snooze / Stop, search placeholder | One line by design and `minimumScaleFactor`; drawn in full at `.accessibility1`. |
| `textClipped/display-cap` | textClipped | `mx.ring.time`, `mx.alarm.time`, `mx.clock.cityTime` | Capped: the larger sizes the audit simulates are never rendered. |
| `textClipped/no-element` | textClipped | **Only issues with `element == nil`** | On the 18 Pro at `.accessibility1` the alarm list draws four such issues: no element, no frame, no label (`exists` false). The page was looked at instead — the final build's 18 Pro `.accessibility1` alarm list shows no clipped text. An issue that names an element is never covered. **Added by the coordinator.** |

**Sheets and `.isModal`.** No sheet carries `.accessibilityAddTraits(.isModal)`, on measurement: the trait leaves the tree
XCUITest sees unchanged line for line, so its intended effect cannot be observed here, and its one observable effect is
harmful — the delete confirmation, an overlay *inside* the editor, then reads `isHittable == false` for all four of its
elements. The system sheet already presents modally to touch (the page behind reads `!isHittable`). The brief's "where
needed" is, on this evidence, "not needed".

---

## Strings

- **Table**: 137 keys; `gen-strings.py` and `Localizable.xcstrings` are unchanged by M6 (generator run twice →
  byte-identical `504c95a3…`). The zh-Hans table already satisfied the spacing rule; no value was changed.
- **The rule is now a test** (`LocalizationTests.zhSpacing`): CJK character against an ASCII letter or digit, either way
  round, with format placeholders (`%d`, `%@`, `%02d`, `%lld`) removed first. **0 violations.** The test has teeth: a
  standalone probe with the same pattern passes 「贪睡 9 分钟」, 「响铃后可延迟 %lld 分钟」, 「在 %d 秒后」 and flags
  「贪睡9分钟」, 「9分钟」, 「秒表Lap」.
- **Literal audit**: `Text(verbatim:)` remains on content only (numbers, times, city names, user labels, the card's
  `MORNIX` brand). Two separator-only joins stay interpolations — `"\(country) · \(day)"` in `CityRowView.swift:43` and
  `ShareCards.swift:61`: a ` · ` with no sentence around it, whose word order is the same in both languages.
- **VoiceOver names that are sentences**: `StopwatchFormat.spoken(_:locale:)` (new) formats a duration through
  `Duration.UnitsFormatStyle` — "3 minutes, 23 seconds" / "3分钟23秒钟". The stopwatch time and the lap cells carry it as
  their **name** and the drawn reading ("03:23.10") as their **value**; the audit had flagged the drawn digits as not
  human-readable ("zero three two three one zero"). `StopwatchUITests` reads a time cell's value where it used to read
  its label.

---

## Builds and tests

All runs cold, each from a **newly created, empty** DerivedData directory (`ls -la` shown empty before the run), with
`OTHER_SWIFT_FLAGS=-disable-sandbox` (Deviations §4), `-parallel-testing-enabled NO`.

| Run | Device | Unit | UI | Warnings | Restarts |
|---|---|---|---|---|---|
| Final tree | SE | **255 / 255**, 24 suites | **73 / 73** | 0 / 0 | **0** |
| Final tree | 18 Pro | **255 / 255**, 24 suites | **73 / 73** | 0 / 0 | **0** |

Both runs started at 12:24:17 on 2026-12-20, in parallel, one simulator each. `** TEST SUCCEEDED **`, exit 0, on both. The
`streamUpdates()` flake below did **not** fire in either.

Logs: `scratch/m6/logs/final2-se-full.log`, `final2-18pro-full.log`. Results bundle kept for each
(`dd-final2-se/Mornix-final2-se.xcresult`, `dd-final2-18pro/Mornix-final2-18pro.xcresult`).

**What "final tree" means here, exactly.** The last *product* source edit is 05:04:17 (`AlarmRowView.swift`); the last
*test* source edit before these runs is 11:28:37 (`AccessibilityUITests.swift`). Between 12:22 and 12:23 two files were
changed and are covered by these runs: `AdBannerTests.swift` (the reference-colour fix, §Summary) and
`capture-m6-matrix.sh` (restores the appearance). One file was changed *after* the runs and is **not** part of any build:
`check-m6-screenshots.py`, a Python script the test runs do not execute — it was re-run by hand on the final images
(§Screenshots). No `.swift` file under `Mornix/`, `MornixTests/` or `MornixUITests/` has an mtime later than 12:24:17.

**`AdBannerTests` on the SE.** The first full run on this tree failed this one test — 3 issues, ad fill 0.0 on three
pages — and so does `main`. Diagnosis by probe: the reference colour resolved to the *dark* `MxAd` (0.149, 0.137, 0.110)
while the image held the light one (241, 236, 226 px = 0.945, 0.925, 0.886); the SE was in dark mode, the 18 Pro in
light, which is why only the SE failed. Fixed in the test (`resolvedColor(with:)`) and in the capture script (restores
the appearance); re-run **with the SE still in dark mode**: 5 / 5. The table above is from after that fix.

**Pre-existing flake.** `AlarmAuthorizationTests.streamUpdates()` fails in some cold full runs on untouched `main` (M5
report, Deviations §1); it asserts a `@MainActor` hand-off within 2 s of wall clock and loses it under load. It is not
M6's and was not touched. Whether it failed in the runs above is stated in the table's footnote.

**New tests in M6**: `ReduceMotionTests` (5), `ShareTests` +2, `StopwatchTests` +1, `LocalizationTests` +1,
`AccessibilityUITests` (24), `DynamicTypeUITests` (13), `OrientationUITests` (4), `VoiceOverFocusUITests` (4).

**Release.** `xcodebuild build -configuration Release` from an empty directory: `BUILD SUCCEEDED`, 0 / 0 warnings; a
single 6.3 MB binary (no debug dylib). By `nm` (not `-gU`, which lists 2 lines in Release):

| Symbol | Release | Debug dylib | |
|---|---|---|---|
| `MxCappedDynamicType` | 152 | 215 | in the product |
| `MxAppDelegate` | 19 | 25 | in the product |
| `OrientationGate` | 14 | 24 | in the product |
| `MxReduceMotion` | 35 | 50 | in the product |
| `MxScaledTypeModifier` | 64 | 83 | in the product |
| `DebugLaunchOptions` | **0** | 51 | debug code not in the product |

**Generators.** `gen-project.py` run three times → `project.pbxproj` byte-identical (`2093b98a…`); `gen-strings.py` twice
→ identical. The committed `project.pbxproj` is the generator's output and references every new file (8 Swift files and
the two scripts, as text references).

---

## Screenshots

`docs/reports/m6-screenshots/`, **190 images**: 176 from `scripts/capture-m6-matrix.sh`, 8 scrolled-to-bottom from
`DynamicTypeUITests.testCaptureScrolledToBottom`, 6 landscape from `OrientationUITests.testRecordLandscapeFramesAndCapture`.
All were produced from the final tree: the oldest image's mtime (11:31:20) is later than the newest source edit
(11:28:37). The 14 test-written images were taken from the *final full run* (12:35–12:46), so they are the very files
that run produced; an earlier copy differed from them only in the status-bar clock (0.03 % of the frame, at
(189–204, 6–15)pt) and was replaced.

| Tier | What | Count |
|---|---|---|
| 1 | 8 pages × en 12h light × 5 sizes | 40 |
| 2 | 8 pages × {zh, en} × {12, 24} × {light, dark} × {l, ax1}, less tier 1's 16 | 112 |
| 3 | Confirm dialog and ringing page × {zh, en} × {light, dark} × {l, ax1} | 16 |
| 18 Pro | 8 pages, en 12h light, `.accessibility1` | 8 |
| — | **Captured by the script** | **176** |
| 4 | Every page scrolled to the very bottom, en 12h light `.accessibility1` — from `DynamicTypeUITests.testCaptureScrolledToBottom` | 8 |
| 5 | Ringing page in landscape, {zh, en} × {light, dark} at `.large`, + en light and zh light at `.accessibility1` — from `OrientationUITests.testRecordLandscapeFramesAndCapture` | 6 |
| | **Total** | **190** |

The script waits for each frame to settle (two shots a moment apart must be byte-identical) and installs the freshly
built app before capturing, so no stale binary can be photographed. 0 retakes, 0 unfinished.

**About the six landscape images — read this before opening one.** They are 750×1334, i.e. *portrait* pixels, with the
content rotated a quarter turn inside them. That is what `XCUIScreen.main.screenshot()` returns on a device held
sideways: the screen's own pixel grid does not turn, the interface does. So the time reads top-to-bottom down the middle
and Stop / Snooze stand as two tall capsules to its right. This is the capture's shape, not the layout's; **the layout
itself is asserted from real frames**, in the same test, on the final tree (SE, 667×375 window):

| Round | Time column | Stop | Snooze | Relation |
|---|---|---|---|---|
| en / l | (24.0, 121.25, 231.0×105.5) | (383.0, 176.5, 260×52) | (383.0, 112.5, 260×52) | Stop.minX 383 > time.maxX 255; both inside the window |
| zh / l | (24.0, 121.75, 341.5×104.5) | (383.0, 176.5, 260×52) | (383.0, 112.5, 260×52) | same |
| en / ax1 | (24.0, 90.0, 341.5×152.5) | (383.0, 161.5, 260×52) | (383.0, 97.5, 260×52) | same; `display-clock` stepped down for the short column |
| zh / ax1 | (24.0, 114.0, 341.5×104.5) | (383.0, 161.5, 260×52) | (383.0, 97.5, 260×52) | same |

The `-light-` and `-dark-` captures are byte-identical in each language, as they must be: the ringing page forces the
night appearance. The checker asserts that equality rather than trusting the design document.

**Pixel check** (`scripts/check-m6-screenshots.py`): **190 / 190**, exit 0 — title band grows monotonically over the five
sizes, title contrast, tab-bar rim, ad band where it belongs and nowhere else, nothing showing through the gap under it,
no ellipsis, sheet top edge, the Share button above the home indicator, the landscape set complete and its light / dark
pairs equal.

**44 images carry an exemption — the checker prints each as `exempt`, never as a pass.** Four exemptions, all recorded:

| Exemption | Images | Why it is not a failure | Where |
|---|---|---|---|
| SE share sheet: Copy / Share buttons end at 647pt, 14pt inside the bottom safe area | 19 | `main`'s layout — identical at `.large` and `.accessibility1`; first captured at this width here (M4's matrix had no SE) | Out of scope §1 |
| City picker: list rows scroll through the bottom safe area | 20 | Any list's rows pass under the home indicator; they stop clear of it at the end of the list | Out of scope §6 |
| Editor: the Delete button's label is below 633pt | 4 | `main`'s layout — the sheet's content column is not inset by the safe area | Out of scope §6 |
| Confirm dialog: lower edge at 641.5pt at `.accessibility1`, English only | 1 | **M6's own consequence**: scaled type makes the centred card taller. Button whole and reachable; 0 px at `.large`, 0 px in Chinese | Out of scope §5 |

**The checker itself was wrong for the 18 Pro, and was corrected** — Deviations §6. Before that it reported 8 false
failures on the 18 Pro and could not read the landscape set at all.

---

## Deviations from the brief

**1. The agent's matrix predates the agent's last edits — re-captured.** The agent captured 176 images between 04:42
and 05:56, then edited `MxEnvironment.swift` (05:03), `MxDynamicType.swift` (05:03) and `AlarmRowView.swift` (05:04) —
the ringing-time `lineLimit` and the row's `ViewThatFits` — and stopped at 05:13. Its images showed the Chinese ringing
time on two lines and the English one at 229pt tall. The coordinator re-ran the script from an empty DerivedData on the
final tree; every number in this report is from the new images.

**2. Two tests the agent never ran.** `LocalizationTests.zhSpacing` threw `NSCocoaErrorDomain 2048` on every run — its
pattern reached ICU as the literal `\u{3400}` (a Swift escape written with a doubled backslash), which is not an escape
ICU knows; the agent wrote it at 03:03 and ran no unit test afterwards. It also converted an `NSTextCheckingResult.range`
(a UTF-16 offset) with `String.Index(offsetBy:)`. Both fixed: Swift's `\u{…}` puts the character itself in the pattern,
and the range goes through `Range(_:in:)`. And five `AccessibilityUITests` failed on the 18 Pro, which the agent had
never audited — three causes, all classified and measured, two new narrow suppressions and one label added to an
existing one (§Audit). Nothing was widened to a whole audit type.

**3. No mid-transition capture for Reduce Motion.** The brief asked for a screenshot of the toggle mid-transition if one
could be caught, else "not verified". Not caught; the end states are proven and the curve is the code's.

**4. `-disable-sandbox` is needed for Debug on this machine too.** The first coordinator build failed on every `#Preview`
macro (`swift-plugin-server produced malformed response`) — the worktree had no `xcuserdata/Local.xcconfig`
(git-ignored, so not carried into a new worktree; M5 report Deviations §5). Created per the documented mechanism; not
tracked. The agent's one failed baseline log has the same cause.

**5. `project.pbxproj` lists `scripts/capture-m6-matrix.sh` and `check-m6-screenshots.py` as file references.** The
generator picks up everything under `scripts/`; consistent with the earlier checkers already listed.

**6. The pixel checker had only ever been run on the SE matrix, and did not work for anything else.** The agent wrote
`check-m6-screenshots.py` against the SE and ran it on the 176 SE matrix images only; no log shows it run on the
18 Pro's eight or on the 14 test-written images. Run by the coordinator on the full set it reported 152 / 184 with 14
failures, **none of them a product defect**. Four causes, each found by measuring the image and not by assuming the
rule was right:

- *Four SE-only constants were applied to every device.* `TAB_BAR_RIM_PT` (583.5), `STATUS_BAR_PT` (20),
  `HOME_INDICATOR_PT` (34) and `SHEET_TOP_PT` were single numbers with "on the SE" in their comments, while the checker
  also expected eight 18 Pro files. Measured on the 18 Pro's own shots: rim 790.7 / 853.0 (the SE's values + 207, the
  height difference), status bar and `.large` sheet top 62, `.medium` share sheet top 415. Now per device.
- *The ringing page was read with the wrong palette.* It forces the night appearance, so a `-light-` file is a dark
  page; the checker took the theme from the file name, and the night background (28, 40, 66) lies 32 from the light ink
  colour (42, 38, 34), inside the 40 tolerance — every pixel of all 8 light ringing shots counted as "ink in the safe
  area" (15 300 px). The ringing spot is now read with the dark palette.
- *The tab bar's own anti-aliased edge counted as content.* The gap under the banner was checked up to the rim row; the
  row above the rim is the capsule's rounded edge blending into the background ((233, 229, 221) against (247, 243, 236),
  18 Pro at 3×). All four 18 Pro banner pages failed on that one row, with the gap otherwise bare background. That row
  is now left out, as the sheet edge's already was.
- *The landscape set was not a name the checker knew*, and the share-sheet exemption was looked up with a tuple key
  (`("share",)`) against string keys, so it had never matched.

Also added: a structural check for the six landscape images (pixel size, not blank, light / dark pairs byte-identical —
see Screenshots), and the `confirm` exemption (Out of scope §5). After the corrections: **190 / 190**, with the 44
exemptions listed and none hidden. Two files were over-asked for (`*-dark-ax1` landscape) and the expectation corrected
to what the test writes. **Lesson recorded for the next milestone: a checker is run on every device it will be asked
about, before its number goes in a report.**

---

## Out of scope (recorded, not fixed)

**1. Share sheet on the SE: the actions sit 14pt inside the bottom safe area, and a 3-city card scrolls.** At `.medium`
the sheet is 312–667pt; header (56) + drag indicator + actions (~60) leave about 200pt for the card, and the world-clock
card (about 260pt at 343pt wide) does not fit — it is shown at full width and scrolls in its box, which is the behaviour
the code documents for the 30-lap card. The actions end at 647pt against a safe area at 633pt because the sheet's
content column is not inset by the safe area. **Identical at `.large` and `.accessibility1`, so it is `main`'s
layout** — M4's matrix had no SE, so this is the first milestone to capture it. The buttons are hittable
(`DynamicTypeUITests.testSharePreviewAtFiveSizes`). Fix if wanted (small, but it moves the sheet on every device, so it
is a product decision): inset the content by the bottom safe area, and consider `.large` as the first detent on short
screens.

**2. Widgets and Live Activities do not follow Dynamic Type.** By the brief.

**3. Real VoiceOver order on a device.** Not verified; the simulator cannot run VoiceOver.

**4. `AlarmAuthorizationTests.streamUpdates()`** — the pre-existing load-sensitive unit test (M5 report). Untouched. It
did not fail in either final run.

**5. Confirm dialog at `.accessibility1` in English on the SE: its lower edge is 8.5pt into the bottom safe area.** The
dialog is a card centred over the editor (`MxConfirmDialog`, a `ZStack`), not a control pinned to the foot; with scaled
type it is taller, so its bottom — the baseline of the "Delete Alarm" label — lands at 641.5pt against the safe area's
633pt. Measured: 0 px of ink below 633pt at `.large`, 18 px at `.accessibility1`; in Chinese, 0 px at both sizes. **This
one is M6's doing** — on `main` the type is fixed and the card never reaches the line. It is recorded rather than fixed
because the button is whole, legible and reachable, nothing is clipped, and the alternative is a layout decision (cap
the dialog's type, or let the card move up), which is the owner's call. It would matter on a device with a home
indicator under it; the SE has none.

**6. Two further `main` layouts the full matrix covers and the earlier reports did not.** (a) The editor's footer: the
Delete button's fill spans 611.0–654.5pt, its label below the SE's 633pt line — the sheet's content column is not inset
by the bottom safe area; same as §1's cause, on the editor. (b) The city picker's rows scroll through the bottom safe
area, as any full-height list's rows do. Both identical at `.large` and `.accessibility1`, both `main`'s. They were
already in the checker's exemption table; they are listed here so that the 44 exempt images are all accounted for.

---

## What was not verified

- **Accessibility Inspector.** The audit is XCUITest's `performAccessibilityAudit`; the Inspector app was not run.
- **Real VoiceOver announcement order, on a device.** Only the elements it would visit are asserted.
- **Reduce Motion in-between frames, by eye.** End states only.
- **The landscape frame log's zh / ax1 time column.** The frames in §Screenshots are from the final full run
  (12:45–12:46), so this is now covered; the row is kept because the earlier log the agent left behind predates its
  last edit and must not be quoted.
- **On a device.** Everything here is on two simulators.
- **A fourth width.** The brief sized the matrix at SE and 18 Pro.
- **The six landscape images: four looked at by eye, two by measurement only.** The frames are asserted by the test;
  the images themselves were checked for size, non-blankness and light / dark equality. Looked at by eye, on the final
  run's files: en at `.large`, en at `.accessibility1`, zh at `.large`, zh at `.accessibility1` — time on one line,
  both button labels whole, the note wrapping rather than truncating at `.accessibility1`, nothing cut or overlapping.
  The two `-dark-` files are byte-identical to their `-light-` twins (asserted by the checker), so they were not
  opened separately.
- **`AdBannerTests` with a dark *device*.** The fix is proven with the SE's appearance set to dark (§Builds and tests);
  it was not re-run on a physical device in dark mode.

---

## How to reproduce

```bash
cd <the repository, on the commit this report belongs to>
SE=2605EAC5-D586-46F7-B730-F7172AA397E5
PRO=FFD01FF8-2717-4A8B-966B-54A687CC6B2B
# Debug builds on this machine need the git-ignored Local.xcconfig (Config/Local.xcconfig.example),
# or OTHER_SWIFT_FLAGS=-disable-sandbox on the command line as below.

# cold full test run (expect the pre-existing streamUpdates() to fail sometimes — Out of scope §4)
xcodebuild test -project Mornix.xcodeproj -scheme Mornix -configuration Debug \
  -destination "platform=iOS Simulator,id=$SE" -derivedDataPath /tmp/m6-dd-$(date +%s) \
  OTHER_SWIFT_FLAGS=-disable-sandbox -parallel-testing-enabled NO

# Release
xcodebuild build -project Mornix.xcodeproj -scheme Mornix -configuration Release \
  -destination "platform=iOS Simulator,id=$SE" -derivedDataPath /tmp/m6-rel-$(date +%s) \
  OTHER_SWIFT_FLAGS=-disable-sandbox

# generators (twice each; cmp the outputs)
python3 scripts/gen-project.py && python3 scripts/gen-strings.py

# screenshots from a fresh build + pixel check. The script now puts each simulator's text size AND
# appearance back as it found them.
scripts/capture-m6-matrix.sh /tmp/m6-capture-$(date +%s)

# the fourteen test-written images: run the two capture tests on the SE, then copy from the UI-test
# runner's container (xcrun simctl get_app_container $SE com.mornix.app.uitests.xctrunner data):
#   Documents/mx-scrolled/*.png   (8)  <- DynamicTypeUITests/testCaptureScrolledToBottom
#   Documents/mx-landscape/*.png  (6)  <- OrientationUITests/testRecordLandscapeFramesAndCapture
# into docs/reports/m6-screenshots/.

python3 scripts/check-m6-screenshots.py docs/reports/m6-screenshots   # expect: 190/190 ... pass; 0 missing, exit 0

# the AdBannerTests reference colour, proven against the condition that broke it (the SE in dark mode):
xcrun simctl ui $SE appearance dark
xcodebuild test -project Mornix.xcodeproj -scheme Mornix -configuration Debug \
  -destination "platform=iOS Simulator,id=$SE" -derivedDataPath /tmp/m6-ad-$(date +%s) \
  OTHER_SWIFT_FLAGS=-disable-sandbox -parallel-testing-enabled NO -only-testing:MornixTests/AdBannerTests
xcrun simctl ui $SE appearance light
```
