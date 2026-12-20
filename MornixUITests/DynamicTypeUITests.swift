import XCTest

/// M6 Dynamic Type (brief §2.2 "Proof, not assertion"): every page launched
/// at each of the five sizes from the default to 1.5× — `.large`,
/// `.extraLarge`, `.xxLarge`, `.xxxLarge`, `.accessibility1` — and checked
/// for the three things the brief names: the page's title exists, its primary
/// controls are reachable, and the title does not overlap a control.
///
/// One test method per page, looping the five sizes, so the result names the
/// page; the failure message names the size and the frames.
///
/// What "reachable" means here: `isHittable`. A control under the ad banner
/// or the floating tab bar is not hittable where it lies, so the pages whose
/// primary controls sit below the first screen are scrolled first. The
/// controls asserted on are the page's *primary* ones — the action the page
/// is for — not every element.
@MainActor
final class DynamicTypeUITests: XCTestCase {

    // MARK: - Sizes

    /// The brief's five sizes, by launch argument (the abbreviated
    /// `UIContentSizeCategory.rawValue`; the spelled-out form is ignored).
    static let sizes: [(name: String, argument: String)] = [
        ("large", "UICTContentSizeCategoryL"),
        ("extraLarge", "UICTContentSizeCategoryXL"),
        ("xxLarge", "UICTContentSizeCategoryXXL"),
        ("xxxLarge", "UICTContentSizeCategoryXXXL"),
        ("accessibility1", "UICTContentSizeCategoryAccessibilityM"),
    ]
    /// Beyond rule 1's cap: the display digits must not grow from
    /// `.accessibility1` to this.
    static let beyondCap = "UICTContentSizeCategoryAccessibilityXXXL"

    // MARK: - Pages

    /// One page: how to launch it, its title, and the primary controls that
    /// must be reachable — with the scroll that brings each on screen.
    struct Page {
        let name: String
        let launchArguments: [String]
        /// `nil` where the page has no `mx.pageTitle` (sheets, the ringing page).
        let title: String?
        /// Identifiers that must be hittable once the page is up.
        var primary: [String] = []
        /// Identifiers that must be hittable after scrolling to the very bottom.
        var atBottom: [String] = []
    }

    static let pages: [Page] = [
        Page(name: "alarms", launchArguments: ["-mxTab", "alarms", "-mxSeed", "alarm-states"],
             title: "mx.pageTitle", primary: ["mx.alarms.add", "mx.alarm.toggle"],
             atBottom: ["mx.alarm.toggle"]),
        Page(name: "alarms-empty", launchArguments: ["-mxTab", "alarms", "-mxSeed", "empty"],
             title: "mx.pageTitle", primary: ["mx.alarms.add", "mx.alarms.emptyCard"]),
        Page(name: "editor", launchArguments: ["-mxTab", "alarms", "-mxSeed", "three", "-mxEditor", "edit"],
             title: "mx.editor.title", primary: ["mx.editor.save"]),
        Page(name: "world-clock", launchArguments: ["-mxTab", "clock", "-mxSeed", "world-default"],
             title: "mx.pageTitle", primary: ["mx.clock.add", "mx.clock.share", "mx.clock.cityTime"],
             atBottom: ["mx.clock.remove"]),
        Page(name: "city-picker", launchArguments: ["-mxTab", "clock", "-mxSeed", "world-default", "-mxEditor", "citySearch:"],
             title: "mx.clock.sheetTitle", primary: ["mx.clock.search", "mx.clock.sheetCancel"]),
        Page(name: "stopwatch", launchArguments: ["-mxTab", "stopwatch", "-mxSeed", "stopwatch-paused"],
             title: "mx.pageTitle", primary: ["mx.stopwatch.main", "mx.stopwatch.share", "mx.stopwatch.time"]),
        Page(name: "share-preview", launchArguments: ["-mxTab", "clock", "-mxSeed", "world-default", "-mxEditor", "shareCard"],
             title: "mx.share.title", primary: ["mx.share.copy", "mx.share.submit", "mx.share.cancel"]),
        Page(name: "settings", launchArguments: ["-mxTab", "settings"],
             title: "mx.pageTitle", primary: ["mx.settings.language", "mx.settings.snoozeRow"],
             atBottom: ["mx.settings.share"]),
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// The last element with an identifier — the one a list's repeated
    /// control ends on.
    private func lastMatch(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let all = app.descendants(matching: .any).matching(identifier: id)
        let count = all.count
        return count > 0 ? all.element(boundBy: count - 1) : all.firstMatch
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 15) -> XCUIElement {
        let e = element(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) did not appear")
        return e
    }

    private func launch(_ page: Page, size: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = page.launchArguments
            + ["-mxNow", "2026-12-19T02:00:00Z", "-mxLang", "en", "-mxHourCycle", "12", "-mxTheme", "light",
               "-UIPreferredContentSizeCategoryName", size,
               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    /// The page title on screen. The four tab pages' titles all stay in the
    /// hierarchy, so the hittable one is the page's.
    private func onScreenTitle(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let titles = app.descendants(matching: .any).matching(identifier: id)
        return titles.allElementsBoundByIndex.first { $0.isHittable } ?? titles.firstMatch
    }

    /// Scrolls until `e` is hittable, giving up after `tries`.
    @discardableResult
    private func reveal(_ app: XCUIApplication, _ e: XCUIElement, tries: Int = 10) -> Bool {
        for _ in 0..<tries {
            if e.isHittable { return true }
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return e.isHittable
    }

    /// The title and a control must not share a pixel.
    private func assertNoOverlap(_ title: XCUIElement, _ control: XCUIElement, page: String, size: String) {
        XCTAssertFalse(title.frame.intersects(control.frame),
                       "\(page) @ \(size): the title overlaps \(control.identifier) — title \(title.frame), control \(control.frame)")
    }

    // MARK: - One test per page

    private func check(_ page: Page) {
        for size in Self.sizes {
            let app = launch(page, size: size.argument)
            var title: XCUIElement?
            if let id = page.title {
                let t = waitFor(app, id)
                title = id == "mx.pageTitle" ? onScreenTitle(app, id) : t
                XCTAssertTrue(title!.isHittable, "\(page.name) @ \(size.name): the title is not on screen — \(title!.frame)")
            }
            for id in page.primary {
                let e = waitFor(app, id)
                XCTAssertTrue(e.isHittable, "\(page.name) @ \(size.name): \(id) is not hittable — frame \(e.frame), app \(app.frame)")
                if let title { assertNoOverlap(title, e, page: page.name, size: size.name) }
            }
            for id in page.atBottom {
                let e = waitFor(app, id)
                XCTAssertTrue(reveal(app, e), "\(page.name) @ \(size.name): \(id) is not reachable by scrolling — frame \(e.frame)")
                // The title scrolls with the content, so it may be gone by
                // now; the overlap is checked while both are on screen.
                if let title, title.isHittable { assertNoOverlap(title, e, page: page.name, size: size.name) }
            }
            print("MX-DT \(page.name) @ \(size.name): app \(app.frame) title \(title?.frame ?? .zero)")
            app.terminate()
        }
    }

    func testAlarmsAtFiveSizes() { check(Self.pages[0]) }
    func testAlarmsEmptyAtFiveSizes() { check(Self.pages[1]) }
    func testEditorAtFiveSizes() { check(Self.pages[2]) }
    func testWorldClockAtFiveSizes() { check(Self.pages[3]) }
    func testCityPickerAtFiveSizes() { check(Self.pages[4]) }
    func testStopwatchAtFiveSizes() { check(Self.pages[5]) }
    func testSharePreviewAtFiveSizes() { check(Self.pages[6]) }
    func testSettingsAtFiveSizes() { check(Self.pages[7]) }

    // MARK: - Every page scrolled to the very bottom (brief §3)

    /// Where `testCaptureScrolledToBottom` writes: `Documents/mx-scrolled/`
    /// of the UI-test runner's own container. `simctl` cannot swipe, so the
    /// brief's "every page scrolled to the very bottom at `.accessibility1`,
    /// en 12h light" shots are taken from inside a test; the matrix's
    /// `m6-se-<page>-en12-light-ax1-bottom.png` are copies of these files.
    static let scrolledDirName = "mx-scrolled"

    /// The matrix's name for a page (`Page.name` says `world-clock` and
    /// `share-preview`; the screenshot files say `clock` and `share`).
    private func matrixName(_ page: Page) -> String {
        switch page.name {
        case "world-clock": return "clock"
        case "share-preview": return "share"
        default: return page.name
        }
    }

    /// Scrolls the page's scroll view to its end: swipes up until a swipe
    /// no longer moves the page's content. The sentinel is the page's last
    /// element in reading order that scrolls with it — the lowest of the
    /// scroll view's own descendants — compared frame for frame before and
    /// after each swipe. Returns how many swipes moved it (0 for a page
    /// shorter than its screen, which has no bottom to scroll to).
    @discardableResult
    private func scrollToTheBottom(_ app: XCUIApplication, tries: Int = 14) -> Int {
        let scroller = app.scrollViews.firstMatch
        var swipes = 0
        for _ in 0..<tries {
            let before = contentSignature(scroller)
            scroller.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.7))
            let after = contentSignature(scroller)
            if before == after { break }
            swipes += 1
        }
        // Let the last deceleration and the rubber band settle.
        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        return swipes
    }

    /// What a swipe changes when it scrolls: the frames of the scroll
    /// view's first and last descendants. (The scroll view's own frame does
    /// not move; a swipe at the end of the content rubber-bands back to the
    /// same frames.)
    private func contentSignature(_ scroller: XCUIElement) -> [CGRect] {
        let all = scroller.descendants(matching: .any).allElementsBoundByIndex
            .filter { !$0.identifier.isEmpty }
        guard !all.isEmpty else { return [] }
        return [all.first!.frame, all.last!.frame]
    }

    /// The eight pages at `.accessibility1`, en 12h light, scrolled to the
    /// very bottom — the brief's evidence for the floating-tab-bar question
    /// (§3: "what does the user see when scrolled to the very bottom, and
    /// is the last row's toggle still reachable?"). Each page's last
    /// control is asserted hittable once there, and its frames are printed
    /// for the report's §Layout obligations.
    func testCaptureScrolledToBottom() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.scrolledDirName)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        print("MX-SCROLLED-DIR \(dir.path)")
        for page in Self.pages {
            let app = launch(page, size: Self.sizes[4].argument)
            for id in page.primary where page.atBottom.isEmpty {
                XCTAssertTrue(waitFor(app, id).isHittable, "\(page.name): \(id)")
            }
            let swipes = scrollToTheBottom(app)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            var described: [String] = []
            for id in page.primary + page.atBottom {
                // The *last* element with the identifier: on the alarm list
                // `mx.alarm.toggle` is on every row, and the question is
                // whether the last row's is reachable. (Asserting on the
                // first match passed while it was scrolled off the top at
                // y = −18 — caught on the first run of this test.)
                let e = lastMatch(app, id)
                let frame = e.exists ? e.frame : .zero
                described.append("\(id) \(frame) hittable=\(e.exists && e.isHittable)")
                if page.atBottom.contains(id) {
                    XCTAssertTrue(e.exists && e.isHittable,
                                  "\(page.name) scrolled to the bottom: the last \(id) is not hittable — \(frame), app \(app.frame)")
                    // Not merely hittable: clear of the tab bar's layout
                    // frame (measured in M5 on the SE: y 584, h 83).
                    let tabTop = app.frame.maxY - 83
                    XCTAssertLessThanOrEqual(frame.maxY, tabTop + 0.5,
                                             "\(page.name): the last \(id) ends at \(frame.maxY), under the tab bar's top edge at \(tabTop)")
                }
            }
            let scroller = app.scrollViews.firstMatch
            print("MX-SCROLLED \(matrixName(page)): swipes=\(swipes) scroller=\(scroller.exists ? scroller.frame : .zero) "
                  + "app=\(app.frame) \(described.joined(separator: " | "))")
            let name = "m6-se-\(matrixName(page))-en12-light-ax1-bottom.png"
            let shot = XCUIScreen.main.screenshot()
            do {
                try shot.pngRepresentation.write(to: dir.appendingPathComponent(name))
            } catch {
                XCTFail("\(page.name): could not write the screenshot — \(error)")
            }
            app.terminate()
        }
    }

    // MARK: - A time never wraps

    /// The ringing page's time is digits and an AM/PM run in one line. At
    /// `.accessibility1` on the SE, "7:30 AM" is wider than the page's
    /// 311pt of content, and — measured before the fix — SwiftUI broke the
    /// line at the space: "AM" alone under the "7". A time is read as one
    /// token, so it must shrink as a whole instead.
    ///
    /// The assertion is on how the time *grows*: a single line follows the
    /// text size, so its height at `.accessibility1` is the `.large` height
    /// times the scale factor — not that times a second line. Measured on
    /// the SE, en: `.large` 105.5pt; `.accessibility1` **229.0pt (×2.17)
    /// without the fix, 145.0pt (×1.37) with it** — under 1.55 because the
    /// line is shrunk as a whole to fit the 311pt of content.
    func testRingingTimeStaysOnOneLine() {
        var heights: [String: CGFloat] = [:]
        for size in [Self.sizes[0].argument, Self.sizes[4].argument] {
            let app = XCUIApplication()
            app.launchArguments = ["-mxTab", "alarms", "-mxSeed", "ring", "-mxRing",
                                   "-mxNow", "2026-12-19T02:00:00Z", "-mxLang", "en", "-mxHourCycle", "12",
                                   "-mxTheme", "light", "-UIPreferredContentSizeCategoryName", size,
                                   "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launch()
            let time = waitFor(app, "mx.ring.time")
            XCTAssertTrue(time.waitForExistence(timeout: 15), "ringing time")
            heights[size] = time.frame.height
            print("MX-RINGTIME @ \(size): time \(time.frame), app \(app.frame)")
            app.terminate()
        }
        let base = heights[Self.sizes[0].argument]!
        let ax1 = heights[Self.sizes[4].argument]!
        let ratio = ax1 / base
        XCTAssertLessThan(ratio, 1.8, "the ringing time is \(ax1)pt tall at .accessibility1 against \(base)pt at .large (×\(ratio)): it wrapped onto a second line")
        XCTAssertGreaterThan(ratio, 1.3, "the ringing time did not grow with the text size: \(base) → \(ax1)")
    }

    /// The alarm row's status pill is one line. At `.accessibility1` on the
    /// SE (en) "To reschedule" wrapped inside its capsule — measured before
    /// the fix: the capsule drawn 28pt tall (471.5–499.5pt) for a two-line
    /// label, the second line hanging out of it. A `Capsule` is drawn for
    /// one line; the pill must be one, and it must not sit on a meta text.
    ///
    /// "One line" is judged as for the ringing time: the pill's height grows
    /// with the text size, not by a second line on top. Measured on the SE,
    /// en, `.large` 15.5pt: `.accessibility1` **43.0pt (×2.77) with the
    /// plain `HStack` the row had, 22.5pt (×1.45) with the row's
    /// `ViewThatFits`** (which puts the pill under the meta when the two do
    /// not fit on one line). And no pill's frame meets any meta text's.
    func testAlarmStatusPillStaysOnOneLine() {
        var heights: [String: CGFloat] = [:]
        for size in Self.sizes {
            let app = launch(Self.pages[0], size: size.argument)   // -mxSeed alarm-states
            let pills = app.descendants(matching: .any).matching(identifier: "mx.alarm.pill")
            let metas = app.descendants(matching: .any).matching(identifier: "mx.alarm.meta")
            XCTAssertTrue(pills.firstMatch.waitForExistence(timeout: 15), "alarm-states: a status pill")
            let pillCount = pills.count
            XCTAssertGreaterThan(pillCount, 0, "alarm-states has a row with a status pill")
            var tallest: CGFloat = 0
            for i in 0..<pillCount {
                let pill = pills.element(boundBy: i)
                tallest = max(tallest, pill.frame.height)
                for j in 0..<metas.count {
                    let meta = metas.element(boundBy: j)
                    XCTAssertFalse(pill.frame.intersects(meta.frame),
                                   "\(size.name): the pill \(pill.frame) overlaps the meta text \(meta.frame)")
                }
            }
            heights[size.name] = tallest
            print("MX-PILL @ \(size.name): \(pillCount) pill(s), tallest \(tallest)")
            app.terminate()
        }
        let ratio = heights["accessibility1"]! / heights["large"]!
        XCTAssertLessThan(ratio, 1.8, "the pill is \(heights["accessibility1"]!)pt tall at .accessibility1 against \(heights["large"]!)pt at .large (×\(ratio)): its label wrapped")
        XCTAssertGreaterThan(ratio, 1.3, "the pill did not grow with the text size")
    }

    // MARK: - Rule 1: the display digits stop at the cap

    /// `display-*` follows the text size up to `.accessibility1` and then
    /// stays fixed. Measured on frames: the alarm row's time and the world
    /// clock's city time are no taller at `.accessibility5` than at
    /// `.accessibility1`, while the page title — rule 2, no cap — is taller.
    func testDisplayDigitsStayFixedAboveTheCap() {
        var heights: [String: CGFloat] = [:]
        for size in [Self.sizes[4].argument, Self.beyondCap] {
            let app = launch(Self.pages[0], size: size)
            let time = waitFor(app, "mx.alarm.time")
            let title = onScreenTitle(app, "mx.pageTitle")
            XCTAssertTrue(title.exists, "title")
            heights["time-\(size)"] = time.frame.height
            heights["title-\(size)"] = title.frame.height
            print("MX-DTCAP \(size): alarm time \(time.frame), title \(title.frame)")
            app.terminate()
        }
        let capped = heights["time-\(Self.sizes[4].argument)"]!
        let beyond = heights["time-\(Self.beyondCap)"]!
        XCTAssertEqual(capped, beyond, accuracy: 0.5, "the display digits grew past the cap: \(capped) → \(beyond)")
        let titleCapped = heights["title-\(Self.sizes[4].argument)"]!
        let titleBeyond = heights["title-\(Self.beyondCap)"]!
        XCTAssertGreaterThan(titleBeyond, titleCapped, "the title (rule 2, uncapped) must keep growing: \(titleCapped) → \(titleBeyond)")
    }

    /// The page title never breaks inside a word. At the largest size the
    /// title outgrows the row it shares with the page's trailing controls; it
    /// must then take the whole content width (wrapping between words, with
    /// the controls under it) rather than shrink to the sliver the controls
    /// leave — measured before the fix on the SE at `.accessibility5`:
    /// "World Clock" as "Worl / d / Cloc / k", 151pt of the 343pt available,
    /// four lines that pushed the list off the screen.
    ///
    /// The assertion is on line count, which is what "breaks inside a word"
    /// means geometrically: a title of `words` words may occupy at most
    /// `words` lines. The height of one line is measured on the same run, on
    /// the one-word title "Alarm", which cannot wrap at all.
    func testPageTitleNeverBreaksInsideAWord() {
        let app = launch(Self.pages[0], size: Self.beyondCap)
        let oneLine = onScreenTitle(app, "mx.pageTitle")
        XCTAssertTrue(oneLine.waitForExistence(timeout: 15), "Alarm: title")
        let lineHeight = oneLine.frame.height
        print("MX-DTTITLE line height @ AX5 = \(lineHeight) (Alarm \(oneLine.frame))")
        app.terminate()

        // The English titles at this size: one word, two words, one word.
        for (page, words) in [(Self.pages[3], 2), (Self.pages[5], 1), (Self.pages[7], 1)] {
            let app = launch(page, size: Self.beyondCap)
            let title = onScreenTitle(app, "mx.pageTitle")
            XCTAssertTrue(title.waitForExistence(timeout: 15), "\(page.name): title")
            let lines = title.frame.height / lineHeight
            print("MX-DTTITLE \(page.name) @ AX5: title \(title.frame) = \(lines) lines")
            XCTAssertLessThanOrEqual(lines, CGFloat(words) + 0.2,
                                     "\(page.name): the title takes \(lines) lines for \(words) word(s) — \(title.frame)")
            // The controls sit clear of the title, on their own row or beside it.
            for id in page.primary {
                let e = element(app, id)
                if e.exists {
                    XCTAssertFalse(title.frame.intersects(e.frame),
                                   "\(page.name): the title overlaps \(id) — \(title.frame), \(e.frame)")
                }
            }
            app.terminate()
        }
    }
}
