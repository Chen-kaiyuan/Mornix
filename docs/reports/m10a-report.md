# M10-A — the label follows the app's language; a rang alarm rings again (report)

Branch `feat/m10-fixes`, based on `main` @ `509fea5`. Three of the five points of the user's device feedback of
2026-12-23 are in this branch: ① the "no ads" note off the ringing page (commit `6679d40`, made before this report
was started), ② the default label in every language, ③ a rang one-time alarm that was saved but never scheduled. ④
and ⑤ are M10-B and are not touched here. Tested tree: **`43bc334`** (the three commits `6679d40` ①, `3d3f8e3` ②, `43bc334` ③, on top of `509fea5`; this report and the screenshot are committed on top and change no compiled file — §5 shows the project-file lines they add). Logs `/tmp/m10a-se-full.log`,
`/tmp/m10a-18pro-full.log`; results `/tmp/m10a-se.xcresult`, `/tmp/m10a-18pro.xcresult`. Every number in §1 is read with
`xcrun xcresulttool get test-results summary` from the bundle named next to it.

The report is written in English like the ones before it (`m9c1-report.md` on). The summary for the user is in the PR.

## 0. Two things to know first

**A process mistake, not hidden.** Commit `6679d40` (①) removed the key `ring.noAds` from the string table — 150 keys →
149 — and did not update the sentinel `LocalizationTests.swift:419` (`keys.count == 150`). **That commit was made without
running the tests**, so on `6679d40` alone `LocalizationTests` is red. The sentinel is corrected to 149 in this branch's
next commit, and the full runs below are on the corrected tree. The commit message of `6679d40` says the catalog was
"regenerated (150 -> 149)"; it should have said that the test was not run.

**③ as the user described it is not reproduced.** The user wrote 「已存在的闹钟改设置后保存不了」 — *cannot save*. What
was found on the device, while tracing that report, is different: on the path below the save **succeeds** (no error, the
editor closes, the toast says saved) and the alarm is nonetheless not scheduled. The fix in §3 is for that silent
failure. Whether it is the failure the user met is **not known** — a page that stays open is another path, and the user
is being asked which they saw (§8). The fix is worth having either way; it is not claimed to be "the user's bug".

## 1. Summary — both devices, from scratch, on the delivered tree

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
| L1 | `enum AlarmLabel`: `display(_:language:)` — `""` → the language's default, anything else → as typed; `display(_:locale:)` — same from a `Locale`, English when it is none of the app's; `normalize(_:)` — a stored default text of **any** of the three languages → `""`, anything else untouched (not trimmed); `defaultText(_:)` — `alarm.defaultLabel` from the app's table | `Mornix/Core/Models/AlarmLabel.swift` (new; `:21`, `:27`, `:43`, `:56`) | `AlarmLabelTests` (8) | full run; mut1, mut3 |
| L2 | `init(from:)`: `label = AlarmLabel.normalize(try c.decode(String.self, forKey: .label))` — the one-line migration. `CodingKeys`, the field count and `encode(to:)` are untouched; nothing is written back at load, the next save of the file for any reason writes the `""` | `Mornix/Core/Models/AlarmRecord.swift:187` | T6, T6b, T7; `AlarmLabelTests` "old file" | mut1 |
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

**What a user who typed "闹钟" on purpose gets.** `normalize` turns it into `""`, so their alarm becomes "unnamed" — shown
as 鬧鐘 on a Traditional screen, as it would have been had they left the field alone. The alternative — leaving a stored
闹钟 alone — would keep every one of the user's existing alarms frozen in Simplified, which is the bug reported. This is
the one ambiguity the chosen migration (A) cannot resolve; it is stated in `AlarmLabel.swift:40-42` and in
`otherLabelsDecodeAsWritten` for everything that is *not* exactly the word (`闹钟 `, `alarm`, `ALARM` stay the user's).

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
rang alarm (`[1 same-id, tomorrow] OK → state=scheduled`). So the system was never the problem; the app never asked.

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
| R1 | `enabled: Self.enabledAfterSave(existing: existing, draft: draft)` | `Mornix/Core/Persistence/AlarmStore.swift:194` | S-R1…S-R5, K-R1, K-R2, K-R3, U-R1, U-R2, U-R3 | mut5, mut6 |
| R2 | `static func enabledAfterSave(existing:draft:) -> Bool`: no existing → `true`; **existing off, `rangAt != nil`, draft `.once` → `true`**; otherwise `existing.enabled` | `AlarmStore.swift:201-205` | same | mut5, mut6 |
| R3 | doc comment on `save` stating the exception and why | `AlarmStore.swift:171-183` | — | — |
| R4 | `AGENT-GUIDE.md` §2.1: the exception written as **唯一的例外（M10-A，待用户最终确认）**, with the two open points | `AGENT-GUIDE.md:53` | — | — |
| seeds | `-mxSeed rangToday`: one alarm, 08:00 today, rang 08:00, off, label `""` | `Mornix/App/MornixApp.swift:469`, `:583`, `:595` | U-R1 | — |

Why the shape is unambiguous: a one-time alarm with `rangAt != nil` **cannot** be switched on by the user — the switch
refuses (`NextOccurrenceCalculator.swift:24` → `AlarmStore.swift:121`), and a refusal writes nothing — so no sequence of
the user's actions leads from it to `enabled == false` other than its already being so. And nothing else sets `rangAt`
on a one-time alarm but the ring (`AlarmRuntimeState.apply:104-105`, which sets `rangAt` and clears `enabled` together).
So `!enabled && rangAt != nil && repeat == .once` means one thing: rang, switched off by the ring. `rangAt` is cleared by
every save, so after the save the alarm is an ordinary scheduled one-time alarm and nothing blocks its switch from then
on. `enabledAfterSave` does not look at `targetDate`, so the same holds whether the date has passed (U-R1 — the shape on
the user's phone, and the only one the ring produces: a rang alarm's confirmed date is the day it rang or earlier) or is
still ahead (U-R2 — a shape the `blocked` seed builds by hand, `MornixApp.swift:561-563`, to show that `.rang` outranks
`.expired`; not one a user's alarm reaches by itself).

### 3.3 The new tests (③: 8 unit, 3 UI)

| | File:line | What it asserts |
|---|---|---|
| S-R1 | `MornixTests/AlarmStoreTests.swift:74` | rang + off, saved again for tomorrow → `enabled == true`, `rangAt == nil`, date = tomorrow, in the store too |
| S-R2 | `:92` | saved for a time still ahead today → on, and it is `nextAlarm` |
| S-R3 | `:106` | **user**-switched-off one-time alarm (never rang, `rangAt == nil`) stays off through an edit |
| S-R4 | `:119` | switched-off *repeating* alarm stays off (unchanged behaviour) |
| S-R5 | `:131` | rang + off, **turned into a repeating alarm** → switch kept (off) — *out of this fix's scope, pinned; see §8* — but nothing blocks switching it on by hand afterwards |
| K-R1 | `MornixTests/AlarmSchedulerTests.swift:123` | rang + off saved for tomorrow → the system's `schedule` **is** called (`fake.methods == ["schedule"]`) |
| K-R2 | `:145` | user-switched-off one-time alarm saved → the system is not touched |
| K-R3 | `:163` | rang + off saved and the system **refuses** → the rang record is restored (`== rang`), `lastFailure == .failed`, throws |
| U-R1 | `MornixUITests/RangAlarmEditUITests.swift:102` | `-mxSeed rangToday`, zh-Hant: 08:00 row off → editor → Save → 「設為明天？」 → 設為明天 → switch **on**; row reads `08:00、鬧鐘、只一次 · 明天 · 預設`, no 「已響」 |
| U-R2 | `:139` | `blocked` seed's 06:30 row (rang, off, confirmed date still ahead): Save with no dialog → switch **on** |
| U-R3 | `:172` | `blocked` seed's 08:45 row (expired, **never rang**, off): 「設為明天？」 confirmed → switch **stays off** — the edge, pinned (§8) |

`RangAlarmEditUITests` launches with `-mxNow 2026-12-19T02:00:00Z` (10:00 local) on the isolated system
(`IsolatedAlarmScheduling`, permission granted), so a save reaches the fake `schedule` and no system prompt comes up.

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

- **On a device.** Nothing of this branch has run on the iPhone. The ② migration of the user's own file is covered by
  L-T7 from the pulled JSON, not by loading the file on the phone; ③ by the isolated scheduler in the UI tests and the
  fake in the unit tests, not by an alarm ringing the next morning.
- **The user's ③ as described** (「保存不了」 — a page that stays open) is not reproduced; see §0 and §8.
- Dark mode, 12-hour, Dynamic Type on the changed rows: not captured for ②. (The accessibility audit and the Dynamic
  Type suites passed in both full runs; they assert no clipping, not the label's wording.)
- Widget / Live Activity showing the resolved label: K-L1 pins what is handed over in the metadata; the extension's
  rendering of it was not looked at on either simulator.

## 8. Open — for the user

1. **③: which did you see?** (a) The editor **stayed open** after Save — "cannot save" as written; or (b) it closed with
   「已保存」 and the alarm did not ring the next day. This branch fixes (b), which is what the probe found on the phone.
   (a) is a different path and needs its own look. Also still open from before: the 4 questions on 「新建了一个闹钟，然后去改标签也改不了」.
2. **The exception to 「编辑不改写开关状态」 (§3.2) — confirm or veto.** It is a rule in `AGENT-GUIDE.md` §2.1, changed here
   and marked 待用户最终确认.
3. **Two shapes the fix does not reach — rule on each.** (a) A rang alarm **turned into a repeating one** and saved: the
   switch stays off (S-R5). It can be switched on by hand — nothing blocks it — but the toast says saved and nothing
   says the alarm is off. (b) An alarm that **expired without ringing** and is off, then 「設為明天」 is confirmed: the
   switch stays off (U-R3). This shape is ambiguous — it looks exactly like a future alarm the user switched off by
   hand — which is why it was not folded into the fix.
4. ④ and ⑤: M10-B, not started. ⑤'s feasibility (raise the system volume to the maximum on ring) has not been checked.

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

Not done by the coordinator: a second person; VoiceOver by hand; a device (§7).
