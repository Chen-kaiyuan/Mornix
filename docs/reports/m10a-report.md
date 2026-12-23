# M10-A — the label follows the app's language; a rang alarm rings again (report)

Branch `feat/m10-fixes`, based on `main` @ `509fea5`. Three of the five points of the user's device feedback of
2026-12-23 are in this branch: ① the "no ads" note off the ringing page (commit `6679d40`, made before this report
was started), ② the default label in every language, ③ a rang one-time alarm that was saved but never scheduled. ④
and ⑤ are M10-B and are not touched here. **Two tested trees.** The 12-23 tree: **`43bc334`** (the three commits `6679d40` ①, `3d3f8e3` ②,
`43bc334` ③, on top of `509fea5`; the report and screenshot of that day are committed on top as `5f434a7` and change no compiled file). Then
the 12-24 changes — the save refusal (§3.4), the two further shapes of §3.2, the versioned file (§2.2) — and both devices run again from
scratch on the delivered tree: **§1b**. §1's logs `/tmp/m10a-se-full.log`,
`/tmp/m10a-18pro-full.log`; results `/tmp/m10a-se.xcresult`, `/tmp/m10a-18pro.xcresult`. Every number in §1 is read with
`xcrun xcresulttool get test-results summary` from the bundle named next to it.

The report is written in English like the ones before it (`m9c1-report.md` on). The summary for the user is in the PR.

## 0. Three things to know first

**A process mistake, not hidden.** Commit `6679d40` (①) removed the key `ring.noAds` from the string table — 150 keys →
149 — and did not update the sentinel `LocalizationTests.swift:419` (`keys.count == 150`). **That commit was made without
running the tests**, so on `6679d40` alone `LocalizationTests` is red. The sentinel is corrected to 149 in this branch's
next commit, and the full runs below are on the corrected tree. The commit message of `6679d40` says the catalog was
"regenerated (150 -> 149)"; it should have said that the test was not run.

**③ as the user described it — found, after seven rounds of trying.** The user wrote 「已存在的闹钟改设置后保存不了」 — *cannot save*: the editor stays
open after Save, no dialog, no toast. **What it is (2026-12-24 01:04–01:06, the user tapping Save on the device with a probe in the app, and the same
thing six seconds apart in an isolated copy):** iOS refuses to *re-schedule* an alarm it still holds. `AlarmManager.schedule` for an id already in the
system's list throws `com.apple.AlarmKit.Alarm Code=0` (`userInfo=[:]`). A new alarm goes through; every later edit of it is refused — so a new alarm,
then a change of label, then Save: the page does not close. **`cancel`, then `schedule`, goes through.** That is the fix (§3.4).

**Two things this report said before, now corrected.** (1) §3.1 below first read "the system accepts a same-id schedule for a rang alarm … so the system
was never the problem". That was true *only for an alarm the system had already dropped* (a one-shot that has run — which is what the 12-23 probe
happened to use); for an alarm still in the list it is false, and the 12-24 probe shows the refusal directly. (2) §0 first read "③ as the user described
it is not reproduced" — it was not, for seven rounds, because every round changed the alarm's state between the create and the edit, or found the row by
"last row" when the list is sorted by time. The user reproduced it by hand in one try. **A condition not found is not a condition absent**; the rounds
are in the PR description, not hidden.

**A defect the tests could not see.** Why 487 tests missed it: `FakeAlarmScheduler.schedule` (and `IsolatedAlarmScheduling`, the UI tests' system)
*overwrote* a held id where the real system refuses, and **no test edited an alarm the system already held** — the write-ahead tests start from a store
whose alarms were never scheduled. A control run — the fake made strict, the scheduler left as it was — passed all 365 unit tests. The fake now refuses
(`refusesToRescheduleHeldAlarm`, default on) and five tests edit a held alarm (§3.4).

## 1. Summary — both devices, from scratch, on the 12-23 tree (`43bc334`)

> **Read with §1b.** The numbers in this section are the full runs of 2026-12-23, on the tree before the 12-24 changes (§3.4, the save
> refusal; the two shapes of §3.2). They are kept as the record of *that* tree. The 12-24 tree's full runs are in **§1b**.

`pgrep -x xcodebuild` empty before each run; the two runs serial. For each: `rm -rf` of the DerivedData folder and the
result bundle, then `ls -la` on both → `No such file or directory`. The workspace fingerprint was taken at the start of
each run and compared after it: `git diff | shasum -a 256` = `5a5c25cf3e8c83bb…`, the four untracked files
(concatenated, sorted) `50be160ae77e2866…` — taken before the SE run, equal after it, equal again before the 18 Pro run and after it. The commands:

``` 
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "platform=iOS Simulator,id=2605EAC5-D586-46F7-B730-F7172AA397E5" \
  -derivedDataPath /tmp/m10a-se-dd -resultBundlePath /tmp/m10a-se.xcresult
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "platform=iOS Simulator,id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B" \
  -derivedDataPath /tmp/m10a-18pro-dd -resultBundlePath /tmp/m10a-18pro.xcresult
```

| Device | Window | `exit` | result | total | passed | failed | expected failures | skipped |
|---|---|---|---|---|---|---|---|---|
| SE (3rd gen.) `2605EAC5…` | 22:39:28 → 23:23:14 (43m46s) | 0 | Passed | **487** | 485 | 0 | 2 | 0 |
| 18 Pro `FFD01FF8…` | 23:24:29 → 00:09:28 (44m59s, across midnight) | 0 | Passed | **487** | 486 | 0 | 1 | 0 |

**Expected on both: 487 = 365 unit + 122 UI.** That is `main`'s 343 + 116 (= 459) plus **22 unit and 6 UI**. The
split is read from the same logs — SE: `✔ Test run with 365 tests in 32 suites passed after 9.587 seconds.` and `Executed 122 tests, with 0 failures (0 unexpected) in 2549.138 (2549.433) seconds`; 18 Pro: `✔ Test run with 365 tests in 32 suites passed after 9.273 seconds.` and `Executed 122 tests, with 0 failures (0 unexpected) in 2625.223 (2625.523) seconds` —
and a third, independent count, the `@Test` / `func test…()` declarations in the source (`git ls-tree` + `git show` on
`509fea5` for the baseline; the working tree for this branch), gives the same 343 / 116 and 365 / 122.

Per file, declarations on `main` vs this branch:

| File | main | branch | Δ |
|---|---|---|---|
| `MornixTests/AlarmLabelTests.swift` (new) | 0 | 8 | **+8** unit |
| `MornixTests/AlarmRecordCodingTests.swift` | 5 | 8 | **+3** unit (T6, T6b, T7) |
| `MornixTests/AlarmSchedulerTests.swift` | 32 | 37 | **+5** unit |
| `MornixTests/AlarmStoreTests.swift` | 19 | 25 | **+6** unit |
| `MornixUITests/AlarmLabelUITests.swift` (new) | 0 | 3 | **+3** UI |
| `MornixUITests/RangAlarmEditUITests.swift` (new) | 0 | 3 | **+3** UI |
| every other test file | — | — | +0 (counts equal, file for file) |

No existing test was removed, renamed, skipped or disabled. One existing assertion changed: the sentinel of §0.

The expected failures are the two gated ones that `main` has: SE — `DynamicTypeUITests.swift:682` (`testLongCityNameWrapsInsteadOfTruncating`, the known 375pt issue of the M7 report, behind `knownIssue375Accessibility1`) and `LiveAlarmKitUITests.swift:81` (`testGrantScheduleEditAndDeleteThroughRealAlarmKit`, `mx.alarm.row did not appear`); 18 Pro — `LiveAlarmKitUITests.swift:81` only (the SE-only `DynamicTypeUITests` one is gated on the 375pt width and does not fire there). Both files are unchanged from `main`, and both are the two `m9c3-report.md` §1.4 names; the 18 Pro's one is the one `MEMORY` records for `main` on that device (458 / 0 / 1).

Warnings, with the pattern every report uses — `grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:" … | grep -v '| ' | grep -v 'M8C1ZHTests.swift:152'` — SE: **no output** (the one line the pattern excludes, `M8C1ZHTests.swift:152`, is `main`'s and is present, 1 line); 18 Pro: **no output** (the same `main` line present, 1). Restarts
(`grep -c "Restarting after unexpected exit"`): SE **0**, 18 Pro **0**; `sandbox_apply` 0 on both. `.ips` files written under `~/Library/Logs/DiagnosticReports` during
the runs: **none from `Mornix`, `MornixUITests-Runner` or `xcodebuild`** (find on those names over both windows → nothing). What was written are macOS
system processes' — `com.apple.Safari.SafeBrowsing.Service` after each run (`XPC_EXIT_REASON_SIGTERM_TIMEOUT`, the service being
reaped at the end) and `dtdeviceinfod` (Xcode's device-info daemon) after the 18 Pro. Not the app's, not the tests'.

## 1b. Summary — both devices, from scratch, on the 12-24 tree (the delivered tree)

> The runs §1 records were on `43bc334`. Three things changed after them — the save refusal (§3.4), the two further shapes of the
> rang-alarm rule (§3.2), and the versioned file (§2.2, L2b) — so both devices were run again from scratch on the tree that is
> delivered. The workspace fingerprint is below; the commits are made from this tree and nothing else.

Same method as §1: `pgrep -x xcodebuild` empty before each run, the two runs serial; `rm -rf` of the DerivedData folder and the result
bundle, then `ls -la` on both → `No such file or directory`. Fingerprint taken before the SE run, compared after it, again before the
18 Pro run and after it — `git diff | shasum -a 256` = `98df9843c06040a8…` and the one untracked file (`AlarmFile.swift`, md5
`4b1bdd0b4f4a10fc5f33fea4e2842b7d`) `28cb96879895b2a5…` — **all four readings equal**. Logs `/tmp/m10b-se-full2.log`,
`/tmp/m10b-18pro-full.log`; results `/tmp/m10b-se.xcresult`, `/tmp/m10b-18pro.xcresult`; numbers read with
`xcrun xcresulttool get test-results summary`.

| Device | Window | `exit` | result | total | passed | failed | expected failures | skipped |
|---|---|---|---|---|---|---|---|---|
| SE (3rd gen.) `2605EAC5…` | 02:07:36 → 02:50:11 (42m35s) | 0 | Passed | **499** | 497 | 0 | 2 | 0 |
| 18 Pro `FFD01FF8…` | 02:50:42 → 03:34:24 (43m42s) | 0 | Passed | **499** | 498 | 0 | 1 | 0 |

**Expected on both: 499 = 377 unit + 122 UI** — `main`'s 459 + **34 unit and 6 UI**. Read from the logs: SE `✔ Test run with 377 tests in
32 suites passed after 5.867 seconds.` / `Executed 122 tests, with 0 failures (0 unexpected) in 2511.552 (2511.743) seconds`; 18 Pro
`… 377 tests in 32 suites passed after 7.832 seconds.` / `… 122 tests … in 2520.235 (2520.470) seconds`. The third, independent count
— `@Test` / `func test…()` declarations, `git ls-tree` + `git show` on `509fea5` for the baseline, the working tree for this one —
gives the same: unit 343 → 377, UI 116 → 122.

Per file, declarations on `main` vs this tree:

| File | main | 12-23 tree | this tree | Δ vs main |
|---|---|---|---|---|
| `MornixTests/AlarmLabelTests.swift` (new) | 0 | 8 | 8 | **+8** unit |
| `MornixTests/AlarmRecordCodingTests.swift` | 5 | 8 | 11 | **+6** unit (T6, T6b, T7, T8, T9, T10) |
| `MornixTests/AlarmSchedulerTests.swift` | 32 | 37 | 44 | **+12** unit |
| `MornixTests/AlarmStoreTests.swift` | 19 | 25 | 27 | **+8** unit |
| `MornixUITests/AlarmLabelUITests.swift` (new) | 0 | 3 | 3 | **+3** UI |
| `MornixUITests/RangAlarmEditUITests.swift` (new) | 0 | 3 | 3 | **+3** UI |
| every other test file | — | — | — | +0 (counts equal, file for file) |

No existing test was removed, skipped or disabled. Declarations changed since the 12-23 tree: 12 more unit (365 → 377). Two existing
tests were **renamed with their assertion reversed**, because the rule they pin was changed by the 「都自动打开」 ruling — both pinned the
old "stays off" behaviour and now pin "comes on": `AlarmStoreTests` S-R5 (`rangAlarmTurnedRepeatingKeepsTheSwitch` →
`rangAlarmTurnedRepeatingIsEnabledAgain`; its record's date is also now in the future, so that "rang" is the only reason it is off) and
`RangAlarmEditUITests` U-R3 (`testSavingAnExpiredAlarmThatNeverRangKeepsItsSwitch_OffByDesign` →
`testConfirmingTomorrowOnAnExpiredAlarmSwitchesItBackOn`). The sentinel of §0 as before.

Expected failures, the gated ones `main` has, both files unchanged from `main`: SE — `DynamicTypeUITests.swift:682` (the known 375pt
issue, behind `knownIssue375Accessibility1`) and `LiveAlarmKitUITests.swift:81` (`mx.alarm.row did not appear`, the simulator's AlarmKit
returns denied without a dialog); 18 Pro — `LiveAlarmKitUITests.swift:81` only.

Warnings, the pattern every report uses: **one line, on both — `M8C1ZHTests.swift:152:9: result of call to 'openLanguageMenu' is unused`.**
That file is byte for byte `main`'s (`git diff 509fea5 -- MornixUITests/M8C1ZHTests.swift` → empty; last touched by `925813c`, M8-C1),
and the line is in both 12-23 logs too (`/tmp/m10a-se-full.log:1497`, `/tmp/m10a-18pro-full.log:1445`). Excluding it: no output on
either device. **Correction:** the 12-23 PR description said 「警告 0」; it should have said one, `main`'s — §1 above had it right, the PR
text took the filtered count for the total. Restarts (`grep -c "Restarting after unexpected exit"`): **0 / 0**. `.ips` under
`~/Library/Logs/DiagnosticReports` during the windows from `Mornix`, `MornixUITests-Runner` or `xcodebuild`: **none**; what was written
is `com.apple.Safari.SafeBrowsing.Service`'s, a macOS system process reaped at the end of a run — not the app's, not the tests'.

**A run that does not count, said so.** A first SE full run on an earlier version of this tree was stopped at 9 minutes (the user's
ruling of 12-24 on the typed 闹钟 meant the tree was about to change; `/tmp/m10b-se-full.log`). It is not a result and is not used above.

## 2. ② The default label follows the app's language

### 2.1 What the user saw, and what the phone held

The screenshot: a Traditional Chinese Alarms page with a row whose label is the Simplified **闹钟**. The file pulled
from the phone (`/tmp/m10-device/alarms.json`, 16:18 that day): two alarms, `label` = `"闹钟"` on both, and
`settings.language = zh-Hant`. So the label was not untranslated — a *translated* word had been **stored**. The editor
saved `text.string("alarm.defaultLabel")` whenever the field was empty (`AlarmEditorView.swift`, the two `AlarmDraft`
calls), in whatever language the app was in at that moment; `AlarmRowView` then drew `alarm.label` verbatim. From then on
the alarm's name was a Simplified word, whatever the app's language.

### 2.2 The change — each line → file:line → test → evidence

Line numbers on the tested tree.

| # | Change | Where | Test that pins it | Evidence |
|---|---|---|---|---|
| L1 | `enum AlarmLabel`: `display(_:language:)` — `""` → the language's default, anything else → as typed; `display(_:locale:)` — same from a `Locale`, English when it is none of the app's; `normalize(_:)` — a stored default text of **any** of the three languages → `""`, anything else untouched (not trimmed) — **used for one thing only, reading a bare-array file (L2b)**; `defaultText(_:)` — `alarm.defaultLabel` from the app's table | `Mornix/Core/Models/AlarmLabel.swift` (new; `:26`, `:32`, `:51`, `:64`) | `AlarmLabelTests` (8) | full run; mut1, mut3 |
| L2 | `init(from:)`: `label = try c.decode(String.self, forKey: .label)` — **as written**. Whether a stored 闹钟 is the app's doing or the user's word is a question about the *file*, decided once in `AlarmFile` (L2b); the record does not ask. `CodingKeys`, the field count and `encode(to:)` are untouched | `Mornix/Core/Models/AlarmRecord.swift:188` | T5, T7 | mut1 |
| L2b | **`enum AlarmFile` (new, 12-24): the shape of the whole file.** Reads two shapes, writes one. A bare array `[…]` — every file written before the label change — has its default texts turned into `""` (the one-time migration). An object `{"version": 2, "alarms": […]}` — every file from now on — is read **as written**, a 闹钟 among them: the editor no longer fills a default in, so a default text there was typed by the user (ruling of 12-24). A version above `currentVersion` throws — not guessed at, a dropped field would be made permanent by the next write; so does anything that is neither shape | `Mornix/Core/Persistence/AlarmFile.swift` (new; `currentVersion :27`, `decode :38`, `encode :60`); `AlarmStore.swift` `load()` `:248`, `persist()` `:260` | T6, T6b (now via `AlarmFile`), **T8, T9, T10**, L-T7 (round trip) | L-mut1, L-mut2, L-mut3 |
| L3 | Editor `seed()` `.new`: `label = ""` (was the default text). The field's placeholder is `editor.labelPlaceholder` = `Label / 标签 / 標籤` — the *field's name*, not the default word — so the user sees that nothing is typed | `Mornix/Features/AlarmEditor/AlarmEditorView.swift:119` (placeholder `:306`) | U-L2, U-L3 | mut4 |
| L4 | Both `AlarmDraft(…)` calls pass `label: label` — the `label.isEmpty ? defaultText : label` fallback removed from `save()` and from `commit(targetDate:)` | `AlarmEditorView.swift:501`, `:568` | `emptyLabelIsSavedEmpty`, U-L1 | mut4 |
| L5 | Alarms row: `Text(verbatim: AlarmLabel.display(alarm.label, locale: text.locale))`; the toggle's accessibility label the same | `Mornix/Features/Alarms/AlarmRowView.swift:46`, `:77` | U-L1 | mut4 |
| L6 | Summary card's detail line the same | `Mornix/Features/Alarms/AlarmSummaryCard.swift:31` | U-L1 (summary asserted) | — |
| L7 | Ringing page model: `label: AlarmLabel.display(record.label, locale: locale)` | `Mornix/Features/Ringing/AlarmRingingHost.swift:21` | `AlarmLabelTests` "ringing page" | mut3 |
| L8 | `MornixAlarmText.title` → `literal(AlarmLabel.display(record.label, language: s.language))` (was `record.label.isEmpty ? s.activityTitle : record.label` — same text, one source now) | `Mornix/Core/Scheduling/AlarmScheduler.swift:65-66` | `unnamedAlarmCarriesTheResolvedDefault` | mut2 |
| L9 | `buildParts`: metadata `label: AlarmLabel.display(record.label, language: s.language)` (was `record.label`). The widget extension reads none of the app's string tables, so the word is resolved here and handed over ready-made; `MornixWidgets.swift` is unchanged | `AlarmScheduler.swift:426` | `unnamedAlarmCarriesTheResolvedDefault`, `typedLabelGoesOverAsTyped` | mut2 |

**`alarm.defaultLabel` and `alarm.activity.title` hold the same three words** (`Alarm / 闹钟 / 鬧鐘`, `gen-strings.py:35` and
the line above it). They stay two keys: one is the alarm's name, the other what the system calls the activity. L8
switched its source from the second to the first; the text on the system card did not change.

**What a user who typed 闹钟 on purpose gets — ruled 12-24: it is a name.** On the 12-23 tree `init(from:)` ran `normalize` on every
decode, so a typed 闹钟 became `""` and the alarm showed as unnamed — on a Traditional screen, 鬧鐘. The user did exactly that on 12-24
while testing the label fix: typed 闹钟 as the new label, and it came back 「unnamed」. The probe: `store.save ok: enabled=true
label='闹钟'` (saved as typed) → file written with `"label": "闹钟"` → next load, `init(from:)` read it as `""` → the row shows 鬧鐘.
Their ruling (§8.5, closed): 「不行，闹钟也需要当做起名了」 — a typed 闹钟 is a name, kept as typed and not following the app's language.

**Why the file had to carry the answer.** A stored 闹钟 and a typed one are the same bytes; only the file they sit in tells them apart.
Before the label change the editor *filled in* the default text, so every 闹钟 in an old file is the app's doing; after it the editor
leaves the field empty, so every 闹钟 in a new file was typed. So the file says which it is — `AlarmFile` (L2b):

- **Old shape, a bare array** `[ {…}, {…} ]` — read, default texts → `""`. This is the one-time migration of the A 方案, moved from the
  record (`init(from:)`) to the file (`AlarmFile.decode`). It runs each time such a file is read, until the next write.
- **New shape, a versioned object** `{"version": 2, "alarms": […]}` — written from now on, labels read **as written**.
- A version above `currentVersion` throws, the store starts empty and logs — it is not read as if it were this build's file: a field
  this build does not know would be dropped, and the next write would make that permanent.

Readers of `alarms.json` in the app: one, `AlarmStore.load()` (grep `alarms.json|\[AlarmRecord\]` over `*.swift`, 12-24). The widget
extension reads none of it — the label is handed to it resolved, in the metadata (L9).

| Mutation of `AlarmFile` | Swap | Result (`-only-testing:MornixTests`, SE) |
|---|---|---|
| L-mut1 | a versioned file put through `normalize` too | **red** — T9 (5 issues), L-T7 (1): the typed 闹钟 is lost again, the user's symptom. `/tmp/m10b-lmut-lmut1.log` |
| L-mut2 | a bare array not normalised | **red** — T6 (3), L-T7 (6): the old file freezes in one language, the reported bug. `/tmp/m10b-lmut-lmut2.log` |
| L-mut3 | the version gate removed | **red** — T10 (1): a file from a later build is read instead of refused. `/tmp/m10b-lmut-lmut3.log` |

Source restored after each (`diff -q` against the snapshot; `grep -c L-MUT` → 0). Unit target on the final source: `✔ Test run with 377
tests in 32 suites passed` (`/tmp/m10b-label-unit.log`).

**Known window, the user's own phone only, one day.** The build on the phone on 12-24 (the 12-23 tree) still writes bare arrays and
runs `normalize` on load. A 闹钟 typed and saved there before the upgrade is in a bare array, so the upgrade reads it as the app's —
the one case the version marker cannot reach. On the phone as pulled at 01:31 the labels are `''` and `'闹钟3'`; 闹钟3 is not a
default text and is not touched.


**The other migration, not chosen.** Resolving at display time only — `display` treating a label equal to *any* language's
default as empty, nothing changed in `init(from:)` — would have given the same screen. It was not chosen because it
leaves the stored word in place: the editor would open on a field reading 闹钟, and a Save would keep it. The user's
ruling, in two steps on 2026-12-23: 21:23, 「不能直接改成多语言吗？跟其他多语言一样」 — what they want is the label to
go through localisation like every other text, which is what storing `""` and resolving on display does; 21:26, **「A
方案」** — for the two words already stored on the phone, turn them into `""` once, on load, rather than resolve them at
display time forever. That record is in the PR.

### 2.3 The new tests (②: 13 unit, 3 UI)

| | File:line | What it asserts |
|---|---|---|
| L-T1 | `MornixTests/AlarmLabelTests.swift:18` | `display("", language:)` is `Alarm` / `闹钟` / `鬧鐘` for en / zh / zh-Hant |
| L-T2 | `:29` | those three are what the table promises (`alarm.defaultLabel`), and they are three different strings |
| L-T3 | `:37` | a typed label (`Gym`, `晨会`) is shown as typed in every language |
| L-T4 | `:45` | `display(_:locale:)`: `en_US` → `Alarm`, `zh_CN` → 闹钟, `zh_HK` → 鬧鐘, `fr_FR` → `Alarm` (fallback) |
| L-T5 | `:59` | `normalize("闹钟")`, `("鬧鐘")`, `("Alarm")` → `""` |
| L-T6 | `:67` | `normalize` leaves `Work`, `晨会`, `闹钟 `, `alarm`, `ALARM` as they are |
| L-T7 | `:82` | **the user's file**: the two records as pulled (labels 闹钟, the 13:50 one `enabled:false` with `rangAt` `2026-12-23T05:50:06Z`) → `AlarmStore` loads → both labels `""`; `display` gives 闹钟 / 鬧鐘 / `Alarm` in the three languages |
| L-T8 | `:120` | `AlarmRinging.model` for an unnamed alarm: the label follows the `locale` passed in |
| T6 | `MornixTests/AlarmRecordCodingTests.swift:176` | a JSON label equal to each of the three default texts decodes to `""` |
| T6b | `:186` | `Work`, `晨会`, `闹钟 `, `alarm`, `ALARM` decode as written |
| T7 | `:197` | `""` round-trips: the key is in the file with an empty value, and the record decodes equal |
| S-L1 | `MornixTests/AlarmStoreTests.swift:169` | `""` and `"   \n"` are saved as `""`; a typed 闹钟 is saved as 闹钟 |
| K-L1 | `MornixTests/AlarmSchedulerTests.swift:582` | `buildParts`: metadata `label` and the card title are the default of `s.language`, for the three languages |
| K-L2 | `:598` | a typed label is handed over as typed, in every language |
| U-L1 | `MornixUITests/AlarmLabelUITests.swift:102` | new alarm, label never touched → row 闹钟, summary `1 小时 0 分钟后 · 闹钟` (zh-Hans) → Settings → 繁體中文 → **the same row** 鬧鐘 → English → `Alarm`. No relaunch, nothing re-saved |
| U-L2 | `:139` | that alarm's editor opens on an **empty** field (`value == ""`); screenshot `editor-unnamed-zh-Hant.png` |
| U-L3 | `:167` | a typed `Gym` stays `Gym` through a language switch, and on reopening the editor |

Line numbers of the tests in `AlarmLabelTests.swift` / `AlarmLabelUITests.swift` are as of the tested tree; re-read them
with `grep -n "@Test\|func test"` before quoting.

### 2.4 XCUITest facts measured on the way (so the next person does not assume)

- An empty SwiftUI `TextField`'s `value` in XCUITest is `""` — **not** the placeholder. (A first draft asserted the
  placeholder text and failed — `AlarmLabelUITests.swift:137`, verbatim: `XCTAssertEqual failed: ("Optional("")) is not equal to ("Optional("標籤")")` (`/tmp/m10a-ui-se-1.log`).) The
  placeholder is shown by the screenshot instead.
- `-mxLang` is only the **initial** value of the settings (`DebugLaunchOptions.settings`); switching the language in
  Settings overrides it within the same launch — which is what lets U-L1 read one alarm in three languages.
- The language menu's option titles are written in the *current* session's language (`settings.language.zhHant` =
  `Traditional Chinese / 繁体中文 / 繁體中文`); `switchLanguage(_:to:from:)` looks them up by the language it is switching
  *from*.
- `-only-testing:MornixTests/<Swift Testing suite name>` matches nothing (`Executed 0 tests`); the target as a whole,
  `-only-testing:MornixTests`, is what runs Swift Testing suites.

## 3. ③ A rang one-time alarm, saved again, is scheduled again

### 3.1 The defect, from the device

The 13:50 alarm on the user's phone (`/tmp/m10-device/alarms.json`): `repeat: once`, `targetDate` 2026-12-23,
**`enabled: false`**, **`rangAt: 2026-12-23T05:50:06Z`** (13:50:06 in Beijing). That is the shape 「响铃后」 leaves:
`AlarmRuntimeState.apply` (`Mornix/Core/…/AlarmRuntimeState.swift:104-105`) sets `rangAt = now` and `enabled = false`.

The probe (`/tmp/m10-device/probe2.txt`, run in the app's own process against the real `AlarmManager`, authorisation
`authorized`), step 4 — `scheduler.save` for that very record, same id, for tomorrow:

```
[4 scheduler.save same-id] OK saved=254E623E-… enabled=false target=2026-12-24 lastFailure=nil
   store now: enabled=false label=probe rangAt=false target=2026-12-24
   system now: ["C55103BD-… scheduled"]
```

No error (`lastFailure=nil`), the record moved to tomorrow with `rangAt` cleared — and `enabled=false`, and the id
**absent from the system's list**. Steps 1–3 of the same probe show the system itself accepts a same-id schedule for a
rang alarm (`[1 same-id, tomorrow] OK → state=scheduled`). **Read with the 12-24 probe (§3.4), that acceptance is
narrower than it looks:** the rang alarm's id was *not in the system's list* at the time (the system had dropped the
one-shot itself), so nothing was re-scheduled — the schedule was a plain add. For an id the system still holds the
same call is **refused**. The sentence that stood here — "so the system was never the problem" — is withdrawn. On *this*
path the system was indeed never reached (the `guard` returned first); on the path the user actually took it was, and
it refused.

The two rules that did not meet: 「响铃后」 switches the alarm off, and 「编辑不改写用户未碰的字段：开关状态」 keeps it off
through the edit (`AlarmStore.save`: `enabled: existing?.enabled ?? true`). `AlarmScheduler.save` then returns early —
`guard saved.enabled else { return saved }` (`AlarmScheduler.swift:161`) — without scheduling. Meanwhile 「不能开启的闹钟」
refuses to let the user switch a rang one-time alarm on by hand: `NextOccurrenceCalculator.nextOccurrence` returns `nil`
for any one-time alarm with `rangAt != nil`, "even if its nominal time is still in the future"
(`NextOccurrenceCalculator.swift:22-24`), so `setEnabled(true)` returns `false` before writing (`AlarmStore.swift:121-123`)
and `blockedReason` reports `.rang` (`AlarmStore.BlockedReason.rang`, `:145`; `rangCannotBeEnabled` in the tests) — and the
rule says the way to use such an alarm again is to edit it. Every rule kept its word; the alarm fell between them.

The prototype's `saveAlarm` has the same line (`enabled: existing ? existing.enabled : true`). The existing test
`savingClearsRangAt` (`AlarmStoreTests.swift:56` on `main`) builds exactly this shape and asserts `rangAt == nil` after
the save — and never looks at `enabled`.

### 3.2 The change

| # | Change | Where | Test | Evidence |
|---|---|---|---|---|
| R1 | `enabled: Self.enabledAfterSave(existing: existing, now: now, calendar: calendar)` | `Mornix/Core/Persistence/AlarmStore.swift` (`save`) | S-R1…S-R7, K-R1…K-R5, U-R1…U-R3 | mut5, mut6, R-mut1–3 |
| R2 | `static func enabledAfterSave(existing:now:calendar:)`: no existing → `true`; on → `true`; **a switched-off *one-time* alarm that the switch would refuse to turn on → `true`** — the same question `blockedReason` asks (`nextOccurrence == nil`: it rang, or its moment has passed); repeating → `false`. **The draft plays no part** — so a rang alarm comes on whether it is saved as one-time or as repeating | `AlarmStore.swift` (`enabledAfterSave`) | same | R-mut1–3 |
| R3 | doc comment on `save` stating the exception, why, and the accepted cost (a user-switched-off alarm whose moment has since passed is the same shape as expired) | `AlarmStore.swift` (`save`) | — | — |
| R4 | `AGENT-GUIDE.md` §2.1: the exception written as **唯一的例外（M10-A，用户 2026-12-24 裁定）**, both shapes, the accepted cost | `AGENT-GUIDE.md` §2.1 | — | — |
| seeds | `-mxSeed rangToday`: one alarm, 08:00 today, rang 08:00, off, label `""` | `Mornix/App/MornixApp.swift:469`, `:583`, `:595` | U-R1 | — |

Why the shape is unambiguous — and where it is not: a one-time alarm with `rangAt != nil` **cannot** be switched on by the
user — the switch refuses (`NextOccurrenceCalculator.swift:24` → `AlarmStore.swift:121`), and a refusal writes nothing — so no
sequence of the user's actions leads from it to `enabled == false` other than its already being so. And nothing else sets `rangAt`
on a one-time alarm but the ring (`AlarmRuntimeState.apply:104-105`, which sets `rangAt` and clears `enabled` together).
`rangAt` is cleared by every save, so after the save the alarm is an ordinary scheduled alarm and nothing blocks its switch
from then on.

**The second shape, and the price of it.** The user's ruling of 2026-12-24 was 「都自动打开」 — the rang alarm turned *repeating*
comes on too, and so does the alarm that **expired without ringing** after 「設為明天」 is confirmed. The expired shape is the one
this report (§8.3, now closed) flagged as ambiguous: a one-time alarm the *user* switched off before its moment and then left
until the moment passed looks **exactly** like it (`rangAt == nil`, moment past, off) — nothing tells the two apart. So the rule
is stated as one question — *would the switch be refused?* — and the cost is named in `AGENT-GUIDE.md` §2.1 and pinned by a test
(S-R7): editing such an alarm switches it on. **Still off:** a one-time alarm the user switched off whose moment has *not* passed
(S-R3, K-R2), and every switched-off repeating alarm (S-R4).

### 3.3 The new tests (③: 11 unit, 3 UI)

| | File:line | What it asserts |
|---|---|---|
| S-R1 | `MornixTests/AlarmStoreTests.swift` (`rangAlarm…`) | rang + off, saved again for tomorrow → `enabled == true`, `rangAt == nil`, date = tomorrow, in the store too |
| S-R2 | (same file) | saved for a time still ahead today → on, and it is `nextAlarm` |
| S-R3 | (`userSwitchedOffAlarmStaysOff`) | **user**-switched-off one-time alarm (never rang, moment ahead) stays off through an edit |
| S-R4 | (`switchedOffRepeatingAlarmStaysOff`) | switched-off *repeating* alarm stays off (unchanged behaviour) |
| S-R5 | (`rangAlarmTurnedRepeatingIsEnabledAgain`) | rang + off, **turned into a repeating alarm** → **on** (the 2026-12-24 ruling; was pinned off). Record's date still ahead, so it is the ring alone that makes it unswitchable |
| S-R6 | (`expiredAlarmSavedAgainIsEnabledAgain`) | expired + never rang + off, saved again → **on** (the ruling; U-R3 was pinned off) |
| S-R7 | (`userSwitchedOffAlarmWhoseMomentPassedComesBackOn`) | the **accepted cost**: user-switched-off, moment since passed → on (same shape as S-R6; `blockedReason == .expired` asserted first) |
| K-R1 | `MornixTests/AlarmSchedulerTests.swift` (`rangAlarmSavedForTomorrowIsScheduled`) | rang + off saved for tomorrow → the system's `schedule` **is** called |
| K-R2 | (`userSwitchedOffOneTimeAlarmIsNotScheduled`) | user-switched-off one-time alarm saved → the system is not touched |
| K-R3 | (`rangAlarmRescheduleFailureRestoresTheRangRecord`) | rang + off saved and the system **refuses** → the rang record is restored, `lastFailure == .failed`, throws |
| K-R4 | (`rangAlarmSavedAsRepeatingIsScheduled`) | rang + off saved as `.daily` → on, and `schedule` reached |
| K-R5 | (`expiredAlarmSavedForTomorrowIsScheduled`) | expired + off saved for tomorrow → on, and `schedule` reached |
| U-R1 | `MornixUITests/RangAlarmEditUITests.swift` (`testConfirmingTomorrowOnARangAlarmSwitchesItBackOn`) | `-mxSeed rangToday`, zh-Hant: 08:00 row off → editor → Save → 「設為明天？」 → 設為明天 → switch **on**; row reads `08:00、鬧鐘、只一次 · 明天 · 預設`, no 「已響」 |
| U-R2 | (`testSavingARangAlarmWithAFutureDateSwitchesItBackOn`) | `blocked` seed's 06:30 row (rang, off, confirmed date still ahead): Save with no dialog → switch **on** |
| U-R3 | (`testConfirmingTomorrowOnAnExpiredAlarmSwitchesItBackOn`) | `blocked` seed's 08:45 row (expired, never rang, off): 「設為明天？」 confirmed → switch **on** (the ruling; was `…KeepsItsSwitch_OffByDesign`) |

`RangAlarmEditUITests` launches with `-mxNow 2026-12-19T02:00:00Z` (10:00 local) on the isolated system
(`IsolatedAlarmScheduling`, permission granted), so a save reaches the fake `schedule` and no system prompt comes up.

**Mutations of the 2026-12-24 rule (R-mut1–3), on the unit target (`/tmp/m10-r2-mut{1,2c,3}.log`), each restored and compared with its snapshot:**

| | Mutation | Killed by |
|---|---|---|
| R-mut1 | the expired shape dropped (`rangAt != nil` only) | **red** — S-R6 ×2 issues, S-R7, K-R5 ×3 (6 issues, 3 tests) |
| R-mut2 | the rang shape dropped (`rangAt == nil && …`) | **red** — S-R1, S-R2, S-R5, K-R1, K-R3 (and the test-name line of K-R3) — 7 tests. **A first form of R-mut2 — "rang saved as one-time only" — survived 374/374 against the first implementation**, which had two clauses; the record in S-R5 had today's date, so the *other* clause turned it on. The rule was then collapsed to one question and S-R5's record given a date still ahead; the mutation as re-cut is killed at `AlarmStoreTests.swift:165` |
| R-mut3 | every switched-off one-time alarm comes on | **red** — S-R3 (`:113`), K-R2 (`:254`, `:255`) — the brief's rule is still pinned |

### 3.4 The user's ③ as they saw it: Save refused for an alarm the system still holds

**Found on 2026-12-24, 01:04–01:06, iPhone 15 Pro, iOS 26.6.1, with the user tapping and a probe in the app.** `/usr/bin/log` is
sealed in the sandbox, so the app wrote its own trace to `NSTemporaryDirectory()/m10-save-probe.txt` (`MXProbe`, an isolated
copy only — not in this PR) and `devicectl device copy from --domain-type appDataContainer --domain-identifier com.mornix.app`
pulled it. The probe's raw lines, verbatim:

```
2026-12-23T17:06:20Z     scheduleWithSystem id=69EA612C label='' target=2026-12-24 system before=["69EA612C:scheduled", "BC68B73E:scheduled"]
2026-12-23T17:06:20Z     scheduleWithSystem THREW Error Domain=com.apple.AlarmKit.Alarm Code=0 "(null)" | nsError=com.apple.AlarmKit.Alarm 0 userInfo=[:]
2026-12-23T17:06:20Z     experiment: cancel OK
2026-12-23T17:06:20Z     experiment: cancel-then-schedule OK; system after=["69EA612C:scheduled", "BC68B73E:scheduled"]
```

— an alarm (`69EA612C`) created at 17:06:10Z and saved again at 17:06:20Z with no change at all. The `system before` line is
the fact: the id **is in the system's list**, and `schedule` for it throws. `cancel`, then `schedule`, goes through.

The user's own taps, same probe file, 01:04:07 → 01:04:13 local: a new alarm saved `OK` at `:07`; at `:13` the edit —
`scheduleAuthorized THREW Error Domain=com.apple.AlarmKit.Alarm Code=0` → `persist() caught error=failed key=toast.scheduleFailed`.
Then **20 more taps on Save, 20 more refusals** (`grep -c "scheduleAuthorized THREW"` → 20). The editor stayed open each time.

**The fix — `AlarmScheduler.scheduleWithSystem`, the one exit every scheduling path goes through (`save`, `setEnabled`, `syncOnLaunch`):**

```swift
let configuration = try makeConfiguration(for: record)
if let held = try? system.alarms() {
    if held.contains(where: { $0.id == record.id }) {
        try system.cancel(id: record.id)          // known to be held: the cancel must succeed
    }
} else {
    try? system.cancel(id: record.id)             // list unreadable: try, let the schedule decide
}
try await system.schedule(id: record.id, configuration: configuration)
```

Three cases, three tests each way (`AlarmSchedulerTests`, MARK *M10-A: editing an alarm the system still holds*):
`editingAHeldAlarmCancelsBeforeScheduling` (`methods == ["alarms", "cancel", "schedule"]`, held once under the same id),
`newAlarmIsScheduledWithoutCancel`, `alarmTheSystemDroppedIsScheduledWithoutCancel` (the real manager throws on `cancel` for an id it
does not hold — seen on the device 12-21 — so the cancel is made only where it can succeed), `refusedCancelFailsTheEdit` (the edit is
rolled back, nothing scheduled on top of a held alarm), `unreadableListTriesTheCancelAndLetsTheScheduleDecide`. Five existing
assertions `fake.methods == ["schedule"]` became `["alarms", "schedule"]` — the list is read first now.

**The fakes were wrong, not just permissive.** `FakeAlarmScheduler.schedule` overwrote a held id; so did `IsolatedAlarmScheduling`, which
is what every UI test saves against. **Control:** the fake made strict (`refusesToRescheduleHeldAlarm = true`, raising
`FakeSystemError.alreadyScheduled`) with the scheduler left as it was → **365 / 365 unit tests green** (`/tmp/m10-resched-baseline.log`).
No test edited an alarm the system already held. With the fix: 370 green (`/tmp/m10-resched-fix.log`). Mutations of the fix, 3, all killed
(`/tmp/m10-mut{1,2,3}.log`): cancel failure swallowed when held → `refusedCancelFailsTheEdit:161`; the fix removed → **10 red**, including
`editingAHeldAlarm…:95: Caught error: .failed` — the device's symptom, reproduced; unconditional cancel → 11 red (a new alarm must not
be cancelled first: `newAlarmIsScheduledWithoutCancel`, and `syncOnLaunch … :519 !contains("cancel")`).

**Verified on the device, no probe in the build** (`testEditAHeldAlarmAndSave`, a one-off UI test in the isolated copy, not in this PR):
edit the 08:00 alarm the system holds, type 上班 by the Pinyin keyboard, Save → `editor closed after Save: true`, row reads 上班.
And by the user since: their 13:50 alarm, whose label they changed to 「闹钟3」 and saved — the file on the phone reads
`13:50 '闹钟3' once enabled=True` (pulled 01:31), which is the edit going through *and* the rang alarm switched back on by the save.

**Not explained: the toast.** `persist()` shows `toast.scheduleFailed` on this failure (`AlarmEditorView.swift`, `persist`), and the
user says they saw no message. The toast is a `safeAreaInset` on the root, under the editor sheet and — with the keyboard up — possibly
behind it; 2.5 s. Not verified on the device either way; §8.4.

## 4. Mutations

Method for every row: apply the exact swap → run the named tests on the SE → keep the log → restore → compare the file
with its snapshot. **Line numbers quoted from a mutation log are the log's own** — of the tree the mutation ran on.
`AlarmStoreTests.swift` and `RangAlarmEditUITests.swift` each gained three comment lines after the mutations (§9), so
the same assertion sits three lines lower on the delivered tree: the test table's numbers are the delivered tree's.
Compare the file (`diff -q` against `/tmp/<File>.swift.orig`, every one taken *after* the fix, before the first mutation).
The UI rows ran `-only-testing:MornixUITests/AlarmLabelUITests` / `RangAlarmEditUITests`; the unit rows
`-only-testing:MornixTests`. `xcodebuild` serial throughout (`pgrep -x xcodebuild` before each).

| | Mutation | Killed by | Result |
|---|---|---|---|
| mut1 | `AlarmLabel.normalize` returns `label` unchanged (`AlarmLabel.swift:47`) | L-T5, L-T7, T6 | **red** — 3 tests, 12 issues: `AlarmLabelTests.swift:61-63` (`normalize("闹钟") == ""` …), `:104-106` (the old file's labels), `AlarmRecordCodingTests.swift:180` ×3 |
| mut2 | `buildParts` metadata `label: record.label` (raw) | K-L1 | **red** — 1 test, 6 issues: `AlarmSchedulerTests.swift:522` (`metadata?.label == expected`), `:524` ×3 languages — line numbers as they were in the first run's tree. **Re-run on the final tree after the full runs** (`-only-testing:MornixTests`, incremental DerivedData `/tmp/m10a-dd`, `/tmp/m10a-mut2-final.log`): `✘ Test run with 365 tests in 32 suites failed after 8.217 seconds with 6 issues` — the same one test, `AlarmSchedulerTests.swift:590` and `:592` (×3 languages). Restored; `diff -q` against the pre-mutation snapshot identical; the workspace fingerprint back to `5a5c25cf…` / `50be160a…`, i.e. the tree both full runs tested |
| mut3 | `display(_:language:)` returns `label` as given | L-T1, L-T4, L-T7, L-T8, K-L1, an existing `record without a label falls back to the localised 'Alarm'` | **red** — 6 tests, 26 issues |
| mut4 | editor `seed()` `.new` prefills the default text (the old behaviour) | U-L1, U-L2, U-L3 | **red** — 3 / 3: `AlarmLabelUITests.swift:113` `("闹钟") is not equal to ("鬧鐘")`; `:148` `("Optional("鬧鐘")") is not equal to ("Optional(""))`; `:173` `("Optional("AlarmGym")") is not equal to ("Optional("Gym"))` |
| mut5 | `enabledAfterSave` → the old `existing?.enabled ?? true` | S-R1, S-R2, K-R1, K-R3 | **red** — 4 tests, 10 issues (`AlarmStoreTests.swift:81, :84, :96, :97`; `AlarmSchedulerTests.swift:136, :138, :174, :178, :179` — line numbers as the log has them, i.e. of the tree the mutation ran on). S-R3, S-R4, S-R5 stayed green — the edges are edges |
| mut6 | the same, UI | U-R1, U-R2 | **red** — 2 of 3: `RangAlarmEditUITests.swift:54` ×2 `timed out waiting for: the alarm's switch to be on` — the `waitUntil` helper's `XCTAssertTrue`, as the log has it. U-R3 (the edge) stayed green |

Snapshots equal to the final sources after the last restore: `AlarmLabel.swift`, `AlarmRecord.swift`,
`AlarmEditorView.swift` byte for byte (`diff -q`); `AlarmStore.swift` — code byte for byte after comments are stripped
(the doc comment gained a clause afterwards, §3.2 R3); `AlarmScheduler.swift` — the mutated line (`:426`) is the same
text in the final file; the `defaultLabel` field mut2's snapshot still carries was removed after mut2 (it had become dead
data — L8 and L9 both resolve through `AlarmLabel.display`), which is why mut2 is re-run on the final tree (the row above; the re-run killed it with the same one test).

Unit-test counts during mut1–mut3 were 358 and during mut5 366, not 365: a test that was removed afterwards
(`systemStringsCarryDefaultLabel`, for the removed field) was still present. None of the tests that killed a mutation is
that test.

## 5. Generators, project file, warnings

- `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py` re-run **in an isolated copy** (`git archive` of the
  tested tree into `/tmp/m10a-gencheck/`, the generator run there twice): ``161 file refs, 122 build files, 4 targets`, twice; `project.pbxproj` md5 `ccf7c4069b432169fbab4e33d6c2e321`, equal to the working tree's`; `project.pbxproj` identical to
  the working tree's before this report existed, `xcscheme` md5 `1d20142590146f026a684934fb45e2a9` unchanged. Then, with
  this report in place, once more — a report `.md` **is** registered (only images under `docs/` are skipped):
  `162 file refs, 122 build files, 4 targets`, twice; pbxproj md5 `60ffc8670aaf95d66e4fa1c5b8ee2e62` both times; the
  diff against `43bc334` is exactly **2 added lines** (`+		184A9B49B54CB2708D0E2499 /* m10a-report.md */ = {isa =
  PBXFileReference; … }` and its group child), the build-file count unmoved. The screenshot is not registered
  (`grep -c m10a-screenshots project.pbxproj` → `0`). **Against `main` the pbxproj diff is 18 added lines, 0 removed**
  — the 16 above plus these 2.
- `python3 scripts/gen-strings.py`: not re-run for ② — **no string was added or changed** in this part of the branch; the
  catalog's only change is ①'s (`ring.noAds`, −22 lines, in `6679d40`).
- **pbxproj lines added, on the tested tree: 16** (4 new Swift files × PBXBuildFile, PBXFileReference, group child,
  Sources phase) — `git diff --stat -- Mornix.xcodeproj/project.pbxproj` → `1 file changed, 16 insertions(+)`, 0 removed, and every added line names one of the four files (`grep -vc` on the four names → 0); +2 with this report = 18 No `__pycache__`, `.pyc` or `DEVELOPMENT_TEAM` in the
  diff (`grep -c` on the added lines → 0).
- The project was not opened in Xcode while this branch was worked on (`pgrep -x Xcode` → none at the time of writing; `Mornix.xcscheme` untouched (`git status` on `xcshareddata/` empty)).

## 6. Screenshot — SE, looked at

`docs/reports/m10a-screenshots/editor-unnamed-zh-Hant.png`, 750×1334 (SE at 2×), light, taken by U-L2 in the full run
(the file is dated 22:49, inside the SE run of §1; md5 `65aec091b2eb87b8673869bbd6b86dcd`).

| What I saw |
|---|
| 編輯鬧鐘. The label row shows the placeholder **標籤** in grey — the field is empty; no 闹钟, no 鬧鐘 in it. Time 11:00, switch on, the rest of the editor as on `main` |

This is the one capture the change calls for: the editor of an unnamed alarm opening on an empty field. What the Alarms
page looks like in the three languages is asserted by U-L1 (`row '闹钟'` → `'鬧鐘'` → `'Alarm'`) and was not captured.

## 7. Not verified

- **On a device — what has and has not.** **Has:** the Save refusal, reproduced with the user tapping and a probe (§3.4); the fix, on a
  build without the probe (`testEditAHeldAlarmAndSave`, isolated copy); the rang-alarm rule, by the user's own 13:50 alarm coming back on
  when they saved it. **Has not:** the ② migration loading the user's real file *as a migration* (L-T7 covers it from the pulled JSON;
  the phone's file now holds `""` and `'闹钟3'`, so the migration has in fact run there — but nothing was read back to prove the order);
  an alarm ringing the next morning after a rang-alarm edit; the two shapes added on 12-24 (turned repeating, expired-never-rang) on the
  device — both are unit + UI tested only; **the versioned file shape (`AlarmFile`) on the device** — the build on the phone on 12-24 still
  writes bare arrays, and a typed 闹钟 surviving the round trip was not tried by hand there (unit + UI only; the user declined
  a device pass for now).
- **The toast on a refused save** (`toast.scheduleFailed`): the user says they saw none, and whether the keyboard hides it is a guess. §8.4.
- Dark mode, 12-hour, Dynamic Type on the changed rows: not captured for ②. (The accessibility audit and the Dynamic
  Type suites passed in both full runs; they assert no clipping, not the label's wording.)
- Widget / Live Activity showing the resolved label: K-L1 pins what is handed over in the metadata; the extension's
  rendering of it was not looked at on either simulator.

## 8. Open — for the user

1. ~~**③: which did you see?**~~ **Closed 2026-12-24** — (a), the editor stayed open; it was iOS refusing a re-schedule of a held alarm
   (§3.4). The 4 questions on 「新建了一个闹钟，然后去改标签也改不了」 are answered by the same probe: 4.1 the typed text *is* in the field,
   4.2 the page did not close, 4.3 no message was seen (→ 4 below), 4.4 they typed Chinese.
2. ~~**The exception to 「编辑不改写开关状态」 — confirm or veto.**~~ **Ruled 2026-12-24: 同意.**
3. ~~**Two shapes the fix does not reach — rule on each.**~~ **Ruled 2026-12-24: 都自动打开.** Both are in (S-R5, S-R6, K-R4, K-R5, U-R3); the
   cost — a user-switched-off alarm whose moment has passed is the same shape — is stated in `AGENT-GUIDE.md` §2.1 and pinned (S-R7).
4. **Open: the toast on a refused save.** `toast.scheduleFailed` is shown by `persist()` on this path and the user saw nothing. With the
   root cause fixed the path is rare, but the message must be *visible when it happens*. To check on the device with the keyboard up.
5. ~~**Open: a typed 闹钟 / 鬧鐘 / Alarm is read as "no name" (§2.2).**~~ **Ruled 2026-12-24: 「不行，闹钟也需要当做起名了」 — it is a name.** Which is
   (甲), implemented the same day as `AlarmFile` (§2.2, L2b): a version marker in `alarms.json`, the one-time migration runs only on bare-array
   files, a typed word survives the round trip (T9, L-T7; mutations L-mut1–3). Known window: one day, the user's own phone (§2.2).
6. ~~**Open: 「設為明天？」 on a label-only edit (③-a).**~~ **Ruled 2026-12-24: no change — 「这是不同的逻辑，设为明天，只在时间低于当前弹」.** The rule is
   the one the code already has (`OneTimeDateResolution.resolve`, `Mornix/Core/Scheduling/AlarmPresentation.swift:140`, unchanged since
   M9): today at that time still ahead → `.today`, no dialog; time unchanged on an edit and the saved date still ahead → `.keepExisting`, no
   dialog; only otherwise → `.needsConfirmation`. A label-only edit of an alarm whose time is still ahead does not ask. The edit the user listed was of
   the 13:50 alarm at about 01:00 — its time had passed, so the ask was by this rule. Checked against the device probe: every save in
   `/tmp/m10-user-try/probe.txt` logs `resolution=today(2026-12-24)`; not one went through `needsConfirmation`. **Nothing changed.**
7. ④ and ⑤: M10-B, not started. ⑤'s feasibility (raise the system volume to the maximum on ring) has not been checked.

## 9. Coordinator review

Written by the same hand as the change — so this section says what was checked by a
command whose output is quoted, and what is only the author reading the author.

- **Both full runs on the delivered tree, and the tree proved to be the same one.** The runs were started from
  `6679d40` + the working tree; the tree was then split into two commits. Afterwards: the four new files,
  concatenated, hash to `50be160ae77e2866…` — the value recorded before each run; the ③ diff of the six tracked
  files, `git diff 3d3f8e3 43bc334` with `index` lines removed, is byte for byte the diff saved from the working tree
  before the commit (`/tmp/m10a-3b-worktree.patch`); the ② files' modification times all precede the first run, and
  `AlarmLabel.swift`, `AlarmRecord.swift`, `AlarmEditorView.swift` are byte for byte the mutation snapshots taken from
  the tested tree, `AlarmStore.swift` so with comments stripped. **`43bc334` is the tree both runs tested.**
- **The intermediate commit stands on its own.** `3d3f8e3` (① + ②) was checked out alone (the ③ changes stashed,
  the untracked file moved aside, `git status` empty) and its unit target run: `✔ Test run with 357 tests in 32 suites
  passed after 7.138 seconds`, `** TEST SUCCEEDED **` (`/tmp/m10a-commit2-unit.log`) — 343 + 14, the number its
  message claims. **The UI target was not run on `3d3f8e3` alone**; its "119" is the declaration count. The stash was
  then popped and the working-tree fingerprints taken before it were equal after it (`bb239a51…` / `97171f57…`).
- **Numbers re-read from the bundles, not from the logs' last lines.** SE `487 / 485 / 0 / 2 / 0`, 18 Pro
  `487 / 486 / 0 / 1 / 0` (`xcresulttool get test-results summary`); the unit/UI split from the `Test run with` /
  `Executed` lines; a third count from the source declarations, 365 / 122, equal on both.
- **Two full runs were thrown away before the two that count**, and why: the first was compiling a tree that changed
  under it (the dead `defaultLabel` field was removed mid-run), the second was stopped when five comments were found
  overstating what the probe had shown (§0) — the comments were corrected and the run restarted from scratch. A
  comment-only change would not have altered the compiled code; it was redone anyway so that "tested tree = delivered
  tree" needs no argument.
- **Mutations**: six, each restored and compared with its snapshot; mut2 repeated on the final tree after the full
  runs and the tree's fingerprint confirmed unchanged afterwards.
- **Generators** in isolated copies (`git archive`): at `6679d40`, `gen-strings.py` → the committed xcstrings
  (`87a4ea0b…`, 149 keys), `gen-project.py` twice → the committed pbxproj (`71b40b2c…`), scheme `1d201425…`; on the
  working tree before the commit, `gen-project.py` twice → `161 file refs, 122 build files, 4 targets`, pbxproj
  `ccf7c406…` equal to the repository's. No `__pycache__` / `.pyc` left in either copy or in `scripts/`.
- **The project file**: `16 insertions(+)`, 0 removed, every line one of the four new files; `xcshareddata/` untouched;
  `DEVELOPMENT_TEAM` 0; `pgrep -x Xcode` → none.
- **Read line by line**: the whole diff against `main` for the 19 files before the first run, and the probe's raw
  output (`probe.txt`, `probe2.txt`, `alarms.json`) rather than the day's notes about it — which is how the three
  overstatements of §0 / §3.1 were caught: "the user's bug" (it is not the user's symptom), "never rang" (nobody
  waited for the next morning), and the refusal's condition (`NextOccurrenceCalculator.swift:24`, not `AlarmStore`).
- **The screenshot** looked at: the field empty, the placeholder `標籤` in grey, nothing clipped.

**The 12-24 tree (§1b).**

- **Both full runs on it, and the tree proved to be the same one.** Fingerprint before the SE run, after it, before the 18 Pro run, after
  it: `git diff | shasum -a 256` `98df9843c06040a8…` four times; the one untracked file (`AlarmFile.swift`) `28cb96879895b2a5…` four
  times, md5 `4b1bdd0b…`. The commits are split from `/tmp/m10b-final-worktree.patch` — the diff saved at the first reading, byte for byte
  what was tested. Nothing compiled was touched between the first reading and the last; the only file written in between is outside the
  repository (the day's notes).
- **Numbers re-read from the bundles**: SE `499 / 497 / 0 / 2 / 0`, 18 Pro `499 / 498 / 0 / 1 / 0`; the split 377 / 122 from the logs; a
  third count from the declarations, 343 → 377 and 116 → 122, equal on both.
- **A warning that is not this branch's.** One line, `M8C1ZHTests.swift:152:9`, on both devices. Read, not assumed: the file has no diff
  against `main` and was last touched by `925813c`; the same line is at `/tmp/m10a-se-full.log:1497` and `/tmp/m10a-18pro-full.log:1445`.
  The 12-23 PR text's 「警告 0」 was the filtered count; corrected in §1b and in the PR.
- **A full run thrown away, said so**: SE, 9 minutes in, stopped because the tree was about to change (§1b).
- **Mutations on this tree**: of the save refusal 3 (§3.4); of the rang-alarm rule 4 (R-mut1–3, §3.2, and the UI one of U-R3); of the file
  shape 3 (L-mut1–3, §2.2). Each restored and compared with its snapshot; `grep -c L-MUT` / `R-MUT` over the three source folders → 0
  before the runs. **The 12-23 label mutations mut1, mut2, mut3 (§4) were run again on the delivered tree** after the commits, since
  `AlarmLabel.swift` and `AlarmScheduler.swift` had changed under them — same issues, same tests killed: mut1 **12 issues** (T6, L-T5,
  L-T7), mut2 **6** (K-L1), mut3 **26** (six tests); `/tmp/m10b-final-mut{1,2,3}.log`; both files restored, `diff -q` equal, `MUT` marks
  0, `git status` clean. Thirteen mutations of the 12-24 changes in all, every one killed.
- **Generators** in the isolated copy `/tmp/m10b-gencheck` (`git archive` + the working-tree changes): `gen-project.py` twice → the
  pbxproj `d251cab0…` both times, equal to the repository's after the copy-back; the diff against `5f434a7` is 4 lines, every one naming
  `AlarmFile.swift`; `xcshareddata/` untouched; `pgrep -x Xcode` → none. No `__pycache__` / `.pyc` in the copy or in `scripts/`.
- **Read line by line**: the whole diff against `5f434a7` for the compiled files before the first run; `AlarmFile.swift` whole; the probe's
  raw lines (§3.4) and the 20 refusals counted from the file, not from the day's note. **Caught on the read**: two test names in §1b first
  written from memory and wrong on both (`…KeepsItOff`, `rangAlarmSavedAgainIsEnabledAgain`) — corrected from `git show 5f434a7:…`; a
  cross-reference in §8.6 to a section that does not exist — pointed at the source line instead.
- **The known window of §2.2 is a fact of the build on the phone, read from it**: `git show 5f434a7:Mornix/Core/Models/AlarmRecord.swift:187`
  runs `normalize` on decode, `AlarmStore.swift:234` writes `encoder.encode(alarms)` — a bare array; `git ls-tree 5f434a7` has no
  `AlarmFile.swift`.

Not done by the coordinator: a second person; VoiceOver by hand; a device for the 12-24 tree (§7) — the user declined a device pass.
