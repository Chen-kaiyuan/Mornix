# M8 — fixing the `streamUpdates()` flake (report)

Branch `feat/m8-release`, based on `de246de`. One source file changed: `MornixTests/AlarmAuthorizationTests.swift` (+ this report's two `project.pbxproj` lines). Executor `m8a-flake`. Logs `/tmp/m8a-flake-logs/`.

## Root cause — read off the old log

`AlarmAuthorization`, its listener task and this suite are all `@MainActor`. The old test polled `auth.state` for
at most 5 s; in the failing M8a run (`/tmp/m8a-logs/test-pro-full.log`) *every* unit test reports `passed after
5.58x seconds` — one long synchronous job held the main actor ~5.6 s, so the listener could not run in the window.

## The fix — plan A (Observation's change callback)

`withObservationTracking` calls `onChange` once, synchronously, from inside the assignment, so the test waits
for the write itself. Two things had to be right: **(1) arm before the yield** — the tracker only reports
writes made after it is armed, and one `async` helper cannot "arm, let the caller yield, then wait" (its
`await` suspends first), so `armNextWrite` is synchronous and returns the signal; **(2) the wake-up must not
queue behind the main actor** — `onChange` yields into an `AsyncStream` off the main actor and the timeout task
is `Task.detached` (an earlier draft resumed a continuation from a `@MainActor` task, re-creating the bug).
`AsyncStream` buffers, so a write landing before the read is kept. The 60 s timeout is a safety net only.

## Diff (helper's doc comment omitted)

```diff
+import Observation
-    private func waitUntil(timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) async -> Bool { … }
+    private func armNextWrite<T: Observable, V>(of keyPath: KeyPath<T, V>, on object: T, timeout: TimeInterval = 60) -> AsyncStream<Bool> {
+        let (signal, source) = AsyncStream<Bool>.makeStream()
+        let arm = Task.detached {           // the safety net must not queue on the main actor either
+            try? await Task.sleep(for: .seconds(timeout))
+            source.yield(false); source.finish()
+        }
+        withObservationTracking { _ = object[keyPath: keyPath] } onChange: {
+            arm.cancel(); source.yield(true); source.finish()
+        }
+        return signal
+    }
-        fake.yieldAuthorization(.authorized)
-        let settled = await waitUntil { auth.state == .authorized }
-        #expect(settled, "the pushed authorization did not reach the state")
+        let write = armNextWrite(of: \.state, on: auth)
+        fake.yieldAuthorization(.authorized)
+        var signal = write.makeAsyncIterator()
+        let written = await signal.next()   // `Bool??`: outer nil = stream finished, false = timeout
+        #expect(written == .some(true), "the pushed authorization was never written to the state")
+        #expect(auth.state == .authorized, "the pushed authorization did not reach the state")
```

## Mutation check — fails when the product stops writing `state`

`AlarmUpdateListener.swift:72` → `_ = next`, SE, `-only-testing:MornixTests/AlarmAuthorizationTests` (`mutant-se-final.log`). Fails at the
safety net, does not hang; the other 10 tests passed. Product file restored from a copy (md5 `5c82b60b4fa0871ff7b13dc3cc6c4386` before/after), `git diff -- Mornix/Core` empty.
```
✘ Test "the stream pushes update the state" recorded an issue at AlarmAuthorizationTests.swift:120:9: Expectation failed: written == .some(true)
↳ the pushed authorization was never written to the state
✘ Test "the stream pushes update the state" recorded an issue at AlarmAuthorizationTests.swift:121:9: Expectation failed: auth.state == .authorized
↳   auth.state → .notDetermined
✘ Test "the stream pushes update the state" failed after 60.099 seconds with 2 issues.
```

## Results

Isolated: `✔ Test run with 11 tests in 1 suite passed after 0.009 seconds.` (SE, `isol-se-r4.log`) / `… 0.006 seconds.` (18 Pro, `isol-pro-r2.log`).
Full `xcodebuild test`, **both devices started together**, one simulator per `xcodebuild`, fresh DerivedData per run, two rounds — all four
`** TEST SUCCEEDED **`, 0 restarts, 0 failed test cases:

| Round | Device | Unit (Swift Testing) — verbatim | UI (XCTest) — verbatim |
|---|---|---|---|
| 1 | iPhone SE | `✔ Test run with 265 tests in 25 suites passed after 7.204 seconds.` | `Executed 83 tests, with 0 failures (0 unexpected)` |
| 1 | iPhone 18 Pro | `✔ Test run with 265 tests in 25 suites passed after 6.516 seconds.` | `Executed 83 tests, with 0 failures (0 unexpected)` |
| 2 | iPhone SE | `✔ Test run with 265 tests in 25 suites passed after 6.586 seconds.` | `Executed 83 tests, with 0 failures (0 unexpected)` |
| 2 | iPhone 18 Pro | `✔ Test run with 265 tests in 25 suites passed after 6.491 seconds.` | `Executed 83 tests, with 0 failures (0 unexpected)` |

Logs `full-{se,pro}-r{1,2}.log`. **The fix is visible here:** under two-device load `streamUpdates` itself took 6.46–7.18 s
(7.175 / 6.434 / 6.562 / 6.464) — longer than the old 5 s window — and passed every time. The gated `Expected failure` (Defect 1,
`DynamicTypeUITests.swift:619`) fired once on the SE per round; untouched. Warnings in all four logs: `.swift:l:c: warning:` **0**,
`file:l:c: warning:` **0**, `macro expansion … warning:` **0**; the only `warning:` line is the build tool's `appintentsmetadataprocessor … Metadata extraction skipped`.

## Caveats

- Not run, by instruction: signing, Archive, `-allowProvisioningUpdates`, device, `devicectl`, push, PR, merge. `project.pbxproj` / `Mornix.xcscheme` are rewritten by the open Xcode here: reverted before commit, then `gen-project.py` re-run (2 lines; deterministic).
