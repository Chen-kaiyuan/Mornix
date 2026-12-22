# M9-C2 — six bundled morning sounds (report)

Branch `feat/m9-c2-sounds`, based on `main` @ `423cc79`. **The source was written by `m9-c2-sounds` (`3b3448b`), which stopped
before any test run; the verification, the build and test fixes, the mutations, the screenshots and this report are by
`m9-c2-finish`.** Tested commit **`097a1ea`** (the source tree; this report is committed on top of it and adds only the
two project-file lines of §8). Logs `/tmp/m9c2-*.log`, results `/tmp/m9c2-*.xcresult`. Simulator: **SE only**
(`2605EAC5-D586-46F7-B730-F7172AA397E5`); the 18 Pro was not touched. Every number in §1 is read with
`xcrun xcresulttool get test-results summary` from the bundle named next to it.

## 1. Summary — SE full run (the delivered tree)

`pgrep -x xcodebuild` empty before the run; `git status --porcelain` empty, `HEAD = 097a1ea`; DerivedData `/tmp/m9c2-dd`,
made fresh at the start of the work (`rm -rf /tmp/m9c2-dd && mkdir /tmp/m9c2-dd && ls -la` → `total 0`) and used for every
run since; 01:22:53 → 02:03:37 (40m44s), `xcodebuild exit=0`, `** TEST SUCCEEDED **`. `/tmp/m9c2-se-final.log`,
`/tmp/m9c2-se-final.xcresult`.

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
Restarts: `grep -c "Restarting after unexpected exit"` → `0`. `sandbox_apply` → `0`.

An earlier full run on `9d82231` (before the two captures of §6 were added to U2 and U3) gave the same numbers — 450 / 448 /
0 / 2, `341 tests in 30 suites`, `Executed 109 tests` — `/tmp/m9c2-se.log`, `/tmp/m9c2-se.xcresult`, 00:35:34 → 01:15:00.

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

`xcodebuild build-for-testing` on fresh DerivedData: `** TEST BUILD SUCCEEDED **`, 0 errors (`/tmp/m9c2-build.log`).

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

## 5. Mutations

Each: apply → run only the named tests → record → restore → `git diff` empty and md5 back. Baseline md5 before the first
mutation: `AlarmRecord.swift f97d00e9…`, `AlarmScheduler.swift 630e5064…`, `gen-project.py 722fca66…`, `dawn.caf 9792fbc9…`,
`project.pbxproj 01d04e56…`. All made on `9d82231`, i.e. before §3.3 moved U2's line 155 to 162.

| | Mutation | Had to fail | Result | The lines |
|---|---|---|---|---|
| M1 | `makeConfiguration` does not pass `sound:` | T6 | **Survived** | `✔ Test "each of the six sounds maps to AlertSound.named(<file name>)" passed`; `Test run with 1 test … passed`. `AlarmScheduler.swift` was recompiled (`SwiftCompile … AlarmScheduler.swift` in the log). Expected — see 5.1. |
| M2 | `bundleFileName` returns `rawValue + ".caf"` | T3 | **Killed** | `AlarmSoundTests.swift:55:13: Expectation failed: url != nil` — `url → nil: dawn.caf.caf is not in Bundle.main` (6 issues); T2 too: `:38:13` `sound.bundleFileName == sound.rawValue` and `:40:13` `hasSuffix(".caf") == false` (12 issues) |
| M3 | `dawn.caf` moved out of `Sounds/`, generator not run | T3, the find | **Neither — the build failed, T3 did not run** | `error: …/Mornix/Resources/Sounds/dawn.caf: No such file or directory (in target 'Mornix')`; `Testing cancelled because the build failed.` xcresult: `totalTestCount 0`. See 5.2. |
| M4 | `nameKey` hard-coded `"sound.system"` | T2, T7, U2 | **Killed** | T2 `AlarmSoundTests.swift:37:13: Expectation failed: sound.nameKey == "sound.\(sound.rawValue)"` (6 issues); T7 `LocalizationTests.swift:508:9`; U2 `AlarmSoundUITests.swift:155: XCTAssertEqual failed: ("Default") is not equal to ("Birdsong")` |
| M5 | `.caf` line removed from `FILE_TYPES`, generator re-run | the find → T3 | **Survived** | `✔ Test "the six sound files are in the app bundle" passed`; six `CpResource … .caf` in the log; the find lists six. See 5.3. |

### 5.1 M1 — a gap in the brief's design, reported as found

T6 verifies `parts.sound`, and `parts.sound` is built in `buildParts` — removing the line that hands it to
`AlarmManager.AlarmConfiguration.init` in `makeConfiguration` cannot change it. The brief's own fallback ("if the fake
cannot read `sound`, verify `parts.sound` and state the limit") is what T6 does. `AlarmConfiguration<Metadata>` has `init`
and two static factories only (`AlarmKit.swiftinterface:256-260`): no `sound` getter, not `Equatable`, so what the fake
receives cannot be read either. **Whether `makeConfiguration` passes `parts.sound` to `AlarmConfiguration.init` cannot be
verified on the simulator.** Nothing in product code was changed to plug this (§10).

### 5.2 M3 — not what the brief says

The brief: move the file, do not run the generator → "T3 and the C2-1 find fail". In fact the project file still names
`dawn.caf`, so `CpResource` fails and **the build stops before any test runs**; and `Mornix.app` in DerivedData is the
previous build's, so the find still lists six (stale). So the literal M3 is "build failed", which is a stronger guard than a
red test — a file missing from disk cannot be shipped — but it is not the evidence the brief wanted, that T3 catches a file
that is on disk and not in the bundle. **This was sent to the coordinator for a ruling; no equivalent mutation was run
without it** (the candidate: leave the file, drop it from the Resources phase only).

### 5.3 M5 — not what the brief says

The brief: remove the line, re-run the generator → "the files do not go into the bundle → T3 fails". In fact
`gen-project.py:167` is `FILE_TYPES.get(ext, "text")`: an unknown extension is not an error, it falls back to `text`. The six
`.caf` stay registered in the Resources phase (six `PBXBuildFile`, six phase entries), `lastKnownFileType` becomes `text`
instead of `audio.xcaf` — 12 changed lines, nothing removed — and all six are copied into the bundle as before. The stale
`.caf` were deleted from `Mornix.app` first, to be sure. So **the `".caf"` line decides the type label only, not whether the
file ships**, and no existing test can kill M5. Not a product defect (C2-1's goal is met), but that line is unprotected.

### 5.4 Revert proof

After M5, `git checkout` of `gen-project.py`, the generator re-run, and every file re-hashed: `git diff` 0 lines; `AlarmRecord.swift
f97d00e95c02283dd55d843dffd156fc`, `AlarmScheduler.swift 630e50647de53b43484de3f84f922c3a`, `gen-project.py
722fca66492169aed1d08fb72d823a28`, `dawn.caf 9792fbc90c1d8b239493b7882f26fbc9`, `project.pbxproj 01d04e56d0c76a3f18b5971893ff28b9`,
`Mornix.xcscheme 1d20142590146f026a684934fb45e2a9` — each equal to its value before the first mutation. No `__pycache__`.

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

## 9. Brief errata — where the brief did not match

1. **pbxproj: 38 → 50.** §6-6 adds up to 38 and left two things out or short: the new `Sounds` group — its own block plus
   its line in the `Resources` group, 14 lines (the coordinator's correction says 12; the block has a blank separator
   line after its children, so it is 13 + 1) — and `SOUNDS-LICENSE.md`, which it counts as 2 lines but which has 4, since
   it is in the Resources phase (the brief's own §7 says that is right). So: 24 (six `.caf`) + 4 (the licence) + 2 (the
   generator script) + 8 (two test files) + 14 (the group) + 2 (this report) = **50**. At `097a1ea` it is 48; the last two
   are this report's.
2. **M1 cannot fail (the coordinator's correction 2).** T6 verifies `parts.sound`, built in `buildParts`; the line M1 removes
   is in `makeConfiguration`. `AlarmConfiguration` has no `sound` getter and is not `Equatable`. Survived, as predicted;
   §5.1 and §10.
3. **M3 does not do what §5 says.** Moving the file fails the build (`CpResource … No such file or directory`); no test
   runs. And the find on a stale `Mornix.app` still lists six. §5.2.
4. **M5 does not do what §5 says.** `FILE_TYPES` has a `text` fallback for unknown extensions, so the `.caf` stay
   registered and still ship; only `lastKnownFileType` changes. Survived. §5.3.
5. **The first row's meta line is "Weekdays · Birdsong", not "Every day · Birdsong".** Seed `three`'s first alarm is
   `repeat: .weekdays` (`MornixApp.swift:527`), so §6-8's "Every day" — and `3b3448b`'s comment at `MornixApp.swift:521-522`
   — is wrong by that one word. In Chinese the log reads `周一至周五 · 鸟鸣` / `平日 · 鳥鳴`. It makes the English line
   shorter than the brief assumed, so nothing rests on it. The comment is `3b3448b`'s; I left product files alone
   (§10).
6. **`AlertSound` needs `import ActivityKit`.** The brief gives the type path but not the import; `3b3448b` wrote the
   unqualified `AlertSound` in `buildParts`, which does not compile. §3.1.
7. **The brief's own §2 C2-4 asked for an experiment it could not run on the simulator** ("`named()` with or without the
   extension — decided by experiment"). What runs is T3: the file is found by the bare name with the `caf` extension. What
   the system's `AlertSound.named(_:)` does with the name is not observable here. §11.
8. **Two of the captures §6-8 asks for did not exist** in `3b3448b`'s tests (the English list as seeded; "after Sunrise, zh").
   Added to U2 and U3. §3.3, §6.

## 10. On my own initiative — for the coordinator to veto

- §3.1, §3.2: the build fixes and the two test fixes. Within "fix tests and obvious typos"; no product logic changed.
- §3.3: two captures and one assertion (U3: the Menu says 日出 after picking it) in `AlarmSoundUITests`. Test-side only.
- A second full run on the final tree (`097a1ea`), so that §1's numbers belong to the commit that ships.
- **Not done, deliberately:** (a) any product change to make M1 fail; (b) an equivalent M3; (c) a test to protect the
  `".caf"` line of `FILE_TYPES` (it would add an 8th unit test and move the count off the brief's 450); (d) correcting the
  "Every day" comment at `MornixApp.swift:520-522` — a product file. (b), (c) and (d) were put to the coordinator; none was
  done without a ruling.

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
- **`lastKnownFileType = audio.xcaf`** — what the type label affects, if anything (M5 survived; a `text`-typed `.caf`
  was copied into the bundle identically).
- **Snooze-related code** was not touched and not re-verified beyond the full run.
