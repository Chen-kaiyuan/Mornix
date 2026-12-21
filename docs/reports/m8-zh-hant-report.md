# M8-C1 — Traditional Chinese (zh-Hant, Hong Kong wording) — report

Branch `feat/m8-zh-hant`, based on `main` @ `6ba7d54`. Tested commit `fff3c49`
(3 commits by executor + 1 line of `AGENT-GUIDE.md` committed by the coordinator).
Report written by the coordinator from its own review and its own two full test
runs; the executor's session stalled before writing it.

## Summary

| Item | Status |
|---|---|
| `MxAppLanguage.zhHant` + `from(identifier:)` prefix matching | **Done** — 6 `languageCode == "zh"` hard-codes collapsed into `usesChineseText` (0 hits left) |
| 140 strings × 3 languages (139 four-tuples + new `settings.language.zhHant`) | **Done** — 0 diffs against the approved draft |
| `InfoPlist.xcstrings` 2 keys | **Done** |
| 40 cities × `nameZhHant` / `countryZhHant` (香港用词: 雪梨 / 三藩市 / 首爾; 「中國」 kept) | **Done** — 40/40 |
| Weekdays `周日 週一…週六`, countdown `N 小時 M 分鐘後` | **Done** |
| Language menu: 跟隨系統 / 简体中文 / 繁體中文 / English | **Done** |
| System-interface snooze button `延遲` (2 chars, user ruling) | **Done** (`alarm.activity.snoozeButton`) |
| 5 Simplified fixes (user ruling) | **Done** |
| Screenshots | 75 (SE 38 + 18 Pro 37; zh-Hant 39 / zh-Hans 20 / en 16) |

| Check | iPhone SE (3rd gen) | iPhone 18 Pro |
|---|---|---|
| `xcodebuild test` verdict | **TEST FAILED** (exit 65) — 1 UI flake, §3 | **TEST SUCCEEDED** |
| Total | **400** | **400** |
| Unit (Swift Testing) | 308 passed + **1 expected failure** (user-ruled, M7) | **309 / 309 passed** |
| UI (XCTest) | **90 / 91 passed**, 1 failed (§3) | **91 / 91 passed** |
| Restarts (`Restarting after unexpected exit`) | 0 | 0 |
| Expected-failure gate | 1 (布宜诺斯艾利斯, `DynamicTypeUITests.swift:619`) | 0 |

Baseline (M8 stage A + icon, `6ba7d54`): 348 = 265 unit + 83 UI, 1 expected failure.
Delta on both devices: **+44 unit, +8 UI = +52**. No test removed, no assertion loosened.

Fresh DerivedData: `/tmp/m8c1-lead-se-dd`, `/tmp/m8c1-lead-pro-dd` (created empty, `ls -la`
shown before the run). Result bundles `/tmp/m8c1-lead-{se,pro}.xcresult`; numbers read with
`xcresulttool get test-results summary`, not from the log.

## 1. What was reviewed (coordinator, independent of the executor's claims)

- **`MxAppLocalization.swift`** — `from(identifier:)` normalises `_`→`-` + lowercases, then
  `zh-hant…` / `zh-tw|hk|mo…` → `.zhHant`, other `zh*` → `.zhHans`, `en*` → `.en`. `isChineseScript`
  and `usesChineseText(locale:)` are the single entry point for "is this Chinese".
- **6 hard-codes** (`TimeFormat.swift` ×3, `AlarmPresentation.swift:67`, `AlarmRecord.swift:24`,
  `WorldClockLogic.swift`) all route through `usesChineseText`; `git grep 'languageCode == "zh"'` → 0.
- **Product code delta is small**: `TimeFormat.swift` branches per language; `AlarmRingingView.swift`
  +11 lines = one `#Preview` only; `SettingsView.swift` = one comment line.
- **Existing tests only tightened**: `ShareTests.keysAreLocalised` went from 2 languages to 3.
- **New UI tests assert real geometry**, not style names: `RingButtonGeometryUITests` reads the
  snooze/stop button frames (equal widths in all 3 languages, gap ≥ 12 pt, height ≥ 52 pt, inside
  the screen, hittable).
- **Generator determinism**: `gen-strings.py` + `gen-project.py` re-run → md5 unchanged for
  `project.pbxproj` (`4075b47a…`), `Localizable.xcstrings` (`dd867407…`), `InfoPlist.xcstrings` (`858320c2…`).
- **`project.pbxproj` delta = 15 lines**: 3 new test files + 1 script registered, `knownRegions` +
  `zh-Hant`. `DEVELOPMENT_TEAM` 0 hits.
- **Built product**: `Mornix.app/zh-Hant.lproj/{Localizable,InfoPlist}.strings` present; read back
  `延遲` / `延遲響鬧 %lld 分鐘` / `繁體中文`.
- **Screenshots eyeballed** (SE, zh-Hant): ring page (`延遲響鬧 9 分鐘` + `停止`, no truncation),
  settings, language menu (4 items), editor with snooze on, world clock (倫敦 / 雪梨 / 紐約).

## 2. Test counts, per file

| Unit test file | main | branch | Δ |
|---|---|---|---|
| AlarmPresentationTests | 15 | 19 | +4 |
| AlarmRingingLayoutTests (new) | 0 | 6 | +6 |
| AlarmRingingModelTests | 8 | 10 | +2 |
| LocalizationTests | 9 | 28 | +19 |
| ShareTests | 18 | 20 | +2 |
| StopwatchTests | 18 | 19 | +1 |
| TimeFormatTests | 11 | 15 | +4 |
| WorldClockTests | 31 | 37 | +6 |
| **Total** | **265** | **309** | **+44** |

UI: `M8C1ZHTests` (new) 5, `RingButtonGeometryUITests` (new) 3 → **83 → 91**.

## 3. The one failure on the SE (not a regression of this branch)

`ShareUITests.testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed` failed once on the SE, at
position ~85 of 91, with `ShareUITests.swift:45` — `timed out waiting for: the share sheet to close`
(5 s). Evidence that it is not this branch:

1. The test runs the **English** interface; the branch did not touch `ShareUITests.swift` or any
   share product code. `SettingsView.swift` changed by one comment line.
2. Same SE, same build, same DerivedData, isolated re-runs: **16 passed / 0 failed**
   (3 single runs + 10 `-test-iterations` + the whole `ShareUITests` suite × 3 iterations).
3. 18 Pro full run: 91/91.
4. The test has existed since M4 (`c2f5b58`) with no recorded failure before.

The system share sheet lives in its own process; a 5-second window after ~35 minutes of
continuous UI testing is tight. **User ruling (2026-12-21): handle later, do not block the merge.**
Recorded in `AGENT-GUIDE.md` M8 acceptance as an open item with the fix (widen to 15 s + retry the
dismiss tap, test only, separate branch).

## 4. Mutation verification (coordinator, SE, same DerivedData as the full run)

Each mutation was applied to the source of truth, the strings regenerated, the related
suites run with `-only-testing`, then reverted with `git checkout --`. After the last revert
`gen-strings.py` + `gen-project.py` were re-run and the tree diffed against `fff3c49`:
zero diff except the 2 `project.pbxproj` lines that register this report.

| # | Mutation | Caught by |
|---|---|---|
| 1 | `ring.snooze` zh-Hant → `小睡 %lld 分鐘` | `LocalizationTests` ×3 (verbatim words; **neither Chinese column leaks a glyph of the other script**; system button) + `RingButtonGeometryUITests` ×2 (label + geometry) — 5 alarms |
| 2 | `alarm.activity.snoozeButton` zh-Hant → `延遲響鬧` (4 chars, undoing the ruling) | `LocalizationTests` ×2 (3 issues) |
| 3 | Sydney `nameZhHant` → `悉尼` | `WorldClockTests`, `ShareCardTextTests`, `LocalizationTests` (city and country names are the Hong Kong wording) — 3 tests |

Result bundles `/tmp/m8c1-mut1.xcresult`, `/tmp/m8c1-mut23.xcresult`.

## 5. Not done / carried over

- Store screenshots are still Simplified + English only; a Traditional set is needed before the
  Hong Kong / Taiwan listing (stage C).
- The share-sheet flake (§3), user ruling: handle later.
- Real-device check of the system alarm interface with the `延遲` button: not done (no screenshot
  command for a physical device; belongs to the M8 stage B device checklist).
