import XCTest

/// M9-C3: swipe-to-delete on the Alarms page (brief §4, U1–U7).
///
/// Since M9-C3 the Alarms page is a `List`, so each alarm row carries the
/// system's swipe action: a swipe from the right edge reveals a delete
/// button; tapping it puts up the page's own confirmation (`mx.alarm.deleteDialog`);
/// confirming deletes through the scheduler. Nothing is deleted by the swipe
/// itself (`allowsFullSwipe: false`).
///
/// What is measured here, and from where:
///   - the delete button's circle — its frame as XCUITest reports it, and its
///     red fill from pixels;
///   - the "Delete" label under the circle — **from pixels only**, and by its
///     grey: the frame XCUITest reports for the button is the circle alone
///     and does not include the label, and the label is not drawn in the
///     circle's red but in a neutral grey (see
///     `testSwipeRevealsACentredDeleteButton`);
///   - the rows — by `mx.alarm.row`, the edit button inside each card. A
///     card is that button's frame grown 14pt up and down (`AlarmRowView`'s
///     `sp-5` vertical padding);
///   - the page margin — by `mx.pageTitle`, `mx.alarms.summaryCard` (whose
///     identifier sits on the card's root, so its frame is the card's) and the
///     first alarm card (the row button's left edge less its 18pt inset).
///
/// Every locator is an `mx.` accessibility identifier; the only localised
/// text read is the dialog's, in `testDialogTextInThreeLanguages`, where the
/// text is the thing under test.
@MainActor
final class SwipeDeleteUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Launch and look-ups

    /// `lang` is the `-mxLang` value: `en`, `zh` or `zh-Hant`.
    private func launch(seed: String = "three", lang: String = "en", theme: String = "light",
                        size: String? = nil, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        var arguments = [
            "-mxTab", "alarms", "-mxSeed", seed, "-mxLang", lang,
            "-mxHourCycle", "24", "-mxTheme", theme, "-mxNow", "2026-12-19T02:00:00Z",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : lang))",
            "-AppleLocale", lang == "zh-Hant" ? "zh_HK" : (lang == "zh" ? "zh_CN" : "en_US"),
        ]
        if let size { arguments += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchArguments = arguments + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func all(_ app: XCUIApplication, _ id: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: id)
    }

    /// The alarm rows, once they are up: `count` of them.
    private func rows(_ app: XCUIApplication, count: Int) -> XCUIElementQuery {
        let rows = all(app, "mx.alarm.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "the alarm rows did not appear")
        XCTAssertEqual(rows.count, count, "expected \(count) alarm rows")
        return rows
    }

    /// The card of row `index`: its edit button's frame grown 14pt up and down.
    private func card(_ app: XCUIApplication, row index: Int) -> CGRect {
        let f = all(app, "mx.alarm.row").element(boundBy: index).frame
        return CGRect(x: f.minX, y: f.minY - 14, width: f.width, height: f.height + 28)
    }

    /// Swipes row `index` to the left and returns the delete button it reveals.
    private func swipeToDelete(_ app: XCUIApplication, row index: Int) -> XCUIElement {
        all(app, "mx.alarm.row").element(boundBy: index).swipeLeft()
        let button = element(app, "mx.alarm.swipeDelete")
        XCTAssertTrue(button.waitForExistence(timeout: 5), "swiping row \(index) did not reveal a delete button")
        return button
    }

    // MARK: - Pixels

    /// Reads a rect of the screen — points, XCUITest convention (origin top-left)
    /// — into an RGBA buffer, one pixel per sample at the screen's scale.
    ///
    /// Drawn the way `AlarmFlowUITests.darkestPixel` draws: the full screenshot
    /// into a context the size of the rect, shifted so the rect lands on the
    /// origin; the y axis is flipped because CG's origin is bottom-left.
    private func pixels(of rect: CGRect, in image: XCUIScreenshot) -> (buffer: [UInt8], width: Int, height: Int, scale: CGFloat) {
        let cg = image.image.cgImage!
        let scale = image.image.scale
        let x = Int(rect.minX * scale), y = Int(rect.minY * scale)
        let w = max(1, Int(rect.width * scale)), h = max(1, Int(rect.height * scale))
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .none
        let fullWidth = Int(cg.width), fullHeight = Int(cg.height)
        let origin = CGPoint(x: -CGFloat(x), y: -CGFloat(fullHeight - y - h))
        ctx.draw(cg, in: CGRect(origin: origin, size: CGSize(width: fullWidth, height: fullHeight)))
        return (buf, w, h, scale)
    }

    /// Red tint of the delete button's circle, `MxDanger` in the light
    /// appearance measured (169, 67, 26): red well above both green and blue.
    private func isCircleRed(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool {
        Int(r) - max(Int(g), Int(b)) > 60
    }

    /// The neutral grey of the label under the circle, measured (136–150,
    /// 134–148, 135–148): the three channels within 14 of each other, dark
    /// enough to be ink and not the page background (247, 243, 236) or the
    /// card (255, 253, 250). Light appearance only: the test that uses it
    /// launches light.
    private func isLabelGrey(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool {
        let (r, g, b) = (Int(r), Int(g), Int(b))
        return abs(r - g) <= 14 && abs(g - b) <= 14 && abs(r - b) <= 14 && r + g + b < 560
    }

    /// The top and bottom of the button's ink in a column, in points from the
    /// top of the screen: the first and the last row of the column that hold
    /// at least `minimum` pixels matching `ink`.
    private func inkExtent(column: CGRect, in image: XCUIScreenshot, minimum: Int,
                           ink: (UInt8, UInt8, UInt8) -> Bool) -> (top: CGFloat, bottom: CGFloat)? {
        let p = pixels(of: column, in: image)
        var rows: [Int] = []
        for y in 0..<p.height {
            var n = 0
            for x in 0..<p.width {
                let i = (y * p.width + x) * 4
                if ink(p.buffer[i], p.buffer[i + 1], p.buffer[i + 2]) { n += 1 }
            }
            if n >= minimum { rows.append(y) }
        }
        guard let first = rows.first, let last = rows.last else { return nil }
        return (column.minY + CGFloat(first) / p.scale, column.minY + CGFloat(last + 1) / p.scale)
    }

    // MARK: - U1

    /// Swiping the first alarm row reveals the delete button, and the button
    /// is centred on the card.
    ///
    /// **The frame XCUITest reports for `mx.alarm.swipeDelete` — 50×50 on the
    /// SE at every text size — is the tinted circle alone. It does not include
    /// the "Delete" label the system draws under the circle**, so the circle's
    /// `midY` is 10pt above the card's while the button as a whole is centred.
    /// An assertion of "circle midY ≈ card midY, ±2" fails on a correct
    /// implementation; it was the brief's first wording of U1 and is why the
    /// label is measured from pixels here.
    ///
    /// What is asserted, on the first row:
    ///   1. the button exists, is hittable, and its frame is at least 44×44;
    ///   2. the circle lies inside the card;
    ///   3. the centre of the button's ink — circle *and* label — is within
    ///      2.5pt of the card's centre (measured −1.75 on the SE, en,
    ///      `.large`; see below for why it is measured at `.large` and not at
    ///      an accessibility size);
    ///   4. the circle and the label are both found in the screenshot — the
    ///      label is what makes 3 a measurement of the whole button;
    ///   5. the revealed area reaches the screen's right edge: the button's
    ///      right edge is within 12pt of it (the system leaves 10);
    ///   6. the page keeps its page margin while the reveal reaches the edge:
    ///      the title, the summary card and the first alarm card start at the
    ///      page margin, and the summary card ends `margin` from the right
    ///      edge. 5 and 6 hold the two wrong layouts apart — see below.
    ///
    /// Why the label is grey and the circle is red, and why they are looked
    /// for separately: the system's swipe button is a tinted circle with the
    /// action's title under it. The circle takes the role's tint (`MxDanger`
    /// in the light appearance, measured 169, 67, 26); the label under it is
    /// drawn in a neutral secondary-text grey (measured 136–150, 134–148,
    /// 135–148) — it is *not* red. A detector for "red" alone finds the circle
    /// and misses the label, so the whole-button centre would come out as the
    /// circle's centre, 10pt high. So there are two detectors — `isCircleRed`
    /// for the circle, `isLabelGrey` for the label — and each must find its
    /// part: the centre is then a measurement of the whole button, not of one
    /// of its parts. The label column is limited to the 24pt under the circle
    /// so the red of a card's status pill or the tint of a switch cannot be
    /// taken for the label.
    ///
    /// Why the centre is measured at `.large` and not at an accessibility
    /// size: the system centres the button's ink with a row height that
    /// rounds to whole pixels as the text size changes, so the residual moves
    /// with the size. Measured on the SE (en, light): −1.75 at `.large`;
    /// −1.00 in zh at `.large`; −2.00 at `.accessibility1` — 0.5pt inside the
    /// 2.5pt threshold. A threshold that an accessibility size passes with
    /// 0.5pt to spare is not a stable assertion at that size, so the size
    /// judged here is `.large`, and the threshold is not widened to make the
    /// ax reading fit (`docs/reports/m9c3-report.md`, "Known").
    ///
    /// The margin, of 5 and 6: `.padding` on the `List` and `.listRowInsets`
    /// are two different layouts, and each one breaks where the other holds:
    ///   - `.padding(.horizontal, margin)` on the `List` shrinks the list's
    ///     frame to the page's content width. The cards keep their margin
    ///     (6 holds) but the reveal stops short of the screen's edge (5
    ///     fails).
    ///   - dropping the row insets leaves the list flush with the edges (5
    ///     holds — the swipe actions are laid out on the cell, which the
    ///     insets never moved) but the cards run from one edge of the screen
    ///     to the other with no margin at all (6 fails).
    ///
    ///     (Readings on the SE, 375pt wide, margin 16 — `m9c3-report.md` §5:
    ///     the list at x 16–359 under the padding; the cards at x 0–375 with
    ///     the insets gone.)
    /// Neither 5 nor 6 alone tells the two apart; see `AlarmListView.list(margin:)`.
    ///
    /// On the second row, structurally: its circle's centre is 15pt above its
    /// card's centre, ±2. The system centres the button on the *cell*, and
    /// every row after the first carries 10pt of top padding (the gap between
    /// cards), so its cell is 10pt taller than its card and the button sits
    /// 5pt high — the circle's 10pt (as on row 0) plus 5. A change to the
    /// padding structure moves this; whoever sees it fail should re-measure,
    /// not widen the tolerance.
    func testSwipeRevealsACentredDeleteButton() throws {
        let app = launch()
        _ = rows(app, count: 3)
        let screen = app.frame

        // — The page margin, before anything is swiped (a swipe moves the
        // card). The margin depends on the width (DESIGN.md §8): 16pt on a
        // screen up to 375pt wide, 20pt on a wider one. A UI test cannot
        // import `MxPageLayout.pageMargin(forWidth:)`, so its rule is
        // restated here, with the three values it is made of
        // (`MxSpacing.pageMarginNarrow`, `MxSpacing.pageMargin`,
        // `MxPageLayout.compactWidthLimit`) — as `AdBannerUITests` restates
        // the banner's. It is the rule that is restated, not one of its two
        // results: with 16 alone the test failed on the iPhone 18 Pro (402pt
        // wide, margin 20) on a page that was right.
        let margin: CGFloat = screen.width <= 375 ? 16 : 20
        let title = element(app, "mx.pageTitle").frame
        XCTAssertEqual(title.minX, margin, accuracy: 0.5, "the title starts at x \(title.minX), not at the page margin")
        // The summary card's identifier is on the card's root, so its frame
        // *is* the card's.
        let summary = element(app, "mx.alarms.summaryCard").frame
        XCTAssertEqual(summary.minX, margin, accuracy: 0.5, "the summary card starts at x \(summary.minX), not at the page margin")
        XCTAssertEqual(screen.maxX - summary.maxX, margin, accuracy: 0.5, "the summary card ends \(screen.maxX - summary.maxX)pt from the right edge, not at the page margin")
        // An alarm card has no identifier of its own (`AlarmRowView`: one
        // would replace the switch's); `mx.alarm.row` is the edit button
        // inside it, which `AlarmRowView` keeps 18pt from the card's left
        // edge (`.padding(.leading, 18)`). The card's left edge is the
        // button's less those 18pt.
        let cardLeft = all(app, "mx.alarm.row").element(boundBy: 0).frame.minX - 18
        XCTAssertEqual(cardLeft, margin, accuracy: 0.5, "the first alarm card starts at x \(cardLeft), not at the page margin")

        // — Row 0: the button is centred on its card.
        let button = swipeToDelete(app, row: 0)
        XCTAssertTrue(button.isHittable, "the delete button is not hittable")
        let circle = button.frame
        let card0 = card(app, row: 0)
        XCTAssertGreaterThanOrEqual(circle.width, 44, "the delete button is \(circle.width)pt wide")
        XCTAssertGreaterThanOrEqual(circle.height, 44, "the delete button is \(circle.height)pt tall")
        XCTAssertGreaterThanOrEqual(circle.minY, card0.minY, "the circle starts above its card: circle \(circle), card \(card0)")
        XCTAssertLessThanOrEqual(circle.maxY, card0.maxY, "the circle ends below its card: circle \(circle), card \(card0)")

        // The revealed area reaches the right edge of the screen.
        XCTAssertGreaterThanOrEqual(circle.maxX, screen.maxX - 12,
                                    "the delete button's right edge is at \(circle.maxX), the screen's at \(screen.maxX): the swipe area does not reach the edge")

        // The ink, from pixels: the circle in a column through the button
        // (±6pt around its frame), the label in the 24pt under the circle.
        let shot = XCUIScreen.main.screenshot()
        let column = CGRect(x: circle.minX, y: circle.minY - 6, width: circle.width, height: circle.height + 30)
        let anyInk: (UInt8, UInt8, UInt8) -> Bool = { r, g, b in self.isCircleRed(r, g, b) || self.isLabelGrey(r, g, b) }
        let circleInk: (UInt8, UInt8, UInt8) -> Bool = { self.isCircleRed($0, $1, $2) }
        let labelInk: (UInt8, UInt8, UInt8) -> Bool = { self.isLabelGrey($0, $1, $2) }
        guard let ink = inkExtent(column: column, in: shot, minimum: 2, ink: anyInk) else {
            return XCTFail("no ink found in the delete button's column \(column)")
        }
        let redColumn = CGRect(x: circle.minX, y: circle.minY - 6, width: circle.width, height: circle.height + 12)
        guard let red = inkExtent(column: redColumn, in: shot, minimum: 20, ink: circleInk) else {
            return XCTFail("the circle's red fill was not found in \(redColumn)")
        }
        let labelColumn = CGRect(x: circle.minX, y: red.bottom, width: circle.width, height: 24)
        guard let label = inkExtent(column: labelColumn, in: shot, minimum: 2, ink: labelInk) else {
            return XCTFail("the label under the circle was not found in \(labelColumn)")
        }
        print("M9C3-U1 page margin \(margin) | title minX \(title.minX) | summary \(summary.minX)..\(summary.maxX) | first card minX \(cardLeft)")
        print("M9C3-U1 row0 circle frame \(circle) | circle ink \(red.top)..\(red.bottom) | label ink \(label.top)..\(label.bottom) "
              + "| card \(card0.minY)..\(card0.maxY) centre \(card0.midY)")
        let inkCentre = (ink.top + ink.bottom) / 2
        XCTAssertEqual(inkCentre, card0.midY, accuracy: 2.5,
                       "the delete button's ink spans \(ink.top)..\(ink.bottom), centre \(inkCentre); its card's centre is \(card0.midY)")

        // — Row 1: the offset the row's top padding causes.
        let button1 = swipeToDelete(app, row: 1)
        XCTAssertTrue(button1.isHittable, "the second row's delete button is not hittable")
        let card1 = card(app, row: 1)
        print("M9C3-U1 row1 circle frame \(button1.frame) centre \(button1.frame.midY) | card \(card1.minY)..\(card1.maxY) centre \(card1.midY)")
        XCTAssertEqual(button1.frame.midY, card1.midY - 15, accuracy: 2,
                       "row 1: the circle's centre is \(button1.frame.midY), its card's \(card1.midY) — expected 15pt above (the cell is the card plus 10pt of top padding, and the system centres on the cell)")
    }

    // MARK: - U2, U3

    /// Tapping the delete button asks first: the confirmation comes up, and
    /// cancelling it leaves the list as it was.
    func testDeleteAsksFirstAndCancelKeepsTheRow() throws {
        let app = launch()
        _ = rows(app, count: 3)
        swipeToDelete(app, row: 0).tap()

        let dialog = element(app, "mx.alarm.deleteDialog")
        XCTAssertTrue(dialog.waitForExistence(timeout: 5), "the delete confirmation did not appear")
        XCTAssertEqual(element(app, "mx.confirm.title").label, "Delete Alarm?")
        element(app, "mx.confirm.cancel").tap()

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: dialog)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(all(app, "mx.alarm.row").count, 3, "a row was deleted although the confirmation was cancelled")
    }

    /// Confirming deletes that one alarm — the row with the time that was
    /// noted before the delete is gone, the other two stay — and the list
    /// still shows two after a round trip to another tab.
    ///
    /// This is one process. Persistence across launches is not what is
    /// checked: `-mxSeed` fills a store that is never written to disk, so a
    /// relaunch would seed three again (`AlarmStoreTests` and
    /// `AlarmSchedulerDeleteTests` hold deletion at the unit level).
    func testConfirmDeletesThatRow() throws {
        let app = launch()
        let before = rows(app, count: 3)
        let deleted = before.element(boundBy: 0).descendants(matching: .any)
            .matching(identifier: "mx.alarm.time").firstMatch.label
        XCTAssertEqual(deleted, "07:00", "the first alarm of the seed `three` is at 07:00, 24h")

        swipeToDelete(app, row: 0).tap()
        let dialog = element(app, "mx.alarm.deleteDialog")
        XCTAssertTrue(dialog.waitForExistence(timeout: 5), "the delete confirmation did not appear")
        element(app, "mx.confirm.ok").tap()

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: dialog)
        waitForExpectations(timeout: 5)

        // Two rows are left, and none of them is the deleted alarm's.
        let remaining = all(app, "mx.alarm.row")
        let two = NSPredicate(format: "count == 2")
        expectation(for: two, evaluatedWith: remaining)
        waitForExpectations(timeout: 5)
        let times = (0..<remaining.count).map {
            remaining.element(boundBy: $0).descendants(matching: .any).matching(identifier: "mx.alarm.time").firstMatch.label
        }
        XCTAssertEqual(times, ["09:30", "18:15"], "the rows left after deleting the 07:00 alarm")
        XCTAssertFalse(times.contains(deleted), "the deleted alarm's time is still on the list")

        // Away to the stopwatch and back: the list is still two.
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(element(app, "mx.stopwatch.main").waitForExistence(timeout: 10), "the stopwatch page did not open")
        app.tabBars.firstMatch.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(all(app, "mx.alarm.row").firstMatch.waitForExistence(timeout: 10), "the alarms page did not come back")
        XCTAssertEqual(all(app, "mx.alarm.row").count, 2, "after the round trip the list is not two rows")
    }

    // MARK: - U4

    /// The summary card is not a deletable row: swiping it reveals nothing.
    func testSummaryCardHasNoSwipeAction() throws {
        let app = launch()
        _ = rows(app, count: 3)
        let summary = element(app, "mx.alarms.summaryCard")
        XCTAssertTrue(summary.exists, "the summary card")
        summary.swipeLeft()

        // The button, if one were offered, would be in the tree. Nothing
        // hittable may carry the identifier.
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        for b in all(app, "mx.alarm.swipeDelete").allElementsBoundByIndex {
            XCTAssertFalse(b.isHittable, "swiping the summary card revealed a delete button")
        }
        XCTAssertFalse(element(app, "mx.alarm.deleteDialog").exists, "swiping the summary card put up the delete confirmation")
    }

    // MARK: - U5

    /// A full swipe does not delete: `allowsFullSwipe: false`. The row is
    /// dragged past the button, far enough that a full swipe would commit —
    /// `swipeLeft()` does not go that far, so the drag is made by hand.
    func testAFullSwipeDoesNotDelete() throws {
        let app = launch()
        let row = all(app, "mx.alarm.row").element(boundBy: 0)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the alarm rows did not appear")
        let f = row.frame
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.maxX - 4, dy: f.midY))
        let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.minX - 240, dy: f.midY))
        start.press(forDuration: 0.1, thenDragTo: end)
        // A commit would be immediate; give the swipe its time to settle.
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        XCTAssertFalse(element(app, "mx.alarm.deleteDialog").exists, "a full swipe put up the delete confirmation")
        XCTAssertEqual(all(app, "mx.alarm.row").count, 3, "a full swipe deleted a row")
    }

    // MARK: - U6

    /// `-mxEditor listConfirmDelete` opens the list page's confirmation on
    /// launch — over the list, with no editor sheet. Proves the
    /// `pendingDelete` path and that the dialog lives at the page's level,
    /// not in the sheet.
    func testLaunchArgumentOpensTheListPageDialogWithoutTheEditor() throws {
        let app = launch(extra: ["-mxEditor", "listConfirmDelete"])
        XCTAssertTrue(element(app, "mx.alarm.deleteDialog").waitForExistence(timeout: 10), "the list page's delete confirmation did not open")
        for id in ["mx.editor.title", "mx.editor.save", "mx.editor.delete"] {
            XCTAssertFalse(element(app, id).exists, "\(id) is in the tree: the editor is open under the list page's dialog")
        }
        XCTAssertEqual(all(app, "mx.alarm.row").count, 3, "the list is behind its dialog")
    }

    // MARK: - U7

    /// The confirmation's text in the three languages: the `confirm.delete.*`
    /// keys, which the editor's delete dialog uses too.
    func testDialogTextInThreeLanguages() throws {
        let expected: [(lang: String, title: String, confirm: String, cancel: String)] = [
            ("en", "Delete Alarm?", "Delete", "Cancel"),
            ("zh", "删除闹钟？", "删除", "取消"),
            ("zh-Hant", "刪除鬧鐘？", "刪除", "取消"),
        ]
        for e in expected {
            let app = launch(lang: e.lang, extra: ["-mxEditor", "listConfirmDelete"])
            XCTAssertTrue(element(app, "mx.alarm.deleteDialog").waitForExistence(timeout: 10), "\(e.lang): the list page's delete confirmation did not open")
            XCTAssertEqual(element(app, "mx.confirm.title").label, e.title, "\(e.lang): confirm.delete.title")
            XCTAssertEqual(element(app, "mx.confirm.ok").label, e.confirm, "\(e.lang): confirm.delete")
            XCTAssertEqual(element(app, "mx.confirm.cancel").label, e.cancel, "\(e.lang): confirm.cancel")
            app.terminate()
        }
    }
}
