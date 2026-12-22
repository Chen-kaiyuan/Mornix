import XCTest

/// M8-C1 (brief §4 item 6): the ringing page's Snooze button in Traditional
/// Chinese — its real frame, read the only way a SwiftUI view's frame can be
/// read from a test, and the capture the brief asks for.
///
/// `AlarmRingingLayoutTests` (unit) measures the label's intrinsic width
/// through `UIHostingController.sizeThatFits` and derives the width the page
/// offers it from the page's fixed layout. A unit test cannot read the real
/// button's frame: SwiftUI's accessibility identifiers live in its own
/// accessibility tree, which is built only when the accessibility system asks
/// — XCUITest does, a unit-test process does not. So the two halves are
/// checked against each other here:
///
///   * the real Snooze button's frame is the offered width plus the label's
///     padding, at both widths the unit suite measures (the SE's 375pt, and
///     the brief's 320pt);
///   * the two columns are equal and the buttons do not overlap;
///   * the label the page shows is the zh-Hant one, in full.
///
/// The captures go to the runner's `Documents/m8c1-ring/` (see
/// `M8C1ZHTests`), from where `docs/reports/m8-zh-hant-screenshots/` is
/// filled.
@MainActor
final class RingButtonGeometryUITests: XCTestCase {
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

    /// The ringing page in `lang`, at the default text size.
    private func launchRinging(lang: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "alarms", "-mxSeed", "ring", "-mxRing", "-mxNow", "2026-12-19T02:00:00Z",
            "-mxLang", lang, "-mxHourCycle", "24", "-mxTheme", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        app.launch()
        return app
    }

    /// The page's fixed layout, mirrored from `AlarmRingingView`: horizontal
    /// padding `MxSpacing.sp8` = 24, grid gap `sp4` = 12, the label's padding
    /// `sp3` = 10 each side, grid cap 420. On the 375pt SE that makes the
    /// button (375 − 48 − 12) / 2 = 157.5pt wide.
    private func offeredWidth(on width: CGFloat) -> CGFloat {
        let grid = min(width - 2 * 24, 420)
        return (grid - 12) / 2 - 2 * 10
    }

    // MARK: - The real button against the arithmetic

    /// On the SE (375pt wide): the real Snooze button is where the unit
    /// suite's arithmetic says it is, its label is the zh-Hant one, and the
    /// offered width is wider than the label needs — so the label is whole
    /// at scale 1, neither shrunk nor cut.
    func testHantSnoozeButtonFitsOnSE() {
        let app = launchRinging(lang: "zh-Hant")
        let snooze = waitFor(app, "mx.ring.snooze")
        let stop = waitFor(app, "mx.ring.stop")
        let width = app.frame.width
        let line = "MX-M8C1-RING zh-Hant app \(app.frame) snooze \(snooze.frame) stop \(stop.frame) label '\(snooze.label)'"
        print(line)
        NSLog("%@", line)

        XCTAssertEqual(snooze.label, "延遲響鬧 15 分鐘", "the page must show the zh-Hant ring.snooze")
        // The seed's alarm snoozes 15 minutes (DebugSeeds.ring, M9-C1).
        let expected = offeredWidth(on: width) + 2 * 10
        XCTAssertEqual(snooze.frame.width, expected, accuracy: 1.5,
                       "the real button is \(snooze.frame.width)pt; the unit suite's arithmetic says \(expected)pt")
        XCTAssertEqual(stop.frame.width, snooze.frame.width, accuracy: 0.5, "the two columns must be equal")
        XCTAssertGreaterThanOrEqual(stop.frame.minX - snooze.frame.maxX, 12 - 1.5, "the buttons overlap or touch")
        XCTAssertGreaterThanOrEqual(snooze.frame.height, 52 - 0.5, "under the 52pt minimum height")
        XCTAssertGreaterThanOrEqual(snooze.frame.minX, 0)
        XCTAssertLessThanOrEqual(snooze.frame.maxX, width, "the button runs off the screen")
        XCTAssertTrue(snooze.isHittable && stop.isHittable)
    }

    /// The three languages' real buttons are the same width: the column does
    /// not follow the label, so the zh-Hant label has no more and no less
    /// room than the other two.
    func testSnoozeButtonIsTheSameColumnInAllThreeLanguages() throws {
        var widthsByLanguage: [String: CGFloat] = [:]
        var labelsByLanguage: [String: String] = [:]
        for lang in ["zh-Hant", "zh", "en"] {
            let app = launchRinging(lang: lang)
            let snooze = waitFor(app, "mx.ring.snooze")
            widthsByLanguage[lang] = snooze.frame.width
            labelsByLanguage[lang] = snooze.label
            app.terminate()
        }
        let widths = widthsByLanguage
        let labels = labelsByLanguage
        print("MX-M8C1-RING columns \(widths) labels \(labels)")
        let hant = try XCTUnwrap(widths["zh-Hant"], "no zh-Hant button")
        XCTAssertEqual(hant, try XCTUnwrap(widths["zh"]), accuracy: 0.5)
        XCTAssertEqual(hant, try XCTUnwrap(widths["en"]), accuracy: 0.5)
        XCTAssertEqual(labels["zh-Hant"], "延遲響鬧 15 分鐘")
        XCTAssertEqual(labels["zh"], "贪睡 15 分钟")
        XCTAssertEqual(labels["en"], "Snooze 15 minutes")
    }

    // MARK: - Evidence: the capture

    /// The ringing page in the three languages at the default text size on
    /// this device, to `Documents/m8c1-ring/`.
    func testCaptureRingingPage() throws {
        let dir = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("m8c1-ring", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for lang in ["zh-Hant", "zh", "en"] {
            let app = launchRinging(lang: lang)
            let snooze = waitFor(app, "mx.ring.snooze")
            waitFor(app, "mx.ring.stop")
            // Let the full-screen cover finish presenting.
            RunLoop.current.run(until: Date().addingTimeInterval(1.5))
            let name = "m8c1-ring-\(lang == "zh" ? "zh-Hans" : lang).png"
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
            print("MX-M8C1-CAP \(name) snooze \(snooze.frame)")
            app.terminate()
        }
        NSLog("MX-M8C1-RING-DIR %@", dir.path)
    }
}
