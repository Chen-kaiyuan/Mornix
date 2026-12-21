# M9-A — two device-reported bugs (report)

Branch `feat/m9-a-bugfix`, based on `main` @ `c395c6b`. Executor `m9-a-bugfix`. Logs `/tmp/m9a-*.log`, results `/tmp/m9a-*.xcresult`.
Simulator: **SE only** (`2605EAC5-D586-46F7-B730-F7172AA397E5`); the 18 Pro was not touched.

> **Status: three items await the coordinator's ruling** (§7). Nothing in this report pre-fills their outcome.
> Every number below is read with `xcrun xcresulttool get test-results summary` from the bundle named next to it.

## 1. What was fixed

### Bug 1 — an added alarm could not be deleted

Root cause (coordinator's device trace, brief §1): `AlarmScheduler.delete(id:)` called `system.cancel(id:)` unconditionally; the real
`AlarmManager` throws (`com.apple.AlarmKit.Alarm Code=0`) for an id it does not hold, and a one-shot alarm that has run is removed by
the system itself — so the delete never got past its first step.

Fix — `Mornix/Core/Scheduling/AlarmScheduler.swift`:

| Location | Change |
|---|---|
| `delete(id:)` `:214-226` | Read the system list first (`:215`); `stop` only when the alarm is there and `.alerting`; `cancel` only when it is there at all; the local record is deleted in every case where no system call threw |
| `setEnabled(_:id:)` off-branch `:193-207` | Same: read the list (`:197`), cancel only an alarm the system holds; an alarm it no longer has is simply switched off |
| `syncOnLaunch` `:319-325` | Untouched — it already iterates the system list (brief §A1) |

Test: `MornixTests/AlarmSchedulerDeleteTests.swift` (new, 7 tests), `MornixTests/AlarmSchedulerTests.swift` (3 tests adjusted, §5).

### Bug 2 — "Save" did nothing after changing the label

Root cause (brief §1): with the permission not `.authorized`, `scheduler.save` throws `.permissionDenied`; the editor rolled the edit
back and showed a 2-second toast that did not say the fix was in Settings.

Fix — `Mornix/Features/AlarmEditor/AlarmEditorView.swift`:

| Location | Change |
|---|---|
| `:20` | `@Environment(AlarmAuthorization.self) private var authorization` (injected at the root, `MornixApp.swift:178`, as `SettingsView.swift:11` reads it) |
| `:43` | `Confirm.permissionDenied` |
| `persist` `:506-511` | when the failure's key is `permissionDenied`: `confirm = .permissionDenied`, **no toast**, editor stays open |
| `resolveConfirm` `:468-472` | `.permissionDenied` + confirmed → `authorization.openSystemSettings()`; **the editor is not dismissed** |
| `confirmTitle` / `confirmCancelKey` / `confirmConfirmKey` / `confirmMessage` | `permission.dialog.title` / `confirm.cancel` (reused) / `permission.dialog.go` / `permission.dialog.message`, `style: .affirmative` |

Strings — `scripts/gen-strings.py:138-140` (next to `settings.permission.*`), generated with `python3 scripts/gen-strings.py`
(143 keys × 3 languages):

| key | en | zh-Hans | zh-Hant |
|---|---|---|---|
| `permission.dialog.title` | Alarm permission is off | 闹钟权限未开启 | 鬧鐘權限未開啟 |
| `permission.dialog.message` | Mornix needs permission to ring alarms. Allow it in Settings, then come back and tap Save. | 简醒需要闹钟权限才能响铃。请到系统设置里允许，回来再点「保存」。 | 簡醒需要鬧鐘權限才能響鬧。請到系統設定裡允許，回來再點「儲存」。 |
| `permission.dialog.go` | Open Settings | 去设置 | 前往設定 |

Test: `MornixUITests/PermissionDialogUITests.swift` (new, 6 tests).

### A2 — the fakes refuse an id they do not hold, as the real system does

`Mornix/Core/Scheduling/IsolatedAlarmScheduling.swift:44` — `enum IsolatedAlarmError: Error { case unknownAlarm(UUID) }`;
`cancel` / `stop` / `pause` / `resume` / `countdown` (`:88-98`) call `requireKnown` (`:133`) and throw it for an id not in `alarmsList`.
`MornixTests/FakeAlarmScheduler.swift` — the same five methods (`:110-141`), `requireKnown` at `:97`. The scripted `fail(...)` still wins
when both apply, so a test can still choose *which* error a known id throws.

`project.pbxproj` was produced only by `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py`; run twice, md5 identical
(`437385c14be5ae92cf09f4b9f97c5991`), diff = the 3 new test files' 12 registration lines; `DEVELOPMENT_TEAM` 0 hits, `__pycache__` / `.pyc` 0 hits.

## 2. Mutation evidence

`delete(id:)` reverted to the unconditional `try system.cancel(id: id)` (one line), `-only-testing:MornixTests/AlarmSchedulerDeleteTests`
on the SE (`/tmp/m9a-mutant.log`, `/tmp/m9a-mutant.xcresult`):

```
✘ Test "deleting an alarm the system does not hold succeeds without calling cancel" recorded an issue at AlarmSchedulerDeleteTests.swift:47:6: Caught error: .failed
✘ Test "deleting an alarm the system does not hold succeeds without calling cancel" failed after … with 1 issue.
✔ Test "switching off an alarm the system does not hold succeeds without calling cancel" passed
✔ Test "switching off an alarm the system holds calls cancel" passed
```

Use case 1 fails at **`AlarmSchedulerDeleteTests.swift:47:6`** under the mutant and passes after the restore. The mutation touched `delete`
only, and the two `setEnabled` tests kept passing — the two groups are independent. `AlarmScheduler.swift` restored from a copy:
md5 `79be51c7b89898b493467145217f6e52` before and after, `git diff -- Mornix/Core` empty.

**What this mutation does not prove.** `unreadableListStaysConservative` *passed* under the mutant, because an unconditional cancel is
also what the conservative reading of an unreadable list does. So the mutant shows use case 1 bites; it says nothing about the
"list could not be read" branch — see §7 item 3.

## 3. SE full run — round 1

Tested tree: `6bb788c` + the uncommitted `XCTExpectFailure` gate on `LiveAlarmKitUITests`. Fresh DerivedData (`mkdir /tmp/m9a-dd && ls -la` →
`total 0`), 20:27:46 → 21:04:17 (36m25s), `exit=65`. `/tmp/m9a-se.log`, `/tmp/m9a-se.xcresult`.

```
$ xcrun xcresulttool get test-results summary --path /tmp/m9a-se.xcresult
totalTestCount: 414   passedTests: 409   failedTests: 3   expectedFailures: 2   result: Failed
```

| | Baseline | Round 1 | Δ | Where the Δ comes from |
|---|---|---|---|---|
| Swift Testing (unit) | 309 | 316 | **+7** | `MornixTests/AlarmSchedulerDeleteTests.swift` |
| XCTest (UI) | 91 | 98 | **+7** | `MornixUITests/PermissionDialogUITests.swift` (+6), `MornixUITests/LiveAlarmKitUITests.swift` (+1) |
| Total | 400 | 414 | +14 | |

- Warnings: `grep -E "file:line: warning:|macro expansion .* warning:" /tmp/m9a-se.log` → **0**
- Restarts: `grep -c "Restarting after unexpected exit" /tmp/m9a-se.log` → **0**
- UI: 97 passed + 1 expected failure, 0 failed. `ShareUITests` 5/5 — the known flake did not occur this run, no rerun needed.

`expectedFailures: 2`, read one by one from the bundle's test tree:
- `testLongCityNameWrapsInsteadOfTruncating()` — M7's existing gate (`DynamicTypeUITests.swift`), the baseline's 1.
- `testGrantScheduleEditAndDeleteThroughRealAlarmKit()` — gated with `#if targetEnvironment(simulator)` + `XCTExpectFailure`; see §6.

`failedTests: 3` — all three are the open items of §7; no unexpected failure:

| Test | Where | Item |
|---|---|---|
| `deleting a ringing alarm goes stop → cancel → local delete, in that order` | `AlarmSchedulerTests.swift:268` | §7.1 |
| `deleting a ringing alarm the system holds goes stop → cancel → local delete` | `AlarmSchedulerDeleteTests.swift:79` | §7.1 |
| `an unreadable system list still cancels, and a throwing cancel still keeps the record` | `AlarmSchedulerDeleteTests.swift:152` | §7.3 |

UI, by class (passed): Accessibility 24, AdBanner 3, AlarmFlow 8, BlockedToggle 4, DynamicType 17 (+1 expected failure), M8C1ZH 5,
MornixUITests 2, Orientation 4, PermissionDialog 6, RingButtonGeometry 3, Share 5, Stopwatch 5, VoiceOverFocus 4, WorldClock 7;
LiveAlarmKit 1 expected failure. A2 broke no UI path: every class that toggles, deletes, or rings on the isolated system passed.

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
| `disableCancels` | `AlarmSchedulerTests.swift:213-226` | depended on the old fake: asserted `methods == ["cancel"]`, and the list is now read first | filter out `alarms`, still assert exactly one `cancel` |
| `cancelFailureRollsBack` | `AlarmSchedulerTests.swift:228-243` | depended on the old fake: expected `cancel` to be called for an alarm the fake did not hold | put the alarm into `alarmsList` (system holds it → cancel is called → its failure rolls back) |
| `every key is in all three languages and the format placeholders agree` | `LocalizationTests.swift:418` | pins the key count at 140; A3 adds 3 keys | 140 → 143, source noted |
| `deleting a ringing alarm goes stop → cancel → local delete, in that order` | `AlarmSchedulerTests.swift:263-285` | **open** — §7.1 | unchanged so far |

No other existing test changed behaviour, and **no product path was found that cancels an id the system does not hold** other than the two
A1 fixed: `syncOnLaunch` iterates the system list; `cancelOrphan` is only called by `AlarmUpdateListener.handle` with ids taken from a
system snapshot.

## 6. The live-AlarmKit UI test — cannot pass on the simulator

`MornixUITests/LiveAlarmKitUITests.swift` runs the live stack (no `-mxSeed`, no `-mxPermission`) and follows the brief's flow
(+ → Save → answer the prompt → row → relabel `Gym` → Save → delete → `mx.alarms.emptyCard`). Without a gate it **fails on the SE** at
`LiveAlarmKitUITests.swift:34` (`mx.alarm.row did not appear`), `/tmp/m9a-dev-ui.log`:

```
2026-12-21 20:21:20.088  (tap on Save)
2026-12-21 20:21:21.497 E  Mornix[44841:a1b233] [com.mornix.app:scheduler] schedule refused: alarm permission is not granted
```

No SpringBoard alert. Had one been waiting for a tap, `requestAuthorization()` would have stayed suspended instead of returning 1.4 s later.
What rules out the other explanations:
- Not a polluted TCC: `sqlite3 …/2605EAC5…/data/Library/TCC/TCC.db "select … where client like '%mornix%'"` → no rows.
- Not grantable by hand: `xcrun simctl privacy` lists calendar / contacts / location / photos / microphone / motion / reminders / siri — **no AlarmKit service**.
- A normal return, not a throw: pid 44841 has no `com.mornix.app:auth` `requestAuthorization failed` line.

This is what `docs/reports/m2-report.md:60` already recorded ("`requestAuthorization()` **不弹权限弹窗，直接返回 `denied`**… 真实系统里从未出现过任何一个
Mornix 闹钟"); M2 noted the "denied at once" step had not been re-taken (`:62`). It was re-taken here.

**So the simulator has never held a single Mornix alarm in its real AlarmKit, and the brief's "first real-AlarmKit UI test" cannot pass
on it.** The test is gated: `#if targetEnvironment(simulator)` → `XCTExpectFailure(...)`, otherwise it must pass outright. In round 1 the
bundle records it as `Expected Failure`, not `Passed` (`xcresulttool get test-results tests`):
```
Test Case | Expected Failure | testGrantScheduleEditAndDeleteThroughRealAlarmKit()
```

What the test actually saw on the SE, step by step: `mx.alarms.add` exists → `mx.alarms.emptyCard` exists → `mx.editor.save` exists and
tapped → **no alert** (`answerPermissionAlert()` returned `nil` after trying Allow / OK / 允许 / 允許 / Allow Once, 2 s each) →
`mx.alarm.row` never appeared → the editor was still open with the refused save. Nothing past the grant was reached, so there is no
element tree to quote for schedule / edit / delete: those steps were not observed. **The end-to-end flow is unverified on every device
this task was allowed to use.**

## 7. Open — awaiting the coordinator's ruling

### 7.1 Does the system still hold an alarm after `stop(id:)`?

A1 (the brief's code, and AGENT-GUIDE V5-7) is `stop` then `cancel` for a ringing alarm. The brief's device trace establishes that
`cancel` / `stop` / `pause` **throw for an id the system does not hold**; it says nothing about whether an alerting alarm is *still held
after* `stop`. The SDK's `swiftinterface` carries no doc comment on either method.

- If it is still held: A1 is right; the fakes' `stop` should keep the id (today both `IsolatedAlarmScheduling.stop` and
  `FakeAlarmScheduler.stop` remove it, which is why `cancel` right after `stop` now trips `unknownAlarm`) — a test-infrastructure change.
- If it is already gone: `cancel` after `stop` throws on the device and **deleting a ringing alarm fails** — Bug 1's root cause through
  another door. That is a product change beyond the brief.

A2 surfaced this: with the fake refusing unknown ids, `stop → cancel` fails at the second call. Both alerting-delete tests fail with
`Caught error: .failed` and are left failing — not bypassed, not marked expected.

### 7.2 The live-AlarmKit UI test (§6)

Default taken: gate it and keep the file (so a device run can execute it as is). Alternative: drop the file from this PR.

### 7.3 The brief's A1 contradicts itself on an unreadable list

The brief's text (`简报-PR-A-bugfix.md:37`): an `alarms()` read failure → "按「系统可能有」处理（调 cancel）". Its code (`:30-33`):
`let systemAlarm = (try? system.alarms())?.first {…}` … `if systemAlarm != nil { try system.cancel(id: id) }` — on a read failure
`systemAlarm` is `nil`, so **`cancel` is not called**, the opposite of the text. I copied the code; the test I added for that branch
caught it (`AlarmSchedulerDeleteTests.swift:152/155/156`: no error thrown, no `cancel`, local record gone).

The risk is the mirror image of Bug 1: the system may still hold the alarm while the local record is gone — one the user cannot see or
delete, that still rings. Proposed: keep the list and the match apart, `if systemAlarm != nil || list == nil { try system.cancel(id: id) }`,
same in `setEnabled`. Three product lines. Once ruled, a second mutation (drop `|| list == nil`) will give that branch its own
failing-before / passing-after pair.

## 8. Not done

- **Nothing was verified on a device.** Both bugs were reproduced only through the fakes' new refusal; the device trace is the coordinator's.
- **The end-to-end flow was not observed on any device** (§6).
- The ringing-alarm delete is unresolved pending §7.1.
- 18 Pro: not run (reserved for the coordinator).
