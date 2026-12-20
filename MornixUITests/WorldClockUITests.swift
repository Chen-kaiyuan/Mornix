import XCTest

/// M3 world clock flow (brief §6.2): the four default cities, adding a city
/// from the search sheet, deleting one without a confirmation, and the "no
/// matching cities" state.
///
/// Every locator is an `mx.` accessibility identifier; no localised text is
/// used to find an element. The app is launched with `-mxSeed world-default`,
/// a world clock on throwaway defaults, so a run never starts from the cities
/// an earlier run (or a screenshot capture) left in the simulator.
@MainActor
final class WorldClockUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches on the World Clock tab with exactly the four default cities.
    private func launch(lang: String = "en", hourCycle: String = "24", seed: String = "world-default") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", "clock", "-mxLang", lang, "-mxHourCycle", hourCycle,
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", seed,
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
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    private func context(_ i: Int) -> String { "row \(i)" }

    /// A row is counted by its delete button: exactly one per city row.
    private func rowCount(_ app: XCUIApplication) -> Int {
        elements(app, "mx.clock.remove").count
    }

    /// The city names on the list, top to bottom.
    private func cityNames(_ app: XCUIApplication) -> [String] {
        elements(app, "mx.clock.cityName").allElementsBoundByIndex.map(\.label)
    }

    // MARK: - The default list

    func testDefaultCitiesAreListedSortedByTheirTime() throws {
        let app = launch()
        waitFor(app, "mx.clock.add")

        // 2026-12-19T02:00Z: London 02:00, Beijing 10:00, Sydney 13:00, New
        // York 21:00 — still on Dec 18. The sort key is the time of day
        // (brief §4.1), so New York, the latest, is last although its
        // calendar date is the earliest.
        waitUntil("four city rows") { self.rowCount(app) == 4 }
        XCTAssertEqual(rowCount(app), 4, "expected the four default cities")
        XCTAssertEqual(cityNames(app), ["London", "Beijing", "Sydney", "New York"],
                       "cities are not ordered by their wall-clock time, earliest first")

        // The times themselves, in 24-hour form, and the offset under each.
        let times = elements(app, "mx.clock.cityTime").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(times, ["02:00", "10:00", "13:00", "21:00"])
        let offsets = elements(app, "mx.clock.cityOffset").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(offsets, ["UTC", "+8h", "+11h", "\u{2212}5h"])
        // The description line is "country · day"; New York is still on Dec 18.
        // The separator is bound to the country with a no-break space (M7),
        // so a row that wraps breaks after the "·", never before it.
        let metas = elements(app, "mx.clock.cityMeta").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(metas, ["United Kingdom\u{00A0}· Today", "China\u{00A0}· Today",
                               "Australia\u{00A0}· Today", "United States\u{00A0}· Yesterday"])

        // The "+" meets the 44pt minimum.
        let add = element(app, "mx.clock.add").frame
        XCTAssertGreaterThanOrEqual(add.width, 44)
        XCTAssertGreaterThanOrEqual(add.height, 44)
        // So does every row's delete button (DESIGN.md §8: 20pt glyph, 44pt hit area).
        for remove in elements(app, "mx.clock.remove").allElementsBoundByIndex {
            let f = remove.frame
            XCTAssertGreaterThanOrEqual(f.width, 44, "the delete button is \(f.width)pt wide")
            XCTAssertGreaterThanOrEqual(f.height, 44, "the delete button is \(f.height)pt tall")
        }
        XCTAssertFalse(element(app, "mx.clock.emptyCard").exists, "the empty state must not show with cities on the list")
    }

    // MARK: - Adding a city

    func testAddingACityFromTheSheetGrowsTheListAndToasts() throws {
        let app = launch()
        waitFor(app, "mx.clock.add")
        waitUntil("four city rows") { self.rowCount(app) == 4 }

        element(app, "mx.clock.add").tap()
        waitFor(app, "mx.clock.sheetTitle")
        // A blank query lists the whole catalogue, and Beijing — already on the
        // list — is one disabled row in it.
        waitFor(app, "mx.clock.option.Asia/Shanghai")
        XCTAssertFalse(element(app, "mx.clock.option.Asia/Shanghai").isEnabled, "a city on the list must be disabled in the sheet")
        XCTAssertEqual(element(app, "mx.clock.option.Asia/Shanghai")
            .descendants(matching: .any).matching(identifier: "mx.clock.optionMeta").firstMatch.label, "Added")

        let search = waitFor(app, "mx.clock.search")
        search.tap()
        search.typeText("Tokyo")
        let tokyo = waitFor(app, "mx.clock.option.Asia/Tokyo")
        XCTAssertEqual(elements(app, "mx.clock.optionName").count, 1, "'Tokyo' should match exactly one city")
        XCTAssertTrue(tokyo.isEnabled)
        tokyo.tap()

        // The sheet closes, the toast comes up, and the list has five rows.
        waitFor(app, "mx.toast")
        waitUntil("the sheet to close") { !self.element(app, "mx.clock.sheetTitle").exists }
        waitUntil("five city rows") { self.rowCount(app) == 5 }
        XCTAssertTrue(cityNames(app).contains("Tokyo"), "Tokyo is not on the list: \(self.cityNames(app))")
        XCTAssertFalse(element(app, "mx.clock.emptyCard").exists)
    }

    // MARK: - Deleting a city

    func testDeletingACityRemovesItsRowWithoutAskingAndToasts() throws {
        let app = launch()
        waitFor(app, "mx.clock.add")
        waitUntil("four city rows") { self.rowCount(app) == 4 }

        // Delete Sydney (third row: London, Beijing, Sydney, New York). No
        // dialog: the row goes and the toast comes up.
        XCTAssertEqual(elements(app, "mx.clock.remove").element(boundBy: 2).label, "Remove Sydney")
        elements(app, "mx.clock.remove").element(boundBy: 2).tap()
        waitFor(app, "mx.toast")
        XCTAssertFalse(element(app, "mx.confirm.ok").exists, "deleting a city must not ask for confirmation")
        waitUntil("three city rows") { self.rowCount(app) == 3 }
        XCTAssertEqual(cityNames(app), ["London", "Beijing", "New York"])

        // The delete button's accessible name names the city.
        XCTAssertEqual(elements(app, "mx.clock.remove").element(boundBy: 0).label, "Remove London")
    }

    // MARK: - Empty search

    func testSearchingWithNoMatchShowsTheEmptyResult() throws {
        let app = launch()
        waitFor(app, "mx.clock.add").tap()
        waitFor(app, "mx.clock.sheetTitle")

        let search = waitFor(app, "mx.clock.search")
        search.tap()
        search.typeText("zzzz")
        waitFor(app, "mx.clock.noMatch")
        XCTAssertEqual(elements(app, "mx.clock.optionName").count, 0, "'zzzz' must match no city")

        // Clearing the query brings the catalogue back.
        search.tap()
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        waitFor(app, "mx.clock.option.Asia/Shanghai")
        XCTAssertFalse(element(app, "mx.clock.noMatch").exists)
    }

    // MARK: - Chinese, 12-hour

    /// zh 12h writes the period in front of the digits as one run, `上午 9:00`.
    func testChineseTwelveHourShowsThePeriodAndTheDayWordsInChinese() throws {
        let app = launch(lang: "zh", hourCycle: "12")
        waitFor(app, "mx.clock.add")
        waitUntil("four city rows") { self.rowCount(app) == 4 }

        XCTAssertEqual(cityNames(app), ["伦敦", "北京", "悉尼", "纽约"])
        let times = elements(app, "mx.clock.cityTime").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(times, ["上午 2:00", "上午 10:00", "下午 1:00", "下午 9:00"])
        let metas = elements(app, "mx.clock.cityMeta").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(metas, ["英国\u{00A0}· 今天", "中国\u{00A0}· 今天", "澳大利亚\u{00A0}· 今天", "美国\u{00A0}· 昨天"])
        let offsets = elements(app, "mx.clock.cityOffset").allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(offsets, ["UTC", "GMT+8", "GMT+11", "GMT\u{2212}5"])
        XCTAssertEqual(element(app, "mx.clock.add").label, "添加城市")
    }

    // MARK: - The empty state

    func testAnEmptiedListShowsTheEmptyStateAndNoRows() throws {
        let app = launch(seed: "world-empty")
        waitFor(app, "mx.clock.emptyCard")
        waitFor(app, "mx.clock.emptyTitle")
        waitFor(app, "mx.clock.emptyHint")
        XCTAssertEqual(rowCount(app), 0, "no city row with an empty list")
        waitFor(app, "mx.clock.add")
    }

    // MARK: - Layout: nothing is truncated on the narrow content

    /// In every row, the name, the description and the offset each fit on one
    /// line inside the row, and the time column and the delete button do not
    /// overlap. English + 12h with the longest names of the 12-city seed
    /// (`San Francisco`, `Kuala Lumpur`) on the default phone.
    /// What this can and cannot see: XCUITest reports an element's `label`
    /// as the full string even when the screen shows it truncated with an
    /// ellipsis, and the frames of a truncated one-line text are the same
    /// as an untruncated one's. So this proves no overlap, no wrapping, one
    /// row height and nothing past the screen edge — NOT the absence of
    /// truncation. That is measured in `WorldClockTests` (`known defect`:
    /// some rows do truncate on the 375pt phone); see the M3 report.
    func testRowsDoNotOverlapOrWrapWithTwelveCities() throws {
        let app = launch(lang: "en", hourCycle: "12", seed: "world-many")
        waitFor(app, "mx.clock.add")
        waitUntil("twelve city rows") { self.rowCount(app) == 12 }

        let names = elements(app, "mx.clock.cityName").allElementsBoundByIndex
        let metas = elements(app, "mx.clock.cityMeta").allElementsBoundByIndex
        let times = elements(app, "mx.clock.cityTime").allElementsBoundByIndex
        let offsets = elements(app, "mx.clock.cityOffset").allElementsBoundByIndex
        let removes = elements(app, "mx.clock.remove").allElementsBoundByIndex
        XCTAssertEqual(names.count, 12)
        XCTAssertEqual(Set(names.map(\.label)), Set(["Beijing", "London", "New York", "Sydney", "San Francisco",
                                                     "Kolkata", "Kathmandu", "Kuala Lumpur", "Tokyo", "Paris",
                                                     "São Paulo", "Auckland"]))

        for i in 0..<12 {
            let context = "row \(i) (\(names[i].label))"
            // Name and description start at the same x and share one column,
            // one under the other.
            XCTAssertEqual(names[i].frame.minX, metas[i].frame.minX, accuracy: 1, "\(context): name and description are not left-aligned")
            XCTAssertLessThanOrEqual(names[i].frame.maxY, metas[i].frame.minY + 1, "\(context): the description is not below the name")
            // The name never runs into the time column, nor the time into the delete button.
            XCTAssertLessThanOrEqual(names[i].frame.maxX + 4, times[i].frame.minX, "\(context): the name overlaps the time")
            XCTAssertLessThanOrEqual(times[i].frame.maxX, removes[i].frame.minX, "\(context): the time overlaps the delete button")
            XCTAssertLessThanOrEqual(offsets[i].frame.maxX, removes[i].frame.minX, "\(context): the offset overlaps the delete button")
            // Each piece is one line: its height is below two lines of its type.
            XCTAssertLessThanOrEqual(names[i].frame.height, 24, "\(context): the name wraps")
            XCTAssertLessThanOrEqual(metas[i].frame.height, 20, "\(context): the description wraps")
            XCTAssertLessThanOrEqual(offsets[i].frame.height, 20, "\(context): the offset wraps")
        }

        // Every row is the same height: nothing in any row wrapped or grew
        // (AGENT-GUIDE acceptance 2, "行高一致").
        let heights = Set(removes.map { Int(($0.frame.height / 2).rounded()) * 2 })
        XCTAssertEqual(heights.count, 1, "row heights differ: \(removes.map { $0.frame.height })")

        // And nothing in any row runs past the screen's trailing edge.
        let screen = app.frame
        for (i, remove) in removes.enumerated() {
            XCTAssertLessThanOrEqual(remove.frame.maxX, screen.maxX, "row \(i) overflows the screen's trailing edge")
            XCTAssertGreaterThanOrEqual(times[i].frame.minX, names[i].frame.maxX, "\(context(i)): the time starts before the name ends")
        }
    }
}
