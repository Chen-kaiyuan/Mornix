import XCTest

/// M9-C2 + M10-B: the six alarm sounds of the app's own, in the editor's
/// sound **list** — a tap chooses a sound and previews it — with the
/// preview volume slider under the list.
///
/// What changed in M10-B (user ruling 2026-12-24: in place, no new page):
/// the sound `Menu` became a list in the field. Each row is a button with
/// its own identifier (`mx.editor.sound.<rawValue>`), the chosen row carries
/// the `selected` trait, and the row whose sound is **playing** has the
/// value "Playing" (the speaker icon is decorative and hidden from the
/// tree). `mx.editor.sound` is the list's container.
///
/// The preview is the app playing a `.caf` with `AVAudioPlayer` — nothing to
/// do with AlarmKit. That is why it **can** be self-tested on the simulator:
/// the probe of 12-24 showed `isPlaying` / `currentTime` / the end-of-file
/// callback all live there. What the simulator cannot vouch for is sound
/// coming out of a speaker; that stays a device acceptance item, as the
/// alarm's own ring does.
///
/// Launched on the isolated (Debug) system with the seed `three`, whose first
/// alarm ("Work") plays `birdsong` — not the default, so a row that still
/// read the default would show it.
///
/// The captures are written to the runner's `Documents/m10b-sounds/`.
@MainActor
final class AlarmSoundUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Where the captures are written.
    static let dirName = "m10b-sounds"

    /// The rows, top to bottom, in English — `allCases`'s order.
    static let englishNames = ["Default", "Dawn", "Morning chime", "Birdsong", "Sunrise", "Rooster", "Morning breeze"]

    /// `rawValue`s in the same order, for the row identifiers.
    static let rawValues = ["system", "dawn", "chime", "birdsong", "sunrise", "cockcrow", "breeze"]

    /// The row of a sound, by its identifier.
    private func row(_ app: XCUIApplication, _ rawValue: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "mx.editor.sound.\(rawValue)").firstMatch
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

    /// Writes a capture and the line the report quotes.
    private func shoot(_ name: String) throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(Self.dirName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
        print("MX-M10B-CAP \(name)")
    }

    private func appleLanguages(_ lang: String) -> String {
        "(\((["zh": "zh-Hans", "zh-Hant": "zh-Hant"] as [String: String])[lang] ?? "en"))"
    }

    private func launchArguments(lang: String, theme: String, editor: Bool) -> [String] {
        var args = [
            "-mxTab", "alarms", "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", theme,
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", "three",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", appleLanguages(lang),
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        if editor { args += ["-mxEditor", "edit"] }
        return args
    }

    /// The editor, already open on the first alarm of `three` (`-mxEditor
    /// edit` opens the list's first row), in `lang`.
    private func launchEditor(lang: String = "en", theme: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = launchArguments(lang: lang, theme: theme, editor: true)
        app.launch()
        waitFor(app, "mx.editor.save")
        return app
    }

    /// The alarm list with the seed `three`, in `lang`.
    private func launchList(lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = launchArguments(lang: lang, theme: "light", editor: false)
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

    /// The seven rows, top to bottom.
    private func rows(_ app: XCUIApplication) -> [XCUIElement] {
        Self.rawValues.map { row(app, $0) }.sorted { $0.frame.minY < $1.frame.minY }
    }

    /// The "Playing" value on a row, as the tree reports it.
    private func isPlaying(_ e: XCUIElement) -> Bool {
        (e.value as? String) == "Playing"
    }

    // MARK: - U1: the seven rows, in order, each a 44pt target

    /// U1: seven rows, top to bottom: the default, then the six in
    /// `allCases`'s order — by their labels, and each with its own
    /// identifier. Every row is at least 44pt tall and wide (DESIGN.md §8),
    /// and the container `mx.editor.sound` is its own element with the rows
    /// under it, which is what `AlarmFlowUITests` measures.
    func testTheListHasTheDefaultAndTheSixSoundsInOrder() throws {
        let app = launchEditor()
        let list = element(app, "mx.editor.sound")
        reveal(app, list)
        let rows = rows(app)
        XCTAssertEqual(rows.map(\.label), Self.englishNames, "the rows, top to bottom")
        XCTAssertEqual(rows.map(\.identifier), Self.rawValues.map { "mx.editor.sound.\($0)" },
                       "each row carries its own identifier, in the same order")
        // A row is exactly 44pt (`minHeight`), and the tree reports frames in
        // floating point: on the 18 Pro (3×) the first row read back
        // 43.99999999999994 — 6e-14 under — where the SE (2×) reads 44.0. A
        // row that really shrank would be a whole point or more short, so the
        // comparison allows half a point for the rounding and no more.
        for r in rows {
            XCTAssertGreaterThanOrEqual(r.frame.height, 44 - 0.5, "\(r.label) is \(r.frame.height)pt tall")
            XCTAssertGreaterThanOrEqual(r.frame.width, 44 - 0.5, "\(r.label) is \(r.frame.width)pt wide")
        }
        // The container is one element, distinct from its rows, and spans them
        // (same half-point allowance for the frame rounding).
        XCTAssertEqual(list.elementType, .other, "the container is a container, not one of the rows")
        XCTAssertGreaterThanOrEqual(list.frame.height, rows.reduce(0) { $0 + $1.frame.height } - 0.5, "the container spans the rows")
        // The seed's first alarm plays birdsong: that row, and only it, is selected.
        for r in rows {
            XCTAssertEqual(r.isSelected, r.label == "Birdsong", "\(r.label) selected")
        }
        try shoot("list-en.png")
        app.terminate()
    }

    // MARK: - U2: pick one, save, reopen

    /// U2: tap "Sunrise" — not "Birdsong", which the seed's first alarm
    /// already plays and so could not show a change — Save, open the same
    /// alarm again: the Sunrise row is the selected one, and the list's meta
    /// line says Sunrise too. The whole path — editor state → draft → store
    /// → record → editor and list — in one go.
    func testPickingASoundAndSavingSticks() throws {
        // The list before anything is changed, for the capture: the seed's
        // first row and its meta line read "Weekdays · Birdsong".
        let list = launchList()
        try shoot("list-birdsong-en.png")
        list.terminate()

        let app = launchEditor()
        reveal(app, element(app, "mx.editor.sound"))
        XCTAssertTrue(row(app, "birdsong").isSelected, "before: the seed's first alarm plays birdsong")
        XCTAssertFalse(row(app, "sunrise").isSelected, "before: Sunrise is not chosen")
        try shoot("editor-before-en.png")

        row(app, "sunrise").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        XCTAssertTrue(row(app, "sunrise").isSelected, "after tapping Sunrise its row must be the selected one")
        XCTAssertFalse(row(app, "birdsong").isSelected, "and Birdsong's must not be")
        try shoot("editor-sunrise-en.png")

        element(app, "mx.editor.save").tap()
        waitFor(app, "mx.alarm.row")
        XCTAssertTrue(element(app, "mx.editor.save").waitForNonExistence(timeout: 10), "the editor did not close after Save")

        // The list's first row: its meta line says Sunrise.
        let meta = app.descendants(matching: .any).matching(identifier: "mx.alarm.meta").firstMatch
        XCTAssertTrue(meta.waitForExistence(timeout: 5), "the list's meta line")
        XCTAssertTrue((meta.label as String).contains("Sunrise"), "the list's meta line must say Sunrise, got \(meta.label)")
        try shoot("list-sunrise-en.png")

        // Reopen the same alarm: the Sunrise row is the selected one.
        element(app, "mx.alarm.row").tap()
        waitFor(app, "mx.editor.save")
        reveal(app, element(app, "mx.editor.sound"))
        XCTAssertTrue(row(app, "sunrise").isSelected, "after the save the alarm must play Sunrise")
        XCTAssertFalse(row(app, "birdsong").isSelected, "and not Birdsong any more")
        try shoot("editor-sunrise-reopened-en.png")
    }

    // MARK: - U3: the names in Chinese, both scripts

    /// U3: in Simplified Chinese the rows and the meta line say 鸟鸣; in
    /// Traditional, 鳥鳴. The seed's first alarm already plays birdsong, so
    /// the name is read where it is shown, in both places. Tapping 日出 in
    /// either script selects it — the choice is the user's, in the user's
    /// language — and the editor is captured with it chosen.
    func testTheSoundNamesInChineseBothScripts() throws {
        let expected = ["zh": ("鸟鸣", ["默认", "拂晓", "晨钟", "鸟鸣", "日出", "晨鸡", "晨风"]),
                       "zh-Hant": ("鳥鳴", ["預設", "拂曉", "晨鐘", "鳥鳴", "日出", "晨雞", "晨風"])]
        for lang in ["zh", "zh-Hant"] {
            let (birdsong, names) = expected[lang]!
            let app = launchList(lang: lang)
            let meta = app.descendants(matching: .any).matching(identifier: "mx.alarm.meta").firstMatch
            XCTAssertTrue(meta.waitForExistence(timeout: 5), "\(lang): the list's meta line")
            XCTAssertTrue((meta.label as String).contains(birdsong), "\(lang): the list's meta line must say \(birdsong), got \(meta.label)")
            try shoot("list-birdsong-\(lang).png")
            app.terminate()

            let editor = launchEditor(lang: lang)
            reveal(editor, element(editor, "mx.editor.sound"))
            let rows = rows(editor)
            XCTAssertEqual(rows.map(\.label), names, "\(lang): the rows, top to bottom")
            XCTAssertTrue(row(editor, "birdsong").isSelected, "\(lang): Birdsong is the seed's choice")
            try shoot("list-\(lang).png")
            // `names[4]` is 日出: `names` follows the list's order, the
            // default then dawn, chime, birdsong, sunrise.
            row(editor, "sunrise").tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            XCTAssertEqual(row(editor, "sunrise").label, names[4], "\(lang): the tapped row")
            XCTAssertTrue(row(editor, "sunrise").isSelected, "\(lang): after tapping \(names[4]) its row must be selected")
            try shoot("editor-sunrise-\(lang).png")
            editor.terminate()
        }
    }

    // MARK: - U4: the list and the slider fit the SE screen

    /// U4: in the sheet on the SE (375×667), every row, the slider and its
    /// caption are whole on screen by scrolling — nothing is clipped by the
    /// sheet's top edge or the Delete footer, and the last row is hittable.
    /// Checked in the three languages, since the rows' widths differ, and in
    /// the dark theme for the capture.
    func testTheListAndTheSliderFitTheScreen() throws {
        for lang in ["en", "zh", "zh-Hant"] {
            let app = launchEditor(lang: lang)
            let screen = app.frame
            let delete = element(app, "mx.editor.delete")
            XCTAssertTrue(delete.waitForExistence(timeout: 5), "\(lang): the Delete footer (edit mode)")
            // Each row, scrolled into the band between the header and the footer.
            for rawValue in Self.rawValues {
                let r = row(app, rawValue)
                reveal(app, r)
                XCTAssertGreaterThanOrEqual(r.frame.minX, screen.minX, "\(lang): \(r.label) starts off the screen: \(r.frame)")
                XCTAssertLessThanOrEqual(r.frame.maxX, screen.maxX, "\(lang): \(r.label) runs off the screen: \(r.frame)")
                XCTAssertLessThan(r.frame.maxY, delete.frame.minY, "\(lang): \(r.label) is under the Delete footer: \(r.frame)")
                XCTAssertTrue(r.isHittable, "\(lang): \(r.label) is not hittable: \(r.frame)")
                print("MX-M10B-ROW \(lang) \(r.frame) '\(r.label)'")
            }
            let slider = element(app, "mx.editor.previewVolume")
            reveal(app, slider)
            XCTAssertLessThanOrEqual(slider.frame.maxX, screen.maxX, "\(lang): the slider runs off the screen: \(slider.frame)")
            XCTAssertTrue(slider.isHittable, "\(lang): the slider is not hittable: \(slider.frame)")
            try shoot("list-fit-\(lang).png")
            app.terminate()
        }

        // The dark theme, English, for the capture.
        let dark = launchEditor(theme: "dark")
        reveal(dark, element(dark, "mx.editor.previewVolume"))
        XCTAssertTrue(row(dark, "breeze").isHittable, "dark: the last row is not hittable")
        try shoot("list-dark-en.png")
        dark.terminate()
    }

    // MARK: - U5: a tap previews; the preview ends; Default plays nothing

    /// U5: the preview, as the tree shows it. Tapping a row puts "Playing"
    /// on that row and on no other; it goes when the file ends (the six
    /// files are 4–5 s); tapping "Default" — no file of the app's — selects
    /// it and plays nothing, and stops a preview that was on; tapping a
    /// second row while one is playing moves "Playing" to it.
    func testATapPreviewsAndThePreviewEnds() throws {
        let app = launchEditor()
        reveal(app, element(app, "mx.editor.sound"))

        XCTAssertFalse(isPlaying(row(app, "birdsong")), "nothing plays before a tap")

        row(app, "sunrise").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        XCTAssertTrue(isPlaying(row(app, "sunrise")), "a tap on Sunrise previews it")
        XCTAssertFalse(isPlaying(row(app, "birdsong")), "and nothing else")
        XCTAssertTrue(row(app, "sunrise").isSelected)
        try shoot("editor-playing-en.png")

        // sunrise.caf is 5.0 s: at 2 s it is still on, at 6 s it is over.
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        XCTAssertTrue(isPlaying(row(app, "sunrise")), "2 s in, the 5 s file is still playing")
        RunLoop.current.run(until: Date().addingTimeInterval(4.0))
        XCTAssertFalse(isPlaying(row(app, "sunrise")), "6 s in, the file has ended and the row is no longer playing")
        XCTAssertTrue(row(app, "sunrise").isSelected, "the choice outlives the preview")

        // Default: chosen, not played.
        row(app, "system").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        XCTAssertTrue(row(app, "system").isSelected, "Default can be chosen")
        XCTAssertFalse(isPlaying(row(app, "system")), "Default has no file of the app's, so nothing plays")
        try shoot("editor-default-en.png")

        // One while another is on: "Playing" moves.
        row(app, "birdsong").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        XCTAssertTrue(isPlaying(row(app, "birdsong")))
        row(app, "chime").tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        XCTAssertFalse(isPlaying(row(app, "birdsong")), "the first preview stopped")
        XCTAssertTrue(isPlaying(row(app, "chime")), "the second one is on")
    }

    // MARK: - U6: the preview volume, and that it survives a relaunch

    /// U6: the slider reports its value as a percentage, `adjust` moves it,
    /// and the value is still there after the app is relaunched — the
    /// volume is a setting, not a property of one editor session.
    ///
    /// The slider starts wherever the last run left it (the probe of 12-24
    /// left 26% in the simulator's defaults), so the test moves it **away
    /// from where it is**: down when it is above half, up when below.
    /// `adjust(toNormalizedSliderPosition:)` lands near, not on, the
    /// requested position (0.3 read back as 26%), so the assertions are
    /// "moved by at least 20 points" and "the same after the relaunch".
    func testThePreviewVolumeMovesAndSurvivesARelaunch() throws {
        let app = launchEditor()
        let slider = element(app, "mx.editor.previewVolume")
        reveal(app, slider)
        // Named for VoiceOver: "80%" alone would not say of what.
        XCTAssertEqual(slider.label, "Preview volume", "the slider's accessibility label")
        let before = try XCTUnwrap(slider.value as? String, "the slider reports a value")
        let beforePoints = try percentPoints(before)
        print("MX-M10B-SLIDER before '\(before)'")

        // Away from where it is: toward the far end.
        let target: Double = beforePoints > 50 ? 0.1 : 0.9
        slider.adjust(toNormalizedSliderPosition: target)
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        let moved = try XCTUnwrap(slider.value as? String, "the slider reports a value after adjust")
        let movedPoints = try percentPoints(moved)
        print("MX-M10B-SLIDER moved '\(moved)'")
        XCTAssertGreaterThanOrEqual(abs(movedPoints - beforePoints), 20, "adjust moves the slider (from \(before) to \(moved))")
        try shoot("editor-volume-\(target == 0.1 ? "low" : "high")-en.png")
        app.terminate()

        let again = XCUIApplication()
        again.launchArguments = app.launchArguments
        again.launch()
        waitFor(again, "mx.editor.save")
        let slider2 = element(again, "mx.editor.previewVolume")
        reveal(again, slider2)
        let after = try XCTUnwrap(slider2.value as? String, "the slider reports a value after relaunch")
        print("MX-M10B-SLIDER relaunch '\(after)'")
        XCTAssertEqual(after, moved, "the preview volume survives a relaunch")
        XCTAssertNotEqual(after, before, "and is the moved value, not the one before")
    }

    /// "26%" → 26.
    private func percentPoints(_ value: String) throws -> Int {
        try XCTUnwrap(Int(value.dropLast()), "not a percentage: \(value)")
    }
}
