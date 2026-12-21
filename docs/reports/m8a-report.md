# M8 stage A — engineering preparation (report)

Branch `feat/m8-release`, based on `main` @ `ae46b2e`.
Scope: AGENT-GUIDE §M8 *阶段 A*, items 1–6. No signing, no archive, no device, no push.

Executor: `m8a-impl`. Every number below points at a log under `/tmp/m8a-logs/`
(session-local; the verbatim evidence lines are quoted so the report stands on
its own). Nothing in this report was run on a physical device.

## Summary

| # | Item | Status |
|---|---|---|
| 1 | `gen-project.py`: skip `__pycache__` / `.pyc` | **Done** |
| 2 | `Local.xcconfig.example` aligned + Release team ID evaluated | **Done (comments); NOT implemented (evaluated → rejected, see §2)** |
| 3 | Settings → Privacy Policy link + ICP placeholder + tests | **Done** — mutation-verified (§7.3) |
| 4 | App Store placeholder link in one place | **Done (verified by grep, no code change needed)** |
| 5 | `scripts/capture-store-shots.sh` + 30 screenshots | **Done** (one deviation, §5) |
| 6 | App icon (concept ⑤) into `AppIcon.appiconset` | **Done** (PIL path, not sips — §6) |

| Check | iPhone SE (3rd gen) | iPhone 18 Pro |
|---|---|---|
| `xcodebuild build` | **SUCCEEDED, 0 warnings** | **SUCCEEDED, 0 warnings** |
| Unit tests (Swift Testing) | **265 / 265 passed** | **264 / 265 passed**, 1 failed — pre-existing flake, §7.2 |
| UI tests (XCTest) | **83 executed, 0 failures** | **83 executed, 0 failures** |
| Restarts (`Restarting after unexpected exit`) | 0 | 0 |
| `xcodebuild test` verdict | `** TEST SUCCEEDED **` | `** TEST FAILED **` (exit 65) — the unit flake only |

Baseline (M7, merged tree): 262 unit + 81 UI per device. Delta on both devices: **+3 unit, +2 UI** —
the tests added in item 3 (§3.3 lists them). No test was removed or skipped. Every test this
branch adds passed on both devices; the one failure is an M2 test this branch does not touch,
which passed 4 of the 5 times it ran on the 18 Pro (§7.2).

Generator determinism: `gen-project.py` and `gen-strings.py` re-run → zero change.
`DEVELOPMENT_TEAM` in `project.pbxproj`: **0** hits.
Icon md5, two runs: `c57859d4427777919b10dcc340ec15e6` / `c57859d4427777919b10dcc340ec15e6`.

---

## 1. `gen-project.py`: `scan_files` skips `__pycache__` and `.pyc`

**Changed:** `scripts/gen-project.py` — `scan_files` (the `os.walk` loop) and the
module docstring.

```python
dirs[:] = sorted(d for d in dirs if d != "__pycache__")
...
if os.path.splitext(f)[1].lower() in (".png", ".jpg", ".jpeg", ".pyc", ".pyo"):
```

**Verification — the fix is shown, not assumed.** A decoy `scripts/__pycache__/gen-project.cpython-39.pyc`
was planted and the OLD and NEW `scan_files("scripts")` were both run:

```
OLD count: 21 | NEW count: 20
OLD pycache hits: ['scripts/__pycache__/gen-project.cpython-39.pyc']
NEW pycache hits: []
```

With the decoy present and **without** `PYTHONDONTWRITEBYTECODE`, the generator
left `project.pbxproj` unmodified and the file contains 0 `__pycache__`/`.pyc`
matches. The decoy was then removed.

> Note on method: a first attempt at this comparison loaded the old script from
> `/tmp`, which made its `REPO_ROOT` (derived from `__file__`) resolve to `/`, so
> it scanned nothing and reported "0 hits" for the old code — a false pass. The
> comparison was redone loading the old script from inside the repo. Recorded
> so nobody reuses the broken check.

Determinism: generator run twice → `cmp` identical.

## 2. `Local.xcconfig.example` + Release team ID

**Changed:** `Config/Local.xcconfig.example` (a new section "SELECTING A TEAM IN
XCODE REWRITES project.pbxproj"), and the `gen-project.py` docstring records the
decision below. **No new `Config/Release.xcconfig`.**

### Evaluation — would Release pick up `-disable-sandbox`? **Yes.**

The question was answered by measurement, not by reading the config. Baseline,
with no command-line override:

```
Release, no override:   OTHER_SWIFT_FLAGS  → absent
                        DEVELOPMENT_TEAM   → absent
Debug,   no override:   OTHER_SWIFT_FLAGS  → -disable-sandbox
                        DEVELOPMENT_TEAM   → <set>   (masked)
```

Then a probe `Release.xcconfig` containing only the same `#include?` of
`Local.xcconfig` was passed with `-xcconfig` (kept outside the repo; nothing was
added to it):

```
Release + the same include:   OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox
                              OTHER_SWIFT_FLAGS =  -disable-sandbox
                              DEVELOPMENT_TEAM = <set>   (masked)
```

**Conclusion.** `#include?` is all-or-nothing. `Mornix.xcodeproj/xcuserdata/Local.xcconfig`
holds **both** `DEVELOPMENT_TEAM` **and** `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`,
so a `Config/Release.xcconfig` with the same include makes a **Release (store)
build compile with `-disable-sandbox`**. That is precisely the side effect the
brief named, so per "if you cannot be 100% sure, do not do it" the file was
**not** created and `gen-project.py`'s Release configuration still has no base
configuration.

**If Release does need the team id later** (for Archive in the Xcode GUI): use a
*separate* local file that contains only `DEVELOPMENT_TEAM`, e.g.
`xcuserdata/Local-Release.xcconfig`, included from a `Config/Release.xcconfig`
that registers as Release's base configuration. That keeps the sandbox flag out
of the store build. Left for the coordinator to rule on — it is not needed for
stage A, and Xcode already writes the team into the pbxproj for the GUI Archive
(which is then reverted before commit).

## 3. Settings → Privacy Policy + ICP placeholder

**Changed:**
- `Mornix/Features/Share/ShareCard.swift` — `MxLinks.privacyPolicy` added
  (`https://chen-kaiyuan.github.io/mornix-privacy/`). `MxLinks.appStore` unchanged.
- `Mornix/Features/Settings/SettingsView.swift` — `MxSettingsDivider()` +
  `privacyPolicyRow` after `shareMornixRow` in the permission group; the ICP row
  at the bottom, guarded by `if !icp.isEmpty`.
- `scripts/gen-strings.py` — `("settings.privacy", "Privacy Policy", "隐私政策")`
  and `("settings.icp", "", "")`; `Localizable.xcstrings` regenerated (32 lines
  added, 0 removed — the two keys only). Not hand-edited.
- `MornixTests/LocalizationTests.swift`, `MornixTests/ShareTests.swift` — 3 unit tests.
- `MornixUITests/ShareUITests.swift` — 2 UI tests (the file that already held the
  Settings "Share Mornix" row test).

### 3.1 The privacy row

A `Link` (not `ShareLink`), styled exactly like `shareMornixRow` — `MxLocalizedText`
+ `.mxScaledType("body")` + `Color.mxAccentInk`, the same frame/padding/
contentShape, `MxPressButtonStyle` — with `arrow.up.right` and
`accessibilityIdentifier("mx.settings.privacy")`. Visually confirmed in zh and en
on both store devices and the SE: accent-ink text, divider above, no blue system
tint.

### 3.2 The empty-string ICP value resolves to `""`, not to its key

`if !icp.isEmpty` only works if the runtime lookup returns an empty string.
`gen-strings.py` imposes no non-empty constraint (verified: the catalog entry is
`"value": ""` in both languages). A unit test, `icpIsEmpty`, pins the *runtime*
result: `language.string("settings.icp", in: .main) == ""` for en and zh-Hans.
It passes, so the row is really hidden.

> A first version of that test had the diagnostic string on the right-hand side
> of `==`, so it compared `""` against a sentence and failed. The compiled-table
> assertions in the same test passed, which is what separated "my assertion is
> wrong" from "the product falls back to the key". Fixed; the product was never
> at fault.

### 3.3 Tests added

Unit (Swift Testing):
- `ShareTests.privacyPolicyLink` — URL, scheme, host.
- `LocalizationTests.privacyPolicyTitle` — `Privacy Policy` / `隐私政策`.
- `LocalizationTests.icpIsEmpty` — table value `""` and runtime lookup `""`.

UI (XCTest, `ShareUITests`):
- `testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable` — zh and en: exists,
  correct label, below "Share Mornix" in the same card, same row height as the
  share row (±0.5pt), width ≥ 44, `isHittable`; and `mx.settings.icp` `exists == false`.
- `testSettingsPrivacyRowTapsWithoutCrashing` — taps the row, re-activates the
  app, asserts the Settings page and the row survive and the app is foreground.

The tap test deliberately does **not** assert on Safari: the link opens in
another process, and its UI is not this app's. The destination is covered by
`privacyPolicyLink`. What the test proves is that the tap is accepted and the
app is intact afterwards.

### 3.4 Mutation check

Two mutations, both on the SE against `ShareUITests`; both new tests fail when the row is
gone, and pass again once the file is restored (md5 checked). Details, the verbatim failure
lines and one honest limit of the tap test: **§7.3**.

## 4. App Store placeholder link — grep

```
$ grep -rn 'id000000000' --include='*.swift' .
./MornixTests/ShareTests.swift:324:        #expect(MxLinks.appStore.absoluteString == "https://apps.apple.com/app/id000000000")
./Mornix/Features/Share/ShareCard.swift:9:    static let appStore = URL(string: "https://apps.apple.com/app/id000000000")!
hit count (Swift): 2
non-Swift hits outside docs/: none
other hardcoded apps.apple.com URLs in Swift: none
consumers of MxLinks.appStore: SettingsView.swift:140 (ShareLink), ShareTests.swift:324–325
```

**Production code has exactly one occurrence — the `MxLinks` definition** (as the
brief states). The second hit is the unit test that *asserts* the placeholder
value; it is not a hardcoded link and it must not be changed (the value stays).
No code change was needed.

⚠️ **For stage D:** when the real App Store ID replaces the placeholder, **two**
places must change together — `ShareCard.swift:9` and the assertion at
`ShareTests.swift:324` — or `appStoreLink` will fail.

## 5. `scripts/capture-store-shots.sh` + screenshots

**New:** `scripts/capture-store-shots.sh`. Output: `docs/reports/m8-store-shots/`
— **30 screenshots**, 15 per device, plus 3 icon previews (§6).

| Device | Files | Pixel size | Role (AGENT-GUIDE §M8 task 11, revised) |
|---|---|---|---|
| `pro-*` iPhone 18 Pro (6.3") | 15 | 1206×2622 | **required** tier |
| `promax-*` iPhone 18 Pro Max (6.9") | 15 | 1320×2868 | optional large-display tier |

Per device: 5 pages × {zh 24h, en 12h} × light = 10, plus 5 pages × en 12h × dark = 5.
Text size `.large`. Frozen clock `-mxNow 2026-12-19T02:00:00Z`. Each device was
run on its own (`promax`, then `pro`), never both at once.

```
==> captured 15 screenshots (0 unfinished) into docs/reports/m8-store-shots   (promax)
==> captured 15 screenshots (0 unfinished) into docs/reports/m8-store-shots   (pro)
```

**Mechanics reused** from `capture-m7b-matrix.sh` / `capture-m6-matrix.sh`:
`simctl ui … appearance` / `content_size`, `simctl launch` with `-AppleLanguages`
/ `-AppleLocale`, the settled-frame test (two identical shots + not one flat
colour), save-and-restore of both simulators' text size and appearance,
`set -euo pipefail`, usage header.

### 5.1 The spec changed mid-task — and it caught a real defect

The coordinator revised AGENT-GUIDE §M8 task 11 while this was running. Two
consequences, both acted on:

1. **One size tier is now required, not 6.7"/6.5".** Apple's 2026 spec asks for
   "iPhone with Dynamic Island (medium display)", accepting **1206×2622** — which
   is exactly what the iPhone 18 Pro simulator produces. The 6.9" set is optional.
   The script header was rewritten to say this (it had described the old
   6.7"/6.5" requirement, which is no longer true).
2. **Screenshots must not have an alpha channel.** The first captures were
   **RGBA** — `simctl io screenshot` always writes RGBA — and would have been
   rejected. Audit of the first run: `exact store screenshot count: 30`,
   `RGBA with fully opaque alpha: 30`, `RGBA with any non-opaque pixel: none`.
   The fix is in the script: after each capture, Pillow flattens the image to
   RGB. Because the alpha was fully opaque, no pixel value changed. Both devices
   were then **re-captured with the fixed script** (not hand-converted), so the
   committed images are exactly what the script produces.

Final audit over all 30 files:
```
WITH alpha channel: none
wrong pixel dimensions: none (promax 1320x2868, pro 1206x2622)
all names match the <device>-<page>-<lang>-<theme> pattern: True
```

### 5.2 Visual check — every one of the 30 images was viewed

Checked for: truncation, placeholder text, anything abnormal beyond the ad
placeholder, and on the alarm page an enabled alarm plus the summary card.

- **alarms** — "下一次响铃 / Next alarm" card present; `周一 07:00` (zh, 24h) and
  `Mon 7:00 AM` (en, 12h); one toggle ON (07:00 Work), two OFF; `已过期`/`Expired`
  pill fully visible. No truncation.
- **editor** — title, wheel, Repeat/Label/Sound/Snooze, and the red Delete button
  fully above the home indicator on both devices.
- **clock** — 4 cities (London/Beijing/Sydney/New York), sorted by time, 12h in en,
  24h in zh. `UTC` for London, `GMT+8` for Beijing in zh and `+8h` in en
  (AGENT-GUIDE §2.1).
- **stopwatch** — all 5 laps fully visible on both devices, not covered by the ad.
- **settings** — the new **Privacy Policy** row is visible in all four settings
  shots (zh/en × 2 devices) and in dark mode; no blank ICP row anywhere.
- **dark** (5 per device) — contrast is fine on every page.

No problems found. **Nothing in product code was changed for the screenshots.**

### 5.3 One deviation, for the coordinator: the stopwatch is *paused*, not running

The brief asks for "running, with laps". **No existing seed gives both:**
`stopwatch-running` has `laps: []`; `stopwatch-paused` has 5 laps. Both were
captured and compared. Running with no laps renders as a large empty area under
the digits, which looks broken in a store shot; paused shows the Lap/Split/Total
table and the Resume button, i.e. it actually shows the feature. So the laps won
over "running".

Adding a "running + laps" seed would be a product-code change, which the brief
forbids for screenshots, so it was not done. **Ruling requested:** accept the
paused shot, or authorise a new Debug seed (≈5 lines in `DebugSeeds`) and re-run
the script (≈2 min per device).

### 5.4 Cosmetic observation (not changed)

The alarm labels are English in the **zh** screenshots too ("Work", "Weekend",
"Call") — the `three` seed's labels are not localized. This is seed data, not a
product defect; a zh store visitor will see English alarm names. Flagged only.

### 5.5 Script portability note

`/bin/bash` on this machine is **3.2.57**, which has no associative arrays. A
first draft used `declare -A` and would have aborted at the save-settings line
under `set -e`; caught by `/bin/bash -c 'declare -A …'` before the first run, and
rewritten with plain scalars as in the M6/M7b scripts.

## 6. App icon (concept ⑤)

**New:** `scripts/gen-app-icon.py`.
**Output:** `Mornix/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
(1024×1024) and a single-size `Contents.json`.

**Colours are the DESIGN.md tokens, not the reference image.** The reference
measures `~#C24617` / `#F7F3ED`; the tokens are `#C9501F` (`--mx-accent` light,
DESIGN.md line 47) and `#F7F3EC` (`--mx-bg` light, line 34). The reference's ink
was re-measured independently and reproduces the brief: width 731px = 71.4%,
height 29.0%, horizontal offset −0.05%, vertical +0.93%.

### 6.1 Why PIL, not `sips`

The brief's first choice was an SVG (`<text font-weight="300">`) through
`sips -s format png`. It was tried and **measured**, and fails on both counts the
ruling cares about:

- `sips` ignores `font-weight="300"` → the digits come out **Bold**;
- `sips` ignores `text-anchor` / `dominant-baseline` → the digits are **not
  centred** and overflow the left and right edges.

So the digits are drawn with Pillow/FreeType from the system font instead:

| | |
|---|---|
| Path | **PIL**, not sips |
| Font file | `/System/Library/Fonts/SFNS.ttf` |
| Index | **0** — the only face Pillow exposes: "System Font / Regular" |
| Weight | the font is **variable**; the named instance **`Light`** (300) is selected with `set_variation_by_name('Light')`, not by index |

This matches the app, which draws time digits with
`Font.system(size:weight: .light).monospacedDigit()` (`MxFont.swift:35`).

**On "tabular figures":** `.monospacedDigit()` is a layout feature for digits
that *change*. For the fixed string `6:30` every digit appears once, so tabular
and proportional cells are indistinguishable (advances at Light: `6` 361, `3` 347,
`0` 358 at 600px — under 2.5% apart), and this Pillow build has no FreeType
feature API for `tnum`. The icon uses the font's default digits; the report does
not claim `tnum` was applied.

The font size (386px) is **solved** so the ink width hits 71.5% of the canvas,
and the digits are centred on their **measured ink bounding box**, not on
typographic ascender/descender metrics.

### 6.2 Measurements (generator output, then re-measured by an independent code path)

```
  background  #C9501F — at (0,0) #C9501F, (1023,1023) #C9501F, (512,20) #C9501F
  ink bbox    x 146..878, y 372..653
  ink width   732px = 71.5% of canvas (target 71.5%, allowed 68–75%)
  ink height  27.4% of canvas
  centring    x +0.00%, y +0.05% off the canvas centre (allowed ±1%)
```
```
format: PNG | size: (1024, 1024) | mode: RGB | has alpha: False
metadata chunks in info: []
independent ink bbox: x 146..877 y 372..652 -> w=732px (71.5%) h=281px (27.4%)
independent centre: dx=+0.0px (+0.00%) dy=+0.5px (+0.05%)
exact #C9501F pixels: 992465 (94.65%) | corners: #C9501F ×4
ink core colour(s): ['#F7F3EC', '#F7F2EB']
```

| Requirement | Target | Measured |
|---|---|---|
| Background | exactly `#C9501F` | all four corners `#C9501F` |
| Digits | `#F7F3EC` | core `#F7F3EC` |
| Ink width | 68–75% | **71.5%** |
| Centred | ≤ 1% | x **+0.00%**, y **+0.05%** |
| Alpha | none | RGB, no metadata chunks |
| Weight | Light 300 | SF variable, named instance `Light` |

Ink **height** is 27.4% against the reference's 29.0%. Expected: the real SF Light
is less tall than the generated reference at the same width; the width — the
dimension the brief specifies — is matched.

**Determinism.** Three runs, same md5 every time:
`c57859d4427777919b10dcc340ec15e6` (run 1) / `c57859d4427777919b10dcc340ec15e6`
(run 2) / `c57859d4427777919b10dcc340ec15e6` (run 3). No renderer time stamp is
embedded: the image is saved as RGB with no metadata.

### 6.3 Preview and build

`docs/reports/m8-store-shots/icon-preview-{60,180,rounded}.png` — committed and
viewed: at 180px the strokes are thin and Light; at **60px `6:30` is still
legible**; the iOS rounded-corner simulation (22.37% radius on a dark ground) has
clean corners, no light fringe, solid coral to the edge, digits clear of the mask.

`Contents.json`:
```json
{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
```

The asset catalog compiler accepted the icon: both device builds below succeeded
with it in the project.

## 7. Builds, tests, mutation

### 7.1 Build (Debug, simulator, no signing)

Fresh DerivedData per run (`mktemp -d`). Warnings counted in **both** formats
(`file:line: warning:` and `macro expansion … warning:`).

| Device | Result | errors | `file:line: warning:` | `macro expansion … warning:` | any `warning:` line |
|---|---|---|---|---|---|
| iPhone SE | `** BUILD SUCCEEDED **` | 0 | **0** | **0** | **0** |
| iPhone 18 Pro | `** BUILD SUCCEEDED **` | 0 | **0** | **0** | **0** |

### 7.2 Full test suite

Run one device at a time (two `xcodebuild test` on one simulator can install the
wrong app — M7b report). Fresh DerivedData per run. Counted the way the M7b report
counts: unit = the `Test run with N tests` line, UI = the bundle's final
`Executed N tests` line. SE first, then the 18 Pro; never both at once.

| Device | Unit (Swift Testing) | UI (XCTest) | Restarts | Verdict | Log |
|---|---|---|---|---|---|
| iPhone SE | **265 / 265** | **83 executed, 0 failures** | 0 | `** TEST SUCCEEDED **` | `test-se-full.log` |
| iPhone 18 Pro | **264 / 265** (1 failed, see below) | **83 executed, 0 failures** | 0 | `** TEST FAILED **`, exit 65 | `test-pro-full.log` |

Evidence (verbatim):

```
(SE)  lines 1365–66  ✔ Test run with 265 tests in 25 suites passed after 5.913 seconds.
                      (an app os_log line, "Unbalanced calls to begin/end appearance
                       transitions", is printed in the middle of this line, so it reads
                       "…265 test<log>s in 25 suites passed after 5.913 seconds.")
(SE)  line 11054     Executed 83 tests, with 0 failures (0 unexpected) in 1799.703 (1799.842) seconds
(SE)  line 11064     ** TEST SUCCEEDED **
(Pro) line 2369      ✘ Test run with 265 tests in 25 suites failed after 5.610 seconds with 1 issue.
(Pro) line 11751     Executed 83 tests, with 0 failures (0 unexpected) in 1818.713 (1818.880) seconds
(Pro) line 11764     ** TEST FAILED **
```

Per test case, both devices: SE `passed 83 / failed 0 / started 83`; Pro
`passed 83 / failed 0 / started 83`. `Restarting after unexpected exit`: **0** in both logs.
The gated expected failure (Defect 1) fired once on the SE and is unchanged:
`DynamicTypeUITests.swift:619: Expected failure in -[MornixUITests.DynamicTypeUITests
testLongCityNameWrapsInsteadOfTruncating]: XCTAssertGreaterThan failed: ("18.5") is not greater
than ("26.0") …`. Its gate is `app.frame.width <= 375 && size.name != "large"`
(`DynamicTypeUITests.swift:597`), so on the 402pt-wide 18 Pro the same assertion runs **hard**
and passes — 0 `Expected failure` lines there, by design, not because the gate was skipped.
`XCTExpectFailure` itself was not touched.

The two new UI tests, verbatim:

```
(SE)  9901  …testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable]' passed (13.691 seconds).
(SE)  9929  …testSettingsPrivacyRowTapsWithoutCrashing]' passed (9.272 seconds).
(Pro) 10598 …testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable]' passed (13.987 seconds).
(Pro) 10626 …testSettingsPrivacyRowTapsWithoutCrashing]' passed (12.046 seconds).
```

**Against baseline 262 / 81:** +3 unit, +2 UI on both devices, all from item 3 (§3.3).

#### The one failure: `AlarmAuthorizationTests.streamUpdates()` — pre-existing, not this branch's

```
✘ Test "the stream pushes update the state" recorded an issue at AlarmAuthorizationTests.swift:91:9: Expectation failed: settled
↳ the pushed authorization did not reach the state
↳ settled → false
✘ Test "the stream pushes update the state" failed after 5.568 seconds with 1 issue.
```

- **What it is.** An M2 unit test (`e95f93d`). It waits up to 5 s for a value yielded into an
  `AsyncStream` to reach `@MainActor` state; under the full parallel run the main actor is
  held by layout-measuring tests and the listener task is not scheduled in time.
- **It is on record.** `m4-report.md` (first cold run failed, second passed), `m5-report.md`
  (3/3 cold runs failed; **a control run on untouched `main` failed the same way**, so it
  predates M5), `m6-report.md` ("pre-existing flake … Untouched").
- **This branch does not touch it.** `AlarmAuthorizationTests.swift`, `AlarmUpdateListener.swift`
  and `FakeAlarmScheduler.swift` are unmodified (`git status` clean for all three).
- **It is not specific to the 18 Pro.** Same device, same tree, after the full run:

| Run (18 Pro) | Selection | Result |
|---|---|---|
| 1 (cold, part of the full run above) | all unit, parallel | **264 / 265** — failed |
| 2 (`test-pro-isol-auth.log`) | `-only-testing:MornixTests/AlarmAuthorizationTests` | `✔ Test run with 11 tests in 1 suite passed after 0.021 seconds.` |
| 3–5 (`test-pro-unit-rerun{1,2,3}.log`) | `-only-testing:MornixTests` (all unit, parallel, warm) | `265 / 265 passed` ×3 |

  On the SE it passed in both the full run and a unit-only re-run
  (`test-se-unit-rerun1.log`: `✔ Test run with 265 tests in 25 suites passed after 4.951 seconds.`).

**So the acceptance line "full suite passes on both devices" is met on the SE and is one
pre-existing flake short on the 18 Pro.** It was **not fixed**: the test, the class it tests
and the fake it uses are not part of this branch, and M5/M6 left it untouched for the same
reason. `m5-report.md` already proposes the fix for its owner: replace the wall-clock poll
with an expectation on the stream's delivery (a continuation the fake resumes). Left for the
coordinator (§9 item 4).

### 7.3 Mutation check — the new UI tests fail when the row is broken

Method: the original `SettingsView.swift` was copied to `/tmp` (md5
`347efa9b827bd82e49c9ee43581be142`) — not `git stash`, which would touch other people's
changes — the mutation was applied with the Edit tool, `ShareUITests` was run on the SE with
`-only-testing:MornixUITests/ShareUITests` (5 tests: 3 existing + the 2 new), then the file
was restored from the copy and **the md5 was checked** before the confirming run.

| Run | Mutation | Result | Log |
|---|---|---|---|
| B | the row is **not rendered** (`privacyPolicyRow` replaced by a comment) | `Executed 5 tests, with 2 failures` — **both new tests fail**; the 3 existing ones pass | `mut-b-se.log` |
| A | the row **is** rendered, but `Link` is replaced by a non-interactive `Group` (same label, icon, frame, padding, identifier) | `Executed 5 tests, with 1 failure` — the exists/hittable test fails; the tap test still passes | `mut-a-se.log` |
| restored | none (md5 verified) | `Executed 5 tests, with 0 failures`, `** TEST SUCCEEDED **` | `mut-restored-se.log` |

**B — what the brief asked for.** Both new tests fail for the right reason, the first
assertion each one makes:

```
ShareUITests.swift:35: error: -[MornixUITests.ShareUITests testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable] : XCTAssertTrue failed - mx.settings.privacy did not appear
ShareUITests.swift:35: error: -[MornixUITests.ShareUITests testSettingsPrivacyRowTapsWithoutCrashing] : XCTAssertTrue failed - mx.settings.privacy did not appear
Test Case '…testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable]' failed (15.740 seconds).
Test Case '…testSettingsPrivacyRowTapsWithoutCrashing]' failed (14.471 seconds).
```

Nothing else fails, so the two tests are tied to this row and to nothing that happens to be
near it.

**A — a stricter mutation, and an honest limit it exposes.** This one keeps everything a
user sees. It compiled (0 build errors), and:

```
ShareUITests.swift:87: error: -[MornixUITests.ShareUITests testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable] : XCTAssertEqualWithAccuracy failed: ("20.5") is not equal to ("52.0") +/- ("0.5") - row height differs from Share in en
```

The exists test still catches it, but **indirectly**: a `Link` is an accessibility container,
so `mx.settings.privacy` resolves to the whole row (52pt, the share row's height). A `Group`
is not, so the identifier lands on the text inside it (20.5pt) and the "same height as the
share row" assertion trips. **The tap test does not catch it at all** — tapping a
non-interactive view neither crashes nor removes it, which is all that test claims to check
(its own comment says so). So:

- "the row exists, where it should be, the size it should be" — guarded (B and A);
- "the row is a *link to the right URL*" — guarded by the **unit** test `privacyPolicyLink`
  on `MxLinks`, not by the UI tests. A mutation of the *destination* (`MxLinks.privacyPolicy`)
  was not run as a UI mutation; it is covered by that unit test, which reads the same constant.

If a UI-level guard on "it is really a `Link`" is wanted, the test would have to assert on
Safari or on the link's accessibility trait; both are outside what this test was asked to do
(§3.3). Flagged, not changed.

### 7.4 Recorded results

All runs above, in the order they were made. Every one is a real log under `/tmp/m8a-logs/`
with a fresh `mktemp -d` DerivedData; nothing in this report is a number without a row here.

| # | Log | Device | What | Result |
|---|---|---|---|---|
| 1 | `build-se.log` | SE | `xcodebuild build` | SUCCEEDED, 0 warnings |
| 2 | `build-pro.log` | 18 Pro | `xcodebuild build` | SUCCEEDED, 0 warnings |
| 3 | `test-se-full.log` | SE | full `xcodebuild test` | SUCCEEDED — unit 265/265, UI 83/0 |
| 4 | `test-pro-full.log` | 18 Pro | full `xcodebuild test` | FAILED (exit 65) — unit 264/265 (pre-existing flake), UI 83/0 |
| 5 | `test-pro-isol-auth.log` | 18 Pro | `-only-testing:…/AlarmAuthorizationTests` | 11/11 passed, 0.021 s |
| 6–8 | `test-pro-unit-rerun{1,2,3}.log` | 18 Pro | `-only-testing:MornixTests` | 265/265 ×3 |
| 9 | `test-se-unit-rerun1.log` | SE | `-only-testing:MornixTests` | 265/265 |
| 10 | `mut-b-se.log` | SE | mutation B | 2 failures (the 2 new tests) |
| 11 | `mut-a-se.log` | SE | mutation A | 1 failure (exists test) |
| 12 | `mut-restored-se.log` | SE | after restore | 0 failures, TEST SUCCEEDED |

Not run, on purpose: any `xcodebuild` with signing, Archive, `-allowProvisioningUpdates`, a
physical device or `devicectl` (§9 item 4).

## 8. Generator determinism and `DEVELOPMENT_TEAM`

```
$ git checkout -- Mornix.xcodeproj/project.pbxproj Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme
$ PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py
wrote Mornix.xcodeproj/project.pbxproj: 127 file refs, 97 build files, 4 targets
wrote Mornix.xcodeproj/xcshareddata/xcschemes/Mornix.xcscheme
(run twice) → cmp: identical
$ PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-strings.py
wrote Mornix/Resources/Localizable.xcstrings: 139 strings x 2 languages
(run twice) → cmp: identical
$ grep -c DEVELOPMENT_TEAM Mornix.xcodeproj/project.pbxproj → 0
$ grep -c -E '__pycache__|\.pyc' Mornix.xcodeproj/project.pbxproj → 0
```

Sequence, so that it can be repeated: the two Xcode-rewritten files are restored from HEAD
first, **then** the generator is re-run — the other order would drop what the generator has to
add. Against HEAD the regenerated `project.pbxproj` differs by exactly 6 added lines, the file
references for the three new non-source files: `scripts/capture-store-shots.sh`,
`scripts/gen-app-icon.py`, and this report (`docs/` markdown is a project file for the
generator, like `m7b-report.md` before it). `Mornix.xcscheme` is rewritten by the generator and
is byte-identical to HEAD. The screenshots under `docs/reports/m8-store-shots/` are PNG and
are skipped by `scan_files` by design (raster images are not project files).

## 9. Not done / needs a ruling

1. **Release team ID — not implemented** (item 2). It *would* leak
   `-disable-sandbox` into the store build; measured, §2. If wanted, use a
   separate team-only local file.
2. **Stopwatch store shot is paused, not running** (item 5). No seed gives
   "running + laps"; adding one is a product change. Ruling requested, §5.3.
3. **6.9" set is optional.** Under the revised spec only `pro-*` (1206×2622) is
   required; whether to also upload `promax-*` is the coordinator's call.
4. **The 18 Pro's full run is one pre-existing flake short of green** (§7.2):
   `AlarmAuthorizationTests.streamUpdates()` failed once in the cold full run and passed
   the other 4 times it ran on that device (1 isolated, 3 all-unit); it passed on the SE too.
   Not fixed — the test, its class and its fake are not part of this branch, and M5/M6 left
   it untouched the same way. **Ruling requested:** accept "83/83 UI, 264/265 unit with the
   known flake" for the 18 Pro, or have the test's owner apply the fix M5 proposed.
5. **Not run, by instruction:** signing, Archive, `-allowProvisioningUpdates`,
   physical device, `devicectl`, push, PR, merge.
6. **Not touched, by instruction:** Defect 1 and its `XCTExpectFailure`;
   `Mornix/DesignSystem/`; `CityRowView.swift`; `MxLinks.appStore`'s value;
   the workspace DESIGN.md, prototype and icon reference; `JianXing/`.
7. **Observed, not changed:** the alarm labels are English in the zh store shots
   (§5.4); on the SE, `settings.note` is partly behind the tab bar — pre-existing
   on `main`, not introduced by the new row (the Pro/Pro Max are fine).
8. **`AGENT-GUIDE.md` is modified in the working tree and is NOT this agent's
   change** (the coordinator's §M8 task 11 revision, mtime 06:00:17). It was left
   alone and is **not** part of this commit.
9. **For stage D (not a blocker):** the App Store placeholder is in two places that must
   change together — `ShareCard.swift:9` and the assertion at `ShareTests.swift:324` (§4).

## 10. Files

Changed: `scripts/gen-project.py`, `scripts/gen-strings.py`,
`Config/Local.xcconfig.example`, `Mornix/Features/Settings/SettingsView.swift`,
`Mornix/Features/Share/ShareCard.swift`, `Mornix/Resources/Localizable.xcstrings`,
`Mornix/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`,
`Mornix.xcodeproj/project.pbxproj` (generator output),
`MornixTests/LocalizationTests.swift`, `MornixTests/ShareTests.swift`,
`MornixUITests/ShareUITests.swift`.

New: `scripts/capture-store-shots.sh`, `scripts/gen-app-icon.py`,
`Mornix/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`,
`docs/reports/m8-store-shots/` (30 screenshots + 3 icon previews),
`docs/reports/m8a-report.md`.
