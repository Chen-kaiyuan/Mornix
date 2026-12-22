import XCTest

/// M9-C2: six alarm sounds of the app's own, in the editor's sound `Menu`.
///
/// The `Menu` lists `AlarmSound.allCases` — the system default, then the six
/// bundled files in the brief's order. A tap stores the choice; there is no
/// preview in the editor (the simulator cannot play an AlarmKit alert, so a
/// preview could not be self-tested here; the system ring is a device
/// acceptance item).
///
/// Launched on the isolated (Debug) system with the seed `three`, whose first
/// alarm ("Work") plays `birdsong` — not the default, so a row that still
/// read the default would show it. The sound `Menu`'s rows carry no
/// identifier on purpose: `AccessibilityUITests` tells the editor's values by
/// label, among the elements with no identifier. They are found by their
/// visible text, as a user sees them.
///
/// The captures the brief asks for are written to the runner's
/// `Documents/m9c2-sounds/`, from where `docs/reports/m9c2-screenshots/` is
/// filled (as `SnoozeDurationUITests` does): a SwiftUI `Menu` opens only on
/// a tap, which `simctl` cannot give.
@MainActor
final class AlarmSoundUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Where the captures are written.
    static let dirName = "m9c2-sounds"

    /// The Menu's rows, top to bottom, in English — `allCases`'s order.
    static let englishNames = ["Default", "Dawn", "Morning chime", "Birdsong", "Sunrise", "Rooster", "Morning breeze"]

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
        print("MX-M9C2-CAP \(name)")
    }

    private func appleLanguages(_ lang: String) -> String {
        "(\((["zh": "zh-Hans", "zh-Hant": "zh-Hant"] as [String: String])[lang] ?? "en"))"
    }

    /// The editor, already open on the first alarm of `three` (`-mxEditor
    /// edit` opens the list's first row), in `lang`.
    private func launchEditor(lang: String = "en", theme: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", theme,
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three", "-mxEditor", "edit",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", appleLanguages(lang),
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        waitFor(app, "mx.editor.save")
        return app
    }

    /// The alarm list with the seed `three`, in `lang`.
    private func launchList(lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", appleLanguages(lang),
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        waitFor(app, "mx.alarm.row")
        return app
    }

    /// Scrolls the sheet until `e` is above the Delete footer (edit mode).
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

    /// The open Menu's rows: the buttons whose label is one of `names` and
    /// that carry no identifier. A SwiftUI `Menu`'s rows are `button`s in
    /// XCUITest. The Menu's own trigger (`mx.editor.sound`) is a button too,
    /// and its label is the chosen sound — a name in `names` — so it is
    /// told from the rows by its identifier, not by its position.
    private func menuRows(_ app: XCUIApplication, names: [String]) -> [XCUIElement] {
        let predicate = NSPredicate(format: "label IN %@ AND identifier == ''", names)
        return app.buttons.matching(predicate).allElementsBoundByIndex
    }

    /// Opens the sound Menu and waits for its last row (`last`), so the list
    /// is complete when it is read.
    private func openMenu(_ app: XCUIApplication, names: [String]) {
        let menu = element(app, "mx.editor.sound")
        reveal(app, menu)
        menu.tap()
        XCTAssertTrue(app.buttons[names.last!].waitForExistence(timeout: 5), "the sound menu did not open")
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    }

    /// Closes the Menu without choosing: tap outside it.
    private func dismissMenu(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.04)).tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
    }

    // MARK: - U1: the Menu's seven rows, in order

    /// U1: seven rows, top to bottom: the default, then the six in
    /// `allCases`'s order. Read by their visible text; the order is the
    /// order on screen (top to bottom), which is the order a user reads.
    func testMenuListsTheDefaultAndTheSixSoundsInOrder() throws {
        let app = launchEditor()
        openMenu(app, names: Self.englishNames)
        let rows = menuRows(app, names: Self.englishNames)
            .sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(rows.map(\.label), Self.englishNames, "the sound menu's rows, top to bottom")
        XCTAssertEqual(rows.count, 7, "the menu must list exactly seven rows")
        try shoot("editor-sound-menu-en.png")
        app.terminate()
    }

    // MARK: - U2: pick one, save, reopen

    /// U2: pick "Sunrise" — not "Birdsong", which the seed's first alarm
    /// already plays and so could not show a change — Save, open the same
    /// alarm again: the Menu says "Sunrise", and the list's meta line does
    /// too. The whole path — editor state → draft → store → record → editor
    /// and list — in one go.
    func testPickingASoundAndSavingSticks() throws {
        // The list before anything is changed, for the capture: the seed's
        // first row and its meta line read "Weekdays · Birdsong".
        let list = launchList()
        try shoot("list-birdsong-en.png")
        list.terminate()

        let app = launchEditor()
        let menu = element(app, "mx.editor.sound")
        reveal(app, menu)
        XCTAssertEqual(menu.label, "Birdsong", "before: the seed's first alarm plays birdsong")
        try shoot("editor-before-en.png")

        openMenu(app, names: Self.englishNames)
        app.buttons["Sunrise"].tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        XCTAssertEqual(element(app, "mx.editor.sound").label, "Sunrise", "after picking Sunrise the Menu must say Sunrise")
        try shoot("editor-sunrise-en.png")

        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
        XCTAssertTrue(element(app, "mx.editor.save").waitForNonExistence(timeout: 10), "the editor did not close after Save")

        // The list's first row: its meta line says Sunrise.
        let meta = app.descendants(matching: .any).matching(identifier: "mx.alarm.meta").firstMatch
        XCTAssertTrue(meta.waitForExistence(timeout: 5), "the list's meta line")
        XCTAssertTrue((meta.label as String).contains("Sunrise"), "the list's meta line must say Sunrise, got \(meta.label)")
        try shoot("list-sunrise-en.png")

        // Reopen the same alarm: the Menu says Sunrise.
        element(app, "mx.alarm.row").tap()
        waitFor(app, "mx.editor.save")
        let reopened = element(app, "mx.editor.sound")
        reveal(app, reopened)
        XCTAssertEqual(reopened.label, "Sunrise", "after the save the alarm must play Sunrise, not \(reopened.label)")
        try shoot("editor-sunrise-reopened-en.png")
    }

    // MARK: - U3: the names in Chinese, both scripts

    /// U3: in Simplified Chinese the rows and the meta line say 鸟鸣; in
    /// Traditional, 鳥鳴. The seed's first alarm already plays birdsong, so
    /// the name is read where it is shown, in both places.
    func testTheSoundNamesInChineseBothScripts() throws {
        let expected = ["zh": ("鸟鸣", ["默认", "拂晓", "晨钟", "鸟鸣", "日出", "晨鸡", "晨风"]),
                       "zh-Hant": ("鳥鳴", ["預設", "拂曉", "晨鐘", "鳥鳴", "日出", "晨雞", "晨風"])]
        for lang in ["zh", "zh-Hant"] {
            let (birdsong, names) = expected[lang]!
            let app = launchList(lang: lang)
            let meta = app.descendants(matching: .any).matching(identifier: "mx.alarm.meta").firstMatch
            XCTAssertTrue(meta.waitForExistence(timeout: 5), "\(lang): the list's meta line")
            XCTAssertTrue((meta.label as String).contains(birdsong), "\(lang): the list's meta line must say \(birdsong), got \(meta.label)")
            print("MX-M9C2-LIST \(lang) meta \(meta.frame) '\(meta.label)' app \(app.frame)")
            try shoot("list-birdsong-\(lang).png")
            app.terminate()

            let editor = launchEditor(lang: lang)
            let menu = element(editor, "mx.editor.sound")
            reveal(editor, menu)
            XCTAssertEqual(menu.label, birdsong, "\(lang): the editor's sound Menu before choosing")
            openMenu(editor, names: names)
            let rows = menuRows(editor, names: names).sorted { $0.frame.minY < $1.frame.minY }
            XCTAssertEqual(rows.map(\.label), names, "\(lang): the sound menu's rows, top to bottom")
            try shoot("editor-sound-menu-\(lang).png")
            // Pick 日出 in the Menu: it says so at once — the choice is the
            // user's, in the user's language — and the editor is captured
            // with it chosen. `names[4]` is 日出: `names` follows the Menu's
            // order, the default then dawn, chime, birdsong, sunrise.
            editor.buttons[names[4]].tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            XCTAssertEqual(element(editor, "mx.editor.sound").label, names[4], "\(lang): after picking \(names[4]) the Menu must say \(names[4])")
            try shoot("editor-sunrise-\(lang).png")
            editor.terminate()
        }
    }

    // MARK: - U4: the open Menu fits the SE screen

    /// U4: opened in the sheet on the SE (375×667), the seven-row Menu stays
    /// inside the screen — the last row, "Morning breeze", whole on screen
    /// and hittable — and is not clipped by the sheet's top edge. Checked in
    /// the three languages, since the rows' widths differ, and in the dark
    /// theme for the capture.
    func testTheOpenMenuFitsTheScreen() throws {
        let names = ["en": Self.englishNames,
                     "zh": ["默认", "拂晓", "晨钟", "鸟鸣", "日出", "晨鸡", "晨风"],
                     "zh-Hant": ["預設", "拂曉", "晨鐘", "鳥鳴", "日出", "晨雞", "晨風"]]
        for lang in ["en", "zh", "zh-Hant"] {
            let app = launchEditor(lang: lang)
            openMenu(app, names: names[lang]!)
            let rows = menuRows(app, names: names[lang]!).sorted { $0.frame.minY < $1.frame.minY }
            XCTAssertEqual(rows.map(\.label), names[lang]!, "\(lang): the sound menu's rows, top to bottom")
            let screen = app.frame
            for row in rows {
                XCTAssertGreaterThanOrEqual(row.frame.minX, screen.minX, "\(lang): \(row.label) starts off the screen: \(row.frame)")
                XCTAssertLessThanOrEqual(row.frame.maxX, screen.maxX, "\(lang): \(row.label) runs off the screen: \(row.frame)")
                XCTAssertGreaterThanOrEqual(row.frame.minY, screen.minY, "\(lang): \(row.label) is above the screen: \(row.frame)")
                XCTAssertLessThanOrEqual(row.frame.maxY, screen.maxY, "\(lang): \(row.label) is below the screen: \(row.frame)")
                print("MX-M9C2-MENU \(lang) \(row.frame) '\(row.label)'")
            }
            let last = rows.last!
            XCTAssertLessThanOrEqual(last.frame.maxY, screen.maxY, "\(lang): the last row's bottom \(last.frame.maxY) is past the screen's \(screen.maxY)")
            XCTAssertTrue(last.isHittable, "\(lang): the last row is not hittable: \(last.frame)")
            try shoot("editor-sound-menu-fit-\(lang).png")
            dismissMenu(app)
            app.terminate()
        }

        // The dark theme, English, for the capture.
        let dark = launchEditor(theme: "dark")
        openMenu(dark, names: Self.englishNames)
        XCTAssertTrue(dark.buttons["Morning breeze"].isHittable, "dark: the last row is not hittable")
        try shoot("editor-sound-menu-dark-en.png")
        dark.terminate()
    }
}
