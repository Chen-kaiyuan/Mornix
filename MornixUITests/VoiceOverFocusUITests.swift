import XCTest

/// M6 VoiceOver focus for sheets (brief §2.6, AGENT-GUIDE task 2). The
/// simulator cannot run VoiceOver, so this asserts the *elements* it would
/// visit — the brief's wording — and not an announcement order:
///
///   - while a sheet is open, its own title and its actions exist and are
///     hittable, and the page behind it is not hittable (so a swipe-through
///     cannot land on it);
///   - once it is closed, its title is gone and the control that opened it is
///     hittable again — the element focus should return to.
///
/// The real announcement order is **not verified on device**; the report says
/// so.
///
/// What this can and cannot show, measured: behind a system `.sheet` the
/// presenting page's controls read `isHittable == false` — a swipe-through
/// cannot land on them — while behind the app's own `MxConfirmDialog` scrim
/// they read `true` (the M6 audit). That is the touch evidence. It is *not*
/// VoiceOver evidence: the page's elements stay in the tree XCUITest sees
/// (dumps in `scratch/m6/evidence/focus/`).
///
/// No sheet carries `.accessibilityAddTraits(.isModal)`, on measurement.
/// With the trait on the editor's root the tree XCUITest sees is unchanged —
/// line for line — so its one intended effect cannot be observed here; and
/// its one observable effect is harmful: the delete confirmation, which is
/// an overlay *inside* the editor, then reads `isHittable == false` for all
/// four of its elements (a tap still lands, but the dialog is reported as
/// covered). Whether VoiceOver would be told the same is not known and is
/// not worth the risk to find out. The system sheet already presents
/// modally to touch; the brief's "where needed" is, on this evidence, "not
/// needed".
@MainActor
final class VoiceOverFocusUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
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

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + [
            "-mxNow", "2026-12-19T02:00:00Z", "-mxLang", "en", "-mxHourCycle", "12", "-mxTheme", "light",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        return app
    }

    /// Lets a sheet presentation finish animating.
    private func settle() { Thread.sleep(forTimeInterval: 1.2) }

    // MARK: - The editor, opened from a row

    /// From the row's own control: open the editor from row 0, close it with
    /// Cancel, and the row's switch is back.
    func testEditorCloseReturnsTheRowToReachability() {
        let app = launch(["-mxTab", "alarms", "-mxSeed", "three"])
        let toggle = waitFor(app, "mx.alarm.toggle")
        XCTAssertTrue(toggle.isHittable, "the row's switch is not reachable before the sheet opens")
        let toggleFrame = toggle.frame

        element(app, "mx.alarm.time").tap()
        let title = waitFor(app, "mx.editor.title")
        waitFor(app, "mx.editor.save")
        waitFor(app, "mx.editor.cancel")
        settle()

        // The sheet exposes its title and its two actions.
        XCTAssertTrue(title.isHittable, "the editor's title is not reachable while it is open: \(title.frame)")
        XCTAssertTrue(element(app, "mx.editor.save").isHittable, "Save is not reachable while the editor is open")
        XCTAssertTrue(element(app, "mx.editor.cancel").isHittable, "Cancel is not reachable while the editor is open")
        // The page behind is not: its controls cannot be hit through the sheet.
        XCTAssertFalse(toggle.isHittable, "the row's switch behind the editor is still hittable")
        XCTAssertFalse(element(app, "mx.alarms.add").isHittable, "the page's + behind the editor is still hittable")
        // For the report: the element tree while the sheet is up, so what an
        // assistive technology can visit is on record and not inferred.
        // (`NSLog` cuts a message this long, so it goes to a file.)
        writeTree(app, name: "editor-open")

        element(app, "mx.editor.cancel").tap()
        waitForDisappearance(title, "mx.editor.title")
        XCTAssertFalse(element(app, "mx.editor.save").exists, "Save is still in the tree after the sheet closed")
        XCTAssertTrue(toggle.waitForExistence(timeout: 5) && toggle.isHittable,
                      "the row's switch is not reachable after the editor closed")
        XCTAssertEqual(toggle.frame.minY, toggleFrame.minY, accuracy: 1,
                       "the list moved while the editor was open: \(toggle.frame) was \(toggleFrame)")
    }

    // MARK: - The city picker and the share preview

    func testCityPickerExposesItsOwnControlsAndHidesThePage() {
        let app = launch(["-mxTab", "clock", "-mxSeed", "world-default"])
        let add = waitFor(app, "mx.clock.add")
        XCTAssertTrue(add.isHittable)
        add.tap()

        let title = waitFor(app, "mx.clock.sheetTitle")
        waitFor(app, "mx.clock.sheetCancel")
        waitFor(app, "mx.clock.search")
        settle()
        XCTAssertTrue(title.isHittable, "the picker's title is not reachable: \(title.frame)")
        XCTAssertTrue(element(app, "mx.clock.sheetCancel").isHittable, "the picker's Cancel is not reachable")
        XCTAssertTrue(element(app, "mx.clock.search").isHittable, "the picker's search field is not reachable")
        XCTAssertFalse(add.isHittable, "the page's + behind the picker is still hittable")
        XCTAssertFalse(element(app, "mx.clock.share").isHittable, "the page's share button behind the picker is still hittable")
        writeTree(app, name: "city-picker-open")

        element(app, "mx.clock.sheetCancel").tap()
        waitForDisappearance(title, "mx.clock.sheetTitle")
        XCTAssertTrue(add.waitForExistence(timeout: 5) && add.isHittable, "the + is not reachable after the picker closed")
    }

    func testSharePreviewExposesItsOwnControlsAndHidesThePage() {
        let app = launch(["-mxTab", "clock", "-mxSeed", "world-default"])
        let share = waitFor(app, "mx.clock.share")
        XCTAssertTrue(share.isHittable)
        share.tap()

        let title = waitFor(app, "mx.share.title")
        waitFor(app, "mx.share.copy")
        waitFor(app, "mx.share.submit")
        waitFor(app, "mx.share.cancel")
        settle()
        XCTAssertTrue(title.isHittable, "the share sheet's title is not reachable: \(title.frame)")
        XCTAssertTrue(element(app, "mx.share.copy").isHittable, "Copy text is not reachable")
        XCTAssertTrue(element(app, "mx.share.submit").isHittable, "Share is not reachable")
        XCTAssertTrue(element(app, "mx.share.cancel").isHittable, "Cancel is not reachable")
        XCTAssertFalse(share.isHittable, "the page's share button behind the sheet is still hittable")
        XCTAssertFalse(element(app, "mx.clock.add").isHittable, "the page's + behind the sheet is still hittable")
        writeTree(app, name: "share-preview-open")

        element(app, "mx.share.cancel").tap()
        waitForDisappearance(title, "mx.share.title")
        XCTAssertTrue(share.waitForExistence(timeout: 5) && share.isHittable, "the share button is not reachable after the sheet closed")
    }

    // MARK: - The ringing page is modal

    /// The ringing page is a `fullScreenCover` marked modal; nothing of the
    /// page under it is reachable while it rings.
    func testRingingPageHidesEverythingUnderIt() {
        let app = launch(["-mxTab", "alarms", "-mxSeed", "ring", "-mxRing"])
        waitFor(app, "mx.ring.stop")
        settle()
        XCTAssertTrue(element(app, "mx.ring.stop").isHittable)
        XCTAssertFalse(element(app, "mx.alarms.add").isHittable, "the list's + is reachable under the ringing page")
        XCTAssertFalse(element(app, "mx.alarm.toggle").isHittable, "a row's switch is reachable under the ringing page")
    }

    // MARK: -

    /// Writes the accessibility element tree to `Documents/mx-focus/<name>.txt`
    /// in the test runner's container — the evidence the report quotes for
    /// what a swipe-through can reach while a sheet is open.
    private func writeTree(_ app: XCUIApplication, name: String) {
        do {
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("mx-focus", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try app.debugDescription.write(to: dir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
        } catch {
            XCTFail("the element tree was not written: \(error)")
        }
    }

    private func waitForDisappearance(_ e: XCUIElement, _ name: String, timeout: TimeInterval = 8) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline && e.exists { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
        XCTAssertFalse(e.exists, "\(name) is still in the tree after its sheet closed")
    }
}
