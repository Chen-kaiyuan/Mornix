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
        // M12: `mx.settings.language` moved from `primary` to `atBottom`.
        // The new "About ads" row (settings.aboutAds, in the permission card)
        // is 52.5pt with its divider, and at `.accessibility1` the language
        // row's bottom edge was already 0.5pt above the tab bar's top edge
        // on the baseline (measured 2026-12-26 on the SE, with the row
        // removed: `(16.0, 531.5, 343.0, 52.0)`, tab bar top 584.0). With the
        // row in, it starts at y=584 — under the floating tab bar, not
        // hittable without a scroll. The four sizes below `.accessibility1`
        // still reach it without one (68.5–106pt to spare). See the M12
        // report, "Existing tests changed".
        Page(name: "settings", launchArguments: ["-mxTab", "settings"],
             title: "mx.pageTitle", primary: ["mx.settings.snoozeRow"],
             atBottom: ["mx.settings.share", "mx.settings.language"]),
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

    /// The scroll container the current page scrolls with: its scroll view
    /// or, where it has none, its collection view.
    ///
    /// Since M9-C3 the Alarms page is a `List`, which XCUITest reports as a
    /// `CollectionView`, so `scrollViews.firstMatch` is not it. The scroll
    /// view is still tried first: the pages that have one (Clock, Stopwatch,
    /// Settings) and the editor's sheet keep being scrolled by it. What the
    /// container is asked to do is unchanged — only which element is found.
    private func scroller(in app: XCUIApplication) -> XCUIElement {
        let scrollView = app.scrollViews.firstMatch
        if scrollView.exists { return scrollView }
        let collectionView = app.collectionViews.firstMatch
        XCTAssertTrue(collectionView.exists, "the page has neither a scroll view nor a collection view to scroll")
        return collectionView
    }

    /// Scrolls until `e` is hittable, giving up after `tries`.
    @discardableResult
    private func reveal(_ app: XCUIApplication, _ e: XCUIElement, tries: Int = 10) -> Bool {
        for _ in 0..<tries {
            if e.isHittable { return true }
            scroller(in: app).swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return e.isHittable
    }

    /// The alarm time whose text is `text`, scrolled for until it is in the
    /// list: a `List` builds a row only once it is on screen, so at the
    /// largest sizes the first alarm's time is not in the tree when the page
    /// comes up. Matched by text, not by position — a swipe can bring a
    /// later alarm in above or below the one wanted, and their times are not
    /// the same height.
    private func revealAlarmTime(_ app: XCUIApplication, text: String) -> XCUIElement {
        let match = app.descendants(matching: .any)
            .matching(identifier: "mx.alarm.time")
            .matching(NSPredicate(format: "label == %@", text))
        for _ in 0..<10 {
            if match.firstMatch.exists { return match.firstMatch }
            scroller(in: app).swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        XCTAssertTrue(match.firstMatch.exists, "mx.alarm.time '\(text)' did not appear")
        return match.firstMatch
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
        let page = scroller(in: app)
        var swipes = 0
        for _ in 0..<tries {
            let before = contentSignature(page)
            page.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(0.7))
            let after = contentSignature(page)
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
            let container = scroller(in: app)
            print("MX-SCROLLED \(matrixName(page)): swipes=\(swipes) scroller=\(container.exists ? container.frame : .zero) "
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
    ///
    /// The alarm's time is scrolled for, not waited for: since M9-C3 the
    /// Alarms page is a `List`, which builds only the rows that are on
    /// screen. At `.accessibility5` on the SE the title and the summary card
    /// fill the screen above the ad banner — no alarm row exists to be
    /// found — whereas under the old `ScrollView` every row was built
    /// whether it was on screen or not, so a plain wait was enough. Two
    /// things follow for the measurement, and neither is a change to it:
    ///   - the title is read *before* the scroll, into a value. It is the
    ///     list's first row, and the swipe that brings the first alarm in
    ///     scrolls it off the top, where the `List` drops it from the tree —
    ///     an `XCUIElement` is a query, so one read afterwards finds nothing;
    ///   - the time is identified by its text, the same one at both sizes, so
    ///     the two heights are of the same alarm whichever rows a swipe
    ///     brought into the list (the seed's three times are not all the
    ///     same height: 103.5pt against 92.5pt at `.accessibility5`, 12h).
    func testDisplayDigitsStayFixedAboveTheCap() {
        var heights: [String: CGFloat] = [:]
        var timeText: String?
        for size in [Self.sizes[4].argument, Self.beyondCap] {
            let app = launch(Self.pages[0], size: size)
            // Before the scroll, and into values: an `XCUIElement` is a
            // query, and one evaluated after the swipe would find the title
            // gone — the first run of this failed on exactly that, the
            // print below asking for the title's frame once more.
            let title = onScreenTitle(app, "mx.pageTitle")
            XCTAssertTrue(title.exists, "title")
            let titleFrame = title.frame
            heights["title-\(size)"] = titleFrame.height
            let time: XCUIElement
            if let timeText {
                time = revealAlarmTime(app, text: timeText)
            } else {
                time = waitFor(app, "mx.alarm.time")
                timeText = time.label
            }
            heights["time-\(size)"] = time.frame.height
            print("MX-DTCAP \(size): alarm time \(time.frame) '\(timeText ?? "")' title \(titleFrame)")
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

    // MARK: - M7b: the bottom of a sheet, and a long city name

    /// The line every page keeps its primary controls above: the screen's
    /// height less the 34pt the home indicator occupies. On a phone with an
    /// indicator (the 18 Pro) the system already insets the content by it;
    /// the SE has none, and its sheet content ran to the screen's edge
    /// before M7b — so the SE is the device the assertions are about, and
    /// the same line is checked on both.
    private static let homeIndicator: CGFloat = 34

    private func homeIndicatorLine(_ app: XCUIApplication) -> CGFloat {
        app.frame.height - Self.homeIndicator
    }

    /// `arguments` carry `-mxLang` themselves; `uikitLanguage` is the
    /// system one (the picker's keyboard and the sheet's strings), which
    /// follows it.
    private func launch(_ arguments: [String], size: String, uikitLanguage: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
            + ["-mxNow", "2026-12-19T02:00:00Z",
               "-UIPreferredContentSizeCategoryName", size,
               "-AppleLanguages", "(\(uikitLanguage))",
               "-AppleLocale", uikitLanguage == "zh-Hans" ? "zh_CN" : "en_US"]
        app.launch()
        return app
    }

    /// Waits out the "added" toast that covers the bottom of the list.
    private func waitForTheSheetToClose(_ app: XCUIApplication) {
        let gone = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: gone, object: element(app, "mx.clock.sheetTitle"))
        _ = XCTWaiter().wait(for: [expectation], timeout: 10)
    }

    /// The share sheet's two actions end above the home-indicator line at
    /// both ends of the matrix, in both languages. Measured on the SE
    /// before the fix (M6 report, Out of scope §1): 647.5pt against 633pt —
    /// the sheet's content column was not inset by the bottom safe area
    /// because the SE has none.
    func testShareActionsClearTheHomeIndicatorLine() {
        for lang in ["en", "zh"] {
            for size in [Self.sizes[0], Self.sizes[4]] {
                let app = launch(["-mxTab", "clock", "-mxSeed", "world-default", "-mxEditor", "shareCard",
                                  "-mxLang", lang, "-mxHourCycle", "12", "-mxTheme", "light"],
                                 size: size.argument, uikitLanguage: lang == "zh" ? "zh-Hans" : "en")
                let line = homeIndicatorLine(app)
                for id in ["mx.share.copy", "mx.share.submit"] {
                    let e = waitFor(app, id)
                    XCTAssertTrue(e.isHittable, "\(lang) @ \(size.name): \(id) is not hittable — \(e.frame)")
                    XCTAssertLessThanOrEqual(e.frame.maxY, line,
                                             "\(lang) @ \(size.name): \(id) ends at \(e.frame.maxY), below the \(line)pt line")
                }
                print("MX-M7B share \(lang) \(size.name): copy \(element(app, "mx.share.copy").frame) "
                      + "submit \(element(app, "mx.share.submit").frame) preview \(element(app, "mx.share.preview").frame)")
                app.terminate()
            }
        }
    }

    /// The editor's footer (edit mode: the red Delete button) ends above the
    /// home-indicator line, and every field is still reachable by
    /// scrolling. Measured on the SE before the fix (M6 report, §6(a)):
    /// the button's fill ran 611.0–654.5pt — 21.5pt into the safe area —
    /// because the sheet's content column was not inset by the bottom safe
    /// area, as in the share sheet.
    func testEditorFooterClearsTheHomeIndicatorLineAndEveryFieldIsReachable() {
        for lang in ["en", "zh"] {
            for size in [Self.sizes[0], Self.sizes[4]] {
                let app = launch(["-mxTab", "alarms", "-mxSeed", "three", "-mxEditor", "edit",
                                  "-mxLang", lang, "-mxHourCycle", "12", "-mxTheme", "light"],
                                 size: size.argument, uikitLanguage: lang == "zh" ? "zh-Hans" : "en")
                let delete = waitFor(app, "mx.editor.delete")
                let line = homeIndicatorLine(app)
                XCTAssertTrue(delete.isHittable, "\(lang) @ \(size.name): mx.editor.delete is not hittable — \(delete.frame)")
                XCTAssertLessThanOrEqual(delete.frame.maxY, line,
                                         "\(lang) @ \(size.name): the Delete button ends at \(delete.frame.maxY), below the \(line)pt line")
                // The footer now ends above the line (577–621pt, where its
                // fill ran 611.0–654.5 before — M6 report §6(a)), so the
                // scroll view above it is that much shorter. Every field
                // must still be reachable — the last one, the snooze
                // switch, by scrolling to the end.
                for id in ["mx.editor.label", "mx.editor.sound", "mx.editor.snooze"] {
                    let e = element(app, id)
                    XCTAssertTrue(reveal(app, e), "\(lang) @ \(size.name): \(id) is not reachable by scrolling — \(e.frame)")
                }
                let snooze = element(app, "mx.editor.snooze")
                print("MX-M7B editor \(lang) \(size.name): delete \(delete.frame) snooze \(snooze.frame) scroller \(app.scrollViews.firstMatch.frame)")
                app.terminate()
            }
        }
    }

    /// The one city name wider than the text column of the 343pt card,
    /// 布宜诺斯艾利斯 in Chinese 12h, wraps onto a second line instead of
    /// being cut with an ellipsis (allowed by the user on 2026-12-20; the
    /// M3 report recorded the truncation). Buenos Aires is added through
    /// the picker, as a user would, because no debug seed carries it; the
    /// default seed stays under it, so 北京 is the short name beside it.
    ///
    /// The rule, asserted on both phones at `.large` and `.accessibility1`
    /// by reading the two names' heights back:
    ///   — 北京 (two ideographs: nowhere to break) is always ONE line. Where
    ///     its column is narrow it is shrunk to fit, so its height is AT
    ///     MOST one line of `body-strong` — 20.3pt at `.large`, 26.3 at
    ///     `.accessibility1` — and well under two.
    ///   — 布宜诺斯艾利斯 (seven: it breaks between characters) is TWO
    ///     lines wherever it does not fit one — measured on the 18 Pro at
    ///     `.accessibility1`, where the time column takes most of the row
    ///     (44.3pt against a 26.3pt line) — and one line where it does
    ///     (the 18 Pro at `.large`: 20.3pt).
    /// Lines are counted in the UNSHRUNK line of `body-strong`, not in
    /// 北京's own height: on a phone where 北京 shrinks (the SE at
    /// `.accessibility1`: 22.5pt) its height is not the unit.
    func testLongCityNameWrapsInsteadOfTruncating() {
        for size in [Self.sizes[0], Self.sizes[4]] {
            let app = launch(["-mxTab", "clock", "-mxSeed", "world-default", "-mxEditor", "citySearch:Buenos",
                              "-mxLang", "zh", "-mxHourCycle", "12", "-mxTheme", "light"],
                             size: size.argument, uikitLanguage: "zh-Hans")
            waitFor(app, "mx.clock.option.America/Argentina/Buenos_Aires").tap()
            waitForTheSheetToClose(app)
            let names = app.descendants(matching: .any).matching(identifier: "mx.clock.cityName").allElementsBoundByIndex
            let metas = app.descendants(matching: .any).matching(identifier: "mx.clock.cityMeta").allElementsBoundByIndex
            let buenos = names.first { $0.label == "布宜诺斯艾利斯" }
            let beijing = names.first { $0.label == "北京" }
            XCTAssertNotNil(buenos, "@ \(size.name): 布宜诺斯艾利斯 is not on the list — \(names.map(\.label))")
            XCTAssertNotNil(beijing, "@ \(size.name): 北京 is not on the list — \(names.map(\.label))")
            guard let buenos, let beijing,
                  let i = names.firstIndex(where: { $0.label == "布宜诺斯艾利斯" }) else { continue }
            let meta = metas[i]
            let times = app.descendants(matching: .any).matching(identifier: "mx.clock.cityTime").allElementsBoundByIndex
            let time = times[i]
            // The name keeps its column: it ends before the time column.
            XCTAssertLessThanOrEqual(buenos.frame.maxX + 1, time.frame.minX,
                                     "@ \(size.name): the name overlaps the time column — name \(buenos.frame), time \(time.frame)")
            // The description sits under the name, on the same leading edge.
            XCTAssertEqual(buenos.frame.minX, meta.frame.minX, accuracy: 1)
            XCTAssertLessThanOrEqual(buenos.frame.maxY, meta.frame.minY + 1)
            // 北京 is ONE line — not stacked, not cut. What "one line" can
            // assert is a bound, not an exact height: the name is shrunk to
            // fit where its column is narrow (`minimumScaleFactor`), and a
            // shrunk line is shorter — measured 22.5pt against the 26.3pt
            // unshrunk line on the SE at `.accessibility1`, where its column
            // is 43.5pt (the time column, "下午 11:00", takes 217.5 of the
            // 343pt card). So: at most the unshrunk line, and well under two
            // (stacked, it was 63pt: `shortIdeographicNameStaysOnOneLine`
            // holds the rule on the hosted row). The first version of this
            // assertion demanded the exact unshrunk height and failed on the
            // SE for the wrong reason — the name was right, the expectation
            // was not.
            let unshrunkLine: CGFloat = size.name == "large" ? 20.33 : 26.33
            XCTAssertLessThanOrEqual(beijing.frame.height, unshrunkLine + 0.5,
                                     "@ \(size.name): 北京 is \(beijing.frame.height)pt tall — one line is \(unshrunkLine)pt, so it is stacked")
            XCTAssertLessThan(beijing.frame.height, unshrunkLine * 1.3,
                              "@ \(size.name): 北京 is \(beijing.frame.height)pt tall — more than 1.3 lines (\(unshrunkLine)pt), so it is stacked")
            // The unshrunk line is the unit the long name is counted in: a
            // shrunk line is shorter in proportion, so 北京's own height is
            // not it on a phone where 北京 shrinks.
            let line = unshrunkLine
            let lines = buenos.frame.height / line
            print("MX-M7B clock \(size.name): buenos \(buenos.frame) beijing \(beijing.frame) = \(lines) lines, meta \(meta.frame) time \(time.frame)")
            // Which the long name is, by width. On the 343pt card the name is
            // wider than the text column at both sizes (`WorldClockTests`:
            // 115.9pt against 98.5pt), so it wraps; on the 370pt card it fits
            // one line at `.large` and wraps at `.accessibility1`.
            // Known issue, ruled by the user on 2026-12-20 (M7 report,
            // §Discovered product defects, defect 1): on the 375pt phone at
            // `.accessibility1` in zh 12h the time column, "下午 11:00",
            // takes 217.5 of the 343pt card and leaves the text column
            // 43.5pt — the name reads "布…", 18.5pt wide and 44.5 tall.
            // Pre-existing: on `be82863` the same row showed "…" alone. The
            // fix needs an explicit font-size computation (measured: no
            // layout modifier alone does it — the HStack splits the space
            // left between the time column and the spacer, and 119.5pt is
            // under the 130.5pt the time needs at `minimumScaleFactor(0.6)`),
            // so the user chose to ship and record it. Exactly this
            // combination is expected to fail below, on the WIDTH assertion
            // only; the 18 Pro at the same size, and both phones at
            // `.large`, stay hard assertions. When the defect is fixed this
            // will fail as "expected failure but none recorded" — remove it
            // then.
            let knownIssue375Accessibility1 = app.frame.width <= 375 && size.name != "large"
            if app.frame.width <= 375 || size.name != "large" {
                // Two lines. Not "twice 北京's height": a shrunk line is
                // shorter in proportion, and this name is shrunk to fit its
                // two lines (`minimumScaleFactor(0.7)`) — measured 44.3pt
                // against a 26.3pt line on the 18 Pro at `.accessibility1`,
                // 1.68 lines' worth, where two unshrunk lines would be 52.7.
                // What tells two lines from one is that it is taller than
                // one line can be; from a stacked single character, below,
                // that it is wider than one character.
                XCTAssertGreaterThan(buenos.frame.height, line * 1.3,
                                     "@ \(size.name): 布宜诺斯艾利斯 is \(buenos.frame.height)pt tall against a \(line)pt line — one line, so it is cut")
                XCTAssertLessThan(buenos.frame.height, line * 2.3,
                                  "@ \(size.name): 布宜诺斯艾利斯 is \(buenos.frame.height)pt tall against a \(line)pt line — more than two lines")
                // … and it takes its two lines as text, not as one
                // character a line: it is wider than one character of the
                // type (26.35pt at `.accessibility1`, 17 at `.large`).
                // (This is the assertion the known issue trips: "布…" is
                // 44.5pt tall — two lines, so the height holds — but only
                // 18.5pt wide. Measured 2026-12-20 23:59 on the SE.)
                if knownIssue375Accessibility1 {
                    XCTExpectFailure("known issue: 375pt phone, zh 12h, .accessibility1 — the name is cut (M7 report, defect 1)") {
                        XCTAssertGreaterThan(buenos.frame.width, size.name == "large" ? 17 : 26,
                                             "@ \(size.name): 布宜诺斯艾利斯 is \(buenos.frame.width)pt wide — one character, so it is stacked")
                    }
                } else {
                    XCTAssertGreaterThan(buenos.frame.width, size.name == "large" ? 17 : 26,
                                         "@ \(size.name): 布宜诺斯艾利斯 is \(buenos.frame.width)pt wide — one character, so it is stacked")
                }
            } else {
                // One line: it fits the column, so it is exactly one line tall.
                XCTAssertEqual(buenos.frame.height, line, accuracy: 0.5,
                               "@ \(size.name): 布宜诺斯艾利斯 is \(buenos.frame.height)pt tall against a \(line)pt line — it fits the column, so expected one line")
            }
            app.terminate()
        }
    }

    /// Buenos Aires, in the matrix's two languages and cycles, both themes,
    /// `.large` and `.accessibility1`: the screenshots the matrix script
    /// cannot take (no seed carries the city), written next to its files.
    func testCaptureBuenosAiresMatrix() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.buenosAiresDirName)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        print("MX-M7B-DIR \(dir.path)")
        for lang in ["zh", "en"] {
            for cycle in ["12", "24"] {
                for theme in ["light", "dark"] {
                    for size in [Self.sizes[0], Self.sizes[4]] {
                        let app = launch(["-mxTab", "clock", "-mxSeed", "world-empty", "-mxEditor", "citySearch:Buenos",
                                          "-mxLang", lang, "-mxHourCycle", cycle, "-mxTheme", theme],
                                          size: size.argument, uikitLanguage: lang == "zh" ? "zh-Hans" : "en")
                        waitFor(app, "mx.clock.option.America/Argentina/Buenos_Aires").tap()
                        waitForTheSheetToClose(app)
                        waitFor(app, "mx.clock.cityName")
                        // The toast leaves after a moment; the row must be shot clean.
                        RunLoop.current.run(until: Date().addingTimeInterval(3))
                        let name = "m7b-se-clock-buenosaires-\(lang)\(cycle)-\(theme)-\(size.name == "large" ? "l" : "ax1").png"
                        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(name))
                        print("MX-M7B-CAP \(name)")
                        app.terminate()
                    }
                }
            }
        }
    }

    /// Where `testCaptureBuenosAiresMatrix` writes: `Documents/m7b-buenosaires/`.
    static let buenosAiresDirName = "m7b-buenosaires"
}
