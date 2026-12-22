# M9-C1 — each alarm has its own snooze length (report)

Branch `feat/m9-c1-snooze-duration`, based on `main` @ `3bbb147`. Executor `m9-c1-snooze`. Tested commit **`50b74d1`** (the
source tree; this report and the screenshots are committed on top of it and change no compiled file — §7 shows the one
project-file line pair they add). Logs `/tmp/m9c1-*.log`, results `/tmp/m9c1-se.xcresult`. Simulator: **SE only**
(`2605EAC5-D586-46F7-B730-F7172AA397E5`); the 18 Pro was not touched — no `xcodebuild`, no install, no launch. Every
number in §1 is read with `xcrun xcresulttool get test-results summary` from the bundle named next to it.

## 1. Summary — SE full run (the delivered tree)

`pgrep -x xcodebuild` empty before the run; `git status --porcelain` empty, `HEAD = 50b74d1`; fresh DerivedData
(`rm -rf /tmp/m9c1-dd && mkdir /tmp/m9c1-dd && ls -la` → `total 0`); 20:47:36 → 21:28:48 (41m12s), `xcodebuild exit=0`,
`** TEST SUCCEEDED **`. `/tmp/m9c1-se.log`, `/tmp/m9c1-se.xcresult`. Command, as the brief §6-2 gives it (plus the
`-disable-sandbox` flag every earlier run of this project on this machine used):

```
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "id=2605EAC5-D586-46F7-B730-F7172AA397E5" -derivedDataPath /tmp/m9c1-dd \
  -resultBundlePath /tmp/m9c1-se.xcresult -parallel-testing-enabled NO
```

`xcrun xcresulttool get test-results summary --path /tmp/m9c1-se.xcresult`:

```
result: Passed
totalTestCount: 439
passedTests: 437
failedTests: 0
expectedFailures: 2
skippedTests: 0
```

**439 = 334 unit + 105 UI, 437 passed / 0 failed / 2 expected failures — exactly the brief's expectation.** The split, from
the same log: `✔ Test run with 334 tests in 29 suites passed after 6.573 seconds.` and
`Executed 105 tests, with 0 failures (0 unexpected) in 2410.588 (2410.886) seconds`. A third, independent count — the
`@Test` / `func test…()` declarations in the source — also gives 334 / 105 / 439.

The two expected failures are the brief's two, each `XCTExpectFailure: matcher accepted Assertion Failure`:
`DynamicTypeUITests.swift:619` (`testLongCityNameWrapsInsteadOfTruncating`) and `LiveAlarmKitUITests.swift:81`
(`testGrantScheduleEditAndDeleteThroughRealAlarmKit`).

**+N per file** (declarations on `main` vs `50b74d1`, cross-checked against the per-suite counts in the xcresult):

| File | main | branch | Δ |
|---|---|---|---|
| `MornixTests/AlarmRecordCodingTests.swift` (new) | 0 | 5 | **+5** unit (T1–T5) |
| `MornixTests/AlarmSchedulerSnoozeDurationTests.swift` (new) | 0 | 3 | **+3** unit (T6–T8) |
| `MornixTests/AlarmStoreTests.swift` | 17 | 19 | **+2** unit (T9, T10) |
| `MornixTests/AppSettingsTests.swift` | 8 | 9 | **+1** unit (T11) |
| `MornixUITests/SnoozeDurationUITests.swift` (new) | 0 | 5 | **+5** UI (U1–U5) |
| every other test file | — | — | +0 |

Total **+11 unit, +5 UI** (423 → 439). No existing test was removed, skipped or disabled.

Warnings, with the brief's exact pattern, are empty:
`grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:" /tmp/m9c1-se.log | grep -v '| ' | grep -v 'M8C1ZHTests.swift:152'`
→ no output. The one it excludes, listed as asked — `MornixUITests/M8C1ZHTests.swift:152:9: warning: result of call to
'openLanguageMenu' is unused` — is `main`'s and was not touched. Restarts: `grep -c "Restarting after unexpected exit"
/tmp/m9c1-se.log` → `0`.

## 2. What changed — each change → file:line → test → evidence

Line numbers are on `50b74d1`.

| # | Change | Where | Test that pins it | Evidence |
|---|---|---|---|---|
| C1-1a | `var snoozeMinutes: Int` on `AlarmRecord`; init gains `snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes` (defaulted — none of the 71 `AlarmRecord(` construction sites in the tests changed) | `Mornix/Core/Models/AlarmRecord.swift:126-129`, `:136`, `:148` | T1–T5 | full run; construction sites: see below the table |
| C1-1b | `CodingKeys` listing the twelve keys the synthesised `Codable` wrote (read off a real encoding, see below); **`encode(to:)` stays synthesised** | `AlarmRecord.swift:156-159` | T4 (key set), T5 | M7d (below) |
| C1-1c | custom `init(from:)`: every field `decode`d as before, `snoozeMinutes` `decodeIfPresent` + default, then **clamped** to `AppSettings.snoozeRange` | `AlarmRecord.swift:169-184` (`snoozeMinutes` `:180-181`), `clamp` `:187-189` | T1, T2, T3, T5 | M2 (T1, T5 red), M3 (T3 red), M7d |
| C1-2 | `AlarmDraft.snoozeMinutes`, defaulted (the 4 `AlarmDraft(` sites untouched) | `Mornix/Core/Persistence/AlarmStore.swift:13` | T10 | M4 |
| C1-2 | `save()` passes `snoozeMinutes: draft.snoozeMinutes` | `AlarmStore.swift:182` | T9, T10 | M4 (T9 red at `:241`, `:242`) |
| C1-3 | `AlarmDefaults.snoozeMinutes`, defaulted | `Mornix/Core/Persistence/AppSettings.swift:27` | T11 | M6 |
| C1-3 | `alarmDefaults` = `AlarmDefaults(snooze: true, snoozeMinutes: snoozeMinutes, sound: .system)` — a new alarm starts from the Settings value | `AppSettings.swift:108-110` | T11 | M6 (T11 red at `:41`, `:43`) |
| C1-3 | `static let snoozeChoices = [1, 3, 5, 9, 10, 15, 20, 30]` | `AppSettings.swift:52` | U4 | U4 passes |
| **C1-4** | **the core line**: `postAlert = record.snooze ? TimeInterval(record.snoozeMinutes * 60) : nil` (was `snoozeMinutes() * 60`, the injected Settings value) | `Mornix/Core/Scheduling/AlarmScheduler.swift:425` | T6, T7, T8 | M1 (T6, T8 red) |
| C1-4 | `private let snoozeMinutes: () -> Int` (`:116`) and the init parameter (`:131`) **kept**; comment at `:113-115` says `buildParts` no longer reads it | `AlarmScheduler.swift:113-116`, `:131` | — | `AlarmScheduler.init` signature unchanged → its 69 call sites untouched |
| C1-5a | `@State private var snoozeMinutes: Int`; initialised to the default; `seed()` `.new` ← `defaults.snoozeMinutes`, `.edit` ← `alarm.snoozeMinutes` | `Mornix/Features/AlarmEditor/AlarmEditorView.swift:31`, `:57`, `:117`, `:126` | U1 (edit), T11 (new, via defaults) | M5 (U1 red at `:136`) |
| C1-5b | `snoozeMeta` reads the local `snoozeMinutes`, no longer `settings.snoozeMinutes`; shown by `snoozeText` | `AlarmEditorView.swift:434-436` (`snoozeMeta`), `:383-390` (`snoozeText`) | U1 | M5 (U1 `:136`, U3 `:195` red); screenshot `editor-snooze-row-*.png` |
| C1-5c | both `AlarmDraft(...)` calls pass `snoozeMinutes: snoozeMinutes` — **both** | `AlarmEditorView.swift:492`, `:560` | U2 | M5 (U2 red at `:173`) |
| C1-5d | the length `Menu` (`snoozeLengthMenu`), styled after `soundField`: title + value + `chevron.down`, `frame(minHeight: 44)`, `contentShape(Rectangle())`; disabled and at 0.38 when the switch is off; identifier still readable | `AlarmEditorView.swift:399-425` (`.disabled` `:422`, `.opacity` `:423`, ids `:406`, `:424`) | U1, U3, U4 | M5; screenshots `editor-snooze-off-en.png`, `editor-snooze-menu*-en.png` |
| C1-5e | an off-list length is shown as the value and listed as a ninth row | `AlarmEditorView.swift:401-402`, `:427-429` (`minutesTitle`) | U4 | M5 (U4 red at `:221`); `editor-snooze-menu-odd-en.png` |
| C1-5f | layout: `ViewThatFits(in: .horizontal)` — first choice title + caption beside the controls, second choice caption on its own full-width line under the title | `AlarmEditorView.swift:350-375` | U1 | three-language screenshots |
| C1-5g | `accessibilityLabel` = `editor.snoozeMinutes` (`:420`); `accessibilityValue` = "N min" (`:421`); row ids `mx.editor.snoozeMinutes.<N>` (`:406`); the caption carries `mx.editor.snoozeMeta` (`:389`, added on my own initiative — coordinator approved keeping it, §10) | `AlarmEditorView.swift:420-424` | U1, U3, U4 | §6.1 audit comparison |
| C1-6 | `AlarmRinging.model(runtime:store:locale:fallbackTitle:)` — the `snoozeMinutes:` parameter removed; the record's value is used; the no-record branch uses the default as a placeholder | `Mornix/Features/Ringing/AlarmRingingHost.swift:16-27` (`:22`, `:26`) | U5, `AlarmRingingModelTests.snoozeLengthFromRecord` | M5b (U5 red at `:252`) |
| C1-6 | call site no longer passes `snoozeMinutes: settings.snoozeMinutes`; the now-unused `@Environment(AppSettings.self) private var settings` removed (`grep -n settings AlarmRingingHost.swift` on `50b74d1` → no output) | `AlarmRingingHost.swift:49-54` | — | builds |
| C1-7 | `("editor.snoozeMinutes", "Snooze length", "贪睡时长", "延遲響鬧時長")` | `scripts/gen-strings.py:88-89` | `LocalizationTests` (144 keys) | `wrote … 144 strings x 3 languages` |
| C1-8 | comment only: `Since M9-C1 it is the starting value of a new alarm; existing alarms keep their own.` | `Mornix/Features/Settings/SettingsView.swift:223-224` | — | `git diff main -- Mornix/Features/Settings/SettingsView.swift`: one comment line replaced by two (`1 -, 2 +`), all `///` |
| seeds | `ring` alarm → `snoozeMinutes: 15` (`ring(snooze:)`, `:498-501`, also reached by `ringNoSnooze`); `three`'s "Work" → 15 (`:525`); new `snoozeOdd` (one alarm, 7; `:505-511`), `-mxSeed snoozeOdd` at `:465` | `Mornix/App/MornixApp.swift:465`, `:498-501`, `:505-511`, `:525` | U1, U4, U5 | — |

**The JSON key names were read off a real encoding, as the brief asks.** Before `CodingKeys` was written, a throw-away
script compiled against the pre-change `AlarmRecord` and encoded a `[AlarmRecord]` with the store's own encoder
(`.prettyPrinted, .sortedKeys`, `.iso8601`). The keys it printed: `id, hour, minute, label, repeat, weekdays, targetDate,
enabled, snooze, sound, rangAt` — eleven, in the order the properties are declared. T1's hand-written JSON uses exactly
these, plus nothing; T4 pins that the encoded output is these eleven **plus `snoozeMinutes`** and no other.

`AlarmRecord(` construction sites in product code (`Mornix/`): **1 on `main`, 1 on `50b74d1`** — `AlarmStore.save()`, whose
continuation line changed (C1-2), the one the brief names. The seeds add **one** new construction, `DebugSeeds.snoozeOdd`
(the brief asks for that seed). `AlarmDraft(` call sites: **2 changed**, the two in `AlarmEditorView` — `main`'s `:412` and
`:480`, the two the brief names. `AlarmScheduler(` sites: **0 changed**. In the tests, none of the 71 `AlarmRecord(` and 69
`AlarmScheduler(` constructions was touched for this change; the `AlarmRecord(` lines that appear in the test diff belong
to the new tests, and the one in `AlarmRingingModelTests`' `record(…)` helper is a defaulted parameter that lets a single
test build a 15-minute record (§4). `AlarmRecord` gained a stored property, so the synthesised `==` now compares it; no
existing test compares two records whose lengths differ (the full run is green), so none was touched on that account.

## 3. The new tests (11 unit, 5 UI)

| | File:line | What it asserts |
|---|---|---|
| T1 | `MornixTests/AlarmRecordCodingTests.swift:73` | a JSON **without** `snoozeMinutes` decodes to exactly one record, every field equal to the JSON, `snoozeMinutes == 9` |
| T2 | `:97` | `"snoozeMinutes": 15` → 15 |
| T3 | `:106` | `0` → 1, `99` → 30, `-5` → 1 |
| T4 | `:118` | encode → decode `==` the original; the encoded key set is exactly the twelve keys; `snoozeMinutes` is written; a `nil` optional is left out (pinned) |
| T5 | `:149` | old JSON → decode → encode → decode: both decodes equal; the new file has the key |
| T6 | `MornixTests/AlarmSchedulerSnoozeDurationTests.swift:41` | injected 9, record 15 → `postAlert == 900`, not 540; and for injected 1 and 30 as well |
| T7 | `:60` | `snooze: false` → `postAlert == nil` for lengths 1, 9, 15, 30 |
| T8 | `:72` | one scheduler, one injected value: A (5) → 300, B (30) → 1800 |
| T9 | `MornixTests/AlarmStoreTests.swift:235` | draft 12 → the saved record is 12, and the store holds 12 |
| T10 | `:245` | a draft with no length → 9 |
| T11 | `MornixTests/AppSettingsTests.swift:36` | `alarmDefaults.snoozeMinutes` is 9, then 20, then 5 — following; `snooze` and `sound` unchanged |
| U1 | `MornixUITests/SnoozeDurationUITests.swift:123` | editor, `three`: in en / zh / zh-Hant the Menu's label is the title and its value `15 min` / `15 分钟` / `15 分鐘`; the caption is the three-language wording with 15 and contains no " 9 " |
| U2 | `:155` | pick 5 → Save → reopen the same alarm from the list → `5 min` |
| U3 | `:183` | switch off → Menu `isEnabled == false`, still present, still 15; switch on → enabled again |
| U4 | `:214` | `snoozeOdd`: the open Menu lists `[1, 3, 5, 9, 10, 15, 20, 30, 7]` in that order, the value shown is `7 min`, every row's frame is on screen; `three` lists the eight |
| U5 | `:248` | `-mxRing`: `mx.ring.snooze` label is `Snooze 15 minutes` at `.large` and at `.accessibility1` |

Why T6–T8 are in a new file rather than appended to `AlarmSchedulerTests.swift`: the brief leaves it to the executor.
`AlarmSchedulerDeleteTests.swift` is the precedent — a focused `AlarmScheduler` suite of its own — and a separate file
makes the diff of the 31-test file a two-test change (§4) instead of a mix of edits and additions.

## 4. Existing tests changed

| File:line (`3bbb147`) | Was | Now | Why |
|---|---|---|---|
| `MornixTests/LocalizationTests.swift:417-419` | `143 = 143 (M9-A) - settings.note + app.name (M9-B)`; `keys.count == 143` | `+ editor.snoozeMinutes (M9-C1)`; `== 144` | new key |
| `MornixTests/AlarmRingingModelTests.swift` — **11 sites** `:34, :42, :57, :66, :76, :78, :96, :103, :137, :151, :165` (`main`) | `snoozeMinutes: 9,` passed to `AlarmRinging.model` (at `:57`: `snoozeMinutes: 15,`) | parameter removed at each | C1-6 changed the signature. Eleven sites, as the brief says; its line numbers (`:33, :41, :56, …`) are each one lower than the parameter's line — they point at the `@Test` / signature line above (§8, 6) |
| `MornixTests/AlarmRingingModelTests.swift:16` | helper `record(…)` | gains `snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes` | lets one test build a 15-minute record |
| `MornixTests/AlarmRingingModelTests.swift:57` | `snoozeLengthFromSettings`: record default, injected 9, `== 9` | `snoozeLengthFromRecord`: record 15, `== 15 && == alarm.snoozeMinutes` | the brief's "one of them asserts the model gives the alarm's own length"; the old name would be false now |
| `MornixTests/AlarmSchedulerTests.swift:459-461` | record default (9), injected 9, `postAlert == 9 * 60` | **same two `#expect`s, unchanged**; a five-line comment inserted above the first (`50b74d1:461-465`; the `#expect`s move to `:466-467`) | passes because the record's default is 9, not because the injection is read |
| `MornixTests/AlarmSchedulerTests.swift:469-475` | `"the snooze length comes from settings"`; record default; injected 15; `== 15 * 60` | `"the snooze length comes from the alarm, not settings"`; record `snoozeMinutes: 15`; `== 15 * 60` | would have failed (540 ≠ 900); the old name is false now |
| `MornixUITests/RingButtonGeometryUITests.swift:79` | `"延遲響鬧 9 分鐘"` | `"延遲響鬧 15 分鐘"` | the `ring` seed snoozes 15 |
| `MornixUITests/RingButtonGeometryUITests.swift:80` | comment `The seed's alarm snoozes 9 minutes` | `… 15 minutes (DebugSeeds.ring, M9-C1)` | same |
| `MornixUITests/RingButtonGeometryUITests.swift:111-113` | `"延遲響鬧 9 分鐘"`, `"贪睡 9 分钟"`, `"Snooze 9 minutes"` | the same with `15` | same |
| `MornixTests/AlarmRingingLayoutTests.swift:95-98, :133` | own strings `"延遲響鬧 9 分鐘"` | **not changed** | they measure a width; they do not read the seed — as the brief says |

`grep -rn "9 分钟\|9 分鐘\|9 minutes\|9 min\b" MornixTests MornixUITests` on `50b74d1` returns four kinds of line, none of
which expects the `ring` seed to say 9: `AlarmRingingLayoutTests.swift:92-133` (its own width fixtures — the brief says not
to change them), `AlarmSchedulerSnoozeDurationTests.swift:41` (T6's *name*: "not the injected 9 min"), and two comment
lines (`AlarmRingingLayoutTests.swift:92`, `LocalizationTests.swift:134`).

## 5. Mutations

Method, for every row: apply the exact string swap → run only the named suite on the SE → keep the log → revert →
`git diff --stat` empty, `git status --porcelain` empty, and the md5 of every changed file equal to its baseline
(`AlarmScheduler.swift 36cb66a6…`, `AlarmRecord.swift e792c84a…`, `AlarmStore.swift 6929fdb3…`, `AppSettings.swift
911f3d2c…`, `AlarmEditorView.swift acf0f095…`, `AlarmRingingHost.swift b6192539…`). The harness refuses a swap whose
original text is not present exactly once, so a half-applied state cannot pass silently. The harness lives in
`/tmp/m9c1-scratch/m.py` and is not part of the repository.

### 5.1 The brief's M1–M7

| | Mutation | Brief says must fail | What actually failed | Killed? |
|---|---|---|---|---|
| M1 | `AlarmScheduler.swift:425` back to `snoozeMinutes() * 60` | T6, T8 | T6 (`:45`, `:46`, `:53` ×2), T8 (`:77`, `:78`, `:79`) — 7 issues, `Test run with 34 tests in 2 suites failed` | **yes** |
| M2 | decoder: `decode` instead of `decodeIfPresent ?? default` | T1, T5 | T1, T5 — `DecodingError.keyNotFound: Key 'snoozeMinutes' not found in keyed decoding container. Path: [0]` | **yes** |
| M3 | decoder: clamp removed | T3 | T3 only — `:108` `0 → 1`, `:109` `99 → 30`, `:110` `-5 → 1` | **yes** |
| M4 | `AlarmStore.save` drops `snoozeMinutes: draft.snoozeMinutes` | T9 | T9 only — `:241` `saved?.snoozeMinutes == 12`, `:242` the store's copy; T10 still passes | **yes** |
| M5 | editor `seed()` `.edit` branch does not read `alarm.snoozeMinutes` | U1, **U5** | U1 `:136` `("Optional("9 min")") is not equal to ("Optional("15 min")")`; also U2 `:173`, U3 `:195`, U4 `:221`. **U5 passed** | **partly — see a** |
| M6 | `AlarmDefaults` hard-coded `snoozeMinutes: 9` | T11 | T11 only — `:41` `== 20`, `:43` `== 5` | **yes** |
| M7 | `CodingKeys` without `rangAt` | T4 | **Does not compile:** `AlarmRecord.swift:183:60: error: type 'AlarmRecord.CodingKeys' has no member 'rangAt'`. No test ran | **see b** |

**a. M5 cannot make U5 fail.** U5 launches with `-mxSeed ring -mxRing` and reads `mx.ring.snooze`; that label comes from
`AlarmRinging.model` → `record.snoozeMinutes` (`AlarmRingingHost.swift:22`). The editor's `seed()` is never called on that
path. The brief's "U1, U5" for M5 is wrong (§8). U1 does fail, so the mutation the brief wanted caught is caught. M5 also
took U2, U3 and U4 down with it — every test that opens the editor on an alarm whose length is not 9.

**b. M7 as written is a compile error, not a test failure.** With a hand-written `init(from:)`, removing a key from
`CodingKeys` leaves `c.decodeIfPresent(Date.self, forKey: .rangAt)` referring to a case that no longer exists. The
compiler stops it before any test runs — a stronger guard than T4, but it means this row has no T4 failure line to show.

### 5.2 Supplementary mutations (mine, not the brief's)

| | Mutation | Why | Result |
|---|---|---|---|
| M5b | `AlarmRingingHost.swift:22` → `snoozeMinutes: AppSettings.defaultSnoozeMinutes` | C1-6's one line had no "fails before" evidence once M5 was shown not to reach U5 | U5 **red** — `:252` `("Snooze 9 minutes") is not equal to ("Snooze 15 minutes")` |
| M7b | a new stored property `var m9c1MutantFlag: Bool = false` on `AlarmRecord`, **not** in `CodingKeys` | the failure T4's comment says it prevents: a field added and forgotten | **survives — T1–T5 all green** |
| M7c | the same with `= true` | ditto, with a non-default | **survives — T1–T5 all green** |
| M7d | decoder ignores the stored key: `snoozeMinutes = AppSettings.defaultSnoozeMinutes` | what T4's round trip *does* catch | T2 `:101`, T3 `:108-110`, T4 `:127` — 5 issues |

**M7b / M7c are a real gap in T4, reported not papered over.** The brief asks T4 to assert "the encoded key set equals
exactly `CodingKeys` … to prevent a field being added later and forgotten". `CodingKeys` is `private`, so the test
hard-codes the twelve key names. A field that is left out of `CodingKeys` is dropped by the synthesised `encode(to:)`,
which adds no key to the output — the hard-coded set still matches — and no existing test assigns the new field, so the
round trip is equal on both sides. T4 catches the symmetric case (M7d: a listed key that is not decoded) and catches a
wrong or extra key name; it does not catch a field silently dropped on save. Closing it needs the test to see
`CodingKeys` (a `static` list on `AlarmRecord`, i.e. a product-code change outside the brief's §2) — not done; left for
the coordinator (§10). The build itself still catches the more common half of the mistake, a key removed (M7).

### 5.3 Revert proof

After the last mutation: `python3 /tmp/m9c1-scratch/m.py M7 check` →

```
OK  AlarmScheduler.swift   36cb66a6e7ce2e77fdec2a0863b93740
OK  AlarmRecord.swift      e792c84a47e4a1787d94784b39bec9f2
OK  AlarmStore.swift       6929fdb32ec46191435f12a853622acc
OK  AppSettings.swift      911f3d2c9a3de6d56bd3970bf5c19637
OK  AlarmEditorView.swift  acf0f095b5f1cfe8e5934c85accc6ff9
OK  AlarmRingingHost.swift b619253956dcd82be0c6a242f8ed6749
ALL BASELINE
```

`git status --porcelain` → empty; `HEAD` still `50b74d1`. The SE full run (§1) was started **after** this, from this
clean tree.

## 6. Screenshots — SE, looked at one by one

`docs/reports/m9c1-screenshots/`, 750×1334 (SE at 2×), light, 24-hour. Each is taken by its own test (`shoot`, in
`SnoozeDurationUITests.swift`), so the picture and the assertion come from the same launch; a SwiftUI `Menu` opens only
on a tap, which `simctl` cannot give. The files are the ones the full run of §1 wrote.

| File | What I saw |
|---|---|
| `editor-snooze-row-en.png` | Edit Alarm. Rows Repeat `Weekdays`, Label `Work`, Sound `Default`, then **Snooze**: title `Snooze`, Menu `15 min ⌄` immediately left of the orange (on) switch, caption `Delay for 15 minutes after ringing` on its own full-width line under the two. No ellipsis, nothing clipped, no overlap, two lines — not a third |
| `editor-snooze-row-zh.png` | 编辑闹钟. 贪睡 · `15 分钟 ⌄` · switch on · `响铃后可延迟 15 分钟` under it. Same layout; no clipping |
| `editor-snooze-row-zh-Hant.png` | 編輯鬧鐘. 延遲響鬧 · `15 分鐘 ⌄` · switch on · `響鈴後可延遲 15 分鐘`. Same; no clipping |
| `editor-snooze-off-en.png` | Snooze switch off (grey-white). The Menu `15 min ⌄` and its chevron are visibly faded to grey; the caption `Delay for 15 minutes after ringing` is **still full-strength dark** (the brief asks for the Menu to be disabled — §9) |
| `editor-snooze-menu-en.png` | Menu open, **eight** rows: `1 min, 3 min, 5 min, 9 min, 10 min, 15 min, 20 min, 30 min`. Whole menu on screen; its top is below the Cancel / Save bar, its bottom above `Delete Alarm`; overlaps neither. No check mark on any row (a SwiftUI `Menu` shows none) |
| `editor-snooze-menu-odd-en.png` | `snoozeOdd`. Menu open, **nine** rows: the eight, then **`7 min`** ninth. Caption behind reads `Delay for 7 minutes after ringing`. Whole menu on screen; clears the header and `Delete Alarm` |
| `editor-snooze-saved-5-en.png` | After U2's pick-5-and-Save, the alarm reopened from the list: Label `Work`, Menu **`5 min ⌄`**, caption `Delay for 5 minutes after ringing` |
| `ring-en-l.png` | Ringing, `.large`: `MORNIX`, `07:30`, `Wake up`, `Weekdays`, buttons **`Snooze 15 minutes`** (complete) and `Stop`, `No ads during ringing, stop, or snooze` |
| `ring-en-a1.png` | Ringing, `.accessibility1`: same page; the snooze button reads **`Snooze 15 minut…`** — truncated with an ellipsis. See §9: a defect that already exists on `main` |

The "snoozeOdd editor shows 7 minutes" capture the brief lists is `editor-snooze-menu-odd-en.png` (its closed-row twin
is covered by U4's `minutesShown == "7 min"` assertion; the Menu's own value is hidden while the menu is open, so the
file shows the ninth row and the caption instead). On the SE, all three languages take `ViewThatFits`'s **second**
choice — caption under the title, full width. The first choice (caption beside the controls) was not produced on the SE
in any language, so there is no SE capture of it; whether it appears on a wider device was not measured.

### 6.1 Accessibility audit vs `main` — same device, same configuration

Condition of keeping `mx.editor.snoozeMeta` (coordinator's ruling): zero new audit issues. `AccessibilityUITests` — 24
tests, `performAccessibilityAudit(for: .all)` over 12 pages at two text sizes — passed **24 / 24** in the full run,
including `testAlarmEditorDefault` and `testAlarmEditorAx1`. The raw audit output is appended to the runner's
`Documents/mx-audit/<page>-<size>.log`; the entry before this run's is the previous audit on this SE — timestamped
03:32–03:36 on 22 Dec, inside M9-B's full run (03:31:23 → 04:07:45, `m9b-report.md` §1), so `main`'s. Per page, that
entry vs this run's:

- **24 of 24 pages: identical issue / suppressed counts.** Zero unsuppressed `ISSUE` lines in this run, on any page.
- `alarm-editor` — the one page this PR changes: default `1 issue(s), 1 suppressed` on both, and the suppressed line is
  word for word the same (`SUPPRESSED(contrast/scrimmed) … label="Sound" … frame=32,569 34×13`); ax1 `0 / 0` on both.
  The new Menu and the caption's identifier added no issue, suppressed or not.
- `ringing`: same two suppressed entries as `main`, same types and frames; the only difference is the label text,
  `Snooze 9 minutes` → `Snooze 15 minutes` — the seed change, on an entry `main` already suppresses
  (`textClipped/fits-by-scaling`, `mx.ring.snooze`). Not a new issue.

`mx.editor.snoozeMeta` is kept.

> **Superseded (§12.1).** The condition was met on the SE and the identifier was *not* kept: the 18 Pro, where the
> snooze row is on screen behind the confirm dialog, failed `testConfirmDeleteDefault` on it. `eb0421d` removed it and
> `SnoozeDurationUITests` finds the caption by its text. §6.1 stands as a description of the SE audit, which cannot see
> that row on the `confirm-delete` page.

## 7. Generators, project file, warnings

- `python3 scripts/gen-strings.py`, twice: `wrote Mornix/Resources/Localizable.xcstrings: 144 strings x 3 languages`
  both times; md5 `bdd11e831fa737e87e8d23e7c695e11a` both times and equal to the committed file. The xcstrings diff is the
  one new key (22 added lines).
- `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py`, twice, **on the tested tree** (before this report existed):
  `141 file refs, 106 build files, 4 targets`; `project.pbxproj` md5 `eb5b4371c1e3e4fb40c8bf79f6b5b8a5` both times —
  equal to the committed file, i.e. the project the full run used is the generator's own output.
- `Mornix.xcscheme` md5 `1d20142590146f026a684934fb45e2a9`, unchanged.
- No `__pycache__`, `.pyc` or `DEVELOPMENT_TEAM` in the pbxproj diff (`grep -c` on its added lines → `0`).
- The project was never opened in Xcode.

**pbxproj lines the generator added, on the tested tree — 12** (3 new test files × PBXBuildFile, PBXFileReference,
group child, Sources phase):

```
+		6426AF23B3B77A43D7FAC85E /* AlarmRecordCodingTests.swift in Sources */ = {isa = PBXBuildFile; fileRef = E604C4B275879B52BEB24857 /* AlarmRecordCodingTests.swift */; };
+		24F77BEC2F872BC0658ED17E /* AlarmSchedulerSnoozeDurationTests.swift in Sources */ = {isa = PBXBuildFile; fileRef = 5B3E9C4DF7CE9C24559B16F8 /* AlarmSchedulerSnoozeDurationTests.swift */; };
+		B5D56C1B420E6BD66D43C9DD /* SnoozeDurationUITests.swift in Sources */ = {isa = PBXBuildFile; fileRef = 0438EEC7DC05FB651138DF01 /* SnoozeDurationUITests.swift */; };
+		E604C4B275879B52BEB24857 /* AlarmRecordCodingTests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "AlarmRecordCodingTests.swift"; sourceTree = "<group>"; };
+		5B3E9C4DF7CE9C24559B16F8 /* AlarmSchedulerSnoozeDurationTests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "AlarmSchedulerSnoozeDurationTests.swift"; sourceTree = "<group>"; };
+		0438EEC7DC05FB651138DF01 /* SnoozeDurationUITests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "SnoozeDurationUITests.swift"; sourceTree = "<group>"; };
+				E604C4B275879B52BEB24857 /* AlarmRecordCodingTests.swift */,
+				5B3E9C4DF7CE9C24559B16F8 /* AlarmSchedulerSnoozeDurationTests.swift */,
+				0438EEC7DC05FB651138DF01 /* SnoozeDurationUITests.swift */,
+				6426AF23B3B77A43D7FAC85E /* AlarmRecordCodingTests.swift in Sources */,
+				24F77BEC2F872BC0658ED17E /* AlarmSchedulerSnoozeDurationTests.swift in Sources */,
+				B5D56C1B420E6BD66D43C9DD /* SnoozeDurationUITests.swift in Sources */,
```

**Then this report was written and the generator run twice more** — the project registers `docs/*.md` (only images are
skipped), so `m9c1-report.md` adds its own PBXFileReference and group child:

```
+		C8C5C39D164FC61B71A332E3 /* m9c1-report.md */ = {isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; path = "m9c1-report.md"; sourceTree = "<group>"; };
+				C8C5C39D164FC61B71A332E3 /* m9c1-report.md */,
```

`142 file refs, 106 build files, 4 targets` (was 141 — the build-file count does not move: a report is not compiled);
`project.pbxproj` md5 `2b5ec7bbdb8e8d394ffd89fe227e98bf` both times; scheme md5 still `1d20142590146f026a684934fb45e2a9`.
**The pbxproj diff against `main` is now 14 added lines, 0 removed** — the 12 above plus these 2 — which is the
coordinator's corrected figure (§8, 1). The screenshots are not registered (`grep -c m9c1-screenshots project.pbxproj`
→ `0`). These two lines and this file are the only differences between the tree the full run tested and the delivered
tree; no compiled file differs, so the numbers in §1 are the delivered tree's.

## 8. Brief errata — where the brief did not match

Recorded as found. The coordinator ruled on 1–2 (both accepted as the brief's errors) and was told of 3–5 in my second
progress report; no ruling on 3–5 had arrived when this was written, and I proceeded as noted. 6–7 were found while
checking this report's own line numbers against `3bbb147`.

1. **§6-6 "报告、截图不登记"** — reports *are* registered. `gen-project.py` skips only images under `docs/`; `m9a-report.md`
   and `m9b-report.md` are both in the pbxproj. So the pbxproj diff is 12 lines on the tested tree and 14 with this
   report (§7), not 12. The screenshots (`.png`) are indeed not registered.
2. **§2 C1-5 "`.opacity` 跟 `soundField` 关闭态一致"** — `soundField` (`AlarmEditorView.swift:308-331` on `main`) has no
   off state. The project's disabled grey is **0.38**: `StopwatchView.swift:267` (`.opacity(enabled ? 1 : 0.38)`) and
   `CityPickerSheet.swift:178` (`.opacity(added ? 0.38 : 1)`), same lines on `main`. 0.38 used.
3. **§5 M5 "必须失败 U1、U5"** — U5 cannot fail under M5 (§5.1a): the ringing page does not go through the editor. U1
   fails. C1-6 is covered by the supplementary M5b.
4. **§5 M7 "临时删掉 `rangAt` → T4"** — does not compile (§5.1b); no test runs. The compiler is the guard for a removed
   key; T4 is not reached.
5. **§4 T4 "断言编码输出的键集合恰好等于 `CodingKeys`（防止以后加字段又忘了解码）"** — cannot be asserted against
   `CodingKeys` itself (it is `private`) and, hard-coded, does not catch a field added without a `CodingKeys` entry
   (§5.2, M7b / M7c). It does catch a listed key that is not decoded (M7d) and a changed key name.
6. **§3 `AlarmRingingModelTests.swift` 的 11 处行号** — the brief lists `:33, :41, :56, :65, :75, :77, :95, :102, :136,
   :150, :164`; on `3bbb147` the `snoozeMinutes:` arguments are at `:34, :42, :57, :66, :76, :78, :96, :103, :137, :151,
   :165` — each one line below the number given (the line above is the `@Test` or the call's first line). The count, 11,
   is right.
7. **Two more line numbers off by one.** §2 C1-8 points at `SettingsView.swift:224` for the comment
   `/// Default snooze length, 1–30 minutes, with a stepper.`; on `3bbb147` that comment is `:223` (`:224` is the
   `private var snoozeRow` line it documents). §3 gives `AlarmSchedulerTests.swift:469-475` for the renamed test; it
   spans `:469-476`. Neither affects what was changed.

Every other line number, count and md5 the brief gives for this PR — `AlarmRecord.swift:125/132/142`,
`AlarmStore.swift:12/181`, `AppSettings.swift:24/99-100`, `AlarmScheduler.swift:421/112/127`, the `AlarmEditorView` sites
(`:30, :56, :113, :121, :353-355, :412, :480`), `AlarmRingingHost.swift:16/22/26/55`, `gen-strings.py:87/107`,
`LocalizationTests.swift:417-418`, `AlarmSchedulerTests.swift:459-461`, `RingButtonGeometryUITests.swift:79-80/:111-113`,
`AlarmRingingLayoutTests.swift:95-98/:133`, `MornixApp.swift:457`, 71 / 69 / 4 construction sites, 143 keys, the
scheme md5 — was read on `3bbb147` and matched.

Not an erratum, but worth knowing: §4 says the caption check in U1 should use `app.staticTexts` near `mx.editor.snooze`;
in XCUITest a SwiftUI `Menu`'s `.label` is its `accessibilityLabel` alone and the number is in `.value`, so U1 reads the
value from `.value` and the caption through the identifier `mx.editor.snoozeMeta` (§10).

## 9. Known issue, not fixed here — the snooze button truncates at `.accessibility1`

**A defect that already exists on `main`; this PR widens how often it is seen.** The rendering code is unchanged:
`git diff --stat main -- Mornix/Features/Ringing/` shows only `AlarmRingingHost.swift` (`3 +, 5 -`); `AlarmRingingView.swift`
— the button's `minimumScaleFactor(0.5)`, its padding, its `frame(maxWidth: .infinity, minHeight: 52)`, the two-column
`LazyVGrid` — is byte for byte `main`'s. On `main` the Settings snooze length is a stepper over
`AppSettings.snoozeRange = 1...30` (`SettingsView.swift:227-243` on `main`; `AppSettings.swift:42`), so a user on `main`
can set 15, 20 or 30 today, and — the view being identical — the ringing page renders `Snooze 15 minutes` and truncates
it the same way. (That last step is read from the code, not re-run on `main`: I did not check out `main` on the SE.) **This
PR does not make any configuration that fitted before truncate:** nothing that showed `9` changes, and 15, 20 and 30
truncated before it. It widens the exposure because a length other than 9 is now one tap away in the editor, where on
`main` it took stepping the Settings value up from 9.

The two captures — `docs/reports/m6-screenshots/m6-se-ringing-en12-light-ax1.png` (M6, 9 minutes, complete) and
`ring-en-a1.png` here (15, truncated) — show the symptom only. **They are not a controlled comparison: the configuration
differs (9 vs 15).** How to fix it is a design choice (scale further down / allow two lines / a shorter string at large
sizes) and is the coordinator's to put to the user with side-by-side captures. Listed under "not fixed / needs the user's
ruling"; not a mutation row, not an acceptance item of this PR. `AlarmRingingView.swift` was not touched.

Also noted, for the coordinator's judgement, not changed: with the switch off, the caption under **Snooze** stays at full
strength while the Menu is faded (`editor-snooze-off-en.png`). The brief asks only for the Menu to be disabled.

And: `AlarmSchedulerTests.configurationSnoozeLength` (`:477`) is not red under M1 — its record is 15 and its injection
is 15, so reading either gives 900. M1 is held down by T6 and T8, which separate the two.

## 10. On my own initiative — for the coordinator to veto

- `mx.editor.snoozeMeta` on the caption (`AlarmEditorView.swift:389`): the brief's U1 says to find the caption with
  `app.staticTexts` by its text. An identifier makes U1's assertion exact (label equal to the caption, not "contains")
  and lets U1 assert it does not say 9. It changes nothing on screen. Kept, per the coordinator's ruling, on the
  condition of §6.1 — met on the SE; **then removed again in `eb0421d`** after the 18 Pro full run failed
  `testConfirmDeleteDefault` on it (§12.1). The caption carries no identifier on the delivered tree.
- The seeds' `ringNoSnooze` shares `ring(snooze:)` with `ring` (`MornixApp.swift:464`), so its record now also carries
  `snoozeMinutes: 15`; its `snooze: false` means the length is neither shown nor scheduled (`postAlert == nil`, T7). No
  test reads it.

**Open for the coordinator:** whether to close T4's gap (§5.2) in this PR — it needs one `static` on `AlarmRecord`,
outside the brief's §2 — or to leave it as a known limit. Left as a known limit; no product code was changed for it.

## 11. Not verified

- The 18 Pro: nothing was run, installed or launched on it. Only the SE was used.
- VoiceOver was not run over the new Menu by hand. What is known is the audit (§6.1) and what XCUITest reads: label
  `Snooze length`, value `15 min`, rows `1 min` … `30 min`, `7 min`.
- A real upgrade from an old `alarms.json` was not performed on a device. T1 / T5 cover the decode of a file without
  the key, written by hand from a real encoding; they do not cover `AlarmStore.load()` end to end with such a file
  (`AlarmStoreTests` has a round-trip test and a corrupt-file test, not an old-file one).
- The `ViewThatFits` first choice was never produced on the SE; its appearance on a wider device was not measured.
- Dark mode and 12-hour: not captured.

## 12. Coordinator review

Independently of the agent's report: `git status` clean before reading it; the source diff against `main` read line by
line (20 files, +799 / −51); the SE `xcresult` of `50b74d1` re-read (`439 / 437 / 0 / 2`; unit 334, UI 105; the two
expected failures the gated ones; warnings 0 by the brief's grep; restarts 0); `gen-project.py` and `gen-strings.py`
re-run twice each in an isolated `git archive` of `50b74d1` and of `598a48e` — every md5 equal to the committed value
(`eb5b4371…`, `bdd11e83…`, `2b5ec7bb…`), `xcscheme` `1d201425…` untouched, 144 keys; the nine screenshots looked at.

### 12.1 The 18 Pro caught what the SE cannot — `mx.editor.snoozeMeta` reverted

The full run on the 18 Pro (`598a48e`, fresh DerivedData, 21:43 → 22:24) came back **439 = 437 passed / 1 failed / 1
expected failure**, warnings 0, restarts 0. The one failure: `AccessibilityUITests.testConfirmDeleteDefault` —
`ISSUE [1] id=mx.editor.snoozeMeta label="Delay for 15 minutes after ringing" … Contrast nearly passed`. Nothing else
was red.

Cause: the `contrast/scrimmed` suppression (`AccessibilityUITests.swift:284-289`) has `identifiers: [""]` — it
matches the editor's captions *among the elements with no identifier*, by label. The identifier §10 put on the
caption took it out of that rule, and an issue that `main` suppresses (`Delay for 9 minutes after ringing`, no id,
`SUPPRESSED(contrast/scrimmed)`) surfaced. The agent had found the same cause and reported it before this run
finished; it was verified against the rule and the log before acting.

Why §6.1 said "met": on the SE the snooze row is below the sheet's footer on the `confirm-delete` page, so the audit
never reaches it (`after ringing` occurs 0 times in the SE entry for that page). The SE comparison was true and had
no power over that row. The coordinator's condition did not say which device decides; it should have — the 18 Pro,
where the row is on screen behind the dialog (`Delete Alarm` at y = 784, the caption at y = 752).

Done in `eb0421d`: both `.accessibilityIdentifier("mx.editor.snoozeMeta")` removed (`AlarmEditorView.swift`, the two
`ViewThatFits` choices; `grep -c` over the repository = 0), with a comment on `snoozeText` saying why the caption
carries none. `SnoozeDurationUITests` finds the caption by its text instead — `snoozeCaption(_:lang:)`, a
`staticTexts` match on the three caption prefixes (`Delay for `, `响铃后可延迟`, `響鬧後延遲`) — at the four places that
used the identifier; the assertions are unchanged. Product code is now exactly the brief's, nothing added.

### 12.2 T4's gap closed — by the key set, read off the record

§5.2 is right: with a hand-written key list, M7b / M7c survived (a field added to `AlarmRecord` and left out of
`CodingKeys` is dropped by the synthesised `encode(to:)`, comes back as its default, and nothing goes red). It was
closed in `eb0421d` without touching product code: the expected set is `Mirror(reflecting: record).children`
` .compactMap(\.label)` — the struct's stored properties, whatever `CodingKeys` says — compared with the JSON's keys,
behind a field-count sentinel (`== 12`).

A per-property round-trip comparison was considered and rejected. Two reasons, both measured on a `swiftc`
prototype before the change: `Mirror`'s `value` is `Any` and does not convert to `AnyHashable` (the first draft did
not compile); and it would not have caught the mutant anyway — the dropped field's default is the same on both
sides, so the comparison passes.

| Mutant | T4 | The line |
|---|---|---|
| M7b — `var m9c1MutantFlag: Bool = false`, not in `CodingKeys` | **fails, 2 issues** | `:144` `properties.count == 12` → `fields: [… "rangAt", "m9c1MutantFlag"]`; `:145` `Set(properties) == Set(object.keys)` → `not coded: ["m9c1MutantFlag"]; unexpected keys: []` |
| M7c — the same, `= true` | **fails, 2 issues** | identical |
| restored | T4 green, 5 / 5 | `AlarmRecord.swift` md5 back to `e792c84a…`, `git diff` empty |

In both runs T1, T2, T3, T5 stayed green: the mutant is caught by T4 alone. (SE, serial, no second `xcodebuild`.)

### 12.3 The runs on `eb0421d`

- SE, targeted: `AlarmRecordCodingTests` + `testEditorShowsTheAlarmsOwnSnoozeLength` +
  `testChangingTheLengthAndSavingSticks` — **7 / 7**, warnings 0.
- SE, full: see §12.4.
- 18 Pro, full: see §12.4. Expected 439 / 438 / 0 / 1, with `testConfirmDeleteDefault` back to green.

### 12.4 Final runs

- **SE, full, `eb0421d`** — fresh DerivedData (`/tmp/m9c1-se2-dd`, `total 0`, created 22:29:22; log 23:12:20):
  `xcresulttool get test-results summary` → `Passed`, **439 = 437 passed / 0 failed / 2 expected failures**
  (`DynamicTypeUITests.swift:619` and `LiveAlarmKitUITests.swift:81`, both gated), unit 334, UI 105. Warnings 0 by the
  brief's grep; `Restarting after unexpected exit` 0.
- **18 Pro, full, `eb0421d`** — fresh DerivedData (`/tmp/m9c1-18pro2-dd`, `total 0`, created 23:16; `pgrep -x xcodebuild`
  empty before the start); 23:16:45 → 23:57:41 (41m), `xcodebuild exit=0`, `** TEST SUCCEEDED **`.
  `/tmp/m9c1-18pro2.xcresult`: `result: Passed`, **439 = 438 passed / 0 failed / 1 expected failure** (unit 334, UI 105;
  `Executed 105 tests, with 0 failures (0 unexpected)`), the expected failure being the gated
  `LiveAlarmKitUITests.swift:81`. `testConfirmDeleteDefault` **passed** (18.970 s) — the one failure of the `598a48e`
  run on this device, back to green. Warnings 0 by the brief's grep; restarts 0; `sandbox_apply` 0.

Both devices now match the brief's expectation for the delivered tree: SE 439 / 437 / 0 / 2, 18 Pro 439 / 438 / 0 / 1.
