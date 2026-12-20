import XCTest

/// M7 (M1 report §5 item 1): the three alarms that cannot be switched on —
/// an expired one-time alarm, a one-time alarm that already rang, and a
/// custom repeat with no weekday (AGENT-GUIDE §2.1). Tapping the switch of
/// one of these must leave it off and explain why with a toast.
///
/// Each test taps one row's switch and asserts three things: the switch is
/// still off, a toast is up, and the toast says exactly this reason's text —
/// in English and in Chinese, each on its own launch.
///
/// Every locator is an `mx.` accessibility identifier; the toast text is
/// only ever compared, never used to find an element. The app is launched
/// with `-mxSeed blocked`, whose three rows are in a fixed order.
@MainActor
final class BlockedToggleUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches on the Alarms tab with the three blocked alarms.
    private func launch(lang: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "blocked",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
            "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
        ]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Every element with `id`, in index order.
    private func elements(_ app: XCUIApplication, _ id: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: id)
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// Waits until `condition` holds, or fails after `timeout`.
    private func waitUntil(_ what: String, timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    /// The switch of row `index` (rows are in time order).
    private func toggle(_ app: XCUIApplication, row index: Int) -> XCUIElement {
        elements(app, "mx.alarm.toggle").element(boundBy: index)
    }

    /// The label of each row, top to bottom. The seed's labels are fixed
    /// whatever the language, so the order of the three rows is read off them.
    private func rowLabels(_ app: XCUIApplication) -> [String] {
        elements(app, "mx.alarm.label").allElementsBoundByIndex.map(\.label)
    }

    /// Taps the switch of row `index` and asserts the switch stays off, the
    /// toast comes up, and it reads `expected`. Returns once the toast is
    /// gone, so the next reason starts from a clean screen.
    private func assertBlocked(app: XCUIApplication, row index: Int, reason: String,
                               expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let switch_ = toggle(app, row: index)
        XCTAssertTrue(switch_.waitForExistence(timeout: 10), "the switch of row \(index) did not appear", file: file, line: line)
        XCTAssertEqual(switch_.value as? String, "0", "row \(index) must start switched off", file: file, line: line)

        switch_.tap()

        // 1. The switch did not flip.
        XCTAssertEqual(switch_.value as? String, "0", "\(reason): the switch turned on", file: file, line: line)

        // 2 + 3. The toast is up and says this reason's text. It dismisses
        // itself after 2.5 s (`ToastCenter.duration`); the wait is kept well
        // inside that window.
        let toast = element(app, "mx.toast")
        XCTAssertTrue(toast.waitForExistence(timeout: 2), "\(reason): no toast", file: file, line: line)
        XCTAssertEqual(toast.label, expected, "\(reason): wrong toast", file: file, line: line)

        // The switch is still off once the toast has gone — nothing was
        // switched on behind the toast.
        waitUntil("the toast to dismiss") { !toast.exists }
        XCTAssertEqual(switch_.value as? String, "0", "\(reason): the switch turned on after the toast", file: file, line: line)
    }

    // MARK: - Expired one-time alarm (row 1: "Expired", 08:45)

    func testSwitchingOnAnExpiredOneTimeAlarmIsRefusedWithItsToast() throws {
        for lang in ["en", "zh"] {
            let app = launch(lang: lang)
            waitFor(app, "mx.alarm.row")
            waitUntil("three alarm rows") { self.elements(app, "mx.alarm.toggle").count == 3 }
            XCTAssertEqual(rowLabels(app), ["Rang", "Expired", "No repeat"],
                           "the blocked seed's rows are not in the expected order")

            assertBlocked(app: app, row: 1, reason: "expired / \(lang)",
                          expected: lang == "en" ? "This alarm has expired. Edit its time"
                                                  : "这个闹钟已过期，请编辑时间")
            app.terminate()
        }
    }

    // MARK: - One-time alarm that already rang (row 0: "Rang", 06:30)

    /// The row's nominal time is still ahead of "now" (its date is tomorrow),
    /// so it is not expired — which makes it the proof that a rang alarm is
    /// reported as rang, never as expired.
    func testSwitchingOnAnAlarmThatAlreadyRangIsRefusedWithItsToast() throws {
        for lang in ["en", "zh"] {
            let app = launch(lang: lang)
            waitFor(app, "mx.alarm.row")
            waitUntil("three alarm rows") { self.elements(app, "mx.alarm.toggle").count == 3 }

            assertBlocked(app: app, row: 0, reason: "rang / \(lang)",
                          expected: lang == "en" ? "This alarm already rang. Edit its time to use it again"
                                                  : "这个闹钟已经响过，请编辑时间后再启用")
            app.terminate()
        }
    }

    // MARK: - Custom repeat with no weekday (row 2: "No repeat", 20:15)

    func testSwitchingOnACustomRepeatWithNoWeekdayIsRefusedWithItsToast() throws {
        for lang in ["en", "zh"] {
            let app = launch(lang: lang)
            waitFor(app, "mx.alarm.row")
            waitUntil("three alarm rows") { self.elements(app, "mx.alarm.toggle").count == 3 }

            assertBlocked(app: app, row: 2, reason: "no weekday / \(lang)",
                          expected: lang == "en" ? "This alarm has no time to ring. Edit its repeat"
                                                  : "这个闹钟没有可响铃的时间，请编辑重复")
            app.terminate()
        }
    }

    // MARK: - The three are told apart on one launch

    /// The three toasts are three different messages. One launch, the three
    /// switches in turn: each toast must be its own row's, not the one before
    /// it. Each tap replaces the toast on screen (`ToastCenter.show`), so
    /// the wait is for the text to change, not for a toast to appear.
    func testTheThreeReasonsAreToldApartOnOneLaunch() throws {
        let app = launch(lang: "en")
        waitFor(app, "mx.alarm.row")
        waitUntil("three alarm rows") { self.elements(app, "mx.alarm.toggle").count == 3 }
        let expected = ["This alarm already rang. Edit its time to use it again",
                        "This alarm has expired. Edit its time",
                        "This alarm has no time to ring. Edit its repeat"]

        for (index, text) in expected.enumerated() {
            toggle(app, row: index).tap()
            let toast = element(app, "mx.toast")
            waitUntil("the toast of row \(index)") { toast.exists && toast.label == text }
            XCTAssertEqual(toast.label, text, "row \(index)")
            XCTAssertEqual(toggle(app, row: index).value as? String, "0", "row \(index) turned on")
        }
        // All three are still off.
        for index in 0..<3 {
            XCTAssertEqual(toggle(app, row: index).value as? String, "0", "row \(index) turned on")
        }
    }
}
