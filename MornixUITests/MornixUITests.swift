import XCTest

/// M0 UI test (brief §5.6): tap the four tabs in turn and assert each page's
/// title appears.
///
/// Locators never use localised text:
///   - page titles:   `mx.pageTitle`
///   - ad banner:     `mx.adBanner` (shown only with an ad — `-mxAdBannerHeight`,
///                     see `AdBannerUITests`; hidden by default since M11)
///   - tab buttons:   index inside the tab bar, in `MxTab.allCases` order
///     (alarms, clock, stopwatch, settings)
///
/// Why the tab buttons are not located by `mx.tab.<name>`: the app does set
/// that identifier (see `MxTab.accessibilityIdentifier`), but on Xcode 27.3 /
/// iOS 27.3 the system `TabBar` does not forward it into the XCUITest element
/// tree — the dumped hierarchy shows the four buttons with a label only.
/// Index order is fixed by the `MxTab.allCases` declaration and is guarded by
/// the `tabButtonCount == 4` assertion, so a reordered tab fails loudly here
/// rather than passing silently.
/// The banner assertions are compiled per configuration: `MornixUITests` is
/// built with the app and sees the same `ENABLE_ADS` flag, so this suite runs
/// unchanged in a default build and in one made with `MX_ADS=0` — where the
/// banner must be absent from every tab (`AdBannerUITests` holds the layout
/// half of that).
@MainActor
final class MornixUITests: XCTestCase {
    /// Tab names in `MxTab.allCases` order (must match the app's declaration).
    private let tabs = ["alarms", "clock", "stopwatch", "settings"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(tab: String? = nil, theme: String? = nil, ad: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var arguments: [String] = []
        if let tab { arguments += ["-mxTab", tab] }
        if let theme { arguments += ["-mxTheme", theme] }
        // M11: with an ad shown, the banner is on the ad pages to be found;
        // by default (no ad) it is hidden and reserves nothing.
        if ad { arguments += ["-mxAdBannerHeight", "60"] }
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    /// The page title currently shown (the other tabs' titles stay in the
    /// hierarchy, so pick the hittable one).
    private func visibleTitle(in app: XCUIApplication) -> XCUIElement {
        let titles = app.descendants(matching: .any).matching(identifier: "mx.pageTitle")
        let visible = titles.allElementsBoundByIndex.first { $0.isHittable }
        return visible ?? titles.firstMatch
    }

    /// The tab bar button at `index`, located by position only.
    private func tabButton(_ app: XCUIApplication, index: Int) -> XCUIElement {
        let buttons = app.tabBars.firstMatch.buttons
        return buttons.element(boundBy: index)
    }

    func testFourTabsSwitchAndShowTheirTitle() throws {
        // Launched with an ad shown (M11), so the banner is there to be
        // found on the pages that carry one; without the argument it is
        // hidden everywhere and this test would say nothing about it.
        let app = launch(ad: true)

        // The tab bar must expose exactly the four tabs, in declaration order.
        let buttons = app.tabBars.firstMatch.buttons
        XCTAssertTrue(buttons.firstMatch.waitForExistence(timeout: 10), "tab bar not found")
        XCTAssertEqual(buttons.count, tabs.count, "expected \(tabs.count) tab buttons")

        // The ad banner: on the first tab in a default build, on no tab at
        // all in a build with ads off.
        let banner = app.descendants(matching: .any).matching(identifier: "mx.adBanner")
        #if ENABLE_ADS
        XCTAssertTrue(banner.firstMatch.waitForExistence(timeout: 10),
                      "ad banner missing on the first tab")
        #else
        XCTAssertFalse(banner.firstMatch.waitForExistence(timeout: 3),
                       "ad banner must not exist on the first tab with ads off")
        #endif

        for (index, tab) in tabs.enumerated() {
            let button = tabButton(app, index: index)
            if index > 0 { button.tap() }

            let title = visibleTitle(in: app)
            XCTAssertTrue(title.waitForExistence(timeout: 5), "no page title after tapping tab \(index)")
            // The title must be the one of the tab that was tapped.
            XCTAssertEqual(title.label, expectedTitle(tab), "wrong page shown for tab \(index)")

            // Settings is the only tab without the ad banner — and with
            // ads off no tab has it.
            #if ENABLE_ADS
            if tab == "settings" {
                XCTAssertFalse(banner.firstMatch.exists, "Settings must not show the ad banner")
            } else {
                XCTAssertTrue(banner.firstMatch.waitForExistence(timeout: 5), "ad banner missing on \(tab)")
            }
            #else
            XCTAssertFalse(banner.firstMatch.exists, "\(tab) must not show the ad banner with ads off")
            #endif
        }
    }

    func testDebugLaunchArgumentSelectsTab() throws {
        for tab in tabs {
            let app = launch(tab: tab)
            let title = visibleTitle(in: app)
            XCTAssertTrue(title.waitForExistence(timeout: 10), "no title with -mxTab \(tab)")
            XCTAssertEqual(title.label, expectedTitle(tab), "-mxTab \(tab) did not select the tab")
            app.terminate()
        }
    }

    /// Titles in the test's own bundle language. The app is launched with
    /// `en` pinned in `launch`, so these are stable.
    private func expectedTitle(_ tab: String) -> String {
        switch tab {
        case "alarms": return "Alarm"
        case "clock": return "World Clock"
        case "stopwatch": return "Stopwatch"
        case "settings": return "Settings"
        default: return ""
        }
    }
}
