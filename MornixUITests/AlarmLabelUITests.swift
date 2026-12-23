import XCTest

/// M10-A: an alarm without a label of its own is shown under the default
/// word of the language the app is in *now* — the user's report of
/// 2026-12-23: 「首页闹钟标签没有多语言」, an alarm made in Simplified Chinese
/// going on showing 闹钟 on a Traditional screen.
///
/// The unit tests (`AlarmLabelTests`, `AlarmRecordCodingTests` T6/T7,
/// `AlarmSchedulerTests`) pin the rule. These are the same facts read off
/// the screen, the way the user saw them:
///
///  1. a new alarm saved with the label field left alone reads 闹钟 in a
///     zh-Hans session, and the *same* alarm reads 鬧鐘 once the language is
///     switched in Settings — no relaunch, nothing re-saved;
///  2. the editor of such an alarm opens on an empty field (with the
///     placeholder drawn, captured for the report) — not on the word — so
///     the user sees "nothing typed", and Save does not freeze a word in;
///  3. a label the user typed is theirs: it does not move with the language.
///
/// Every locator is an `mx.` accessibility identifier; the Chinese words
/// read here are the thing under test.
@MainActor
final class AlarmLabelUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func all(_ app: XCUIApplication, _ id: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: id)
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    private func waitUntil(_ what: String, timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    /// `lang` is the `-mxLang` value (`zh` = zh-Hans). Empty list, frozen
    /// clock at 10:00 local so a new alarm's next whole hour (11:00) is ahead
    /// and Save asks nothing about tomorrow.
    private func launchEmpty(lang: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "empty",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        waitFor(app, "mx.alarms.add")
        return app
    }

    /// New alarm → Save, with the label field never touched.
    private func saveUnnamedAlarm(_ app: XCUIApplication) {
        waitFor(app, "mx.alarms.add").tap()
        waitFor(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
    }

    /// The Settings language menu, and the option to pick for `lang` as it is
    /// written in the *current* session's language (`from`).
    private func switchLanguage(_ app: XCUIApplication, to lang: String, from: String) {
        app.tabBars.firstMatch.buttons.element(boundBy: 3).tap()
        waitFor(app, "mx.settings.language").tap()
        // The option's title is written in the session's language.
        let titles: [String: [String: String]] = [
            "zh": ["zh-Hant": "繁体中文", "en": "English"],
            "zh-Hant": ["zh": "簡體中文", "en": "English"],
            "en": ["zh": "Simplified Chinese", "zh-Hant": "Traditional Chinese"],
        ]
        let title = titles[from]?[lang] ?? lang
        let option = app.buttons[title]
        XCTAssertTrue(option.waitForExistence(timeout: 5), "the language menu did not offer \(title)")
        option.tap()
        // Back to the Alarms tab; the list is rebuilt in the new language.
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        app.tabBars.firstMatch.buttons.element(boundBy: 0).tap()
        waitFor(app, "mx.alarm.row")
    }

    /// The label of the first row, and the summary card's detail line.
    private func rowLabel(_ app: XCUIApplication) -> String { element(app, "mx.alarm.label").label }
    private func summaryDetail(_ app: XCUIApplication) -> String { element(app, "mx.alarms.summaryDetail").label }

    // MARK: - 1. The same alarm, read in three languages

    func testUnnamedAlarmFollowsTheAppLanguage() {
        let app = launchEmpty(lang: "zh")
        saveUnnamedAlarm(app)

        // zh-Hans: the row, and the summary card's line, read the zh-Hans word.
        XCTAssertEqual(rowLabel(app), "闹钟", "zh-Hans: the row's label")
        XCTAssertTrue(summaryDetail(app).hasSuffix("闹钟"), "zh-Hans: the summary line, got \(summaryDetail(app))")
        print("MX-M10A-LABEL zh-Hans row '\(rowLabel(app))' summary '\(summaryDetail(app))'")

        // Switch to Traditional in Settings: the same alarm, nothing re-saved.
        switchLanguage(app, to: "zh-Hant", from: "zh")
        XCTAssertEqual(rowLabel(app), "鬧鐘", "zh-Hant: the row's label must follow the language")
        XCTAssertTrue(summaryDetail(app).hasSuffix("鬧鐘"), "zh-Hant: the summary line, got \(summaryDetail(app))")
        print("MX-M10A-LABEL zh-Hant row '\(rowLabel(app))' summary '\(summaryDetail(app))'")

        // And to English.
        switchLanguage(app, to: "en", from: "zh-Hant")
        XCTAssertEqual(rowLabel(app), "Alarm", "en: the row's label must follow the language")
        XCTAssertTrue(summaryDetail(app).hasSuffix("Alarm"), "en: the summary line, got \(summaryDetail(app))")
        print("MX-M10A-LABEL en row '\(rowLabel(app))' summary '\(summaryDetail(app))'")
    }

    // MARK: - 2. The editor shows the field empty, with the placeholder

    /// Where `testUnnamedAlarmOpensWithAnEmptyFieldAndThePlaceholder` writes.
    static let dirName = "m10a-label"

    /// Opening the unnamed alarm's editor: the field holds no text, so the
    /// user sees that nothing is typed — and Save, with nothing typed, does
    /// not freeze a word in. Before M10-A the field came up holding the
    /// stored word ("闹钟"), which Save then wrote back.
    ///
    /// What the empty field *draws* is its placeholder, `editor.labelPlaceholder`
    /// — the field's own name ("Label" / "标签" / "標籤"), not the default
    /// alarm word. XCUITest cannot read it (`value` is `""` for an empty
    /// field — measured, see below), so the open editor is captured for the
    /// report, where the grey 標籤 is visible.
    func testUnnamedAlarmOpensWithAnEmptyFieldAndThePlaceholder() throws {
        let app = launchEmpty(lang: "zh-Hant")
        saveUnnamedAlarm(app)
        XCTAssertEqual(rowLabel(app), "鬧鐘")

        element(app, "mx.alarm.row").tap()
        let field = waitFor(app, "mx.editor.label")
        // Measured on the SE simulator: `value` of an empty `TextField` is
        // the empty string, not its placeholder.
        XCTAssertEqual(field.value as? String, "", "the field must be empty, not hold a stored word: '\(field.value as? String ?? "nil")'")
        print("MX-M10A-EDITOR zh-Hant field value '\(field.value as? String ?? "nil")'")

        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(Self.dirName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent("editor-unnamed-zh-Hant.png"))
        NSLog("MX-M10A-DIR %@", dir.path)

        // Save without touching anything: the word is not frozen in.
        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
        XCTAssertEqual(rowLabel(app), "鬧鐘")
    }

    // MARK: - 3. A typed label is the user's

    func testTypedLabelStaysAsTypedAcrossLanguages() {
        let app = launchEmpty(lang: "en")
        waitFor(app, "mx.alarms.add").tap()
        let field = waitFor(app, "mx.editor.label")
        field.tap()
        field.typeText("Gym")
        XCTAssertEqual(field.value as? String, "Gym")
        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
        XCTAssertEqual(rowLabel(app), "Gym")

        switchLanguage(app, to: "zh-Hant", from: "en")
        XCTAssertEqual(rowLabel(app), "Gym", "a typed label is the user's own words, never translated")

        // And opening it again shows the typed text, not the placeholder.
        element(app, "mx.alarm.row").tap()
        XCTAssertEqual(waitFor(app, "mx.editor.label").value as? String, "Gym")
    }
}
