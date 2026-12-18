import SwiftUI

/// The four tabs. Raw values double as the Debug launch argument
/// (`-mxTab alarms|clock|stopwatch|settings`) used by the screenshot matrix.
enum MxTab: String, CaseIterable, Hashable {
    case alarms
    case clock
    case stopwatch
    case settings

    /// Localisation key of the tab's title.
    ///
    /// A plain `String` key, resolved through `MxAppLanguage` (see `title`),
    /// not a `LocalizedStringKey`: the latter is resolved by SwiftUI in the
    /// *system* language and would ignore the app's own language setting.
    var titleKey: String {
        switch self {
        case .alarms: "tab.alarms"
        case .clock: "tab.clock"
        case .stopwatch: "tab.stopwatch"
        case .settings: "tab.settings"
        }
    }

    /// The title in `language`.
    func title(in language: MxAppLanguage) -> String {
        language.string(titleKey, in: .main)
    }

    var systemImage: String {
        switch self {
        case .alarms: "alarm"
        case .clock: "globe"
        case .stopwatch: "timer"
        case .settings: "gearshape"
        }
    }

    /// Identifier for the tab: `mx.tab.<name>` (never localised text).
    ///
    /// It is attached with the `TabContent` modifier, which is what marks the
    /// tab button itself. Applying `.accessibilityIdentifier` to the page
    /// content instead would stamp every child of the page with it and leave
    /// the button unlabelled.
    ///
    /// Known limitation (Xcode 27.3 / iOS 27.3): the system `TabBar` does not
    /// forward this identifier into the XCUITest element tree — the tab
    /// buttons only expose their label and SF Symbol identifier. `MornixUITests`
    /// therefore locates the buttons by their index in `MxTab.allCases` order
    /// (see the M0 report). The identifier is kept for other accessibility
    /// clients and for when the framework starts forwarding it.
    var accessibilityIdentifier: String { "mx.tab.\(rawValue)" }
}

/// Tab container. Tint and tab-bar colours come from the design tokens.
///
/// The tab identifiers are set with the `TabContent` modifier on each `Tab`,
/// which is what marks the tab *button*. Applying `.accessibilityIdentifier`
/// to the page content instead would stamp every child of the page with it
/// and leave the button unlabelled.
struct MxRootTabView: View {
    @State private var selection: MxTab
    @Environment(\.mx.language) private var language

    init(initialTab: MxTab = .alarms) {
        _selection = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(MxTab.allCases, id: \.self) { tab in
                Tab(tab.title(in: language), systemImage: tab.systemImage, value: tab) {
                    tabContent(tab)
                }
                .accessibilityIdentifier(tab.accessibilityIdentifier)
            }
        }
        .tint(Color.mxAccentInk)
    }

    @ViewBuilder
    private func tabContent(_ tab: MxTab) -> some View {
        switch tab {
        case .alarms: AlarmListView()
        case .clock: WorldClockView()
        case .stopwatch: StopwatchView()
        case .settings: SettingsView()
        }
    }
}
