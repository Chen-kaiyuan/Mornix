import XCTest

/// M5: the ad switch's layout acceptance (AGENT-GUIDE §5 M5, acceptance 1 —
/// "开/关两种构建下，三页底部内容与标签栏坐标一致（标签栏贴底不变）").
///
/// This file is compiled into `MornixUITests` in both configurations, with
/// the same `ENABLE_ADS` flag as the app. Every assertion about the tab bar
/// and the scroll area is therefore written once and run twice: once by the
/// default build and once by `xcodebuild test ... MX_ADS=0`. Only the
/// assertions that name the banner are under `#if ENABLE_ADS`, because with
/// ads off `mx.adBanner` is not in the accessibility tree at all.
///
/// The numbers of the two runs are what the acceptance is decided on. A
/// single run can only assert what is true *within* one build:
///
///   tab bar      one frame on every tab, pinned: its bottom edge is the
///                bottom of the screen (the home indicator is inside it)
///   scroll area  a page with a banner reserves exactly its block inside the
///                page column: its scroll area ends 60 + 8pt above the tab
///                bar, at the banner's top. A page without one reserves
///                nothing: its scroll area runs to the bottom of the screen.
///                (Pages are laid out under the floating tab bar, so that is
///                667pt on the SE, not the tab bar's 584pt top edge.)
///
/// and, with ads on, additionally:
///
///   banner       60pt tall, 16pt from each edge, 8pt above the tab bar, and
///                the scroll area ends exactly at its top
///   no banner    on Settings, in the editor, in the permission states, and
///                none reachable on the ringing page (AGENT-GUIDE M5 task 1,
///                acceptance 2)
///
/// The comparison *across* the two builds is in `docs/reports/m5-report.md`
/// ("Tab bar coordinates, ads on vs off"): each run prints its frames to the
/// test log with the prefix `M5-FRAMES`, and the two logs are put side by
/// side there.
@MainActor
final class AdBannerUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The four tabs in `MxTab.allCases` order, with their `-mxTab` names
    /// (see `MornixUITests` for why tab buttons are located by index).
    private let tabs = ["alarms", "clock", "stopwatch", "settings"]
    private let adTabs = ["alarms", "clock", "stopwatch"]

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// The page title currently shown (the other tabs' titles stay in the
    /// hierarchy, so pick the hittable one).
    private func visibleTitle(in app: XCUIApplication) -> XCUIElement {
        let titles = app.descendants(matching: .any).matching(identifier: "mx.pageTitle")
        let visible = titles.allElementsBoundByIndex.first { $0.isHittable }
        return visible ?? titles.firstMatch
    }

    private func tabButton(_ app: XCUIApplication, index: Int) -> XCUIElement {
        app.tabBars.firstMatch.buttons.element(boundBy: index)
    }

    private func banner(_ app: XCUIApplication) -> XCUIElement {
        element(app, "mx.adBanner")
    }

    /// Launches the app in the frozen matrix state: a prepared store and
    /// settings on throwaway defaults, so a run never inherits what an
    /// earlier run left in the simulator.
    private func launch(tab: String, seed: String, extra: [String] = [], lang: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", tab, "-mxSeed", seed, "-mxLang", lang, "-mxTheme", "light",
            "-mxHourCycle", "24", "-mxNow", "2026-12-19T02:00:00Z",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
            "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
        ] + extra
        app.launch()
        return app
    }

    /// The page's own scroll view: the one that is on screen and holds the
    /// page title. (`Picker`s and the time wheel have scroll views of their
    /// own; those are small and do not contain the title.)
    ///
    /// The Alarms page is a `List` since M9-C3, which XCUITest reports as a
    /// `CollectionView`, so both container kinds are looked through. The
    /// condition is the same for either: on screen, and containing the title.
    private func pageScrollView(in app: XCUIApplication) -> XCUIElement? {
        let title = visibleTitle(in: app)
        let containers = app.scrollViews.allElementsBoundByIndex + app.collectionViews.allElementsBoundByIndex
        for scroll in containers where scroll.isHittable {
            if scroll.frame.contains(title.frame) { return scroll }
        }
        return nil
    }

    /// Waits until the page has settled: its title and scroll view exist and
    /// their frames have stopped changing.
    @discardableResult
    private func settle(_ app: XCUIApplication) -> (tabBar: CGRect, scroll: CGRect, title: CGRect) {
        XCTAssertTrue(visibleTitle(in: app).waitForExistence(timeout: 10), "no page title")
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "no tab bar")
        let none = CGRect(x: 0, y: 0, width: 0, height: 0)
        var last = ""
        var stable = 0
        let deadline = Date().addingTimeInterval(10)
        var frames: (tabBar: CGRect, scroll: CGRect, title: CGRect) = (app.tabBars.firstMatch.frame, none, visibleTitle(in: app).frame)
        while Date() < deadline {
            let scroll = pageScrollView(in: app)?.frame ?? none
            frames = (app.tabBars.firstMatch.frame, scroll, visibleTitle(in: app).frame)
            let now = "\(frames.tabBar)|\(frames.scroll)|\(frames.title)"
            stable = now == last ? stable + 1 : 0
            if stable >= 3, scroll != none { break }
            last = now
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertNotEqual(frames.scroll, none, "the page's scroll view was not found")
        return frames
    }

    /// One line of the `M5-FRAMES` table: `<state>|<tab>|<tabBar>|<scroll>|
    /// <title>|<banner or ->`, frames as `x,y,w×h` with one decimal.
    private func logFrames(_ state: String, _ tab: String, _ f: (tabBar: CGRect, scroll: CGRect, title: CGRect),
                           bannerFrame: CGRect?) {
        func fmt(_ r: CGRect) -> String {
            String(format: "%.1f,%.1f,%.1fx%.1f", r.minX, r.minY, r.width, r.height)
        }
        print("M5-FRAMES \(state)|\(tab)|\(fmt(f.tabBar))|\(fmt(f.scroll))|\(fmt(f.title))|\(bannerFrame.map(fmt) ?? "-")")
    }

    /// The tab bar is pinned to the bottom of the screen: its frame is the
    /// given one, it spans the full width, and it ends at the screen's bottom
    /// edge (the home-indicator area is part of the tab bar's own frame).
    private func assertTabBarPinned(_ tabBar: CGRect, screen: CGRect, where_ context: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(tabBar.minX, screen.minX, accuracy: 0.5, "\(context): the tab bar does not start at the screen's left edge", file: file, line: line)
        XCTAssertEqual(tabBar.maxX, screen.maxX, accuracy: 0.5, "\(context): the tab bar does not reach the screen's right edge", file: file, line: line)
        XCTAssertEqual(tabBar.maxY, screen.maxY, accuracy: 0.5, "\(context): the tab bar's bottom is \(tabBar.maxY), the screen's is \(screen.maxY) — it is not pinned to the bottom", file: file, line: line)
        XCTAssertEqual(tabBar.minY, screen.maxY - 83, accuracy: 1, "\(context): the tab bar is \(tabBar.height)pt tall", file: file, line: line)
    }

    // MARK: - The four tabs: tab bar and scroll-area frames

    /// Every tab of one build: the tab bar has one frame on all four tabs,
    /// at the bottom of the screen; on the three ad pages the scroll area
    /// ends at the same distance above the tab bar; Settings is the
    /// exception the product asks for.
    func testTabBarAndScrollAreaFramesOnEveryTab() throws {
        var tabBarFrames: [String: CGRect] = [:]
        var scrollFrames: [String: CGRect] = [:]

        for tab in tabs {
            let app = launch(tab: tab, seed: tab == "clock" ? "world-default" : (tab == "stopwatch" ? "stopwatch-idle" : "three"))
            let f = settle(app)
            let screen = app.frame
            let context = "[\(tab)]"
            assertTabBarPinned(f.tabBar, screen: screen, where_: context)

            // The page column spans the screen's width and starts at the
            // top of the screen (under the status bar; the content's own
            // top padding clears it). How far down it runs depends on
            // whether the page carries a banner — see below.
            XCTAssertEqual(f.scroll.minX, screen.minX, accuracy: 0.5, "\(context): the scroll area does not start at the screen's left edge")
            XCTAssertEqual(f.scroll.maxX, screen.maxX, accuracy: 0.5, "\(context): the scroll area does not reach the screen's right edge")
            XCTAssertEqual(f.scroll.minY, screen.minY, accuracy: 0.5, "\(context): the scroll area starts at y=\(f.scroll.minY), expected the top of the screen")

            // The title sits inside the scroll area, on screen.
            XCTAssertTrue(f.scroll.contains(f.title), "\(context): the page title is not inside the scroll area")

            #if ENABLE_ADS
            if adTabs.contains(tab) {
                let b = waitForBanner(app, context)
                // The banner block: 60pt + the 8pt gap to the tab bar.
                XCTAssertEqual(b.height, 60, accuracy: 0.5, "\(context): the banner is \(b.height)pt tall")
                XCTAssertEqual(b.minX, screen.minX + 16, accuracy: 0.5, "\(context): the banner is \(b.minX - screen.minX)pt from the left edge")
                XCTAssertEqual(screen.maxX - b.maxX, 16, accuracy: 0.5, "\(context): the banner is \(screen.maxX - b.maxX)pt from the right edge")
                XCTAssertEqual(f.tabBar.minY - b.maxY, 8, accuracy: 0.5, "\(context): the gap between the banner and the tab bar is \(f.tabBar.minY - b.maxY)pt")
                // The banner reserves its space *inside* the page column:
                // the scroll area ends exactly at the banner's top.
                XCTAssertEqual(f.scroll.maxY, b.minY, accuracy: 0.5, "\(context): the scroll area ends at \(f.scroll.maxY), the banner starts at \(b.minY)")
                XCTAssertEqual(f.tabBar.minY - f.scroll.maxY, 68, accuracy: 0.5, "\(context): the banner block takes \(f.tabBar.minY - f.scroll.maxY)pt above the tab bar, expected 68")
                logFrames("ads-on", tab, f, bannerFrame: b)
            } else {
                // Settings has no banner, so its scroll area runs the full
                // height of the screen — the page is laid out under the
                // (floating) tab bar, as every page is that has no banner.
                // Nothing is reserved: a reserved strip here would be the
                // "hole" the acceptance forbids.
                assertNoBanner(app, context)
                XCTAssertEqual(f.scroll.maxY, screen.maxY, accuracy: 0.5, "\(context): Settings' scroll area ends at \(f.scroll.maxY), expected the bottom of the screen (\(screen.maxY)) — it reserves space it has no banner for")
                logFrames("ads-on", tab, f, bannerFrame: nil)
            }
            #else
            // With ads off no page has a banner, so every page's scroll area
            // runs the full height of the screen, exactly as Settings always
            // does: nothing is reserved, no hole is left behind.
            assertNoBanner(app, context)
            XCTAssertEqual(f.scroll.maxY, screen.maxY, accuracy: 0.5, "\(context): the scroll area ends at \(f.scroll.maxY) with ads off, expected the bottom of the screen (\(screen.maxY)) — a hole was left behind")
            logFrames("ads-off", tab, f, bannerFrame: nil)
            #endif

            tabBarFrames[tab] = f.tabBar
            scrollFrames[tab] = f.scroll
            app.terminate()
        }

        // The tab bar is in one place on all four tabs of this build.
        let first = tabBarFrames[tabs[0]]!
        for tab in tabs.dropFirst() {
            XCTAssertEqual(tabBarFrames[tab], first, "[\(tab)]: the tab bar moved between tabs: \(tabBarFrames[tab]!) vs \(first)")
        }
        // ... and the three ad pages give their content the same height.
        #if ENABLE_ADS
        let alarms = scrollFrames["alarms"]!
        for tab in ["clock", "stopwatch"] {
            XCTAssertEqual(scrollFrames[tab]!.height, alarms.height, accuracy: 0.5, "[\(tab)]: the scroll area is \(scrollFrames[tab]!.height)pt tall, on alarms \(alarms.height)pt")
            XCTAssertEqual(scrollFrames[tab]!.maxY, alarms.maxY, accuracy: 0.5, "[\(tab)]: the scroll area ends at \(scrollFrames[tab]!.maxY), on alarms \(alarms.maxY)")
        }
        // Settings, without a banner, reserves nothing: its scroll area
        // runs to the bottom of the screen. Measured from the tab bar's top
        // edge — the line the ad pages' scroll areas are cut off at — that
        // is exactly the banner block, 60pt + the 8pt gap, more content
        // height than an ad page of the same build. (Screen bottom to
        // screen bottom it is 68 + 83: the ad pages end above the tab bar
        // because the banner sits there, Settings carries on under it.)
        let settings = scrollFrames["settings"]!
        XCTAssertEqual(settings.maxY, first.maxY, accuracy: 0.5, "Settings' scroll area ends at \(settings.maxY), expected the bottom of the screen (\(first.maxY))")
        XCTAssertEqual(settings.maxY - alarms.maxY, 68 + first.height, accuracy: 0.5,
                       "the scroll area on Settings ends \(settings.maxY - alarms.maxY)pt below the one on alarms, expected the banner block plus the tab bar (\(68 + first.height))")
        // The real statement of "the banner reserves 68pt": measured from
        // the tab bar's top edge, an ad page's scroll area stops exactly
        // 68pt short of it — the banner block. (Settings is not measured
        // this way: with no banner its scroll area carries on under the
        // tab bar to the bottom of the screen, which is the assertion
        // above.)
        XCTAssertEqual(first.minY - alarms.maxY, 68, accuracy: 0.5, "on alarms the banner block is \(first.minY - alarms.maxY)pt tall, expected 68")
        #endif
    }

    // MARK: - Frames on the device the brief names (the report's table)

    /// The SE run that the report's "Tab bar coordinates, ads on vs off"
    /// table is read from: one launch per ad page and per configuration,
    /// each printed as an `M5-FRAMES` line. The assertions are the same as
    /// in `testTabBarAndScrollAreaFramesOnEveryTab`; this test exists so
    /// the three lines are logged from one place, on one seed each.
    func testFramesForTheReportTable() throws {
        let seeds = ["alarms": "three", "clock": "world-default", "stopwatch": "stopwatch-idle"]
        var tabBarFrames: [CGRect] = []
        for tab in adTabs {
            let app = launch(tab: tab, seed: seeds[tab]!)
            let f = settle(app)
            assertTabBarPinned(f.tabBar, screen: app.frame, where_: "[\(tab)]")
            #if ENABLE_ADS
            let b = waitForBanner(app, "[\(tab)]")
            XCTAssertEqual(f.tabBar.minY - f.scroll.maxY, 68, accuracy: 0.5, "[\(tab)]: the banner block takes \(f.tabBar.minY - f.scroll.maxY)pt above the tab bar")
            logFrames("report-ads-on", tab, f, bannerFrame: b)
            #else
            assertNoBanner(app, "[\(tab)]")
            XCTAssertEqual(f.scroll.maxY, app.frame.maxY, accuracy: 0.5, "[\(tab)]: the scroll area ends at \(f.scroll.maxY) with ads off, expected the bottom of the screen — a hole was left behind")
            logFrames("report-ads-off", tab, f, bannerFrame: nil)
            #endif
            tabBarFrames.append(f.tabBar)
            app.terminate()
        }
        for frame in tabBarFrames.dropFirst() {
            XCTAssertEqual(frame, tabBarFrames[0], "the tab bar moved between the ad pages: \(frame) vs \(tabBarFrames[0])")
        }
    }

    // MARK: - Ads on only: the banner is nowhere else

    #if ENABLE_ADS
    /// The banner is on the three ad tabs and nowhere else. Settings is
    /// covered by `testTabBarAndScrollAreaFramesOnEveryTab`; here: the alarm
    /// editor (new and edit), the two permission prompts of the Settings
    /// page, and the ringing page. None of them is built on
    /// `MxPageScaffold`, so none can show the banner — asserted, not
    /// assumed (AGENT-GUIDE M5 task 1, acceptance 2).
    func testBannerIsOnThreeTabsAndNowhereElse() throws {
        // The three ad tabs have it.
        for tab in adTabs {
            let app = launch(tab: tab, seed: tab == "clock" ? "world-default" : (tab == "stopwatch" ? "stopwatch-idle" : "three"))
            settle(app)
            waitForBanner(app, "[\(tab)]")
            app.terminate()
        }

        // The editor, opened from the "+" of the Alarms page: a sheet over
        // the page. The banner is behind the sheet there, which is fine —
        // what must not happen is a banner *inside* the sheet. A sheet with
        // a banner of its own would report two `mx.adBanner` elements.
        let editor = launch(tab: "alarms", seed: "three")
        settle(editor)
        waitForBanner(editor, "[alarms]")
        XCTAssertEqual(bannerCount(editor), 1, "the Alarms page must have exactly one banner")
        element(editor, "mx.alarms.add").tap()
        XCTAssertTrue(element(editor, "mx.editor.save").waitForExistence(timeout: 10), "the editor did not open")
        XCTAssertEqual(bannerCount(editor), 1, "a second banner appeared with the editor — the editor has one of its own")
        // The one banner there is belongs to the page behind: it is not
        // hittable while the sheet covers it.
        XCTAssertFalse(banner(editor).isHittable, "the banner is in front of the editor sheet")
        editor.terminate()

        // The permission flow: the Settings page in its "not determined"
        // and "denied" states, each with its own prompt button.
        for state in ["notDetermined", "denied"] {
            let app = launch(tab: "settings", seed: "three", extra: ["-mxPermission", state])
            XCTAssertTrue(element(app, "mx.settings.permissionRow").waitForExistence(timeout: 10), "the permission row did not show for \(state)")
            XCTAssertTrue(element(app, state == "denied" ? "mx.settings.permissionOpenSettings" : "mx.settings.permissionRequest").exists,
                          "the \(state) prompt button did not show")
            assertNoBanner(app, "[settings/\(state)]")
            app.terminate()
        }

        // The ringing page: a full-screen cover over everything, the tab
        // bar included. No banner is reachable on it. The page behind, with
        // its banner, is still in the element tree under the cover — an
        // XCUITest query sees through a cover — so the tree is not evidence
        // either way (the cover itself is proven from pixels by M2's
        // screenshot checker). What this test can assert is that nothing
        // advertising is *hittable* while the ringing page is up.
        let ringing = launch(tab: "alarms", seed: "ring", extra: ["-mxRing"])
        XCTAssertTrue(element(ringing, "mx.ring.time").waitForExistence(timeout: 10), "the ringing page did not show")
        for b in ringing.descendants(matching: .any).matching(identifier: "mx.adBanner").allElementsBoundByIndex {
            XCTAssertFalse(b.isHittable, "an ad banner is reachable on the ringing page")
        }
        ringing.terminate()
    }

    @discardableResult
    private func waitForBanner(_ app: XCUIApplication, _ context: String) -> CGRect {
        let b = banner(app)
        XCTAssertTrue(b.waitForExistence(timeout: 10), "\(context): the ad banner did not appear")
        XCTAssertTrue(b.isHittable, "\(context): the ad banner is not hittable")
        return b.frame
    }

    private func bannerCount(_ app: XCUIApplication) -> Int {
        app.descendants(matching: .any).matching(identifier: "mx.adBanner").count
    }
    #endif

    /// Fails when a banner is in the tree. Compiled in both configurations;
    /// with ads on it is called only for the pages that must not have one.
    private func assertNoBanner(_ app: XCUIApplication, _ context: String,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(banner(app).exists, "\(context): an ad banner is showing", file: file, line: line)
    }
}
