# M9-C2 — six bundled morning sounds (report)

Branch `feat/m9-c2-sounds`, based on `main` @ `423cc79`. **The source was written by `m9-c2-sounds` (`3b3448b`), which stopped
before any test run; the verification, the build and test fixes, the mutations, the screenshots and this report are by
`m9-c2-finish`.** Tested commit **`097a1ea`** (the source tree; this report is committed on top of it and adds only the
two project-file lines of §8). Logs `/tmp/m9c2-*.log`, results `/tmp/m9c2-*.xcresult`. Simulator: **SE only**
(`2605EAC5-D586-46F7-B730-F7172AA397E5`); the 18 Pro was not touched. Every number in §1 is read with
`xcrun xcresulttool get test-results summary` from the bundle named next to it.

## 1. Summary — SE full run (the delivered tree)

`pgrep -x xcodebuild` empty before the run (`pgrep-before exit=1`); `git status --porcelain` empty, `HEAD = 097a1ea`; DerivedData
`/tmp/m9c2-dd`, made fresh at the start of the work (`rm -rf /tmp/m9c2-dd && mkdir /tmp/m9c2-dd && ls -la` → `total 0`) and used
for every run until §5's M3b; first to last timestamp inside the log 01:22:43 → 02:03:38, `xcodebuild exit=0`,
`** TEST SUCCEEDED **`. `/tmp/m9c2-se-final.log`, `/tmp/m9c2-se-final.xcresult`.

**That this run exercised `097a1ea`'s code — stated, because the run itself compiled nothing.** The build phase of
`se-final` is 4 `ProcessInfoPlistFile` and no `SwiftCompile`, no `CpResource`: it reused the products already in
`/tmp/m9c2-dd`. Those were built from the same bytes, and here is the chain, each step from the transcript's timestamps:

1. `097a1ea` differs from `9d82231` in `MornixUITests/AlarmSoundUITests.swift` and the 14 screenshots only — 15 files,
   `14 insertions(+)` (`git diff --stat 9d82231 097a1ea`). The four edits to that file are at 01:17:56, 01:17:56,
   01:18:04 and 01:18:20.
2. `tui2` was launched at 01:18:28 — after the last edit, before the commit — on the working tree, and **recompiled the
   UI-test target**: its 3 `SwiftCompile` lines are all `AlarmSoundUITests.swift (in target 'MornixUITests')`. So the
   test bundle in `/tmp/m9c2-dd` was built from the file as it is in `097a1ea`.
3. The app target's products are older and that is right: no file under `Mornix/`, `MornixTests/` or `MornixWidgets/` changed
   after `9d82231`. Their last compile is M5's run (00:34), whose 3 `SwiftCompile` lines are all
   `AlarmRecord.swift (in target 'Mornix')` — the restore of M4 compiled back into place (`M4 restore: diff lines=0 md5
   f97d00e9…`, 00:34:04), with M5's own change confined to `gen-project.py` and the regenerated project file. Every later
   run before `se-final` (`se`, `tui2`) compiled 0 app-target files.
4. `git add … && git commit` at 01:22:22 → `097a1ea (HEAD -> feat/m9-c2-sounds)` at 01:22:23.
5. `se-final` at 01:22:31 — eight seconds after the commit — printed `HEAD under test: 097a1ead6a5…` and an empty `git
   status --porcelain` before launching. **No `Edit`, `Write` or generator ran between the last edit (01:18:20) and this
   launch**, and none inside the run's window (§1.1).

So the binaries `se-final` ran are the ones built from the tree that was then committed as `097a1ea`. A from-scratch build
of `097a1ea` was not made for this run. What from-scratch builds there were, and the one that is missing, are listed in §11.

```
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "id=2605EAC5-D586-46F7-B730-F7172AA397E5" -derivedDataPath /tmp/m9c2-dd \
  -resultBundlePath /tmp/m9c2-se-final.xcresult -parallel-testing-enabled NO
```

`xcrun xcresulttool get test-results summary --path /tmp/m9c2-se-final.xcresult`:

```
result: Passed
totalTestCount: 450
passedTests: 448
failedTests: 0
expectedFailures: 2
skippedTests: 0
```

**450 = 341 unit + 109 UI, 448 passed / 0 failed / 2 expected failures — exactly the brief's expectation.** The split, from the
same log: `✔ Test run with 341 tests in 30 suites passed after 5.251 seconds.` and
`Executed 109 tests, with 0 failures (0 unexpected) in 2443.248 seconds`. A third, independent count — the `@Test` /
`func test…()` declarations in the source — gives 334 / 105 at `423cc79` and **341 / 109** at `097a1ea`; no parameterised
test, no `XCTSkip`, no `.disabled` suite.

The two expected failures are the brief's two (SE always has them): `DynamicTypeUITests/testLongCityNameWrapsInsteadOfTruncating()`
and `LiveAlarmKitUITests/testGrantScheduleEditAndDeleteThroughRealAlarmKit()`, each `Expected Failure` in the xcresult.
**Neither turned into a failure**, although this branch makes the first row's meta line longer.

**+N per file** (declarations at `423cc79` vs `097a1ea`, cross-checked against the per-suite counts in the xcresult):

| File | main | branch | Δ |
|---|---|---|---|
| `MornixTests/AlarmSoundTests.swift` (new) | 0 | 5 | **+5** unit (T1–T5) |
| `MornixTests/AlarmSchedulerTests.swift` | 31 | 32 | **+1** unit (T6) |
| `MornixTests/LocalizationTests.swift` | 28 | 29 | **+1** unit (T7) |
| `MornixUITests/AlarmSoundUITests.swift` (new) | 0 | 4 | **+4** UI (U1–U4) |
| every other test file | — | — | +0 |

Total **+7 unit, +4 UI** (439 → 450). No existing test was removed, skipped or disabled.

Warnings, with the brief's exact pattern, are empty:
`grep -E "\.swift:[0-9]+:[0-9]+: warning:|macro expansion .* warning:" /tmp/m9c2-se-final.log | grep -v '| ' | grep -v 'M8C1ZHTests.swift:152'`
→ no output. The one it excludes — `MornixUITests/M8C1ZHTests.swift:152:9: warning: result of call to 'openLanguageMenu' is
unused` — is `main`'s and was not touched. It is in the **clean** `build-for-testing` log (`/tmp/m9c2-build.log`, the only
source warning there); it is **not** in either full-run log, because those were incremental and did not recompile that file.
Restarts: `grep -c "Restarting after unexpected exit"` → `0`. `sandbox_apply` → `0` in all **14** `/tmp/m9c2-*.log` files of
mine (`build, targeted-units, tu, tui, tui2, m1, m2, m3, m3b, m4, m4ui, m5, se, se-final`), each counted with
`grep -c sandbox_apply`. How the runs were kept serial, and five other `m9c2-*.log` files that are **not** mine: §1.1.

An earlier full run on `9d82231` (before the two captures of §6 were added to U2 and U3) gave the same numbers — 450 / 448 /
0 / 2, `341 tests in 30 suites`, `Executed 109 tests` — `/tmp/m9c2-se.log`, `/tmp/m9c2-se.xcresult`, 00:35:12 → 01:15:01.

### 1.1 Test environment — one `xcodebuild` at a time, checked after the fact

The coordinator's brief allows one `xcodebuild` at a time (the sandbox refuses a second) and saw two in `pgrep -x xcodebuild`
while looking in; so the whole session was reconstructed from my own transcript — each `Bash` call's start timestamp paired
with the timestamp of its result — rather than vouched for from memory.

- **21 invocations** of the `xcodebuild` binary in all: six `build-for-testing`, one `test-without-building`, fourteen
  `test`. Nineteen ran in foreground `Bash` calls that returned only when `xcodebuild` had exited; the two full runs were
  background tasks waited on with `TaskOutput(block=true)`. **All 21 ran one after another; no two overlap** — each start is
  later than the previous end. The two the coordinator asked about: M4's UI half 00:33:20 → 00:34:04, M5 00:34:26 →
  00:34:43 — 22 seconds apart.
- **What else ran while a full run was on the simulator.** `se-final`, the run §1's numbers come from: 8 calls inside its
  window (01:22:31 → 02:03:38), five of them the `TaskOutput` waits, three read-only `Bash` (`echo`, `grep`, `git
  status`); **no `Edit`, no `Write`, no generator, nothing that writes to the tree.** The earlier `se` (on `9d82231`): 18
  calls, none an `Edit`/`Write` and none an `xcodebuild`, **but two of them re-ran the generators while the run was on** —
  `gen-strings.py` twice at 00:35:20 and `gen-project.py` twice at 00:35:28, the idempotence check of §8. That was a thing
  not to do during a run, and I note it rather than leave it out. It changed nothing, on two grounds. (i) The build phase of
  `se` had no compiling or copying left to do — the products were M5-restore's, already in place: its log has 4
  `ProcessInfoPlistFile`, 0 `SwiftCompile`, 0 `CpResource`, and `xcstringstool` only as `--dry-run` probes; the test host
  was up at 00:35:21 and the unit run began at 00:35:23. The build reads the project file in its first seconds (the steps
  have no timestamps of their own; 00:35:21 is the bound I can show). (ii) Both generators wrote their own bytes back:
  `.xcstrings` `fdce7e27…` before, after pass 1 and after pass 2; `project.pbxproj` `01d04e56…` likewise; `git diff lines:
  0`. So `se` is unaffected, and it is in any case the superseded run: the delivered numbers are `se-final`'s, inside whose
  window nothing wrote.
- **Before each of the 21, `pgrep -x xcodebuild` printed nothing** (`pgrep-before exit=1`; exit 1 = no match). For the
  nineteen foreground runs the line is in the call's own output; for the two background runs it is in the task's output,
  read back with `TaskOutput`.
- The two full runs bracket one other run — the targeted UI re-run `tui2`, 01:18:28 → 01:21:20 — which sits between them,
  inside neither. No other agent of the team invoked `xcodebuild` after 01:10 (their transcripts, read the same way).
- Consistently: no `sandbox_apply` in any of my logs (above), no `Database is locked`, no restart.
- **No result was discarded** for having run in parallel, so nothing was re-run for that reason.
- **What I cannot explain:** the two processes the coordinator saw. Between `se-final`'s last log line (02:03:38) and the
  coordinator's message (timed 02:10:27) I issued 29 calls and **none of them starts `xcodebuild`**: reading the xcresult,
  the generator idempotence check, writing this report, `git add` / `git commit`. At 02:09:33 I ran `pgrep -x xcodebuild`
  and it printed nothing (`exit=1`). So the two were not started by a command of mine in that window, and none of my 21
  overlapped another; where the two came from I cannot see. If the coordinator has the moment of the reading, I will match
  it against this list.
- **Five logs in `/tmp` are not mine:** `/tmp/m9c2-probe{,2,3,3b,3c}.log`, 2026-12-22 20:11–20:12 — four hours before this
  agent started (00:17:38) — four begin `sandbox-exec: sandbox_apply: Operation not permitted` and all five end `** BUILD
  FAILED **`. They look like the probes behind the brief's §7 note on the sandbox; the name `m9c2-probe` occurs in the
  coordinator's transcript, not in mine. I did not write them, run them or delete them. **They are not evidence for or against
  anything in this report**; they are listed so that a `grep sandbox_apply /tmp/m9c2-*.log` does not read as a contradiction
  of the line above.

The 21, start → end, `pgrep` before, exit code — read off the transcript, not off memory:

```
 #  start     end       fg/bg  xcodebuild …             result bundle               pgrep-before  exit
 1  00:19:45  00:20:05  fg     build-for-testing        (build.log, overwritten)         1          65
 2  00:20:59  00:21:06  fg     build-for-testing        (same file)                      1          65
 3  00:21:21  00:21:24  fg     build-for-testing        (same file)                      1          65
 4  00:21:38  00:21:42  fg     build-for-testing        (same file)                      1          65
 5  00:21:48  00:21:57  fg     build-for-testing        (same file)                      1          65
 6  00:22:13  00:22:30  fg     build-for-testing        (same file)                      1           0
 7  00:22:58  00:23:40  fg     test-without-building    targeted-units.xcresult          1          65
 8  00:23:57  00:23:58  fg     test                     targeted-units.xcresult (existed) 1          64
 9  00:24:10  00:24:29  fg     test                     tu.xcresult                      1           0
10  00:24:50  00:26:51  fg     test                     tui.xcresult                     1          65
11  00:27:15  00:30:12  fg     test                     tui.xcresult                     1           0
12  00:30:34  00:30:52  fg     test                     m1.xcresult                      1           0
13  00:31:09  00:31:40  fg     test                     m2.xcresult                      1          65
14  00:31:52  00:31:58  fg     test                     m3.xcresult                      1          65
15  00:32:36  00:33:11  fg     test                     m4.xcresult                      1          65
16  00:33:20  00:34:04  fg     test                     m4ui.xcresult                    1          65
17  00:34:26  00:34:43  fg     test                     m5.xcresult                      1           0
18  00:35:12  01:15:01  bg     test                     se.xcresult                      1           0
19  01:18:28  01:21:20  fg     test                     tui2.xcresult                    1           0
20  01:22:31  02:03:38  bg     test                     se-final.xcresult                1           0
21  02:16:06  02:16:58  fg     test                     m3b.xcresult                     1          65
```

Exit 65 is a failed build or a failed test — each expected where it stands. #1–5: the compile errors of §3.1. #7: the first
run of the targeted unit tests, `66 tests: 65 passed, 1 failed` — the one is T7, miswritten (§3.2); its result bundle
`/tmp/m9c2-targeted-units.xcresult` is that first run's. #8: `xcodebuild` refused to start, exit 64 — the result-bundle
path already existed — and no test ran; this is the trap noted under §5. #9 is #7 again after the fix, 66 / 66. #10: the
miswritten UI tests of §3.2. #12 is M1, which survives, and so passes. #13–16: the mutations that are killed. #21: M3b,
killed. For #18 and #20 the `pgrep` line and the exit code are those of the background task, read back when it completed.

## 2. What changed — each change → file:line → test → evidence

Line numbers are at `097a1ea`.

| # | Change | Where | Test(s) | Evidence |
|---|---|---|---|---|
| C2-1 | six `.caf` files + `SOUNDS-LICENSE.md` in `Mornix/Resources/Sounds/` (new folder); `gen-alarm-sounds.py` copied to `scripts/` | `Mornix/Resources/Sounds/*`, `scripts/gen-alarm-sounds.py` (md5 = the coordinator's copy, `7eac94ce…`) | T3; C2-1 find + md5 (§4) | bundle lists 6 `.caf`, md5 each = the brief's table (§4) |
| C2-1 | `".caf": "audio.xcaf"` in `FILE_TYPES` | `scripts/gen-project.py:136` | — (see M5, §5) | generator registers the six in the Resources phase (§8) |
| C2-2 | `AlarmSound`: six new cases; `nameKey` and `bundleFileName` follow `rawValue` | `Mornix/Core/Models/AlarmRecord.swift:107-118` (`:109` enum, `:111` cases, `:114` `nameKey`, `:117` `bundleFileName`) | T1, T2, T4 | `AlarmSoundTests` 5/5 |
| C2-3 | editor Menu lists `allCases` (code unchanged; one comment) | `Mornix/Features/AlarmEditor/AlarmEditorView.swift:312-337` (`:318` `ForEach`) | U1, U3, U4 | Menu rows in order, en / zh / zh-Hant (§6) |
| C2-3 | row meta line shows the sound's name (code unchanged) | `Mornix/Core/Scheduling/AlarmPresentation.swift:95` | U2, U3 | `Weekdays · Sunrise` / `周一至周五 · 鸟鸣` (§6) |
| C2-4 | `ConfigurationParts.sound`; `buildParts` makes it; `makeConfiguration` passes it | `Mornix/Core/Scheduling/AlarmScheduler.swift:389` (type), `:459` (`named(file)` / `.default`), `:416` (`sound: parts.sound`) | T5, T6 | `.system` → `.default`; six → `named(file)` |
| C2-4 | `import ActivityKit` — **added by `m9-c2-finish`**: `AlertSound` is ActivityKit's type and the file only imported AlarmKit | `Mornix/Core/Scheduling/AlarmScheduler.swift:1` | — | the build (§3.1) |
| C2-5 | six `sound.*` strings, three languages | `scripts/gen-strings.py:66-71` | T7 | `150 strings x 3 languages` (§8) |
| C2-5 | key count 144 → 150 | `MornixTests/LocalizationTests.swift:419` | the key-count test | 150 |
| seed | seed `three`'s first alarm plays `birdsong` | `Mornix/App/MornixApp.swift:528` (comment `:520-522`) | U2 ("before: Birdsong"), U3 | list meta line (§6) |
| — | editor preview: **not done**, as the brief says (§4 C2-6) | — | — | the simulator cannot play an AlarmKit alert, so it could not be self-tested |

## 3. What `3b3448b` needed to build and pass — test-side and spelling only

`3b3448b` had never been compiled. Nothing below is a change of product logic.

### 3.1 The build (`678c2ad`)

Three compile errors, all in code the brief had specified:

1. `AlarmScheduler.swift:388:20: error: cannot find type 'ActivityKit' in scope` —
   `AlertSound` is declared in **ActivityKit** (`ActivityKit.swiftinterface:359`, `public struct AlertConfiguration` → nested
   `AlertSound`), not AlarmKit, and the file did not import it. Added `import ActivityKit`. The brief's type path
   `ActivityKit.AlertConfiguration.AlertSound` was right; only the import was missing. The same import was added to
   `AlarmSchedulerTests.swift`, whose new T6 names the same type (that file had not been reached by the compiler yet —
   the app target failed first — so this one was foreseen, not read off an error message).
2. `AlarmScheduler.swift:458:20: error: cannot find type 'AlertSound' in scope` — `buildParts` used the unqualified
   `AlertSound`, which a nested type does not put in scope. Spelled in full, as the brief does and as `:389` already did:
   `ActivityKit.AlertConfiguration.AlertSound` (`:459`). (A `private typealias` was tried and rejected by the compiler —
   "property must be declared fileprivate because its type uses a private type" — and removed.)
3. `AlarmSoundTests.swift:18:16: error: call to main actor-isolated initializer … in a synchronous nonisolated context` —
   the suite lacked `@MainActor`; `AlarmStore`, `FakeAlarmScheduler()`, `AlarmScheduler` and `configurationParts(for:)` are all
   main-actor-isolated, as every other scheduler suite already assumes. Added `@MainActor` (`:12`).

`xcodebuild build-for-testing`: `** TEST BUILD SUCCEEDED **`, 0 errors (`/tmp/m9c2-build.log` — the sixth attempt, 00:22:13 →
00:22:30; the five before it are the errors above, one per fix). It compiled **all 97 `.swift` files of the four targets**
— 127 `SwiftCompile` lines, 97 distinct files, the whole tree and not a delta — and 0 `CpResource`, because the resources
had already been copied by the first build (§4). The DerivedData was the session's one, not fresh at that point.

### 3.2 Two new tests were miswritten (`9d82231`)

- **T7** `LocalizationTests.soundNamesInThreeLanguages` compared the six new keys with the `nameKey`s of **all seven**
  cases — `sound.system` made the sets differ, so it could never pass:
  `Set(AlarmSound.allCases.map(\.nameKey)) → ["sound.system", …]`. Now compared with the six bundled cases' `nameKey`s
  (`:507-508`), and every case's `nameKey` is checked to resolve to a non-empty row in each language (`:509-513`) — which
  is what its comment claimed.
- **U1, U3, U4** `AlarmSoundUITests.menuRows` selected buttons by `label IN names`. The Menu's own trigger
  (`mx.editor.sound`) is a button whose label is the chosen sound — "Birdsong" — so it was read as an eighth row:
  `["Default", "Dawn", "Morning chime", "Birdsong", "Sunrise", "Rooster", "Morning breeze", "Birdsong"]`. The rows are now
  told from the trigger by the identifier the trigger has and the rows lack (`:108`,
  `label IN %@ AND identifier == ''`) — the same rule `AccessibilityUITests` uses. **No identifier was added to any text.**
  U2 passed on the first run.

### 3.3 Two captures the brief asks for and the tests did not take (`097a1ea`)

`AlarmSoundUITests` only, no assertion removed, still 4 tests: U2 now starts on the list, so the seed's first row is
captured as shipped; U3 now picks 日出 in the open Menu, asserts the Menu says so, and captures the editor with it chosen.

## 4. The six files in the bundle — C2-1

`find /tmp/m9c2-dd/Build/Products/Debug-iphonesimulator/Mornix.app -maxdepth 1 -name '*.caf' | sort` → six:
`birdsong.caf breeze.caf chime.caf cockcrow.caf dawn.caf sunrise.caf`. Each compared with the brief's table, with the
coordinator's source folder (`…/Mornix-反馈修复-M9/铃声/v2/caf/`) and with the repo copy (`cmp`, byte for byte):

| File | Size | md5 (`md5 -q`, bundle) | Brief | Repo copy = source |
|---|---|---|---|---|
| `dawn.caf` | 484,096 | `9792fbc90c1d8b239493b7882f26fbc9` | match | identical |
| `chime.caf` | 388,096 | `7cb236d5308bec2d642254eeaac5794d` | match | identical |
| `birdsong.caf` | 484,096 | `5efb0e9ad9e1c1f4e54875aec32c1f40` | match | identical |
| `sunrise.caf` | 484,096 | `b13744ac63795970369e419afbeb1ada` | match | identical |
| `cockcrow.caf` | 436,096 | `968f3f5b215196fa4eb48733f3f36f55` | match | identical |
| `breeze.caf` | 484,096 | `142d256d8720ef07cb61c31886bb0d03` | match | identical |

`afinfo dawn.caf`: `caff`, 1 ch, 48000 Hz, Int16, 5.0 s. `SOUNDS-LICENSE.md` is in the bundle too (472 bytes), as intended.
T3 is the unit-level evidence of the same fact: `Bundle.main.url(forResource: "dawn", withExtension: "caf") != nil` for all six.

*When this was read, and off which product.* At 00:22:52, right after the first `build-for-testing` that succeeded
(`/tmp/m9c2-build.log`, `** TEST BUILD SUCCEEDED **`, 00:22:13 → 00:22:30). The six `.caf` in that `Mornix.app` carried the
mtime **00:20** — that is what `ls -la` printed at the time. The DerivedData had been empty at 00:19:40 (`total 0`), and the
only builds before 00:21 were #1 (00:19:45 → 00:20:05) and #2 (00:20:59 → 00:21:06), both of which exited 65 (§1.1). So
the files were put there by a build that then failed. I did not keep those two builds' logs — the `build.log` path was
overwritten at each attempt and holds only #6 — so **how** a failed build came to copy its resources is not something I read
off a log; the plain reading is that the copy step and the compile step are independent and the copy had finished first.
What is observed: the files were there at 00:22:52 with an 00:20 mtime, six of them, md5 as above.
Every later build found them up to date: the successful build's own log has **0 `CpResource`** lines and 127 `SwiftCompile`;
it compiled and did not copy. So the find and the md5s above are of files the first minute of the session put there, not of
the last build — and they were read again, same six, same md5s, on M5's product, which **did** copy all six afresh after
they had been deleted (§5.3: `CpResource` ×6, mtime 00:34:32, `cmp`-identical). Two products, one answer.

The second reading matters for a reason the first cannot meet: a find on a `Mornix.app` that earlier builds have written
into shows what is there, not what the last build put there (§5.2, the stale product). **The reading that does meet it is
M3b's and M5's**: fresh DerivedData or deleted-then-recopied, build time stated.

## 5. Mutations

Each: apply → run only the named tests → record → restore → `git diff` empty and md5 back. Baseline md5 before the first
mutation: `AlarmRecord.swift f97d00e9…`, `AlarmScheduler.swift 630e5064…`, `gen-project.py 722fca66…`, `dawn.caf 9792fbc9…`,
`project.pbxproj 01d04e56…`. M1–M5 were made on `9d82231`, i.e. before §3.3 moved U2's line 155 to 162. **M3b** was made
later, at the coordinator's ruling, on `f3899bd` — the same source tree plus this report — in a fresh DerivedData (5.2).

| | Mutation | Brief says must fail | Result | The lines |
|---|---|---|---|---|
| M1 | `makeConfiguration` does not pass `sound:` | T6 | **Survived** | `✔ Test "each of the six sounds maps to AlertSound.named(<file name>)" passed`; `Test run with 1 test … passed`. `AlarmScheduler.swift` was recompiled (`SwiftCompile … AlarmScheduler.swift` in the log). Expected — see 5.1. |
| M2 | `bundleFileName` returns `rawValue + ".caf"` | T3 | **Killed** | `AlarmSoundTests.swift:55:13: Expectation failed: url != nil` — `url → nil: dawn.caf.caf is not in Bundle.main` (6 issues); T2 too: `:38:13` `sound.bundleFileName == sound.rawValue` and `:40:13` `hasSuffix(".caf") == false` (12 issues) |
| M3 | `dawn.caf` moved out of `Sounds/`, generator not run | T3, the find | **Neither — the build failed, T3 did not run. Not a kill** | `error: …/Mornix/Resources/Sounds/dawn.caf: No such file or directory (in target 'Mornix')`; `Testing cancelled because the build failed.` xcresult: `totalTestCount 0`. See 5.2. |
| **M3b** | `dawn.caf` left on disk; only its **Resources-phase line** deleted from `project.pbxproj`; generator not run | — (added on ruling; this is the mutation the brief's M3 meant) | **Killed — by T3** | `✘ Test "the six sound files are in the app bundle" recorded an issue at AlarmSoundTests.swift:55:13: Expectation failed: url != nil` → `↳ dawn.caf is not in Bundle.main` → `url → nil`; `failed … with 1 issue`; xcresult `totalTestCount 1, failedTests 1`. The find lists **5**. See 5.2. |
| M4 | `nameKey` hard-coded `"sound.system"` | T2, T7, U2 | **Killed** | T2 `AlarmSoundTests.swift:37:13: Expectation failed: sound.nameKey == "sound.\(sound.rawValue)"` (6 issues); T7 `LocalizationTests.swift:508:9`; U2 `AlarmSoundUITests.swift:155: XCTAssertEqual failed: ("Default") is not equal to ("Birdsong")` |
| M5 | `.caf` line removed from `FILE_TYPES`, generator re-run | the find → T3 | **Survived** | Swift Testing: `✔ Test "the six sound files are in the app bundle" passed after 0.001 seconds.`; `✔ Test run with 1 test in 1 suite passed after 0.004 seconds.` (`/tmp/m9c2-m5.log:221`, `:223`). Six `CpResource … .caf` in the log; the find lists six. See 5.3. |

### 5.1 M1 — a gap in the brief's design, reported as found

T6 verifies `parts.sound`, and `parts.sound` is built in `buildParts` — removing the line that hands it to
`AlarmManager.AlarmConfiguration.init` in `makeConfiguration` cannot change it. The brief's own fallback ("if the fake
cannot read `sound`, verify `parts.sound` and state the limit") is what T6 does. `AlarmConfiguration<Metadata>` has `init`
and two static factories only (`AlarmKit.swiftinterface:256-260`): no `sound` getter, not `Equatable`, so what the fake
receives cannot be read either. **Whether `makeConfiguration` passes `parts.sound` to `AlarmConfiguration.init` cannot be
verified on the simulator.** Nothing in product code was changed to plug this (§10).

### 5.2 M3 and M3b — the brief's M3 is a build failure; M3b is the one T3 kills

**M3 as written — build failure, not a test failure.** The brief: move the file, do not run the generator → "T3 and the C2-1
find fail". What happened, `/tmp/m9c2-m3.log`, `/tmp/m9c2-m3.xcresult`, 00:31:52 → 00:31:58:

```
error: /Users/chenkaiyuan/code/github/Mornix/Mornix/Resources/Sounds/dawn.caf: No such file or directory (in target 'Mornix' from project 'Mornix')
	Testing cancelled because the build failed.
```

`xcodebuild exit=65`; the xcresult says `result: unknown`, `totalTestCount 0`, `passedTests 0`, `failedTests 0`. **T3 did
not run.** Nothing here is a kill, and this report does not call it one: no test failed, because no test started.

Why it cannot go any other way: `dawn.caf` is registered four times in `project.pbxproj` — `PBXBuildFile` (`:76`),
`PBXFileReference` (`:232`), a child of the `Sounds` group (`:591`), and an entry of the app target's **Resources phase**
(`:911`) — and the phase entry is what makes `CpResource` a build step. A file that the project names and the disk lacks
stops the build. So M3 as written shows something real, and something earlier than a test: **a file that is registered but
missing from disk does not build** — a gate in front of the tests, not behind them. It is not the evidence the brief wanted,
which is that T3 catches a file that *is* on disk and is *not* in the bundle. The repo has the precedent: C1's M7, "does not
compile … no test ran" (`m9c1-report.md`, its mutation table, M7).

**A stale product, noted.** After that failed build the C2-1 find on `/tmp/m9c2-dd/…/Mornix.app` still listed **six** `.caf`,
`dawn.caf` among them — files copied into that `Mornix.app` by the session's **first** build (mtime 00:20; see §4 on how they
got there) and untouched since, because no build between had needed to copy them and this one had stopped before the copy
step. A find on a DerivedData that earlier runs have written into proves nothing about the run just made. This is why M3b
was run in a fresh DerivedData and why §4 states when its product was made.

**M3b — the mutation the brief's M3 meant; killed by T3.** Done at the coordinator's ruling (both: record M3 as it is, *and*
add M3b). `dawn.caf` left on disk, byte for byte (md5 `9792fbc90c1d8b239493b7882f26fbc9`, `cmp` with the coordinator's source
folder: identical). Only the Resources-phase line deleted — `F3B23D6CEA91CD507E2B03CF /* dawn.caf in Resources */,`, at
`:911` at `f3899bd` (`:909` at `097a1ea`; the ID is the generator's, derived from the path). The `PBXBuildFile`, the
`PBXFileReference` and the group child stay. **The generator was not run.** `git diff --numstat` → `0 1`; the four kinds of
registration counted after the edit: `1 / 1 / 1 / 0`.

*How the find was made to read this run's product.* Not by deleting the old `Mornix.app` — by never sharing a DerivedData
with an earlier run. `/tmp/m9c2-dd-m3b` was `rm -rf`'d, `mkdir`'d, and listed (`total 0`; `find … -name Mornix.app` → 0)
before the run. DerivedData born 02:16:06; `Mornix.app` born 02:16:08; the xcresult's own `startTime` 02:16:07 and
`finishTime` 02:16:57; the command 02:16:06 → 02:16:58. One `Mornix.app` under that DerivedData. `/tmp/m9c2-dd`, the one the
stale find had read, was not touched and was not used.

| | Expected (the coordinator's) | Got |
|---|---|---|
| build | succeeds — the file exists, it is just not copied | succeeded: no `Testing cancelled`, no `error:`; the tests ran |
| T3 | red | **red** — `✘ Test "the six sound files are in the app bundle" recorded an issue at AlarmSoundTests.swift:55:13: Expectation failed: url != nil` / `↳ dawn.caf is not in Bundle.main` / `↳ url → nil` / `failed after 0.009 seconds with 1 issue` |
| xcresult | — | `result: Failed`, `totalTestCount 1`, `failedTests 1`, `passedTests 0`; `xcodebuild exit=65` |
| the find | **5** | **5** — `birdsong breeze chime cockcrow sunrise`; `dawn.caf` nowhere in the bundle |
| `CpResource … dawn.caf` | — | 0 lines (each of the other five: 1); the only line in the whole log that names `dawn.caf` is T3's own failure message |

```
✘ Test "the six sound files are in the app bundle" recorded an issue at AlarmSoundTests.swift:55:13: Expectation failed: url != nil
↳ dawn.caf is not in Bundle.main
↳ url != nil → false
↳   url → nil
✘ Test "the six sound files are in the app bundle" failed after 0.009 seconds with 1 issue.
✘ Test run with 1 test in 1 suite failed after 0.013 seconds with 1 issue.
```

**One issue**, for the one file that was dropped: T3 reports per file, so the count itself says which file is missing. The
other five are in the bundle, each `cmp`-identical to its source; `SOUNDS-LICENSE.md` (472 bytes) is there too.

**M3b against M5.** Both leave the file on disk and the build green, and they are not the same change:

| | M5 | M3b |
|---|---|---|
| what is wrong | the generator does not know the `.caf` **type** | nothing is wrong with the file or its type |
| what was edited | `FILE_TYPES` in `gen-project.py`, then the generator re-run | the Resources-phase line in `project.pbxproj`; generator not run |
| effect on the project file | `lastKnownFileType` `audio.xcaf` → `text` on six `PBXFileReference`s — `6 insertions(+), 6 deletions(-)` in `project.pbxproj`, nothing removed | one line removed from the copy list; `lastKnownFileType` still `audio.xcaf` |
| is the file in the copy list | **yes** | **no** |
| `CpResource` | six | five |
| T3 | passes (nothing observable changed) | **fails** |
| the find | 6 | 5 |
| verdict | survives — the line guards no behaviour | **killed** — T3 does what it is for |

**M3b against M3.** M3 takes the file off the disk: the build stops, no test runs. M3b takes the file out of the copy list
only: the build succeeds and T3 is the thing that notices. M3b, not M3, is the evidence that T3 is worth having.

Restored after M3b: `git checkout -- Mornix.xcodeproj/project.pbxproj` → `git diff` 0 lines; the generator run twice, md5
`e064aca3be44a3fb9b7e1ec7d7d23e92` before and after each; `git status --porcelain` empty. All four `dawn.caf` lines are back
(`:76`, `:232`, `:591`, `:911`).

### 5.3 M5 — survives; `FILE_TYPES` is a label

The brief: remove the `.caf` line, re-run the generator → "the files do not go into the bundle → T3 fails". It does not
happen, and the generator says why before any run does:

- `gen-project.py:281` — `phase = "Sources" if path.endswith(".swift") else "Resources"`. **Whether a file is put in the
  Resources phase looks at `.swift` and nothing else**; `FILE_TYPES` is not consulted.
- `gen-project.py:164-167` — `file_type()` returns `FILE_TYPES.get(os.path.splitext(path)[1], "text")`. `FILE_TYPES` fills
  `lastKnownFileType` only, and an unknown extension is not an error: it falls back to `text`.

So after the mutation the six `.caf` are still registered — six `PBXBuildFile`, six Resources-phase entries — with
`lastKnownFileType = text` instead of `audio.xcaf`. The generator's own diff after it was re-run: `project.pbxproj | 12
++++++------`, `2 files changed, 6 insertions(+), 7 deletions(-)` — six labels changed in the project file (6 + 6), the
`.caf` line of `FILE_TYPES` gone (the seventh deletion), **nothing removed from the project file**. The six `PBXBuildFile`
lines were read back at the time and were the unmutated ones. The build (`/tmp/m9c2-m5.log`):

```
CpResource /tmp/m9c2-dd/Build/Products/Debug-iphonesimulator/Mornix.app/dawn.caf /Users/chenkaiyuan/code/github/Mornix/Mornix/Resources/Sounds/dawn.caf (in target 'Mornix' from project 'Mornix')
    cd /Users/chenkaiyuan/code/github/Mornix
    builtin-copy -exclude .DS_Store … -resolve-src-symlinks /Users/chenkaiyuan/code/github/Mornix/Mornix/Resources/Sounds/dawn.caf /tmp/m9c2-dd/Build/Products/Debug-iphonesimulator/Mornix.app/dawn.caf
```

six times, once per file. The step is `CpResource` and the command under it is `builtin-copy`: a byte-for-byte copy, the
same step as with the `audio.xcaf` label. The label did not select a different rule. T3, from the same log — Swift Testing,
whose lines are separate from XCTest's `Executed 0 tests` at the end of the log (that count is the XCTest half, and there
is no XCTest test in this run):

```
✔ Test "the six sound files are in the app bundle" passed after 0.001 seconds.
✔ Suite "AlarmSound" passed after 0.001 seconds.
✔ Test run with 1 test in 1 suite passed after 0.004 seconds.
```

The six stale `.caf` had been deleted from `Mornix.app` before the run (`rm -f "$APP"/*.caf` → `remaining: 0`), so the six
the run produced were produced by that run; the xcresult: `totalTestCount 1, passedTests 1`. **Survived.**

That run's product is still on disk and I compared it myself, so this is my evidence and not only the coordinator's (who
had `cmp`'d `dawn.caf` and `chime.caf` before ruling): the six `.caf` under `/tmp/m9c2-dd/Build/Products/Debug-iphonesimulator/Mornix.app/`
carry the copy time **00:34:32**, inside M5's run (00:34:26 → 00:34:43), and the three later runs on that DerivedData
(`se`, `tui2`, `se-final`) contain **0** `CpResource … .caf` lines — they found the files up to date and did not copy again —
so these are M5's copies. Each is `cmp`-identical to the repo source and to the coordinator's source folder; md5 = the
brief's table for all six:

| File | copied | Size | md5 | `cmp` repo | `cmp` coordinator's |
|---|---|---|---|---|---|
| `dawn.caf` | 00:34:32 | 484,096 | `9792fbc90c1d8b239493b7882f26fbc9` | identical | identical |
| `chime.caf` | 00:34:32 | 388,096 | `7cb236d5308bec2d642254eeaac5794d` | identical | identical |
| `birdsong.caf` | 00:34:32 | 484,096 | `5efb0e9ad9e1c1f4e54875aec32c1f40` | identical | identical |
| `sunrise.caf` | 00:34:32 | 484,096 | `b13744ac63795970369e419afbeb1ada` | identical | identical |
| `cockcrow.caf` | 00:34:32 | 436,096 | `968f3f5b215196fa4eb48733f3f36f55` | identical | identical |
| `breeze.caf` | 00:34:32 | 484,096 | `142d256d8720ef07cb61c31886bb0d03` | identical | identical |

A `text` label triggered no conversion.

What this means: **the `".caf": "audio.xcaf"` line of C2-1 decides the type label only — not whether the file ships, and not
what is copied.** Its value in the repo is that Xcode's file list shows the right type. It carries no observable behaviour,
so **no test protects it and none is needed**; a test asserting on the project file's text would be a guard over a label.
Nothing was added. **This is an erratum of the brief (§9), not a product defect**: C2-1's goal — six files in the bundle,
md5 for md5 — is met, with or without the line.

### 5.4 Revert proof

After M5, `git checkout` of `gen-project.py`, the generator re-run, and every file re-hashed: `git diff` 0 lines; `AlarmRecord.swift
f97d00e95c02283dd55d843dffd156fc`, `AlarmScheduler.swift 630e50647de53b43484de3f84f922c3a`, `gen-project.py
722fca66492169aed1d08fb72d823a28`, `dawn.caf 9792fbc90c1d8b239493b7882f26fbc9`, `project.pbxproj 01d04e56d0c76a3f18b5971893ff28b9`,
`Mornix.xcscheme 1d20142590146f026a684934fb45e2a9` — each equal to its value before the first mutation. No `__pycache__`.

After M3b (5.2), the same five files re-hashed against the same baseline: `AlarmRecord.swift f97d00e9…`, `AlarmScheduler.swift
630e5064…`, `gen-project.py 722fca66…`, `dawn.caf 9792fbc9…` all equal; `project.pbxproj e064aca3be44a3fb9b7e1ec7d7d23e92`,
which is the generated file with this report in it (two lines more than `01d04e56…`, §8) and equal to its value before M3b;
`Localizable.xcstrings fdce7e27e915efdd9cc0f67d3e5f2444`, unchanged. No `__pycache__` in `scripts/`.

## 6. Screenshots — SE, looked at one by one

`docs/reports/m9c2-screenshots/`, 14 files, 750×1334, no alpha, written by `AlarmSoundUITests` in the run of §1's tree
(`097a1ea`) and pulled from the runner's `Documents/m9c2-sounds/`. Light theme unless named dark. What each shows:

| File | What I see |
|---|---|
| `editor-sound-menu-en.png` | Edit Alarm, Menu open. Seven rows top to bottom: Default, Dawn, Morning chime, Birdsong, Sunrise, Rooster, Morning breeze — all seven read off the picture. The popover lies wholly inside the screen (its rows span y 134.5–428.5 pt of 667, read from the test's log), not clipped by the sheet's top edge. It covers the Sound row's own value. |
| `editor-sound-menu-zh.png` | Same in Simplified Chinese: 默认, 拂晓, 晨钟, 鸟鸣, 日出, 晨鸡, 晨风 — all seven inside the screen. |
| `editor-sound-menu-zh-Hant.png` | Traditional: 預設, 拂曉, 晨鐘, 鳥鳴, 日出, 晨雞, 晨風 — all seven inside the screen. |
| `editor-sound-menu-fit-zh-Hant.png` | U4's own capture of the same open Menu (the frame assertions of U4 were made on this screen). Same picture as the previous file. |
| `editor-sound-menu-dark-en.png` | Dark theme, English: same seven rows, light text on a dark popover, every row legible; inside the screen. |
| `editor-before-en.png` | Menu closed. Rows Repeat / Weekdays, Label / Work, **Sound / Birdsong** (one line, chevron at the right), Snooze on, 15 min. |
| `editor-sunrise-en.png` | After picking Sunrise: **Sound / Sunrise**, one line, nothing moved or overlapped. |
| `editor-sunrise-zh.png` | 铃声 / 日出, one line. |
| `editor-sunrise-zh-Hant.png` | 鈴聲 / 日出, one line. |
| `editor-sunrise-reopened-en.png` | Saved, the list opened, the same alarm reopened: **Sound / Sunrise** — the choice persisted. |
| `list-birdsong-en.png` | List as seeded (`-mxSeed three`). First card 07:00, Work, toggle on, meta **"Weekdays · Birdsong" on one line**. No status pill on an enabled alarm, so no pill is pushed to a third line. Second card 09:30 Weekend off, "Weekends · Default". |
| `list-birdsong-zh.png` | 周一至周五 · 鸟鸣, one line. |
| `list-birdsong-zh-Hant.png` | 平日 · 鳥鳴, one line. |
| `list-sunrise-en.png` | After U2's save: **"Weekdays · Sunrise"** on one line. |

U4's numbers, from the same log: every row at x 62.5–312.5 (screen 375 wide); the last row's bottom at 428.5 pt (en) and
446.5 pt (zh, zh-Hant) against a 667 pt screen; the last row `isHittable` in all three languages and in the dark theme. The
meta line's frame is 16 pt high in zh and zh-Hant (`'周一至周五 · 鸟鸣'`, `'平日 · 鳥鳴'`) — one line.

The run wrote 16 captures; 14 are kept. Two were byte-identical to another (`editor-sound-menu-fit-en` = `editor-sound-menu-en`,
`editor-sound-menu-fit-zh` = `editor-sound-menu-zh` — U1 and U4 open the same Menu), so the `-fit-` copy of each is dropped.
`editor-sound-menu-fit-zh-Hant.png` was not byte-identical to `editor-sound-menu-zh-Hant.png` (it encodes the same picture
differently); both are kept, so U4's own capture is in the folder.

## 7. Existing tests changed

| File:line | Was | Now | Why |
|---|---|---|---|
| `MornixTests/LocalizationTests.swift:419` | `keys.count == 144` | `== 150`; comment `+ 6 sound.* (M9-C2)` | six new keys |
| `MornixUITests/AccessibilityUITests.swift:241-242` `scrimmedEditorLabels` | `[… "Default", "Once"]` | `+ "Dawn", "Morning chime", "Birdsong", "Sunrise", "Rooster", "Morning breeze"` | seed `three`'s first alarm now shows Birdsong in the editor; the scrim suppression tells values by label. `:250` `snoozeMetaPrefixes` untouched. |
| `MornixTests/AlarmSchedulerTests.swift:1` | `import AlarmKit` | `+ import ActivityKit` | T6 names `ActivityKit.AlertConfiguration.AlertSound` |

Greps the brief asked for, with its result: `AlarmSound.allCases` / `allCases == [.system]` — no assertion on the old
single case (the hits are the new T1, the new T7, the editor's `ForEach`, a comment). `Every day · Default` / `每天 · 默认` /
`每天 · 預設` — `AlarmPresentationTests.swift:218-219` only (a record it builds itself) and a comment; **no test reads the
seed's first meta line.** `"Default"` in the test targets — `AccessibilityUITests.swift:241` (handled) and the new UI test's
row list.

Not changed, as the brief says: `AlarmEditorView.swift`'s Menu code, `AlarmPresentation.swift:95`, every
`AlarmRecord(… sound: .system)` in the tests, `AlarmFlowUITests.swift`'s `("mx.editor.sound", "Sound")`,
`DynamicTypeUITests.swift`'s meta collection, `AlarmPresentationTests.swift:210-225`.

## 8. Generators, project file

- `python3 scripts/gen-strings.py` twice: `wrote …/Localizable.xcstrings: 150 strings x 3 languages`; md5
  `fdce7e27e915efdd9cc0f67d3e5f2444` before, after the first and after the second run. The seven `sound.*` rows read back
  from the file are the brief's, verbatim, in en / zh-Hans / zh-Hant.
- `PYTHONDONTWRITEBYTECODE=1 python3 scripts/gen-project.py` twice: `152 file refs, 115 build files, 4 targets`; md5
  `01d04e56d0c76a3f18b5971893ff28b9` before, after the first and after the second run — at `097a1ea`, before this report
  existed. Run twice more with this report in place: `153 file refs`, md5 `e064aca3be44a3fb9b7e1ec7d7d23e92` after both —
  the delivered project file. `Mornix.xcscheme` md5 `1d20142590146f026a684934fb45e2a9`, unchanged. No `__pycache__` left
  in `scripts/`.
- `Localizable.xcstrings`: +132 lines, no removal.

**`project.pbxproj`, every added line** — `git diff --numstat 423cc79..<tip>` → **+50 / −0**: 48 at `097a1ea` plus the two
this report adds. The brief §6-6 says 38; the coordinator's correction says 50; 50 is what it is. By kind:

| Kind | Lines | Count |
|---|---|---|
| six `.caf`, 4 each: `PBXBuildFile`, `PBXFileReference`, child of the `Sounds` group, Resources-phase entry | #2–7, #11–16, #25–30, #41–46 | 24 |
| `SOUNDS-LICENSE.md`, 4: the same four — it is in the Resources phase, as §7 of the brief says is right | #1, #10, #24, #40 | 4 |
| `gen-alarm-sounds.py`: `PBXFileReference`, child of the `scripts` group | #19, #39 | 2 |
| `AlarmSoundTests.swift`, `AlarmSoundUITests.swift`, 4 each: `PBXBuildFile`, `PBXFileReference`, group child, Sources-phase entry | #8–9, #17–18, #37–38, #47–48 | 8 |
| the new `Sounds` group: its own block (13 lines, one of them the blank separator after the children) + its one line as a child of the `Resources` group | #20–36 | 14 |
| this report: `PBXFileReference` + child of the `docs/reports` group | #49–50 | 2 |
| **total** | | **50** |

In file order, as `git diff -U0 423cc79..<the tip commit> -- Mornix.xcodeproj/project.pbxproj | grep '^+'` gives them
once this report is committed (the object IDs are the generator's, derived from the path):

```
 1  4B500BDACC70F99FC622F15C /* SOUNDS-LICENSE.md in Resources */ = {isa = PBXBuildFile; fileRef = FADDFF7AC2C599272D5E40DC /* SOUNDS-LICENSE.md */; };
 2  D58E817EADD1C9702BB5F9B7 /* birdsong.caf in Resources */ = {isa = PBXBuildFile; fileRef = A896EE8059A730CB82BE2C78 /* birdsong.caf */; };
 3  2F723225A06C160379773B0D /* breeze.caf in Resources */ = {isa = PBXBuildFile; fileRef = D1510FE1B4B912D28FFA7C92 /* breeze.caf */; };
 4  EDD47FB83A37DFD3496E51D6 /* chime.caf in Resources */ = {isa = PBXBuildFile; fileRef = 00EE1E4B95FF320D1084CF9C /* chime.caf */; };
 5  10481BC7827E50BA8A5A044D /* cockcrow.caf in Resources */ = {isa = PBXBuildFile; fileRef = 9606D9CFB785EA968F6D8182 /* cockcrow.caf */; };
 6  F3B23D6CEA91CD507E2B03CF /* dawn.caf in Resources */ = {isa = PBXBuildFile; fileRef = 732F31351DE8EC3D5262D384 /* dawn.caf */; };
 7  F9C2314C7FDC23734921EAC9 /* sunrise.caf in Resources */ = {isa = PBXBuildFile; fileRef = 5E39A5B3009CC93247E68DCA /* sunrise.caf */; };
 8  A970131794EC6C58A98947F2 /* AlarmSoundTests.swift in Sources */ = {isa = PBXBuildFile; fileRef = 4C863C7CB13181428C006BE5 /* AlarmSoundTests.swift */; };
 9  DDB8FCE64D4B2AC2D5F8F45D /* AlarmSoundUITests.swift in Sources */ = {isa = PBXBuildFile; fileRef = 3B47285E18F5DE58A3736DED /* AlarmSoundUITests.swift */; };
10  FADDFF7AC2C599272D5E40DC /* SOUNDS-LICENSE.md */ = {isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; path = "SOUNDS-LICENSE.md"; sourceTree = "<group>"; };
11  A896EE8059A730CB82BE2C78 /* birdsong.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "birdsong.caf"; sourceTree = "<group>"; };
12  D1510FE1B4B912D28FFA7C92 /* breeze.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "breeze.caf"; sourceTree = "<group>"; };
13  00EE1E4B95FF320D1084CF9C /* chime.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "chime.caf"; sourceTree = "<group>"; };
14  9606D9CFB785EA968F6D8182 /* cockcrow.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "cockcrow.caf"; sourceTree = "<group>"; };
15  732F31351DE8EC3D5262D384 /* dawn.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "dawn.caf"; sourceTree = "<group>"; };
16  5E39A5B3009CC93247E68DCA /* sunrise.caf */ = {isa = PBXFileReference; lastKnownFileType = audio.xcaf; path = "sunrise.caf"; sourceTree = "<group>"; };
17  4C863C7CB13181428C006BE5 /* AlarmSoundTests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "AlarmSoundTests.swift"; sourceTree = "<group>"; };
18  3B47285E18F5DE58A3736DED /* AlarmSoundUITests.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "AlarmSoundUITests.swift"; sourceTree = "<group>"; };
19  CD81A17922E5F76D67D137B1 /* gen-alarm-sounds.py */ = {isa = PBXFileReference; lastKnownFileType = text; path = "gen-alarm-sounds.py"; sourceTree = "<group>"; };
20      8D9DAE3853240F17A86CE8BC /* Sounds */,
21  8D9DAE3853240F17A86CE8BC /* Sounds */ = {
22      isa = PBXGroup;
23      children = (
24          FADDFF7AC2C599272D5E40DC /* SOUNDS-LICENSE.md */,
25          A896EE8059A730CB82BE2C78 /* birdsong.caf */,
26          D1510FE1B4B912D28FFA7C92 /* breeze.caf */,
27          00EE1E4B95FF320D1084CF9C /* chime.caf */,
28          9606D9CFB785EA968F6D8182 /* cockcrow.caf */,
29          732F31351DE8EC3D5262D384 /* dawn.caf */,
30          5E39A5B3009CC93247E68DCA /* sunrise.caf */,
31
32      );
33      name = "Sounds";
34      path = "Sounds";
35      sourceTree = "<group>";
36  };
37      4C863C7CB13181428C006BE5 /* AlarmSoundTests.swift */,
38      3B47285E18F5DE58A3736DED /* AlarmSoundUITests.swift */,
39      CD81A17922E5F76D67D137B1 /* gen-alarm-sounds.py */,
40      4B500BDACC70F99FC622F15C /* SOUNDS-LICENSE.md in Resources */,
41      D58E817EADD1C9702BB5F9B7 /* birdsong.caf in Resources */,
42      2F723225A06C160379773B0D /* breeze.caf in Resources */,
43      EDD47FB83A37DFD3496E51D6 /* chime.caf in Resources */,
44      10481BC7827E50BA8A5A044D /* cockcrow.caf in Resources */,
45      F3B23D6CEA91CD507E2B03CF /* dawn.caf in Resources */,
46      F9C2314C7FDC23734921EAC9 /* sunrise.caf in Resources */,
47      A970131794EC6C58A98947F2 /* AlarmSoundTests.swift in Sources */,
48      DDB8FCE64D4B2AC2D5F8F45D /* AlarmSoundUITests.swift in Sources */,
49  A63A7818ADD5A5BBF0496014 /* m9c2-report.md */ = {isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; path = "m9c2-report.md"; sourceTree = "<group>"; };
50      A63A7818ADD5A5BBF0496014 /* m9c2-report.md */,
```

The screenshots are not registered in the project file (as `m9c1-screenshots` is not), so the 14 PNGs add no line.

## 9. Brief errata — where the brief was wrong

Four of these the coordinator has ruled on and owns ("all four are my mistakes in writing the brief; write them as they
are"): 1–4. They are written as they are.

1. **pbxproj: the brief says 38; it is 50.** The coordinator's arithmetic in §6-6 left two things out or short: the new
   `Sounds` group — its own block plus its line in the `Resources` group, 14 lines (the coordinator's correction says 12; the
   block has a blank separator line after its children, so it is 13 + 1) — and `SOUNDS-LICENSE.md`, which the brief counts
   as 2 lines but which has 4, since it is in the Resources phase (the brief's own §7 says that is right). So: 24 (six
   `.caf`) + 4 (the licence) + 2 (the generator script) + 8 (two test files) + 14 (the group) + 2 (this report) = **50**. At
   `097a1ea` it is 48; the last two are this report's. §8.
2. **M1: the brief's mutation table first said T6 must fail. It cannot.** T6 verifies `parts.sound`, which is built in
   `buildParts`; the line M1 removes is in `makeConfiguration`. `AlarmConfiguration` has no `sound` getter and is not
   `Equatable` (`AlarmKit.swiftinterface:256-260`). **Survived**, as the coordinator's 00:40 correction predicted. §5.1.
3. **M3: the brief says "T3 and the find fail". It is a build failure, not a test failure.** `.caf` is registered in the
   Resources phase, so `CpResource` is a build step; with the file off the disk the build stops — `No such file or
   directory`, `Testing cancelled because the build failed`, `totalTestCount 0` — and **T3 never runs**. It is not a kill and
   is not reported as one. What it does show is a different, earlier gate: a file registered but missing does not build.
   The find on a stale `Mornix.app` listed six, which proved nothing. The evidence the brief wanted is **M3b**, added on the
   coordinator's ruling: T3 red, the find 5. §5.2.
4. **M5: the brief says the files stop going into the bundle and T3 fails. They do not, and it passes.** The `.caf` line of
   `FILE_TYPES` is a label. `gen-project.py:281` decides the phase by `.swift` alone; `:164-167` use `FILE_TYPES` for
   `lastKnownFileType` only, with a `text` fallback. With the line removed the six files are still registered and still
   copied by `CpResource` / `builtin-copy`, byte for byte. **Survived.** Not a product defect — C2-1's goal is met — and no
   test is wanted: a label carries no behaviour to protect. §5.3.
5. **The first row's meta line is "Weekdays · Birdsong", not "Every day · Birdsong".** Seed `three`'s first alarm is
   `repeat: .weekdays` (`MornixApp.swift:527`), so §6-8's "Every day" — and `3b3448b`'s comment at `MornixApp.swift:521-522`
   — is wrong by that one word. In Chinese the log reads `周一至周五 · 鸟鸣` / `平日 · 鳥鳴`. It makes the English line
   shorter than the brief assumed, so nothing rests on it. The comment is `3b3448b`'s; I left product files alone
   (§10). *Coordinator's note, 2026-12-23:* ruled "change it" — one word, comment only — and, the agent having already
   finished, applied by the coordinator in `2815f8b`. The brief's §6-8 is corrected the same way.
6. **`AlertSound` needs `import ActivityKit`.** The brief gives the type path but not the import; `3b3448b` wrote the
   unqualified `AlertSound` in `buildParts`, which does not compile. §3.1.
7. **The brief's own §2 C2-4 asked for an experiment it could not run on the simulator** ("`named()` with or without the
   extension — decided by experiment"). What runs is T3: the file is found by the bare name with the `caf` extension. What
   the system's `AlertSound.named(_:)` does with the name is not observable here. §11.
8. **Two of the captures §6-8 asks for did not exist** in `3b3448b`'s tests (the English list as seeded; "after Sunrise, zh").
   Added to U2 and U3. §3.3, §6.
9. **The brief's row numbers for `dawn.caf` in `project.pbxproj` are those of `097a1ea`.** The coordinator's ruling cites
   `:76`, `:232`, `:590`, `:909`; with this report's two lines in the file they are `:76`, `:232`, `:591`, `:911`. The
   object IDs are unchanged.

## 10. On my own initiative — for the coordinator to veto

- §3.1, §3.2: the build fixes and the two test fixes. Within "fix tests and obvious typos"; no product logic changed.
- §3.3: two captures and one assertion (U3: the Menu says 日出 after picking it) in `AlarmSoundUITests`. Test-side only.
- A second full run on the final tree (`097a1ea`), so that §1's numbers belong to the commit that ships.
- §1.1: the serial-run audit from my transcript. Asked for by the coordinator; the five non-mine probe logs and the
  correction of my own `sandbox_apply → 0` sentence are mine.
- **M3b** was run only after the coordinator ruled on it ("both: record M3 as it is, and add M3b").
- **Not done, on the coordinator's ruling or for want of one:** (a) any product change to make M1 fail — not done, as
  instructed; (b) a test to protect the `".caf"` line of `FILE_TYPES` — **ruled: do not add** ("a test over a label that
  carries no behaviour is false protection"); (c) correcting the "Every day" comment at `MornixApp.swift:520-522` — a
  product file; put to the coordinator, ruled "change it" after this agent had finished, and changed by the coordinator
  (`2815f8b`).
- **Not done, on the coordinator's ruling:** a third full run on SE from fresh DerivedData. Offered by this agent; ruled
  "no — the coordinator runs the from-scratch full run on the 18 Pro against the final tip instead" (§11, last-but-one
  item, and §13).

## 11. Not verified

- **Whether the six sounds actually play on a device.** The simulator cannot schedule through AlarmKit, and nothing here
  plays audio. T3 shows the files are in the bundle; it does not show the system rings with them. **Device acceptance.**
- **What `AlertSound.named(_:)` does with the name — with or without the extension.** The app passes the bare name
  (`"dawn"`); T3 shows `Bundle.main.url(forResource: "dawn", withExtension: "caf")` finds the file, which is the
  `UNNotificationSound(named:)` convention the brief cites and not proof for `AlertSound`. (The brief says Apple's
  `AlertSound` documentation page is a 404; I did not check that myself.) If the system wants `"dawn.caf"`, the six alarms
  would fall back to the default sound on a device. **Device acceptance.**
- **Whether `makeConfiguration` passes `parts.sound` to `AlarmConfiguration.init`** (M1 survived). No getter, no
  `Equatable`; the only way to verify is the six sounds ringing on a device.
- **VoiceOver** of the seven-row Menu and of the meta line with a sound's name. Not run.
- **18 Pro.** Not touched: `testAlarmEditorDefault` and `testConfirmDeleteDefault`, which the scrimmed-label change
  (`AccessibilityUITests.swift:241`) is there to protect, **were not run on the device where they bite**; on the SE both
  are `Passed` (as are the other 22 of `AccessibilityUITests`). The coordinator's run decides.
- **`lastKnownFileType = audio.xcaf`** — what the type label affects, if anything, was not looked for. M5 survived: a
  `text`-typed `.caf` was copied into the bundle byte for byte. What the label changes in Xcode's own behaviour (the file
  list's type column, any editor it opens) is outside this report. That the line is needed for the files to ship is **not**
  an open question — it is settled, and the answer is no (§5.3).
- **Snooze-related code** was not touched and not re-verified beyond the full run.
- **A from-scratch build and full run of the exact tip.** Not done as such. What there is: (i) `se-final` (§1), an
  incremental run that compiled nothing, on binaries built from the same bytes (the chain in §1); (ii) `/tmp/m9c2-build.log`,
  a build of all 97 `.swift` files on `678c2ad`'s source, which is the tip minus two test files' later fixes; (iii) **M3b's
  build** (`/tmp/m9c2-m3b.log`), which *is* from scratch — empty DerivedData, all four targets, 97 source files, 0 `error:`,
  the only warning `main`'s `M8C1ZHTests.swift:152` — but of the tip **with one project-file line removed**. So the tip is
  known to build from scratch in every particular except that one line, and that line is a Resources-phase entry whose
  presence M5's run (§5.3) and `se-final` both exercised without error. A from-scratch build of the tip exactly as it ships,
  followed by a full run on fresh DerivedData, is not in this report. It was offered to the coordinator and **ruled: not on
  SE** — the coordinator runs it on the 18 Pro against the final tip; see §13.
- **The two `xcodebuild` processes the coordinator saw** (§1.1). Not explained. My own record shows 21 serial invocations
  with `pgrep` empty before each; where the two came from is not something I can see. *Coordinator's note:* the
  coordinator's own transcript holds no output for that observation either, so no timestamp exists to compare against;
  the agent's 21-invocation reconstruction stands and nothing was re-run on account of it.

## 12. Coordinator review

Independently of the agent's report: `git status` and the remote read before trusting it; the source diff against `main`
read line by line (product code, the three existing test files, the two new test files, both generators); both
generators re-run twice in the working tree **and** in an isolated `git archive` of the tip — `project.pbxproj`
`e064aca3…`, `Localizable.xcstrings` `fdce7e27…` (150 keys), `Mornix.xcscheme` `1d201425…`, identical everywhere,
`__pycache__` 0; the SE `xcresult` re-read from both full runs (§12.3); Apple's documentation opened for the `AlertSound`
API the brief had called undocumented (§12.2).

### 12.1 What the agent left open, and what was done

The agent pushed `e30a06a` and then ended (a model-side error while reading a screenshot, unrelated to the code) before
the coordinator's wrap-up instructions reached it, so three things it had put to the coordinator were done by the
coordinator:

- **The "Every day" comment** (§9-5, §10c): ruled *change it*; changed in `2815f8b` — one word, `MornixApp.swift:521`.
- **A third full run on SE from fresh DerivedData** (§11, next-to-last item): ruled *no*. The from-scratch full run is
  the coordinator's, on the 18 Pro, against the final tip (§12.4) — the evidence wanted, without another 41 minutes on
  the SE. The agent's disclosure in §1 stands as written.
- **The two `xcodebuild` processes the coordinator saw** (§1.1, §11): not explained by either side. The coordinator's own
  transcript holds no output for that observation, so there is no timestamp to compare against. The agent's
  reconstruction — 21 invocations, no two overlapping, `pgrep` empty before each — is the better record and is accepted;
  nothing was re-run on account of it.

### 12.2 `AlertSound.named(_:)` — the brief's "404" was wrong

The brief (§1) and §9-7 say Apple documents `AlertSound` only by a 404 page and one sentence. **Not so.** The page exists:
<https://developer.apple.com/documentation/activitykit/alertconfiguration/alertsound/named(_:)>, and the SDK's own
`ActivityKit.swiftmodule/arm64e-apple-ios.swiftdoc` carries the same text:

> **name** — The name of the sound file to use for the alert. Choose a file that's in your app's main bundle or the
> `Library/Sounds` folder of your app's data container.

What this settles: **where** the file must be — the main bundle is one of the two places, and C2-1 puts the six files
there (T3, M3b). What it does **not** settle: whether `name` includes the extension. Neither this page nor
`UNNotificationSound.init(named:)` ("The method chooses the first file it finds with the specified name") says. The app
passes the bare name (`"dawn"`), which is the convention of `UNNotificationSound` — but a convention is not a
specification, and so **this stays a device acceptance item** (§11, second item), not downgraded. If the device wants
`"dawn.caf"` instead, the six alarms would fall back to the default sound silently; the acceptance step is to ring a
`birdsong` alarm and listen for the difference from `Default`.

One comment carried the assumption as fact — `AlarmSoundTests.swift:39`, "The extension is not part of the name
`AlertSound.named` takes" — and was reworded in `48a6af5` to say what is known and what is not. Comment only.

### 12.3 What was re-read, and what it showed

- **Product code** (the whole diff under `Mornix/` except the six files): six `AlarmSound` cases, `nameKey` from the raw
  value, `bundleFileName` (`nil` for `.system`); `ConfigurationParts.sound`, built in `buildParts` by
  `bundleFileName.map { .named($0) } ?? .default`, passed by `makeConfiguration`; `import ActivityKit` (where `AlertSound`
  is declared — `ActivityKit.swiftinterface:359`, not AlarmKit). `AlarmEditorView` needed **no code change** — `soundField`
  already iterates `allCases` and resolves `nameKey` (`AlarmEditorView.swift:318-323`) — so the seven-row Menu is a
  consequence of the enum, not a special case. The debug seed's first alarm takes `sound: .birdsong`.
- **The trap the brief predicted** (§3, §7): that seed change turns the editor's sound value from `Default` into
  `Birdsong`, and `-mxEditor edit` opens exactly that alarm, so `AccessibilityUITests.scrimmedEditorLabels` would stop
  matching it and `testAlarmEditorDefault` / `testConfirmDeleteDefault` would go red **on the 18 Pro only** — the same
  trap C1 fell into. The six display names were added to that list (`AccessibilityUITests.swift:241-242`). Whether they
  hold is decided by the 18 Pro run alone; the SE cannot see the row (C1 report §12.1). **§12.4.**
- **Unit tests T1–T7** and **UI tests U1–U4**: every assertion read, and each bites — T2 asserts the name has *no*
  `.caf` suffix as well as the key and the file; T3 asserts `system.caf` is *not* in the bundle; T4 decodes a record as
  the app wrote it before C2; T6 asserts each sound is `named(file)` *and* not `.default`; T7 pins 18 strings verbatim
  and the key set; U2 picks the one sound the seed does *not* already play, saves, reads the list's meta line, reopens
  and reads it again; U4 bounds all seven rows inside the screen on the SE in three languages.
- **The `Sounds` group's line count** (§9-1): the agent is right that it is 14, not the coordinator's 12 — the block
  ends with a blank separator line the coordinator's count dropped, offset by a child line double-counted. The total, 50,
  was never in dispute.
- **SE numbers**: both `xcresult`s re-read with `xcresulttool` — `450 / 448 / 0 / 2`, unit 341, UI 109, the two expected
  failures the gated ones — matching §1. The agent's disclosure that `se-final` compiled nothing (§1) was checked against
  its own log and stands; it is why §12.4 is a from-scratch run.

### 12.4 Final run — the 18 Pro, from scratch, on the tip

The run §11 said was missing, made by the coordinator on the branch tip **`48a6af5`** (= `097a1ea` plus three comment-only
commits: the report and its two project-file lines, the seed comment, the T2 comment — no executable difference).

```
xcodebuild test -project Mornix.xcodeproj -scheme Mornix \
  -destination "id=FFD01FF8-2717-4A8B-966B-54A687CC6B2B" -derivedDataPath /tmp/m9c2-18pro-dd \
  -resultBundlePath /tmp/m9c2-18pro.xcresult -parallel-testing-enabled NO
```

Empty DerivedData, shown before the run (`mkdir` → `ls -la` → `total 0`); `pgrep -x xcodebuild` empty; `git status
--porcelain` empty; `HEAD` and both generator md5s printed in the same call that launched `xcodebuild`. 02:36:30 →
03:16:24, `xcodebuild exit=0`, `** TEST SUCCEEDED **`. `/tmp/m9c2-18pro.log`, `/tmp/m9c2-18pro.xcresult`.

**This one compiled.** `SwiftCompile` 139 step lines, `SwiftDriver` 47, `CpResource` 8 — six of them the `.caf` files,
copied into the 18 Pro's `Mornix.app` at 02:36 with the six md5s of §1's table, re-read from that bundle by the
coordinator. The from-scratch build of the tip, as it ships, is therefore on record.

`xcrun xcresulttool get test-results summary --path /tmp/m9c2-18pro.xcresult`:

```
result: Passed
totalTestCount: 450
passedTests: 449
failedTests: 0
expectedFailures: 1
skippedTests: 0
```

**450 = 341 unit + 109 UI, 449 passed / 0 failed / 1 expected failure** — the baseline `423cc79` (439 / 438 / 0 / 1) plus
the 11 new tests. Splits from the log: `✔ Test run with 341 tests in 30 suites passed after 5.792 seconds.` and
`Executed 109 tests, with 0 failures (0 unexpected) in 2326.076 seconds`. The one non-pass, the only one in the bundle, is
`LiveAlarmKitUITests.testGrantScheduleEditAndDeleteThroughRealAlarmKit()` — `Expected Failure`, the end-to-end gate. The
SE's second gate, `DynamicTypeUITests.testLongCityNameWrapsInsteadOfTruncating`, is an SE-only issue and **passed** here,
as on `main`.

**The two the review watches, and why.** The seed change turns the editor's sound value into `Birdsong`
(`AccessibilityUITests.swift:241-242` adds the six names to the scrim suppression's label list). On the 18 Pro:

| Test | Result | Duration |
|---|---|---|
| `AccessibilityUITests.testAlarmEditorDefault()` | Passed | 10 s |
| `AccessibilityUITests.testConfirmDeleteDefault()` | Passed | 17 s |

Both green. The whole `AccessibilityUITests` suite is 24 / 24. The trap C1 fell into (C1 report §12.1) did not open.

Warnings, by the brief's pattern, excluding `main`'s `M8C1ZHTests.swift:152`: **none.** The excluded one occurs once — as
it must in a run that recompiles that file, and as on `main`. Restarts `0`; `sandbox_apply` `0`; `Database is locked` `0`;
`error:` `0`.

Released to merge on this run.
