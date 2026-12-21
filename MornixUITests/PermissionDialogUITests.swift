import XCTest

/// M9-A, Bug 2: Save refused because the alarm permission is off.
///
/// The editor used to roll the edit back and show a 2-second toast that did
/// not say where the fix was. Now it puts up the in-app confirm dialog whose
/// confirm button opens the Settings app, and the editor stays open so the
/// draft survives the round trip.
///
/// Launched on the isolated (Debug) system with `-mxPermission denied`, which
/// is what makes `scheduler.save` throw `.permissionDenied`.
@MainActor
final class PermissionDialogUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// Three seeded alarms, the editor already open on the first one, the
    /// alarm permission denied. English seed, so the dialog's title is the
    /// English string.
    private func launchDeniedEditor(lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three",
            "-mxPermission", "denied", "-mxEditor", "edit",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : (lang == "zh-Hant" ? "zh-Hant" : "en")))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        waitFor(app, "mx.editor.save")
        return app
    }

    /// Replace the label with `text` through the keyboard, as a user would.
    private func retypeLabel(_ app: XCUIApplication, _ text: String) {
        let label = waitFor(app, "mx.editor.label")
        label.tap()
        let existing = (label.value as? String) ?? ""
        if !existing.isEmpty {
            label.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        label.typeText(text)
        XCTAssertEqual(label.value as? String, text, "the label field did not take the new text")
    }

    // MARK: - The dialog

    /// Change the label, tap Save: the permission dialog comes up — not a
    /// toast — with the English title.
    func testSaveWithPermissionDeniedShowsDialogInsteadOfToast() {
        let app = launchDeniedEditor()
        retypeLabel(app, "Gym")

        element(app, "mx.editor.save").tap()

        // The dialog. Read the toast at once: one would be on screen right
        // now if the old behaviour were still there (it dismisses itself
        // after 2.5 s).
        let ok = waitFor(app, "mx.confirm.ok")
        XCTAssertEqual(element(app, "mx.confirm.title").label, "Alarm permission is off", "the dialog's title")
        XCTAssertEqual(element(app, "mx.confirm.cancel").label, "Cancel", "the dialog's cancel button")
        XCTAssertEqual(ok.label, "Open Settings", "the dialog's confirm button")
        XCTAssertFalse(element(app, "mx.toast").exists, "the refused save must not show a toast")
    }

    /// Cancel keeps the editor — with the draft — and closes the dialog.
    func testPermissionDialogCancelKeepsTheEditorOpen() {
        let app = launchDeniedEditor()
        retypeLabel(app, "Gym")
        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.confirm.cancel").tap()

        XCTAssertTrue(waitFor(app, "mx.editor.save").exists, "the editor must stay open after Cancel")
        XCTAssertFalse(element(app, "mx.confirm.ok").exists, "the dialog must close on Cancel")
        XCTAssertEqual(element(app, "mx.editor.label").value as? String, "Gym", "the draft must survive the dialog")
    }

    /// "Open Settings" opens the Settings app and leaves the editor as it
    /// was. The Settings app itself cannot be asserted from here (it is
    /// another process); what is asserted is that the app does not dismiss
    /// the editor and does not crash.
    func testPermissionDialogConfirmKeepsTheEditorOpen() {
        let app = launchDeniedEditor()
        retypeLabel(app, "Gym")
        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.confirm.ok").tap()

        // Back to the app: `activate` brings it to the front again, from
        // wherever the Settings URL sent the simulator.
        app.activate()
        XCTAssertTrue(waitFor(app, "mx.editor.save").exists, "the editor must stay open after Open Settings")
        XCTAssertFalse(element(app, "mx.confirm.ok").exists, "the dialog must close on Open Settings")
        XCTAssertEqual(element(app, "mx.editor.label").value as? String, "Gym", "the draft must survive the round trip")
        XCTAssertEqual(app.state, .runningForeground, "the app is not in the foreground after the round trip")
    }

    /// Save again after coming back: with the permission still denied the
    /// dialog comes up again — it is not a once-per-editor thing.
    func testPermissionDialogComesUpAgainOnTheNextSave() {
        let app = launchDeniedEditor()
        retypeLabel(app, "Gym")
        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.confirm.cancel").tap()
        XCTAssertFalse(element(app, "mx.confirm.ok").exists)

        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.confirm.ok")
        XCTAssertEqual(element(app, "mx.confirm.title").label, "Alarm permission is off")
    }

    // MARK: - Layout

    /// The two buttons of the permission dialog are equally wide and 12pt
    /// apart, 44pt tall (DESIGN.md §4.6), as for the other two dialogs
    /// (`AlarmFlowUITests.testConfirmDialogButtonsAreEquallyWideAndTwelvePointsApart`).
    func testPermissionDialogButtonsAreEquallyWideAndTwelvePointsApart() {
        for lang in ["en", "zh", "zh-Hant"] {
            let app = launchDeniedEditor(lang: lang)
            retypeLabel(app, "Gym")
            element(app, "mx.editor.save").tap()
            let cancel = waitFor(app, "mx.confirm.cancel")
            let ok = waitFor(app, "mx.confirm.ok")
            let c = cancel.frame, k = ok.frame
            XCTAssertEqual(c.width, k.width, accuracy: 1, "button widths differ (\(lang)): cancel \(c.width) vs confirm \(k.width)")
            XCTAssertEqual(k.minX - c.maxX, 12, accuracy: 1, "gap between the buttons (\(lang)): \(k.minX - c.maxX)")
            XCTAssertEqual(c.minY, k.minY, accuracy: 1, "buttons are not on one line (\(lang))")
            XCTAssertEqual(c.height, 44, accuracy: 1, "button height (\(lang)): \(c.height)")
            XCTAssertGreaterThanOrEqual(c.width, 44, "cancel button (\(lang)) is \(c.width)pt wide")
            XCTAssertGreaterThanOrEqual(k.width, 44, "confirm button (\(lang)) is \(k.width)pt wide")
            app.terminate()
        }
    }

    // MARK: - The granted permission: no dialog

    /// The control: the same edit with the permission granted saves and
    /// closes the editor — the dialog is the refused path's alone.
    func testSaveWithPermissionGrantedClosesTheEditorWithoutDialog() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", "en", "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three",
            "-mxPermission", "authorized", "-mxEditor", "edit",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        retypeLabel(app, "Gym")
        element(app, "mx.editor.save").tap()

        XCTAssertTrue(waitFor(app, "mx.alarm.row").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "mx.editor.save").exists, "the editor must close on a successful save")
        XCTAssertFalse(element(app, "mx.confirm.ok").exists, "no dialog on the granted path")
        XCTAssertEqual(element(app, "mx.alarm.label").label, "Gym", "the list shows the new label")
    }
}
