import XCTest

/// The ad banner's layout acceptance (M5, re-pinned for M11).
///
/// M11 replaced the placeholder with the Google Mobile Ads SDK's banner, and
/// with it the rule changed from "the banner is always 60pt" to "**the banner
/// reserves nothing while it has no ad, and exactly its ad's height + 8pt
/// while it does**" (project owner's decision ②A: hide on load failure).
///
/// This file is compiled into `MornixUITests` in both configurations, with
/// the same `ENABLE_ADS` flag as the app. The shape table:
///
///   build        launch                    ad pages              Settings
///   ───────────  ────────────────────────  ────────────────────  ─────────────
///   ads on       (default)                 no banner; scroll to  no banner;
///                                          the screen's bottom   scroll to bottom
///   ads on       -mxAdBannerHeight 60      banner 60pt tall,     no banner;
///                                          16pt from each edge,  scroll to bottom
///                                          8pt above the tab bar
///   ads off      any                       no banner; scroll to  no banner;
///                                          the screen's bottom   scroll to bottom
///
/// The "ad arrived" state is driven by `-mxAdBannerHeight`, a Debug launch
/// argument that makes the banner show as if an ad of that height had come
/// in — without the SDK. Whether the SDK serves an ad in a simulator is
/// neither fast nor guaranteed, and these tests have to be both.
///
/// What a single run can assert *within* one build:
///
///   tab bar      one frame on every tab, pinned: its bottom edge is the
///                bottom of the screen (the home indicator is inside it)
///   scroll area  a page with a showing banner ends at the banner's top;
///                a page without one runs to the bottom of the screen
///                (pages are laid out under the floating tab bar, so that is
///                667pt on the SE, not the tab bar's 584pt top edge)
///
/// and, with an ad shown, additionally:
///
///   banner       the given height, 16pt from each edge, 8pt above the tab
///                bar, and the scroll area ends exactly at its top
///   no banner    on Settings, in the editor, in the permission states, and
///                none reachable on the ringing page
///
/// The frames are logged with the prefix `M5-FRAMES` for the report.
@MainActor
final class AdBannerUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The four tabs in `MxTab.allCases` order, with their `-mxTab` names
    /// (see `MornixUITests` for why tab buttons are located by index).
    private let tabs = ["alarms", "clock", "stopwatch", "settings"]
    private let adTabs = ["alarms", "clock", "stopwatch"]

    /// The ad height the "ad arrived" launches ask for. 60 — a height the
    /// SDK really returns on several phones, and the placeholder's old one,
    /// so the frames line up with the M5 report.
    private let adHeight: CGFloat = 60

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

    /// Whether an ad banner is *showing* — as opposed to being in the tree.
    ///
    /// Since M11 the banner's view exists for the whole life of the page,
    /// also while it has no ad: the SDK loads *into* that view, so it is
    /// kept and merely given a height of 0 (measured on the SE, no ad:
    /// `mx.adBanner` is in the tree at `(16, 584, 343, 0)`). Nothing is
    /// drawn and no space is taken, but `exists` is `true`. "Is an ad
    /// showing" is therefore asked by height, not by existence; with ads
    /// off (`MX_ADS=0`) the element is not in the tree at all, which is
    /// "not showing" by the same rule.
    private func bannerIsShowing(_ app: XCUIApplication) -> Bool {
        let b = banner(app)
        return b.exists && b.frame.height > 0.5
    }

    /// Launches the app in the frozen matrix state: a prepared store and
    /// settings on throwaway defaults, so a run never inherits what an
    /// earlier run left in the simulator. `ad:` adds `-mxAdBannerHeight`.
    private func launch(tab: String, seed: String, extra: [String] = [], lang: String = "en",
                        ad: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-mxTab", tab, "-mxSeed", seed, "-mxLang", lang, "-mxTheme", "light",
            "-mxHourCycle", "24", "-mxNow", "2026-12-19T02:00:00Z",
            "-AppleLanguages", "(\(lang == "zh" ? "zh-Hans" : "en"))",
            "-AppleLocale", lang == "zh" ? "zh_CN" : "en_US",
        ] + extra + (ad ? ["-mxAdBannerHeight", String(Int(adHeight))] : [])
        app.launch()
        return app
    }

    /// The page's own scroll view: the one whose top edge is on screen and
    /// which holds the page title. (`Picker`s and the time wheel have scroll
    /// views of their own; those are small and do not contain the title.)
    ///
    /// The Alarms page is a `List` since M9-C3, which XCUITest reports as a
    /// `CollectionView`, so both container kinds are looked through. The
    /// condition is the same for either: its top edge on screen, and
    /// containing the title.
    ///
    /// "On screen" is read off the frame, not `isHittable`. A page without a
    /// banner runs on *under* the floating tab bar, and XCUITest reports a
    /// scroll view it overlaps as not hittable — with `isHittable` as the
    /// condition, the Alarms page's list (375×667, top edge 0) was never
    /// found and `settle` timed out (M11, first run of
    /// `testNoAdReservesNothingOnEveryTab`). The condition used to hold only
    /// because the placeholder banner always kept every ad page clear of the
    /// tab bar; nothing had run a full-height `List` through here before.
    private func pageScrollView(in app: XCUIApplication) -> XCUIElement? {
        let title = visibleTitle(in: app)
        let screen = app.frame
        let containers = app.scrollViews.allElementsBoundByIndex + app.collectionViews.allElementsBoundByIndex
        for scroll in containers {
            let frame = scroll.frame
            // Top edge on screen: it is neither above the top nor below the bottom.
            guard frame.minY >= screen.minY, frame.minY < screen.maxY else { continue }
            if frame.contains(title.frame) { return scroll }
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
        if frames.scroll == none {
            // Not found: say what was there, so a failure names the cause
            // instead of only the symptom.
            let title = visibleTitle(in: app).frame
            let candidates = app.scrollViews.allElementsBoundByIndex + app.collectionViews.allElementsBoundByIndex
            var lines: [String] = []
            for c in candidates {
                lines.append("\(c.elementType.rawValue) hittable=\(c.isHittable) frame=\(c.frame) containsTitle=\(c.frame.contains(title))")
            }
            XCTFail("the page's scroll view was not found: title \(title); containers seen: \(lines.count) [\(lines.joined(separator: " | "))]")
        }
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

    /// A page with no showing banner: no banner taking space (see
    /// `bannerIsShowing`), and its scroll area runs the full height of the
    /// screen — nothing reserved, no hole left behind. True for every page
    /// with ads off, for Settings always, and for an ad page whose banner
    /// has no ad.
    private func assertNoBannerAndFullScroll(_ app: XCUIApplication, _ f: (tabBar: CGRect, scroll: CGRect, title: CGRect),
                                             _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(bannerIsShowing(app), "\(context): an ad banner is showing (\(banner(app).frame))", file: file, line: line)
        XCTAssertEqual(f.scroll.maxY, app.frame.maxY, accuracy: 0.5,
                       "\(context): the scroll area ends at \(f.scroll.maxY), expected the bottom of the screen (\(app.frame.maxY)) — it reserves space it has no banner for",
                       file: file, line: line)
    }

    /// The seed each tab is launched with.
    private func seed(for tab: String) -> String {
        tab == "clock" ? "world-default" : (tab == "stopwatch" ? "stopwatch-idle" : "three")
    }

    // MARK: - No ad: every page reserves nothing

    /// The default state — the banner has no ad — on all four tabs: no
    /// banner anywhere, and every page's scroll area runs the full height of
    /// the screen, Settings included. The tab bar is pinned throughout.
    ///
    /// This is the same for both builds: with ads off there is no banner at
    /// all, with ads on there is one that has nothing to show.
    func testNoAdReservesNothingOnEveryTab() throws {
        var tabBarFrames: [String: CGRect] = [:]
        for tab in tabs {
            let app = launch(tab: tab, seed: seed(for: tab))
            let f = settle(app)
            let screen = app.frame
            let context = "[\(tab)]"
            assertTabBarPinned(f.tabBar, screen: screen, where_: context)
            XCTAssertEqual(f.scroll.minX, screen.minX, accuracy: 0.5, "\(context): the scroll area does not start at the screen's left edge")
            XCTAssertEqual(f.scroll.maxX, screen.maxX, accuracy: 0.5, "\(context): the scroll area does not reach the screen's right edge")
            XCTAssertEqual(f.scroll.minY, screen.minY, accuracy: 0.5, "\(context): the scroll area starts at y=\(f.scroll.minY), expected the top of the screen")
            XCTAssertTrue(f.scroll.contains(f.title), "\(context): the page title is not inside the scroll area")
            assertNoBannerAndFullScroll(app, f, context)
            logFrames("no-ad", tab, f, bannerFrame: nil)
            tabBarFrames[tab] = f.tabBar
            app.terminate()
        }
        let first = tabBarFrames[tabs[0]]!
        for tab in tabs.dropFirst() {
            XCTAssertEqual(tabBarFrames[tab], first, "[\(tab)]: the tab bar moved between tabs: \(tabBarFrames[tab]!) vs \(first)")
        }
    }

    // MARK: - Ads on, an ad showing: the banner block

    #if ENABLE_ADS
    /// With an ad shown (`-mxAdBannerHeight`): on the three ad pages the
    /// banner is `adHeight` tall, 16pt from each edge, 8pt above the tab
    /// bar, and the scroll area ends exactly at its top; Settings has no
    /// banner and its scroll area runs to the screen's bottom. The tab bar
    /// is in one place on all four tabs — the banner never moves it.
    func testAdBannerBlockOnAdPagesAndNoneOnSettings() throws {
        var tabBarFrames: [String: CGRect] = [:]
        var scrollFrames: [String: CGRect] = [:]
        for tab in tabs {
            let app = launch(tab: tab, seed: seed(for: tab), ad: true)
            let f = settle(app)
            let screen = app.frame
            let context = "[\(tab)]"
            assertTabBarPinned(f.tabBar, screen: screen, where_: context)
            XCTAssertEqual(f.scroll.minX, screen.minX, accuracy: 0.5, "\(context): the scroll area does not start at the screen's left edge")
            XCTAssertEqual(f.scroll.maxX, screen.maxX, accuracy: 0.5, "\(context): the scroll area does not reach the screen's right edge")
            XCTAssertEqual(f.scroll.minY, screen.minY, accuracy: 0.5, "\(context): the scroll area starts at y=\(f.scroll.minY), expected the top of the screen")
            XCTAssertTrue(f.scroll.contains(f.title), "\(context): the page title is not inside the scroll area")

            if adTabs.contains(tab) {
                let b = waitForBanner(app, context)
                // The banner block: the ad's height + the 8pt gap to the tab bar.
                XCTAssertEqual(b.height, adHeight, accuracy: 0.5, "\(context): the banner is \(b.height)pt tall")
                XCTAssertEqual(b.minX, screen.minX + 16, accuracy: 0.5, "\(context): the banner is \(b.minX - screen.minX)pt from the left edge")
                XCTAssertEqual(screen.maxX - b.maxX, 16, accuracy: 0.5, "\(context): the banner is \(screen.maxX - b.maxX)pt from the right edge")
                XCTAssertEqual(f.tabBar.minY - b.maxY, 8, accuracy: 0.5, "\(context): the gap between the banner and the tab bar is \(f.tabBar.minY - b.maxY)pt")
                // The banner reserves its space *inside* the page column:
                // the scroll area ends exactly at the banner's top.
                XCTAssertEqual(f.scroll.maxY, b.minY, accuracy: 0.5, "\(context): the scroll area ends at \(f.scroll.maxY), the banner starts at \(b.minY)")
                XCTAssertEqual(f.tabBar.minY - f.scroll.maxY, adHeight + 8, accuracy: 0.5, "\(context): the banner block takes \(f.tabBar.minY - f.scroll.maxY)pt above the tab bar, expected \(adHeight + 8)")
                logFrames("ads-on", tab, f, bannerFrame: b)
            } else {
                // Settings has no banner, so its scroll area runs the full
                // height of the screen. Nothing is reserved: a reserved
                // strip here would be the "hole" the acceptance forbids.
                assertNoBannerAndFullScroll(app, f, context)
                logFrames("ads-on", tab, f, bannerFrame: nil)
            }
            tabBarFrames[tab] = f.tabBar
            scrollFrames[tab] = f.scroll
            app.terminate()
        }

        // The tab bar is in one place on all four tabs.
        let first = tabBarFrames[tabs[0]]!
        for tab in tabs.dropFirst() {
            XCTAssertEqual(tabBarFrames[tab], first, "[\(tab)]: the tab bar moved between tabs: \(tabBarFrames[tab]!) vs \(first)")
        }
        // The three ad pages give their content the same height, and Settings
        // — without a banner — that much more: exactly the banner block,
        // measured from the tab bar's top edge, the line the ad pages' scroll
        // areas are cut off at.
        let alarms = scrollFrames["alarms"]!
        for tab in ["clock", "stopwatch"] {
            XCTAssertEqual(scrollFrames[tab]!.height, alarms.height, accuracy: 0.5, "[\(tab)]: the scroll area is \(scrollFrames[tab]!.height)pt tall, on alarms \(alarms.height)pt")
            XCTAssertEqual(scrollFrames[tab]!.maxY, alarms.maxY, accuracy: 0.5, "[\(tab)]: the scroll area ends at \(scrollFrames[tab]!.maxY), on alarms \(alarms.maxY)")
        }
        let settings = scrollFrames["settings"]!
        XCTAssertEqual(first.minY - alarms.maxY, adHeight + 8, accuracy: 0.5, "on alarms the banner block is \(first.minY - alarms.maxY)pt tall, expected \(adHeight + 8)")
        XCTAssertEqual(settings.maxY - alarms.maxY, adHeight + 8 + first.height, accuracy: 0.5,
                       "the scroll area on Settings ends \(settings.maxY - alarms.maxY)pt below the one on alarms, expected the banner block plus the tab bar (\(adHeight + 8 + first.height))")
    }

    // MARK: - Frames on the device the brief names (the report's table)

    /// The SE run the report's "Tab bar coordinates, ads on vs off" table is
    /// read from: one launch per ad page and per configuration, each printed
    /// as an `M5-FRAMES` line.
    func testFramesForTheReportTable() throws {
        var tabBarFrames: [CGRect] = []
        for tab in adTabs {
            let app = launch(tab: tab, seed: seed(for: tab), ad: true)
            let f = settle(app)
            assertTabBarPinned(f.tabBar, screen: app.frame, where_: "[\(tab)]")
            let b = waitForBanner(app, "[\(tab)]")
            XCTAssertEqual(f.tabBar.minY - f.scroll.maxY, adHeight + 8, accuracy: 0.5, "[\(tab)]: the banner block takes \(f.tabBar.minY - f.scroll.maxY)pt above the tab bar")
            _ = b
            logFrames("report-ads-on", tab, f, bannerFrame: b)
            tabBarFrames.append(f.tabBar)
            app.terminate()
        }
        for frame in tabBarFrames.dropFirst() {
            XCTAssertEqual(frame, tabBarFrames[0], "the tab bar moved between the ad pages: \(frame) vs \(tabBarFrames[0])")
        }
    }

    // MARK: - The banner is nowhere else

    /// The banner is on the three ad tabs and nowhere else. Settings is
    /// covered by `testAdBannerBlockOnAdPagesAndNoneOnSettings`; here: the
    /// alarm editor (opened over the Alarms page), the two permission prompts
    /// of the Settings page, and the ringing page. None of them is built on
    /// `MxPageScaffold`, so none can show the banner — asserted, not
    /// assumed (AGENT-GUIDE M5 task 1, acceptance 2).
    ///
    /// Launched with an ad shown, so that "no banner" is a statement about
    /// these surfaces and not about the SDK having served nothing.
    func testBannerIsOnThreeTabsAndNowhereElse() throws {
        // The three ad tabs have it.
        for tab in adTabs {
            let app = launch(tab: tab, seed: seed(for: tab), ad: true)
            settle(app)
            waitForBanner(app, "[\(tab)]")
            app.terminate()
        }

        // The editor, opened from the "+" of the Alarms page: a sheet over
        // the page. The banner is behind the sheet there, which is fine —
        // what must not happen is a banner *inside* the sheet. A sheet with
        // a banner of its own would report two `mx.adBanner` elements.
        let editor = launch(tab: "alarms", seed: "three", ad: true)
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
        // and "denied" states, each with its own prompt button. Launched
        // with an ad shown — a banner that followed the argument onto
        // Settings would show up here.
        for state in ["notDetermined", "denied"] {
            let app = launch(tab: "settings", seed: "three", extra: ["-mxPermission", state], ad: true)
            XCTAssertTrue(element(app, "mx.settings.permissionRow").waitForExistence(timeout: 10), "the permission row did not show for \(state)")
            XCTAssertTrue(element(app, state == "denied" ? "mx.settings.permissionOpenSettings" : "mx.settings.permissionRequest").exists,
                          "the \(state) prompt button did not show")
            XCTAssertFalse(banner(app).exists, "[settings/\(state)]: an ad banner is showing")
            app.terminate()
        }

        // The ringing page: a full-screen cover over everything, the tab
        // bar included. No banner is reachable on it. The page behind, with
        // its banner, is still in the element tree under the cover — an
        // XCUITest query sees through a cover — so the tree is not evidence
        // either way (the cover itself is proven from pixels by M2's
        // screenshot checker). What this test can assert is that nothing
        // advertising is *hittable* while the ringing page is up.
        let ringing = launch(tab: "alarms", seed: "ring", extra: ["-mxRing"], ad: true)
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
    #else
    /// With ads off the report's lines are the no-ad ones; this keeps the
    /// test — and its `M5-FRAMES` output — present in the ads-off run.
    func testFramesForTheReportTable() throws {
        for tab in adTabs {
            let app = launch(tab: tab, seed: seed(for: tab))
            let f = settle(app)
            assertTabBarPinned(f.tabBar, screen: app.frame, where_: "[\(tab)]")
            assertNoBannerAndFullScroll(app, f, "[\(tab)]")
            logFrames("report-ads-off", tab, f, bannerFrame: nil)
            app.terminate()
        }
    }
    #endif
}
