import XCTest

/// M9-C1: each alarm carries its own snooze length.
///
/// The editor's snooze row gains a `Menu` for the length, beside the switch;
/// the caption under the title reads the alarm's length, no longer the
/// Settings value; and the ringing page's button shows the alarm's length.
///
/// Launched on the isolated (Debug) system with the prepared seeds, which is
/// what makes saves go through without the real `AlarmManager`:
///   `three`      "Work" snoozes 15 minutes — not the default 9, so a row
///                that still read the Settings default would show 9
///   `snoozeOdd`  one alarm at 7 minutes, a length the Menu's eight choices
///                do not include
///   `ring`       the `-mxRing` alarm, 15 minutes
///
/// Each test also takes the captures the brief asks for, to the runner's
/// `Documents/m9c1-snooze/`, from where `docs/reports/m9c1-screenshots/` is
/// filled (as `M8C1ZHTests` does): a SwiftUI `Menu` opens only on a tap,
/// which `simctl` cannot give.
@MainActor
final class SnoozeDurationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Where the captures are written.
    static let dirName = "m9c1-snooze"

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// Writes a capture and the line the report quotes.
    private func shoot(_ name: String) throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(Self.dirName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
        print("MX-M9C1-CAP \(name)")
    }

    /// The length a `Menu` shows: its `accessibilityValue`, as XCUITest
    /// reports it. (The element's `.label` is the `accessibilityLabel` alone —
    /// "Snooze length" — the two are not joined, as they are for the Settings
    /// rows' menus.)
    private func minutesShown(_ menu: XCUIElement) -> String {
        (menu.value as? String) ?? ""
    }

    /// The Menu's rows, by identifier prefix: the eight choices, plus the
    /// alarm's own length when it is not one of them.
    private func menuRows(_ app: XCUIApplication) -> [XCUIElement] {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'mx.editor.snoozeMinutes.'"))
            .allElementsBoundByIndex
    }

    /// The snooze row's caption ("Delay for 15 minutes after ringing"), told
    /// by its text: it carries no identifier on purpose — an identifier would
    /// take it out of the `contrast/scrimmed` suppression in
    /// `AccessibilityUITests`, which matches that caption among the elements
    /// with no identifier. The prefixes are the caption key's three strings
    /// up to the number.
    private func snoozeCaption(_ app: XCUIApplication, lang: String) -> XCUIElement {
        let prefixes = ["en": "Delay for ", "zh": "响铃后可延迟", "zh-Hant": "響鬧後延遲"]
        return app.staticTexts
            .matching(NSPredicate(format: "label BEGINSWITH %@", prefixes[lang] ?? "Delay for "))
            .firstMatch
    }

    /// The editor, already open on the first alarm of `seed` (`-mxEditor
    /// edit` opens the list's first row).
    private func launchEditor(seed: String, lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", seed, "-mxEditor", "edit",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        waitFor(app, "mx.editor.save")
        return app
    }

    private func launchRinging(size: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxSeed", "ring", "-mxRing",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxLang", "en", "-mxHourCycle", "24", "-mxTheme", "light",
            "-UIPreferredContentSizeCategoryName", size,
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        return app
    }

    /// Scrolls the sheet until `e` is above the Delete footer (edit mode),
    /// as `M8C1ZHTests.testCaptureSettingsAndEditor` does: on the SE the
    /// snooze row is below the fold at the default text size.
    private func reveal(_ app: XCUIApplication, _ e: XCUIElement) {
        let delete = element(app, "mx.editor.delete")
        var swipes = 0
        while !(e.isHittable && (!delete.exists || e.frame.midY < delete.frame.minY)) && swipes < 8 {
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            swipes += 1
        }
        XCTAssertTrue(e.isHittable, "\(e.identifier) is not reachable by scrolling — \(e.frame)")
    }

    /// Opens the length Menu and waits for its last row, so the list is
    /// complete when it is read.
    private func openMenu(_ app: XCUIApplication, last: String) {
        waitFor(app, "mx.editor.snoozeMinutes").tap()
        XCTAssertTrue(element(app, last).waitForExistence(timeout: 5), "the length menu did not open")
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    }

    // MARK: - The row shows the alarm's own length

    /// U1: the first alarm of `three` ("Work") snoozes 15 minutes. Both the
    /// Menu's title and the caption under the row title say 15 — the caption
    /// used to read the Settings value, 9. Checked in the three languages,
    /// since the caption's wording and width differ.
    func testEditorShowsTheAlarmsOwnSnoozeLength() throws {
        let titles = ["en": "Snooze length", "zh": "贪睡时长", "zh-Hant": "延遲響鬧時長"]
        let minutes = ["en": "15 min", "zh": "15 分钟", "zh-Hant": "15 分鐘"]
        let captions = ["en": "Delay for 15 minutes after ringing",
                        "zh": "响铃后可延迟 15 分钟",
                        "zh-Hant": "響鬧後延遲 15 分鐘"]
        for lang in ["en", "zh", "zh-Hant"] {
            let app = launchEditor(seed: "three", lang: lang)
            let menu = element(app, "mx.editor.snoozeMinutes")
            reveal(app, menu)
            RunLoop.current.run(until: Date().addingTimeInterval(0.8))
            // The Menu's label: `editor.snoozeMinutes`, then its value.
            XCTAssertTrue(menu.label.contains(titles[lang]!), "\(lang): the Menu's label, got \(menu.label)")
            XCTAssertEqual(minutesShown(menu), minutes[lang], "\(lang): the length the Menu shows")

            let meta = snoozeCaption(app, lang: lang)
            reveal(app, meta)
            XCTAssertTrue(meta.exists, "\(lang): the snooze caption, by its text")
            XCTAssertEqual(meta.label, captions[lang], "\(lang): the caption with the alarm's length")
            XCTAssertFalse(meta.label.contains(" 9 "), "\(lang): the Settings default leaked into the caption: \(meta.label)")

            let toggle = element(app, "mx.editor.snooze")
            print("MX-M9C1-ROW \(lang) menu \(menu.frame) '\(menu.label)' '\(minutesShown(menu))' meta \(meta.frame) '\(meta.label)' toggle \(toggle.frame) app \(app.frame)")
            try shoot("editor-snooze-row-\(lang).png")
            app.terminate()
        }
    }

    // MARK: - Changing it, and saving

    /// U2: pick 5 from the Menu, Save, open the same alarm again: the row
    /// says 5. The whole path — editor state → draft → store → record →
    /// editor — in one go.
    func testChangingTheLengthAndSavingSticks() throws {
        let app = launchEditor(seed: "three")
        let menu = element(app, "mx.editor.snoozeMinutes")
        reveal(app, menu)
        openMenu(app, last: "mx.editor.snoozeMinutes.30")
        element(app, "mx.editor.snoozeMinutes.5").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        XCTAssertEqual(minutesShown(element(app, "mx.editor.snoozeMinutes")), "5 min", "after picking 5 the Menu must say 5")
        XCTAssertTrue(snoozeCaption(app, lang: "en").label.contains("5"))

        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
        XCTAssertTrue(element(app, "mx.editor.save").waitForNonExistence(timeout: 10), "the editor did not close after Save")

        element(app, "mx.alarm.row").tap()
        waitFor(app, "mx.editor.save")
        let reopened = element(app, "mx.editor.snoozeMinutes")
        reveal(app, reopened)
        XCTAssertEqual(minutesShown(reopened), "5 min", "after the save the alarm must snooze 5, not \(minutesShown(reopened))")
        let reopenedCaption = snoozeCaption(app, lang: "en")
        XCTAssertTrue(reopenedCaption.label.contains("5"), "the caption must follow, got \(reopenedCaption.label)")
        try shoot("editor-snooze-saved-5-en.png")
    }

    // MARK: - Switch off: the Menu is disabled

    /// U3: with snooze off the Menu cannot be opened. It is still in the
    /// tree, with its value, so assistive technology reads what it holds.
    func testSwitchingSnoozeOffDisablesTheLengthMenu() throws {
        let app = launchEditor(seed: "three")
        let toggle = element(app, "mx.editor.snooze")
        reveal(app, toggle)
        XCTAssertTrue(element(app, "mx.editor.snoozeMinutes").isEnabled, "snooze is on: the Menu must be enabled")

        toggle.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        XCTAssertEqual(toggle.value as? String, "0", "the switch did not turn off")
        let menu = element(app, "mx.editor.snoozeMinutes")
        XCTAssertFalse(menu.isEnabled, "snooze is off: the Menu must be disabled")
        XCTAssertTrue(menu.exists, "the Menu stays in the tree while disabled")
        XCTAssertEqual(minutesShown(menu), "15 min", "and keeps showing the alarm's length while disabled")
        try shoot("editor-snooze-off-en.png")

        // Back on: enabled again, and the length was not lost.
        toggle.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        XCTAssertTrue(menu.isEnabled)
        XCTAssertEqual(minutesShown(menu), "15 min", "switching off and on must not lose the length")
    }

    // MARK: - A length off the list

    /// U4: the `snoozeOdd` alarm snoozes 7 minutes — not one of the eight
    /// choices. The Menu lists 7 as a ninth row, and its title says 7:
    /// never another number in its place. (The rows are plain buttons, so
    /// the menu marks no row as the current one — iOS shows no checkmark
    /// for a `Button` in a `Menu`; the title is what carries the value.)
    /// The `three` alarm's Menu is the control: eight rows, since 15 is one
    /// of them.
    func testALengthOffTheChoiceListIsListedAndShown() throws {
        for (seed, expected, name) in [("snoozeOdd", [1, 3, 5, 9, 10, 15, 20, 30, 7], "editor-snooze-menu-odd-en"),
                                       ("three", [1, 3, 5, 9, 10, 15, 20, 30], "editor-snooze-menu-en")] {
            let app = launchEditor(seed: seed)
            let menu = element(app, "mx.editor.snoozeMinutes")
            reveal(app, menu)
            if seed == "snoozeOdd" {
                XCTAssertEqual(minutesShown(menu), "7 min", "the Menu must show the alarm's own 7, not another number")
            }
            openMenu(app, last: "mx.editor.snoozeMinutes.\(expected.last!)")
            let rows = menuRows(app)
            XCTAssertEqual(rows.map(\.identifier), expected.map { "mx.editor.snoozeMinutes.\($0)" },
                           "\(seed): the menu's rows, top to bottom")
            // Every row whole inside the screen: the Menu opens upward in
            // the sheet on the SE, and must not leave it.
            for row in rows {
                XCTAssertGreaterThanOrEqual(row.frame.minX, app.frame.minX, "\(row.identifier) starts off the screen: \(row.frame)")
                XCTAssertLessThanOrEqual(row.frame.maxX, app.frame.maxX, "\(row.identifier) runs off the screen: \(row.frame)")
                XCTAssertGreaterThanOrEqual(row.frame.minY, app.frame.minY, "\(row.identifier) is above the screen: \(row.frame)")
                XCTAssertLessThanOrEqual(row.frame.maxY, app.frame.maxY, "\(row.identifier) is below the screen: \(row.frame)")
                print("MX-M9C1-MENU \(name) \(row.identifier) \(row.frame)")
            }
            try shoot("\(name).png")
            app.terminate()
        }
    }

    // MARK: - The ringing page

    /// U5: the `-mxRing` alarm snoozes 15 minutes, and its button says so —
    /// the page used to read the Settings value. Captured at the default
    /// text size and at `.accessibility1`, where the button's label shrinks
    /// (`AlarmRingingView.button`), since "15" is one character more than
    /// the "9" that was measured there.
    func testRingingPageShowsTheAlarmsOwnLength() throws {
        for (size, suffix) in [("UICTContentSizeCategoryL", "l"), ("UICTContentSizeCategoryAccessibilityL", "a1")] {
            let app = launchRinging(size: size)
            let snooze = waitFor(app, "mx.ring.snooze")
            XCTAssertEqual(snooze.label, "Snooze 15 minutes", "\(suffix): ring.snooze with the alarm's own length")
            RunLoop.current.run(until: Date().addingTimeInterval(1.0))
            print("MX-M9C1-RING \(suffix) snooze \(snooze.frame) '\(snooze.label)' app \(app.frame)")
            try shoot("ring-en-\(suffix).png")
            app.terminate()
        }
    }
}
