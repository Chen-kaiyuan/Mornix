import XCTest

/// M8-C1 (brief §4 item 3): the Settings page's language menu, open, with its
/// four options — the one item the brief says to look at hardest on the SE.
///
/// The menu is a SwiftUI `Menu`; no launch argument opens it and `simctl`
/// cannot tap, so the capture is taken from a UI test, the way
/// `DynamicTypeUITests.testCaptureBuenosAiresMatrix` takes its own.
///
/// Also the pages a launch argument *can* reach but only a tap completes:
/// the weekday capsules in the editor (the ruled zh-Hant names, 週一 not 周一).
@MainActor
final class M8C1ZHTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The four options, in `MxAppLanguage.allCases` order — the menu's order.
    private static let hantOptions = ["跟隨系統", "簡體中文", "繁體中文", "English"]
    /// Where `testCaptureSettingsAndEditor` writes.
    static let dirName = "m8c1-zh"

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    /// `lang` is the `-mxLang` value: `zh-Hant`, `zh` or `en`.
    private func launch(_ lang: String, tab: String, seed: String? = nil, editor: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var arguments = [
            "-mxTab", tab, "-mxNow", "2026-12-19T02:00:00Z", "-mxHourCycle", "24", "-mxTheme", "light",
            "-mxLang", lang, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        if let seed { arguments += ["-mxSeed", seed] }
        if let editor { arguments += ["-mxEditor", editor] }
        app.launchArguments = arguments
        app.launch()
        return app
    }

    /// The open menu's option labels, top to bottom. The result may be dropped
    /// by a caller that only wants the menu left open (a screenshot).
    @discardableResult
    private func openLanguageMenu(_ app: XCUIApplication) -> [String] {
        waitFor(app, "mx.settings.language").tap()
        // The menu is a new window's collection of buttons; wait for the
        // last option so the list is complete when it is read.
        let english = app.buttons["English"]
        XCTAssertTrue(english.waitForExistence(timeout: 5), "the language menu did not open")
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        return app.buttons.allElementsBoundByIndex
            .filter { Self.hantOptions.contains($0.label) || ["跟随系统", "简体中文", "繁体中文"].contains($0.label) }
            .map(\.label)
    }

    // MARK: - The menu, open, in Traditional Chinese

    /// The four options in order, every one of them in zh-Hant, on the SE's
    /// width and inside its screen.
    func testLanguageMenuHasFourOptionsInTraditionalChinese() {
        let app = launch("zh-Hant", tab: "settings")
        let row = waitFor(app, "mx.settings.language")
        // The row's accessibility label, as the app composes it (title and
        // current value): printed, and pinned by the call below.
        XCTAssertTrue(row.label.contains("語言"), "the row's title must be the zh-Hant settings.language, got \(row.label)")
        let options = openLanguageMenu(app)
        print("MX-M8C1-MENU row \(row.label) options \(options) app \(app.frame)")
        NSLog("MX-M8C1-MENU %@", options.joined(separator: " | "))
        XCTAssertEqual(options, Self.hantOptions, "the menu must read the four zh-Hant options in order")

        // Every option lies whole inside the screen: on the SE the menu is
        // as wide as its longest option, and none may be clipped. (The
        // system menu's own row height is UIKit's, not this design's — 42pt
        // measured — so it is recorded, not asserted.)
        for title in Self.hantOptions {
            let option = app.buttons[title]
            XCTAssertTrue(option.exists, "\(title) is not in the menu")
            XCTAssertTrue(option.isHittable, "\(title) is not reachable")
            let f = option.frame
            XCTAssertGreaterThanOrEqual(f.minX, app.frame.minX, "\(title) starts off the screen: \(f)")
            XCTAssertLessThanOrEqual(f.maxX, app.frame.maxX, "\(title) runs off the screen: \(f)")
            print("MX-M8C1-MENU-OPTION \(title) frame \(f)")
        }
        // The widest option is narrower than the screen.
        let widest = Self.hantOptions.map { app.buttons[$0].frame.width }.max() ?? 0
        XCTAssertLessThan(widest, app.frame.width, "an option is as wide as the screen")
    }

    /// Picking the new option from the menu, in a zh-Hans session, switches
    /// the page to zh-Hant. The row's label is its title, the current value
    /// and a separator (`语言、简体中文` before) — so the value is seen to
    /// change script, not just the title.
    func testPickingTraditionalChineseSwitchesThePage() {
        let app = launch("zh", tab: "settings")
        let before = waitFor(app, "mx.settings.language").label
        XCTAssertTrue(before.contains("语言"), "the session starts in zh-Hans, got \(before)")
        XCTAssertTrue(before.contains("简体中文"), "the current value is the zh-Hans one, got \(before)")
        waitFor(app, "mx.settings.language").tap()
        // In a zh-Hans session the option is written in Simplified glyphs.
        let option = app.buttons["繁体中文"]
        XCTAssertTrue(option.waitForExistence(timeout: 5), "the language menu did not open")
        option.tap()
        let row = waitFor(app, "mx.settings.language")
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        let after = row.label
        let hourCycle = waitFor(app, "mx.settings.hourCycle").label
        let appearance = waitFor(app, "mx.settings.appearance").label
        print("MX-M8C1-PICK before \(before) after \(after) hourCycle \(hourCycle) appearance \(appearance)")
        XCTAssertTrue(after.contains("語言"), "after picking 繁體中文 the row reads \(after)")
        XCTAssertTrue(after.contains("繁體中文"), "the value must now be the zh-Hant one, got \(after)")
        XCTAssertTrue(hourCycle.contains("時間格式"), "the next row switched too, got \(hourCycle)")
        XCTAssertTrue(appearance.contains("外觀"), "the appearance row switched too, got \(appearance)")
    }

    /// The same menu in Simplified Chinese has the new option too, as
    /// 繁体中文 — the brief's four-item menu in the other Chinese script.
    func testSimplifiedMenuHasTheNewOptionInSimplifiedGlyphs() {
        let app = launch("zh", tab: "settings")
        waitFor(app, "mx.settings.language")
        let options = openLanguageMenu(app)
        XCTAssertEqual(options, ["跟随系统", "简体中文", "繁体中文", "English"])
        app.terminate()
    }

    // MARK: - Evidence

    /// SE and Pro alike: the Settings page, the open language menu, the
    /// editor with a custom repeat (the weekday capsules), and the editor's
    /// snooze row — all in zh-Hant at the default text size.
    func testCaptureSettingsAndEditor() throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(Self.dirName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        func shoot(_ name: String) throws {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
            print("MX-M8C1-CAP \(name)")
        }

        let settings = launch("zh-Hant", tab: "settings")
        waitFor(settings, "mx.settings.snoozeRow")
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        try shoot("settings-zh-Hant.png")
        openLanguageMenu(settings)
        try shoot("settings-languagemenu-zh-Hant.png")
        settings.terminate()

        let editor = launch("zh-Hant", tab: "alarms", seed: "three", editor: "custom")
        waitFor(editor, "mx.editor.save")
        waitFor(editor, "mx.editor.weekday.2")
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        try shoot("editor-custom-zh-Hant.png")
        editor.terminate()

        // §4 item 2: the snooze row — "延遲響鬧" with its meta line — and
        // 儲存 in the same frame. On the SE the row is below the fold at the
        // default text size (the unscrolled editor is taller than 667pt and
        // the Delete footer covers what is under it), so the page is scrolled
        // until the row sits above the footer, then shot.
        let scrolled = launch("zh-Hant", tab: "alarms", seed: "three", editor: "edit")
        let save = waitFor(scrolled, "mx.editor.save")
        XCTAssertEqual(save.label, "儲存", "editor.save in zh-Hant")
        let toggle = waitFor(scrolled, "mx.editor.snooze")
        XCTAssertEqual(toggle.label, "延遲響鬧", "editor.snooze in zh-Hant, the full Apple-HK term")
        let delete = waitFor(scrolled, "mx.editor.delete")
        var swipes = 0
        while toggle.frame.midY > delete.frame.minY && swipes < 8 {
            scrolled.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            swipes += 1
        }
        XCTAssertLessThan(toggle.frame.midY, delete.frame.minY,
                          "the snooze row is still under the Delete footer: \(toggle.frame) vs \(delete.frame)")
        // The header stays put while the form scrolls.
        XCTAssertTrue(save.isHittable, "儲存 must still be in the header after scrolling")
        print("MX-M8C1-EDITOR-SNOOZE toggle \(toggle.label) \(toggle.frame) delete \(delete.frame) after \(swipes) swipes")
        try shoot("editor-snooze-zh-Hant.png")
        scrolled.terminate()

        NSLog("MX-M8C1-ZH-DIR %@", dir.path)
    }

    // MARK: - Evidence: the Simplified fixes that need a tap (§4 item 7)

    /// Three of the five approved Simplified fixes (brief §2), in the column
    /// they are in — the other two (`editor.save`, `clock.searchPlaceholder`)
    /// are on pages a launch argument reaches, and the matrix script takes
    /// them:
    ///   `toast.saved`        闹钟已存储 → 闹钟已保存   after Save
    ///   `clock.added`        城市已添加 → 已添加城市   after adding a city
    ///   `clock.addedAlready` 已在列表中 → 已添加       on a city already listed
    /// A toast is on screen for 2.5 s (`ToastCenter.duration`), so each shot
    /// is taken the moment `mx.toast` appears.
    func testCaptureToasts() throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(Self.dirName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func shoot(_ name: String) throws {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
            print("MX-M8C1-CAP \(name)")
        }

        // A new alarm, saved: the editor closes and the toast comes up over
        // the list.
        let saved = launch("zh", tab: "alarms")
        waitFor(saved, "mx.alarms.add").tap()
        let save = waitFor(saved, "mx.editor.save")
        XCTAssertEqual(save.label, "保存", "editor.save is one of the five Simplified fixes")
        save.tap()
        let toast = waitFor(saved, "mx.toast", timeout: 5)
        XCTAssertEqual(toast.label, "闹钟已保存", "toast.saved is one of the five Simplified fixes")
        try shoot("toast-saved-zh-Hans.png")
        saved.terminate()

        // Adding a city that is already in the list shows 已添加 on its row;
        // adding a new one shows the 已添加城市 toast.
        let added = launch("zh", tab: "clock", seed: "world-sf", editor: "citySearch:London")
        waitFor(added, "mx.clock.search")
        // London is one of the four defaults, so its row reads 已添加.
        let london = waitFor(added, "mx.clock.option.Europe/London")
        let meta = london.descendants(matching: .any).matching(identifier: "mx.clock.optionMeta").firstMatch
        XCTAssertTrue(meta.waitForExistence(timeout: 5), "the London row has no meta line")
        XCTAssertEqual(meta.label, "已添加", "clock.addedAlready is one of the five Simplified fixes")
        try shoot("clock-alreadyadded-zh-Hans.png")

        let dubai = launch("zh", tab: "clock", seed: "world-default", editor: "citySearch:Dubai")
        waitFor(dubai, "mx.clock.search")
        waitFor(dubai, "mx.clock.option.Asia/Dubai").tap()
        let addedToast = waitFor(dubai, "mx.toast", timeout: 5)
        XCTAssertEqual(addedToast.label, "已添加城市", "clock.added is one of the five Simplified fixes")
        try shoot("toast-added-zh-Hans.png")
        dubai.terminate()

        NSLog("MX-M8C1-ZH-DIR %@", dir.path)
    }
}
