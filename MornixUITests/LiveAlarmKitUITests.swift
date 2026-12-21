import XCTest

/// M9-A: the first UI test against the real `AlarmManager.shared`.
///
/// Every other UI test launches on the isolated (Debug) system, whose fake
/// used to succeed where the real system throws — which is how Bug 1 (an
/// alarm that cannot be deleted) got past 400 tests. This one has no
/// `-mxSeed`, no `-mxPermission`: it runs the live stack, asks for the real
/// permission, schedules a real alarm, edits it and deletes it. The delete
/// is the scheduled-state one (the ringing one needs an alarm to actually
/// ring).
///
/// ## Why it cannot pass on the simulator
///
/// The simulator's AlarmKit shows no permission prompt: `requestAuthorization()`
/// returns `denied` at once, so no Mornix alarm has ever been scheduled in the
/// simulator's real system. Four pieces of evidence, taken 2026-12-21 on the SE
/// (`2605EAC5-…`) with this very test:
///
/// 1. **No prompt, refused 1.4 s after the tap.** Save was tapped at
///    `20:21:20.088`; the app logged `schedule refused: alarm permission is
///    not granted` at `20:21:21.497`; no SpringBoard alert in between. Had an
///    alert been waiting for a tap, `requestAuthorization()` would have stayed
///    suspended instead of returning. Command:
///    `xcrun simctl spawn <UDID> log show --last 4m --predicate 'subsystem == "com.mornix.app"'`
/// 2. **Not a polluted permission store.** `sqlite3 …/data/Library/TCC/TCC.db
///    "select … from access where client like '%mornix%'"` returns no rows.
/// 3. **Not grantable by hand.** `xcrun simctl privacy` lists calendar,
///    contacts, location, photos, microphone, motion, reminders, siri — no
///    AlarmKit service.
/// 4. **Already on record.** `docs/reports/m2-report.md:58-63` says the same
///    for M2: "`requestAuthorization()` 不弹权限弹窗，直接返回 `denied`" —
///    "真实系统里从未出现过任何一个 Mornix 闹钟".
///
/// So the test is gated on `targetEnvironment(simulator)`: there it is an
/// expected failure; **on a device the gate is off and it must pass outright** —
/// **unverified**: that branch has never been run (see "The device path is not
/// verified" below).
/// If it ever passes on the simulator Xcode reports "expected failure but
/// none recorded" and the gate is to be removed — the mechanism
/// `DynamicTypeUITests.swift:619` already uses.
///
/// ## The device path is not verified
///
/// The `#else` branch has never been run: no device was attached to this task.
/// It expects the system permission alert on SpringBoard and answers its button
/// (`Allow` / `OK` / `允许` / `允許`, each waited for 2 s); on a device where the
/// permission was already granted there is no alert and the loop falls through
/// in about 10 s. Whether the alert's button is really found by those titles,
/// and whether the grant → schedule → edit → delete round trip completes, is
/// **to be verified on a device** (M8 stage B, acceptance item 16).
///
/// ## What this test does not settle
///
/// It deletes a *scheduled* alarm, so it never reaches `stop`. It therefore
/// says nothing about whether the system still holds an alarm after `stop(id:)`
/// — the question `AlarmScheduler.delete` re-reads the list for. That needs its
/// own device check (M8 stage B, acceptance item 17).
///
/// Run on the SE only (`2605EAC5-…`); the 18 Pro belongs to the coordinator.
@MainActor
final class LiveAlarmKitUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = false
        // Terminate, never reinstall: the permission is asked once per
        // install, and a second run must cope with there being no prompt.
        // `setUpWithError` is nonisolated (XCTest), but XCTest runs it on the
        // main thread, which is what `assumeIsolated` states.
        MainActor.assumeIsolated { XCUIApplication().terminate() }
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 15) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// The system permission alert, in whichever language the device is in.
    /// `nil` when no alert came up — the permission was already granted.
    /// (Not verified on a device: see the type comment.)
    private func answerPermissionAlert() -> String? {
        for title in ["Allow", "OK", "允许", "允許", "Allow Once"] {
            let button = springboard.buttons[title]
            if button.waitForExistence(timeout: 2) {
                button.tap()
                return title
            }
        }
        return nil
    }

    func testGrantScheduleEditAndDeleteThroughRealAlarmKit() {
        #if targetEnvironment(simulator)
        XCTExpectFailure("模拟器 AlarmKit requestAuthorization 不弹窗、直接返回 denied；仅真机可验证（m2-report.md:58-63）") {
            runLiveDeleteRoundTrip()
        }
        #else
        runLiveDeleteRoundTrip()
        #endif
    }

    private func runLiveDeleteRoundTrip() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", "en", "-mxHourCycle", "24",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        waitFor(app, "mx.alarms.add")

        // Whatever an earlier run left in the store, get to an empty list so
        // the one alarm this test creates is the one `mx.alarm.row` finds.
        let rows = app.descendants(matching: .any).matching(identifier: "mx.alarm.row")
        while rows.firstMatch.exists {
            rows.firstMatch.tap()
            waitFor(app, "mx.editor.delete").tap()
            waitFor(app, "mx.confirm.ok").tap()
            if !waitFor(app, "mx.alarms.emptyCard", timeout: 15).exists { break }
        }
        waitFor(app, "mx.alarms.emptyCard")

        // + → Save: the first enabled alarm is when the permission is asked
        // for (brief §5). The prompt may or may not come — answer it if so.
        waitFor(app, "mx.alarms.add").tap()
        waitFor(app, "mx.editor.save").tap()
        let answered = answerPermissionAlert()

        // With the permission granted the row is on the list, switched on.
        let row = waitFor(app, "mx.alarm.row")
        XCTAssertTrue(row.waitForExistence(timeout: 15), "the alarm was not scheduled (prompt answered: \(answered ?? "none"))")
        XCTAssertEqual(element(app, "mx.alarm.toggle").value as? String, "1", "a new alarm is enabled")

        // Edit the label.
        row.tap()
        let label = waitFor(app, "mx.editor.label")
        label.tap()
        let existing = (label.value as? String) ?? ""
        if !existing.isEmpty {
            label.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        label.typeText("Gym")
        XCTAssertEqual(label.value as? String, "Gym")
        element(app, "mx.editor.save").tap()

        // The editor closes and the list shows the new label: the real
        // system took the re-schedule of the edited alarm.
        waitFor(app, "mx.alarm.label")
        XCTAssertTrue(element(app, "mx.editor.save").waitForNonExistence(timeout: 15), "the editor did not close after Save")
        XCTAssertEqual(element(app, "mx.alarm.label").label, "Gym", "the list must show the edited label")

        // Delete: the scheduled-state path through the real manager —
        // read the list, find the alarm, cancel it, delete locally.
        element(app, "mx.alarm.row").tap()
        waitFor(app, "mx.editor.delete").tap()
        waitFor(app, "mx.confirm.ok").tap()
        waitFor(app, "mx.alarms.emptyCard")
        XCTAssertFalse(element(app, "mx.alarm.row").exists, "the alarm row must be gone")
        XCTAssertTrue(element(app, "mx.editor.save").waitForNonExistence(timeout: 10), "the editor must close after the delete")
    }
}
