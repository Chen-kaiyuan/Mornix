# M9-A — two device-reported bugs (report)

Branch `feat/m9-a-bugfix`, based on `main` @ `c395c6b`. Executor `m9-a-bugfix`. Tested commit **`e03ae3a`** (the source
tree; this report is committed on top of it and changes no compiled file).
Logs `/tmp/m9a-*.log`, results `/tmp/m9a-*.xcresult`. Simulator: **SE only** (`2605EAC5-D586-46F7-B730-F7172AA397E5`);
the 18 Pro was not touched. Every number below is read with `xcrun xcresulttool get test-results summary` from the bundle
named next to it.

**Nothing in this report was verified on a device.** Both bugs were reproduced only through the fakes' new refusal; the device
trace is the coordinator's. §8 lists what the simulator cannot verify and §9 the two device acceptance items that follow.

## 1. Summary — SE full run, round 3 (the delivered tree)

`pgrep -x xcodebuild` empty before the run; fresh DerivedData (`rm -rf /tmp/m9a-dd3 && mkdir /tmp/m9a-dd3 && ls -la` → `total 0`);
22:12:00 → 22:47:48 (35m48s), `exit=0`. `/tmp/m9a-se3.log`, `/tmp/m9a-se3.xcresult`. The tree it ran, by md5 of the three edited
files at start: `AlarmScheduler.swift` `6aae0f5592f981beac9364ff8751afb4`, `AlarmSchedulerDeleteTests.swift`
`c4f86a057d485a242195aedfd448f89e`, `LiveAlarmKitUITests.swift` `b9c07528765a2b6f6d32ff218e809321` — the same as `git show
e03ae3a:<file> | md5` gives for each, i.e. the tested commit is the tested tree. (A first attempt at this round was stopped 51 s in, before any test had run, because a doc-comment edit to
`LiveAlarmKitUITests.swift` landed 2 s after that target had been compiled; the run above is the restart.)

```
$ xcrun xcresulttool get test-results summary --path /tmp/m9a-se3.xcresult
totalTestCount: 418   passedTests: 416   failedTests: 0   expectedFailures: 2   result: Passed
```

| | Baseline (M8) | Round 3 | Δ | Where the Δ comes from |
|---|---|---|---|---|
| Unit — Swift Testing (`MornixTests`) | 309 | **320** | **+11** | `MornixTests/AlarmSchedulerDeleteTests.swift` (11 tests, new file) |
| UI — XCTest (`MornixUITests`) | 91 | **98** | **+7** | `MornixUITests/PermissionDialogUITests.swift` (6, new file); `MornixUITests/LiveAlarmKitUITests.swift` (1, new file) |
| Passed | — | **416** | | |
| Failed | — | **0** | | |
| Expected failures | 1 | **2** | +1 | +1 = `LiveAlarmKitUITests` (§6) |
| **Total** | **400** | **418** | **+18** | |

- Unit: `✔ Test run with 320 tests in 27 suites passed after 6.021 seconds.` (`/tmp/m9a-se3.log`)
- UI: `Executed 98 tests, with 0 failures (0 unexpected) in 2096.268 (2096.441) seconds`
- Warnings — **corrected at review (§13)**. The executor's pattern `grep -E "file:line: warning:|macro expansion .* warning:"` cannot match a
  real xcodebuild line (`…/File.swift:69:27: warning: …` has no literal `file:line:`), so it always printed 0. The real count in `/tmp/m9a-se3.log`
  with `grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:"`: **3 lines — 2 new in this PR**
  (`LiveAlarmKitUITests.swift:69:27` and `:69:9`, `ActorIsolatedCall`; fixed after round 3, see §13) **and 1 pre-existing on `main`**
  (`M8C1ZHTests.swift:152:9`, `openLanguageMenu` result unused, from PR #12 — not this PR's, left alone).
- Restarts: `grep -c "Restarting after unexpected exit" /tmp/m9a-se3.log` → **0**
- `expectedFailures: 2`, read one by one from the bundle's test tree (`xcresulttool get test-results tests`):
  - `DynamicTypeUITests` / `testLongCityNameWrapsInsteadOfTruncating()` — M7's existing gate (`DynamicTypeUITests.swift:619`), the
    baseline's 1.
  - `LiveAlarmKitUITests` / `testGrantScheduleEditAndDeleteThroughRealAlarmKit()` — gated on the simulator; §6.
- Note on the log: xcodebuild prints `Test Case … passed` for an expected failure too (that is why the per-class count below
  shows `LiveAlarmKitUITests 1`). **The bundle is the authority**: 416 `Passed`, those two `Expected Failure`.

UI by class (`Test Case … passed` in the log): Accessibility 24, AdBanner 3, AlarmFlow 8, BlockedToggle 4, DynamicType 17,
LiveAlarmKit 1 (expected failure), M8C1ZH 5, MornixUITests 2, Orientation 4, PermissionDialog 6, RingButtonGeometry 3, Share 5,
Stopwatch 5, VoiceOverFocus 4, WorldClock 7 = 98.
- `ShareUITests` 5/5; the known flake `testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed` passed this run (9.767 s),
  no rerun needed.

### Rounds 1 and 2, for the record

**Round 1** — before the three rulings: tested tree `6bb788c` + the uncommitted gate (committed as `254ef35`), fresh DerivedData
`/tmp/m9a-dd`, 36m25s. `/tmp/m9a-se.log`, `/tmp/m9a-se.xcresult`: **414 / 409 passed / 3 failed / 2 expected failures, Failed**. The
three failures were the open items:

| Test | Where | Closed by |
|---|---|---|
| `deleting a ringing alarm goes stop → cancel → local delete, in that order` | `AlarmSchedulerTests.swift:268` | ruling 1 — the fakes' `stop` keeps the id |
| `deleting a ringing alarm the system holds goes stop → cancel → local delete` | `AlarmSchedulerDeleteTests.swift:79` | ruling 1 |
| `an unreadable system list still cancels, and a throwing cancel still keeps the record` | round-1 file | ruling 3 — the unreadable list cancels (§2.1) |

**Round 2** — commit `3f1dea5` (the executor's own shape of `delete`: it re-read the list on *every* path), fresh DerivedData
`/tmp/m9a-dd2`, 35m54s. `/tmp/m9a-se2.log`, `/tmp/m9a-se2.xcresult`: **417 / 415 passed / 0 failed / 2 expected failures, Passed**
(unit 319, UI 98). Superseded: round 3 replaces it with the coordinator's final shape (§2.1) and one more test (§3, test 6). `3f1dea5`
was never pushed.

## 2. What was fixed

### 2.1 Bug 1 — an added alarm could not be deleted

Root cause (coordinator's device trace, brief §1): `AlarmScheduler.delete(id:)` called `system.cancel(id:)` unconditionally; the
real `AlarmManager` throws (`com.apple.AlarmKit.Alarm Code=0`) for an id it does not hold, and a one-shot alarm that has run is
removed by the system itself — so the delete never got past its first step.

`Mornix/Core/Scheduling/AlarmScheduler.swift`:

| Location | Change |
|---|---|
| `delete(id:)` `:227-247` | `list = try? system.alarms()` (`:228`), `systemAlarm = list?.first {…}` (`:229`); `stop` only when `systemAlarm?.state == .alerting` (`:231-232`); **only then is the list read again** — `afterStop = try? system.alarms()` (`:234`); on that path `cancel` when `afterStop` holds the id, **or when `afterStop` is `nil`** (`:235`, `!= false`); on every other path `cancel` when the system holds the id, **or when `list` is `nil`** (`:236`); a list that was read and does not hold the id → no `cancel` (`:240`); then the local record is deleted (`:246`) |
| `setEnabled(_:id:)` off-branch `:193-210` | `list = try? system.alarms()` (`:199`); `cancel` when `list` holds the id **or `list == nil`** (`:200`) |
| `syncOnLaunch` `:342-348` | Untouched — it already iterates the system list |

This is the coordinator's final shape (rulings 1 and 3 together), not the executor's round-2 shape. The round-2 `delete` re-read
the list on *every* path, which had a flaw of its own: when the read before the stop found the system did **not** hold the id and
the re-read then failed, it cancelled an id the system did not have — Bug 1's own throw, on the unreadable-list path. The final
shape reads the list once, and again only after a `stop`.

Two decisions are the coordinator's rulings, both recorded in the code:

- **Re-read after `stop`** (ruling 1). Whether the system still holds an alerting alarm *after* `stop(id:)` has not been verified on
  a device (the SDK interface carries no doc comment on it). Rather than assume either way, `delete` reads the list again after
  the stop: if the system still holds the id the cancel runs; if it dropped it, the cancel is skipped (the real system would throw on
  it); if that read fails, the cancel is tried. Right in all three cases, whichever the device turns out to be. The snapshot from
  before the stop says nothing about what the system holds now.
- **An unreadable list cancels** (ruling 3). `alarms()` throwing gives `nil`, which is not evidence the alarm is gone: the cancel
  is tried, and its failure is what the caller sees. This holds for **both** reads in `delete` — the one before the stop (`list`,
  `:236`) and the one after it (`afterStop`, `:235`) — and for the read in `setEnabled` (`:200`). The brief's code snippet collapsed
  "could not read" and "not in the list" into the same `nil` and skipped the cancel — leaving a system alarm with no local record,
  one the user cannot see or delete and that still rings (Bug 1's mirror image). The brief's text asked for the conservative
  reading; the text is what was implemented (§10).

Test: `MornixTests/AlarmSchedulerDeleteTests.swift` (new, 11 tests, §3), `MornixTests/AlarmSchedulerTests.swift` (3 adjusted, §5).

### 2.2 Bug 2 — "Save" did nothing after changing the label

Root cause (brief §1): with the permission not `.authorized`, `scheduler.save` throws `.permissionDenied`; the editor rolled the
edit back and showed a 2-second toast that did not say the fix was in Settings.

`Mornix/Features/AlarmEditor/AlarmEditorView.swift`:

| Location | Change |
|---|---|
| `:20` | `@Environment(AlarmAuthorization.self) private var authorization` (injected at the root, `MornixApp.swift:178`, as `SettingsView.swift:11` reads it) |
| `:43` | `Confirm.permissionDenied` |
| `persist` `:497-` | when the failure's key is `permissionDenied`: `confirm = .permissionDenied` (`:509`), **no toast**, editor stays open |
| `resolveConfirm` `:454-` | `.permissionDenied` (`:467`) + confirmed → `authorization.openSystemSettings()` (`:471`); **the editor is not dismissed** |
| `confirmTitle` / `confirmCancelKey` / `confirmConfirmKey` / `confirmMessage` | `permission.dialog.title` (`:423`) / `confirm.cancel` (reused) / `permission.dialog.go` (`:439`) / `permission.dialog.message`, `style: .affirmative` |

Strings — `scripts/gen-strings.py:138-140` (next to `settings.permission.*`), generated with `python3 scripts/gen-strings.py`
(143 keys × 3 languages):

| key | en | zh-Hans | zh-Hant |
|---|---|---|---|
| `permission.dialog.title` | Alarm permission is off | 闹钟权限未开启 | 鬧鐘權限未開啟 |
| `permission.dialog.message` | Mornix needs permission to ring alarms. Allow it in Settings, then come back and tap Save. | 简醒需要闹钟权限才能响铃。请到系统设置里允许，回来再点「保存」。 | 簡醒需要鬧鐘權限才能響鬧。請到系統設定裡允許，回來再點「儲存」。 |
| `permission.dialog.go` | Open Settings | 去设置 | 前往設定 |

Test: `MornixUITests/PermissionDialogUITests.swift` (new, 6 tests, §4).

### 2.3 A2 — the fakes refuse an id they do not hold, as the real system does

- `Mornix/Core/Scheduling/IsolatedAlarmScheduling.swift:44` — `enum IsolatedAlarmError: Error { case unknownAlarm(UUID) }`.
  `cancel` / `stop` / `pause` / `resume` / `countdown` call `requireKnown` (`:137`) and throw it for an id not in `alarmsList`.
- `MornixTests/FakeAlarmScheduler.swift` — the same five methods (`requireKnown` at `:103`). The scripted `fail(...)` still wins when
  both apply, so a test can choose *which* error a known id throws.
- **`stop` keeps the alarm, as `.scheduled`** (ruling 1): `IsolatedAlarmScheduling.stop` (`:97-100`) replaces the alerting alarm
  with a `.scheduled` one; `cancel` is what removes it. `FakeAlarmScheduler.stopRemovesFromSystem` (`:51`) switches `stop` to the
  other reading — the system drops the alarm — so the scheduler is covered for both.

## 3. `AlarmSchedulerDeleteTests` — the 11 new unit tests

| # | Test (`MornixTests/AlarmSchedulerDeleteTests.swift`) | Pins |
|---|---|---|
| 1 | `deleting an alarm the system does not hold succeeds without calling cancel` (`:47`) | the Bug 1 case: local record deleted, `cancel` never called, no `stop` |
| 2 | `deleting an alarm the system holds scheduled goes cancel → local delete, once` (`:63`) | `cancel` exactly once, no `stop` |
| 3 | `deleting a ringing alarm the system holds goes stop → cancel → local delete` (`:79`) | reading (a): the system still holds it after `stop` → `stop, cancel` in order (AGENT-GUIDE V5-7) |
| 4 | `deleting a ringing alarm the system drops on stop succeeds without calling cancel` (`:99`) | reading (b): `stopRemovesFromSystem = true` → `stop` only, delete succeeds |
| 5 | `when the re-read after stop fails the cancel is still attempted` (`:118`) | read 2 fails → conservative `cancel`; the system holds it → `stop, cancel`, record deleted (ruling 1, use case ②) |
| 6 | `when the re-read after stop fails and the cancel throws, the local record stays` (`:139`) | read 2 fails, the system dropped the alarm → the conservative `cancel` is attempted **and** throws `unknownAlarm` → `.failed`, **record kept** (ruling 1, use case ②, second half) |
| 7 | `a cancel that throws keeps the local record and throws failed (unchanged behaviour)` (`:160`) | existing behaviour unchanged |
| 8 | `switching off an alarm the system does not hold succeeds without calling cancel` (`:178`) | `setEnabled(false)` without a system alarm |
| 9 | `switching off an alarm the system holds calls cancel` (`:192`) | `setEnabled(false)` with one |
| 10 | `an unreadable system list still cancels, and a throwing cancel still keeps the record` (`:210`) | read fails → `cancel` tried; it throws (unknown id) → `.failed`, record kept |
| 11 | `switching off with an unreadable system list still cancels` (`:228`) | the same for `setEnabled(false)` (ruling 3) |

`UnreadableListScheduler` (`:249`) forwards to a `FakeAlarmScheduler` and fails the `alarms()` reads named in `failsReads`
(1-based call counts), so one test can fail exactly the re-read after `stop`.

## 4. `PermissionDialogUITests` — what each test saw

Launched with `-mxTab alarms -mxSeed three -mxPermission denied -mxEditor edit` (isolated system, permission denied).

| Test | Saw |
|---|---|
| `testSaveWithPermissionDeniedShowsDialogInsteadOfToast` | after Save: `mx.confirm.ok` label **Open Settings**, `mx.confirm.title` label **Alarm permission is off**, `mx.confirm.cancel` label **Cancel**; `mx.toast` **does not exist** (read at once — a toast dismisses itself after 2.5 s) |
| `testPermissionDialogCancelKeepsTheEditorOpen` | after Cancel: `mx.editor.save` exists, `mx.confirm.ok` gone, `mx.editor.label` value **Gym** |
| `testPermissionDialogConfirmKeepsTheEditorOpen` | after Open Settings: `app.activate()`; `mx.editor.save` exists, `mx.confirm.ok` gone, label **Gym**, `app.state == .runningForeground` |
| `testPermissionDialogComesUpAgainOnTheNextSave` | Cancel → Save again → `mx.confirm.ok` exists, title **Alarm permission is off** |
| `testPermissionDialogButtonsAreEquallyWideAndTwelvePointsApart` | en / zh / zh-Hant: widths equal (±1), gap 12 (±1), same `minY`, height 44 (±1), each ≥ 44 wide |
| `testSaveWithPermissionGrantedClosesTheEditorWithoutDialog` | control, `-mxPermission authorized`: `mx.alarm.row` exists, `mx.editor.save` gone, no `mx.confirm.ok`, `mx.alarm.label` **Gym** |

## 5. Existing tests changed because of A2

| Test | Where | Verdict | Change |
|---|---|---|---|
| `disableCancels` | `AlarmSchedulerTests.swift:214` | depended on the old fake: asserted `methods == ["cancel"]`, and the list is now read first | filter out `alarms`, still assert exactly one `cancel` |
| `cancelFailureRollsBack` | `AlarmSchedulerTests.swift:229` | depended on the old fake: expected `cancel` for an alarm the fake did not hold | put the alarm into `alarmsList` (system holds it → cancel is called → its failure rolls back) |
| `every key is in all three languages and the format placeholders agree` | `LocalizationTests.swift:418` | pins the key count at 140; A3 adds 3 keys | 140 → 143, source noted |
| `deleting a ringing alarm goes stop → cancel → local delete, in that order` | `AlarmSchedulerTests.swift:268` | was failing under the old fakes' `stop` (removed the id, so `cancel` tripped `unknownAlarm`); the test itself was right | **unchanged** — passes once `stop` keeps the id (ruling 1) |

No other existing test changed behaviour, and **no product path was found that cancels an id the system does not hold** other than
the two A1 fixed: `syncOnLaunch` iterates the system list; `cancelOrphan` is only called by `AlarmUpdateListener.handle` with ids
taken from a system snapshot. A2 broke no UI path: every class that toggles, deletes, or rings on the isolated system passed (§1).

## 6. The live-AlarmKit UI test — cannot pass on the simulator

`MornixUITests/LiveAlarmKitUITests.swift` runs the live stack (no `-mxSeed`, no `-mxPermission`) and follows the brief's flow
(+ → Save → answer the prompt → row → relabel `Gym` → Save → delete → `mx.alarms.emptyCard`). Without a gate it **fails on the SE** at
`mx.alarm.row did not appear` (`/tmp/m9a-dev-ui.log`):

```
2026-12-21 20:21:20.088  (tap on Save)
2026-12-21 20:21:21.497 E  Mornix[44841:a1b233] [com.mornix.app:scheduler] schedule refused: alarm permission is not granted
```

No SpringBoard alert. Had one been waiting for a tap, `requestAuthorization()` would have stayed suspended instead of returning
1.4 s later. What rules out the other explanations:
- Not a polluted TCC: `sqlite3 …/2605EAC5…/data/Library/TCC/TCC.db "select … from access where client like '%mornix%'"` → no rows.
- Not grantable by hand: `xcrun simctl privacy` lists calendar / contacts / location / photos / microphone / motion / reminders /
  siri — **no AlarmKit service**.
- A normal return, not a throw: pid 44841 has no `com.mornix.app:auth` `requestAuthorization failed` line.
- Already on record: `docs/reports/m2-report.md:58-63` ("`requestAuthorization()` 不弹权限弹窗，直接返回 `denied`" … "真实系统里从未出现过任何一个
  Mornix 闹钟"); M2 noted the "denied at once" step had not been re-taken. It was re-taken here.

The brief asked for this test to run on the simulator; that was the brief's error (§10), not the implementation's. Per ruling 2 the
test stays, gated exactly as the coordinator specified:

```swift
func testGrantScheduleEditAndDeleteThroughRealAlarmKit() {
    #if targetEnvironment(simulator)
    XCTExpectFailure("模拟器 AlarmKit requestAuthorization 不弹窗、直接返回 denied；仅真机可验证（m2-report.md:58-63）") {
        runLiveDeleteRoundTrip()
    }
    #else
    runLiveDeleteRoundTrip()
    #endif
}
```

On a device the gate is off and the test must pass outright; should it ever pass on the simulator, Xcode reports "expected failure
but none recorded" and the gate is to be removed — the mechanism `DynamicTypeUITests.swift:619` already uses. In round 3 the
bundle records it as `Expected Failure`, not `Passed` (`/tmp/m9a-se3.xcresult`): the bundle's test tree lists
`LiveAlarmKitUITests / testGrantScheduleEditAndDeleteThroughRealAlarmKit()` with result `Expected Failure`, one of 2 such nodes
against 416 `Passed`.

The doc comment (`LiveAlarmKitUITests.swift:36-38`) says so **next to** that sentence, per ruling 2: "on a device the gate is off
and it must pass outright — **unverified**: that branch has never been run", and a section of its own (`:43-51`, "The device path
is not verified").

**What it actually saw on the SE, step by step**: `mx.alarms.add` exists → `mx.alarms.emptyCard` exists → `mx.editor.save` exists
and tapped → **no alert** (`answerPermissionAlert()` returned `nil` after trying Allow / OK / 允许 / 允許 / Allow Once, 2 s each) →
`mx.alarm.row` never appeared → the editor still open with the refused save. Nothing past the grant was reached, so there is no
element tree to quote for schedule / edit / delete: **those steps were not observed.**

**The `#else` (device) branch has never been run.** No device was attached to this task. It expects the system alert on SpringBoard
and answers its button by title; whether those titles are the right ones, and whether the round trip completes on a device, is
**unverified** — device acceptance item 16 (§9).

## 7. Mutation evidence

Redone on the delivered `delete` (the coordinator's final shape, §2.1). Each mutant: `AlarmScheduler.swift` edited by hand,
`-only-testing:MornixTests/AlarmSchedulerDeleteTests` and `-only-testing:MornixTests/AlarmSchedulerTests` on the SE
(`-derivedDataPath /tmp/m9a-dev-dd` — 42 tests, 11 + 31), then restored from a copy. The base for every mutant is the delivered
file, md5 `6aae0f5592f981beac9364ff8751afb4` — identical after each restore (`md5` equal, `cmp` byte-identical, `grep -c MUTANT` → 0,
checked after every one). The counts are from each bundle's `xcresulttool get test-results summary`.

| Mutant | The change (all in `AlarmScheduler.swift`) | Failed (test:line) | Bundle | Caught by |
|---|---|---|---|---|
| **M1** | `delete`: `cancel` unconditional — the original Bug 1 code | 2 of 42: `…does not hold succeeds without calling cancel` **`:47:6`**; `…the system drops on stop…` **`:99:6`** | `/tmp/m9a-M1.xcresult` → 40 / 2 | tests 1 (the brief's use case 1) and 4 |
| **M2** | drop the `nil` clause in both places — `if list?.contains(…) == true` in `setEnabled`, `if afterStop?.contains(…) == true` after the stop (the brief's snippet) | 3 of 42: `switching off with an unreadable system list still cancels` **`:239:9`**, `:241:9`; `when the re-read after stop fails and the cancel throws…` **`:152:15`**, `:155:9`, `:156:9`, `:157:9`; `when the re-read after stop fails the cancel is still attempted` **`:130:9`**, `:132:9` | `/tmp/m9a-M2.xcresult` → 39 / 3 | tests 11, 6, 5 — the "unreadable" paths after the stop and in `setEnabled` |
| **M3** | reuse the snapshot from before the stop — `let afterStop = list` (i.e. cancel unconditionally after a stop) | 1 of 42: `…the system drops on stop…` **`:99:6`** | `/tmp/m9a-M3.xcresult` → 41 / 1 | test 4, reading (b) — "the system does not hold it after stop" |
| **M4** | `afterStop?.contains(…) != false` → `== true` (no cancel when that read fails) | 2 of 42: `…the cancel is still attempted` **`:130:9`**, `:132:9`; `…and the cancel throws, the local record stays` **`:152:15`**, `:155:9`, `:156:9`, `:157:9` | `/tmp/m9a-M4.xcresult` → 40 / 2 | tests 5 and 6 — "the read after stop fails" |
| **M5** | `setEnabled`: drop `list == nil ||` | 1 of 42: `switching off with an unreadable system list still cancels` **`:239:9`**, `:241:9` | `/tmp/m9a-M5.xcresult` → 41 / 1 | test 11 |
| **M6** *(added by the executor)* | `delete`: drop `|| list == nil` from the non-alerting branch (`else if systemAlarm != nil`) — the read **before** the stop fails | 1 of 42: `an unreadable system list still cancels…` **`:218:15`**, `:221:9`, `:222:9` | `/tmp/m9a-M6.xcresult` → 41 / 1 | test 10 |

Key lines, verbatim from the logs:
```
# M1  (/tmp/m9a-M1.log)
✘ Test "deleting a ringing alarm the system drops on stop succeeds without calling cancel" recorded an issue at AlarmSchedulerDeleteTests.swift:99:6: Caught error: .failed
✘ Test "deleting an alarm the system does not hold succeeds without calling cancel" recorded an issue at AlarmSchedulerDeleteTests.swift:47:6: Caught error: .failed
# M2  (/tmp/m9a-M2.log)
✘ Test "switching off with an unreadable system list still cancels" recorded an issue at AlarmSchedulerDeleteTests.swift:239:9: Expectation failed: systemCalls(base) == ["cancel"]
✘ Test "switching off with an unreadable system list still cancels" recorded an issue at AlarmSchedulerDeleteTests.swift:241:9: Expectation failed: base.alarmsList.isEmpty
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:152:15: Expectation failed: an error was expected but none was thrown
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:155:9: Expectation failed: systemCalls(base) == ["stop", "cancel"]
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:156:9: Expectation failed: store.alarm(id: id) != nil
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:157:9: Expectation failed: scheduler.lastFailure == .failed
✘ Test "when the re-read after stop fails the cancel is still attempted" recorded an issue at AlarmSchedulerDeleteTests.swift:130:9: Expectation failed: systemCalls(base) == ["stop", "cancel"]
✘ Test "when the re-read after stop fails the cancel is still attempted" recorded an issue at AlarmSchedulerDeleteTests.swift:132:9: Expectation failed: base.alarmsList.isEmpty
# M3  (/tmp/m9a-M3.log)
✘ Test "deleting a ringing alarm the system drops on stop succeeds without calling cancel" recorded an issue at AlarmSchedulerDeleteTests.swift:99:6: Caught error: .failed
# M4  (/tmp/m9a-M4.log)
✘ Test "when the re-read after stop fails the cancel is still attempted" recorded an issue at AlarmSchedulerDeleteTests.swift:130:9: Expectation failed: systemCalls(base) == ["stop", "cancel"]
✘ Test "when the re-read after stop fails the cancel is still attempted" recorded an issue at AlarmSchedulerDeleteTests.swift:132:9: Expectation failed: base.alarmsList.isEmpty
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:152:15: Expectation failed: an error was expected but none was thrown
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:155:9: Expectation failed: systemCalls(base) == ["stop", "cancel"]
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:156:9: Expectation failed: store.alarm(id: id) != nil
✘ Test "when the re-read after stop fails and the cancel throws, the local record stays" recorded an issue at AlarmSchedulerDeleteTests.swift:157:9: Expectation failed: scheduler.lastFailure == .failed
# M5  (/tmp/m9a-M5.log)
✘ Test "switching off with an unreadable system list still cancels" recorded an issue at AlarmSchedulerDeleteTests.swift:239:9: Expectation failed: systemCalls(base) == ["cancel"]
✘ Test "switching off with an unreadable system list still cancels" recorded an issue at AlarmSchedulerDeleteTests.swift:241:9: Expectation failed: base.alarmsList.isEmpty
# M6  (/tmp/m9a-M6.log)
✘ Test "an unreadable system list still cancels, and a throwing cancel still keeps the record" recorded an issue at AlarmSchedulerDeleteTests.swift:218:15: Expectation failed: an error was expected but none was thrown
✘ Test "an unreadable system list still cancels, and a throwing cancel still keeps the record" recorded an issue at AlarmSchedulerDeleteTests.swift:221:9: Expectation failed: base.methods.contains("cancel")
✘ Test "an unreadable system list still cancels, and a throwing cancel still keeps the record" recorded an issue at AlarmSchedulerDeleteTests.swift:222:9: Expectation failed: store.alarm(id: id) != nil
```

So each decision in `delete` and in `setEnabled` has a test that fails without it:

| Decision | Mutant that removes it |
|---|---|
| no `cancel` for an alarm the system does not hold (Bug 1) | M1 |
| the list is read **again after** `stop` — reading (b), the system dropped it | M3 |
| a failed read after `stop` still cancels | M4 |
| a failed read before `stop` still cancels | M6 |
| a failed read in `setEnabled` still cancels | M5 |

**Why M6 is not in the coordinator's list.** M2 as specified (drop the `nil` clause "in both places") was written against the round-2
shape, where `delete` had two clauses of its own. In the final shape "unreadable → conservative" lives in **three** places: `afterStop
… != false` (`:235`), `|| list == nil` (`:236`), and `|| list == nil` in `setEnabled` (`:200`). M2 as the coordinator defined it
(the `afterStop` line and `setEnabled`) failed tests 5, 6 and 11 — but **not** test 10, the read that fails *before* the stop. Ruling 3
says both reads in `delete` must be conservative, so M6 was run for the third clause; test 10 fails under it and under no other
mutant. Listed separately so the coordinator's M1–M5 keep their meaning.

**Reading (a) after `stop` — the system still holds it — has no mutant of its own in this round.** Test 3 (`deleteAlerting`, `:79`)
pins `stop, cancel` for it, and it is the default of both fakes; but no single-line mutant of the delivered code makes *only* that
path wrong, so the row is absent above rather than filled with a coarse one. The round-2 mutant for it (M3c) was run on a different
`delete` and is not carried over.

**Honest notes.**
- *Round 1.* The mutation check was M1 alone, and the test for an unreadable list *passed* under it: an unconditional cancel is also
  what the conservative reading does, so M1 could not tell the two apart. That is why the brief-snippet bug (ruling 3) was caught by
  the full run, not by the mutation check.
- *Round 2.* The four mutants (M1, M2, M3a, M3c) were run on the round-2 `delete`, which is not the delivered one; they are superseded
  by the table above and their bundles (`/tmp/m9a-m1…m3c.xcresult`, lower-case) are kept only for the record.

## 8. What the simulator cannot verify

**项目至今没有任何 Mornix 闹钟在模拟器的真 AlarmKit 里调度成功过。** The simulator's AlarmKit returns `denied` from
`requestAuthorization()` without showing a prompt (§6), so nothing can be scheduled against the real manager there. Consequences:

| Item | Status on the simulator | Why |
|---|---|---|
| Grant → schedule → edit → delete against the real `AlarmManager` | **not observed** — stops at the grant | no prompt, no grant (§6) |
| Bug 1 itself — the real `AlarmKit.Alarm Code=0` on `cancel` of an unheld id | **reproduced only through the fakes** (`IsolatedAlarmError.unknownAlarm`, built to the coordinator's device trace) | the real throw needs the permission |
| Bug 2 itself — the real `.permissionDenied` on Save | **reproduced only on the isolated system** with `-mxPermission denied` (`PermissionDialogUITests`) | the live stack does refuse on the simulator, but with a 2-second prompt-less denial, not the device's state |
| Whether the system still holds an alerting alarm after `stop(id:)` | **unknown** | needs a real alerting alarm; M2 report §2.1 already records that the simulator cannot trigger one. `delete` is written to be right either way and covered for both (§7: M3 for reading (b); test 3 for reading (a)) |
| The device branch (`#else`) of `LiveAlarmKitUITests` | **never run** | no device attached |

## 9. Device acceptance items (to append to M8 stage B, as items 16 and 17)

**16. Live AlarmKit end-to-end: grant → schedule → ring → delete** — this is `LiveAlarmKitUITests.testGrantScheduleEditAndDeleteThroughRealAlarmKit`
with the gate off.
- Steps: install on the device → run that one test from Xcode (device selected as the run destination) → on the system alert tap
  **Allow** → in the app: + → Save → the row appears, switched on → tap the row → relabel `Gym` → Save → the editor closes and the
  row reads `Gym` → tap the row → Delete Alarm → confirm → the empty card. Then let an alarm ring and delete it from the list while
  it rings.
- Expected: every step as written; the test reports **passed** (an "expected failure but none recorded" message means the gate was
  still on — remove it, the `#if` already takes it off on a device).
- Evidence: the test's xcresult; a screen recording of the alert and the delete; `Console` filtered on `com.mornix.app` showing no
  `schedule refused` / `delete: system call failed` line.

**17. Does the system still hold an alarm after `stop(id:)`?** — decides which branch `delete` actually takes on a device.
- Steps: let an alarm ring → stop it from the in-app ringing page (`stopRinging`, or the system card) → immediately read the list
  (Settings → the alarm's row, or a `log` line from `scheduler.systemAlarms()` after the stop).
- Expected: **either** the alarm is still listed (reading (a): `delete` then cancels it) **or** it is gone (reading (b): `delete`
  skips the cancel). Both are handled; record which one the device does, so the fakes' default (`stopRemovesFromSystem = false`,
  reading (a)) can be set to match.
- Evidence: the `alarms()` dump after the stop (log), plus a screenshot of the system's alarm list. Then delete the stopped alarm
  from the app and confirm it is gone from both the app and the system list.

Also to re-check on a device, since the fix was only fake-verified: delete a one-shot alarm **after it has run** (the user's Bug 1
report) and switch off an alarm the system no longer holds.

## 10. Errata in the brief (for whoever writes the next one)

Three places where `简报-PR-A-bugfix.md` did not match the code or itself; all three ruled by the coordinator, all three recorded
here as they were found.

1. **§A1, text vs code (`:37` vs `:30-33`).** The text: an `alarms()` read failure → "按「系统可能有」处理（调 cancel）". The code:
   `let systemAlarm = (try? system.alarms())?.first {…}` … `if systemAlarm != nil { try system.cancel(id: id) }` — on a read failure
   `systemAlarm` is `nil`, so the cancel is **not** called, the opposite of the text. Copied as written in round 1; caught by the test
   added for that branch (`unreadableListStaysConservative`; now `:210`, test 10). Ruling: implement the text — and in the final
   shape (`§2.1`) the brief's snippet is the M2 + M6 mutants of §7, each caught by a test.
2. **§A4 "端到端（真 AlarmKit）".** Asks for a real-AlarmKit UI test on the simulator, tapping the system alert's Allow. The
   simulator shows no prompt and returns `denied` (`m2-report.md:58-63`, §6), so the test cannot pass there — the brief's author had
   not read M2 report §2.1. Ruling: keep the test, gate it on `targetEnvironment(simulator)`, verify on a device (item 16).
3. **§A3 `AlarmUpdateListener.swift:98-101`.** The file is in `Mornix/Core/Scheduling/`, not `Core/AlarmKit/` (the directory the
   brief's wording implied). Lines 17 / 98-101 were as stated; nothing to change.

Also noted while checking line numbers: every other location in the brief (`AlarmScheduler.swift:210-221 / 193-202 / 319-325 /
335-342 / 446-450`, `AlarmEditorView.swift:478-495`, `IsolatedAlarmScheduling.swift:75`, `MxConfirmDialog.swift:10`,
`MornixApp.swift:435-438`, `SettingsView.swift:11 / 95-97`) matched.

## 11. How the three new test files entered the targets

Only through the generator: each file was written under its target's folder (`MornixTests/`, `MornixUITests/`), then
`PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py` was run, which registers every file it finds under those folders
(`scan_files`). Run twice after the last new file **and twice again after the final edit** (no new file that round): md5
`f23031e21cc9b28e7f6500bdfa7ddc5f` every time, i.e. zero change against `HEAD`. Against `main` the
`project.pbxproj` diff is the registration of the three test files (12 lines) plus `docs/reports/m9a-report.md` (2 lines — the
generator also registers the reports folder, as it does for `m8a-report.md`). `DEVELOPMENT_TEAM` 0 hits, `__pycache__` / `.pyc`
0 hits. The project was never opened in Xcode. No file was added by hand to the pbxproj.

## 12. Not done

- **Nothing was verified on a device** (§8, §9). 18 Pro: not run — reserved for the coordinator.
- The ringing-alarm delete is covered for both readings of what `stop` does, but which reading the device has is unknown (item 17).
- `LiveAlarmKitUITests` has only ever been run on the simulator, where it is an expected failure; its device branch has never executed.
- Reading (a) after `stop` (the system still holds it) has no mutant of its own on the delivered code; it is pinned by test 3 only (§7).
- The product code carries two Chinese comments in `delete` (`:233`, `:237`, `:240`) — the coordinator's final shape, kept verbatim.
  Every other comment in the file is English; if that is to be made uniform, it is a comment-only change.

## 13. Coordinator review — finding, fix, and the runs after it

**Finding.** Reading `/tmp/m9a-se3.log` for `warning:` found two new compiler warnings that §1 had reported as none:

```
MornixUITests/LiveAlarmKitUITests.swift:69:27: warning: call to main actor-isolated instance method 'terminate()' in a synchronous nonisolated context [#ActorIsolatedCall]
MornixUITests/LiveAlarmKitUITests.swift:69:9:  warning: call to main actor-isolated initializer 'init()' in a synchronous nonisolated context [#ActorIsolatedCall]
```

Cause: the class is `@MainActor`, but `setUpWithError()` is XCTest's nonisolated protocol method, and `XCUIApplication()` / `terminate()` are
main-actor-isolated. The same two lines were in the coordinator's own 18 Pro build. Not a behaviour problem — the test ran — but the project's
baseline is 0 warnings and the report said 0.

**Fix** (coordinator, one line in `MornixUITests/LiveAlarmKitUITests.swift`): `MainActor.assumeIsolated { XCUIApplication().terminate() }` —
`setUpWithError()` does run on the main thread, so the assertion is true. Product code untouched; no other test touched.

**Verification.**
- Coordinator's independent full run on the **18 Pro** (`FFD01FF8-…`), tested tree `06aaa91` (= `e03ae3a` for every compiled file), fresh
  DerivedData `/tmp/m9a-lead-pro-dd`, 22:51 → 23:07, `exit=0`, `/tmp/m9a-lead-pro.xcresult`: **418 = 320 unit + 98 UI, 417 passed / 0 failed /
  1 expected failure**, 0 restarts. The one expected failure is the `LiveAlarmKitUITests` gate; M7's long-city-name test is a hard assertion on the
  18 Pro (its gate is `app.frame.width <= 375`) and passed.
- After the warning fix only `LiveAlarmKitUITests` was re-run, on the **18 Pro**, fresh DerivedData `/tmp/m9a-lead-warn-dd`,
  `-only-testing:MornixUITests/LiveAlarmKitUITests`, `exit=0`, `/tmp/m9a-lead-warn.xcresult`: **1 test, 0 passed / 0 failed / 1 expected
  failure** (the gate, as before). The UI-test target was recompiled from scratch and its log has **0 `warning:` lines in
  `LiveAlarmKitUITests.swift`**; the only `warning:` line in the whole build is the pre-existing `M8C1ZHTests.swift:152:9` one.
- **The full suite was then re-run on the final tree** (the warning fix in place), by the coordinator on the **18 Pro**, fresh DerivedData
  `/tmp/m9a-lead-final-dd`, 23:32 → 00:08, `exit=0`, `/tmp/m9a-lead-final.xcresult`: **418 = 320 unit + 98 UI, 417 passed / 0 failed / 1 expected
  failure** (the `LiveAlarmKitUITests` gate), 0 restarts. Compiler warnings in that build, counted with the corrected pattern: **1 line, the
  pre-existing `M8C1ZHTests.swift:152:9` one**; nothing from this PR. The UI-test binary of that run was compiled at 23:32:10, after the last edit
  to `LiveAlarmKitUITests.swift` (23:29:30).

**The delivered tree.** The tested commit of record for the merged code is the commit that carries the one-line fix; against `e03ae3a` it
differs in `MornixUITests/LiveAlarmKitUITests.swift` only (3 insertions, 1 deletion, all inside `setUpWithError`) plus this report. Every
compiled product file is byte-identical to `e03ae3a`, which is what the SE's full round 3 ran.
