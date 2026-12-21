import XCTest

/// M9-A: the first UI test against the real `AlarmManager.shared`.
///
/// Every other UI test launches on the isolated (Debug) system, whose fake
/// used to succeed where the real system throws — which is how Bug 1 (an
/// alarm that cannot be deleted) got past 400 tests. This one has no
/// `-mxSeed`, no `-mxPermission`: it runs the live stack, asks for the real
/// permission, schedules a real alarm, edits it and deletes it.
///
/// The delete here is the scheduled-state one (the ringing one needs an
/// alarm to actually ring). It proves the grant → schedule → edit → delete
/// round trip against AlarmKit.
///
/// **On the simulator this test is an expected failure.** The simulator's
/// AlarmKit does not show the permission prompt: `requestAuthorization()`
/// returns `denied` at once, so no Mornix alarm has ever been scheduled in
/// the simulator's real system (`docs/reports/m2-report.md:60`; re-taken
/// 2026-12-21 for M9-A — the save is refused 1.4 s after the tap, with no
/// SpringBoard alert, and `simctl privacy` has no AlarmKit service to grant
/// it by hand). The expectation is gated on `targetEnvironment(simulator)`:
/// on a device the test must pass outright, and when it does this gate —
/// like the one in `DynamicTypeUITests` — is to be removed.
///
/// Run on the SE only (`2605EAC5-…`); the 18 Pro belongs to the coordinator.
@MainActor
final class LiveAlarmKitUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = false
        // Terminate, never reinstall: the permission is asked once per
        // install, and a second run must cope with there being no prompt.
        XCUIApplication().terminate()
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

    /// The system permission alert, in whichever language the simulator is
    /// in. `nil` when no alert came up — the permission was already granted.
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
        XCTExpectFailure("simulator: AlarmKit's requestAuthorization() returns denied without a prompt, so nothing can be scheduled (m2-report.md:60). Must pass on a device.") {
            grantScheduleEditDelete()
        }
        #else
        grantScheduleEditDelete()
        #endif
    }

    private func grantScheduleEditDelete() {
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
