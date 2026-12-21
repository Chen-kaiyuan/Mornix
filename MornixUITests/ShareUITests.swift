import XCTest

/// M4 share flow (brief §5): the Settings row, the world-clock preview and
/// its toast, and the stopwatch share button appearing only with a result.
///
/// Every locator is an `mx.` accessibility identifier. The system share
/// sheet is the one exception — it is UIKit's, not ours — so it is found by
/// its container (`ActivityListView`) and dismissed by tapping its outside
/// (`PopoverDismissRegion`): this SDK's sheet has no "Close" button.
@MainActor
final class ShareUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// `lang`: `en` / `zh` / `zh-Hant` — the app's language setting, with the
    /// device language and locale to match.
    private func launch(tab: String, seed: String, lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        let appleLanguage = ["zh": "zh-Hans", "zh-Hant": "zh-Hant"][lang] ?? "en"
        let appleLocale = ["zh": "zh_CN", "zh-Hant": "zh_HK"][lang] ?? "en_US"
        app.launchArguments = [
            "-mxTab", tab, "-mxLang", lang, "-mxHourCycle", "24",
            "-mxNow", "2026-12-19T02:00:00Z", "-mxSeed", seed,
            "-AppleLanguages", "(\(appleLanguage))",
            "-AppleLocale", appleLocale,
        ]
        app.launch()
        return app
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

    private func waitUntil(_ what: String, timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(condition(), "timed out waiting for: \(what)")
    }

    // MARK: - 1. Settings: "Share Mornix" (brief §5)

    func testSettingsRowOpensTheSystemShareSheetAndItCanBeDismissed() throws {
        let app = launch(tab: "settings", seed: "neutral")
        let row = waitFor(app, "mx.settings.share")
        XCTAssertEqual(row.label, "Share Mornix")

        row.tap()
        // The system share sheet is UIKit's and runs in its own process; what
        // reaches this app's tree is its container. This SDK's sheet has no
        // "Close" button — it is dismissed by tapping outside it, which is
        // what the dismissal region is for.
        let sheet = app.descendants(matching: .any).matching(identifier: "ActivityListView").firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "the system share sheet did not open")
        // Behind the sheet the page's own controls can no longer be reached.
        XCTAssertFalse(row.isHittable, "the Settings row is still tappable under the share sheet")

        let dismiss = app.descendants(matching: .any).matching(identifier: "PopoverDismissRegion").firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 3))
        // A tap above the sheet, on the page it covers.
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 201, dy: 110)).tap()
        waitUntil("the share sheet to close") { !sheet.exists }
        waitUntil("the Settings row to be tappable again") { row.isHittable }
    }

    // MARK: - 1a. Settings: the share row's name follows the language (M9-B)

    /// M9-B: the row reads the app's name in the app's language — `Mornix`
    /// in English, the Chinese name in both Chinese languages (the user's
    /// ruling of 2026-12-22: not a two-name "简醒 Mornix").
    func testSettingsShareRowNamesTheAppInEachLanguage() throws {
        for (lang, title) in [("en", "Share Mornix"), ("zh", "分享简醒"), ("zh-Hant", "分享簡醒")] {
            let app = launch(tab: "settings", seed: "neutral", lang: lang)
            let row = waitFor(app, "mx.settings.share")
            XCTAssertEqual(row.label, title, "wrong title in \(lang)")
        }
    }

    /// M9-B: the "no ads on Settings" closing note is gone — the user asked
    /// for it to be removed (2026-12-21, item 4). The share row above it is
    /// still there, which proves the right line was deleted and not the page.
    func testSettingsPageHasNoAdsNote() throws {
        let app = launch(tab: "settings", seed: "neutral")
        waitFor(app, "mx.settings.share")
        XCTAssertFalse(element(app, "mx.settings.note").exists, "the ads note is still on the Settings page")
    }

    // MARK: - 1b. Settings: "Privacy Policy" and the ICP placeholder (M8 stage A)

    /// The privacy row exists in both languages, sits under "Share Mornix",
    /// is a real link (its label is the row's title) and is tappable.
    func testSettingsPrivacyRowExistsInBothLanguagesAndIsHittable() throws {
        for (lang, title) in [("en", "Privacy Policy"), ("zh", "隐私政策")] {
            let app = launch(tab: "settings", seed: "neutral", lang: lang)
            let privacy = waitFor(app, "mx.settings.privacy")
            XCTAssertEqual(privacy.label, title, "wrong title in \(lang)")

            let share = waitFor(app, "mx.settings.share")
            // It is the row AFTER "Share Mornix", inside the same card.
            XCTAssertGreaterThan(privacy.frame.minY, share.frame.maxY, "privacy is not below Share in \(lang)")
            // Same row metrics as the share row: ≥ 44pt touch target.
            XCTAssertEqual(privacy.frame.height, share.frame.height, accuracy: 0.5, "row height differs from Share in \(lang)")
            XCTAssertGreaterThanOrEqual(privacy.frame.width, 44)
            XCTAssertTrue(privacy.isHittable, "privacy row not hittable in \(lang)")

            // The ICP number is an empty string for now, so the row is absent.
            XCTAssertFalse(element(app, "mx.settings.icp").exists, "ICP row shown although the value is empty in \(lang)")
        }
    }

    /// Tapping the row hands the URL to the system. The page opens in Safari
    /// (another process), so this only asserts the tap is accepted without
    /// taking the app down and that the row is still there afterwards; the
    /// destination itself is checked by the unit test on `MxLinks`.
    func testSettingsPrivacyRowTapsWithoutCrashing() throws {
        let app = launch(tab: "settings", seed: "neutral")
        let privacy = waitFor(app, "mx.settings.privacy")
        privacy.tap()
        // Give the system a moment to open the link, then bring the app back.
        sleep(2)
        app.activate()
        XCTAssertTrue(privacy.waitForExistence(timeout: 10), "the Settings page is gone after tapping the privacy link")
        XCTAssertEqual(privacy.label, "Privacy Policy")
        XCTAssertTrue(app.state == .runningForeground, "app is not foreground after activate()")
    }

    // MARK: - 2. World clock: the preview sheet and "Copy text" (brief §5)

    func testWorldClockShareOpensThePreviewAndCopyTextShowsTheToast() throws {
        let app = launch(tab: "clock", seed: "world-default")
        waitFor(app, "mx.clock.add")

        // The share button meets the 44pt minimum.
        let share = waitFor(app, "mx.clock.share")
        XCTAssertGreaterThanOrEqual(share.frame.width, 44)
        XCTAssertGreaterThanOrEqual(share.frame.height, 44)

        share.tap()
        waitFor(app, "mx.share.title")
        waitFor(app, "mx.share.preview")
        waitFor(app, "mx.share.copy")
        waitFor(app, "mx.share.submit")

        // "Copy text" puts the text on the clipboard and shows the toast.
        element(app, "mx.share.copy").tap()
        waitFor(app, "mx.toast")
        XCTAssertEqual(element(app, "mx.toast").label, "Copied")

        // The sheet closes.
        element(app, "mx.share.cancel").tap()
        waitUntil("the preview sheet to close") { !self.element(app, "mx.share.title").exists }
    }

    // MARK: - 3. Stopwatch: the share button appears with a result (brief §5)

    func testStopwatchShareButtonIsAbsentWhileRunningAndPresentWhenPaused() throws {
        let app = launch(tab: "stopwatch", seed: "stopwatch-idle")
        let main = waitFor(app, "mx.stopwatch.main")
        let lap = element(app, "mx.stopwatch.lap")

        // Idle: no result, no share button. The three buttons' positions.
        let idleY = lap.frame.origin.y
        XCTAssertFalse(element(app, "mx.stopwatch.share").exists, "no share button at idle")

        main.tap()
        waitUntil("Start to become Pause") { self.element(app, "mx.stopwatch.main").label == "Pause" }
        // Running: still none.
        XCTAssertFalse(element(app, "mx.stopwatch.share").exists, "no share button while running")

        main.tap()
        waitUntil("Pause to become Resume") { self.element(app, "mx.stopwatch.main").label == "Resume" }
        // Paused with a time: the button is there, and it moves nothing.
        let share = waitFor(app, "mx.stopwatch.share")
        XCTAssertGreaterThanOrEqual(share.frame.width, 44)
        XCTAssertGreaterThanOrEqual(share.frame.height, 44)
        XCTAssertEqual(lap.frame.origin.y, idleY, accuracy: 0.5, "the Lap button moved when the share button appeared")

        // It opens the preview.
        tapCenter(app, share)
        waitFor(app, "mx.share.title")
        waitFor(app, "mx.share.preview")
    }

    private func tapCenter(_ app: XCUIApplication, _ e: XCUIElement) {
        let f = e.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
    }
}
