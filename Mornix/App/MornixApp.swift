import SwiftUI

@main
struct MornixApp: App {
    var body: some Scene {
        WindowGroup {
            rootContent
        }
    }

    /// Debug-only launch arguments used by the screenshot matrix:
    ///
    ///   -mxTab alarms|clock|stopwatch|settings   initial tab
    ///   -mxTheme light|dark                      forced color scheme
    ///
    /// The reading code is compiled out in Release, so the arguments have no
    /// effect there.
    @ViewBuilder
    private var rootContent: some View {
        #if DEBUG
        let tab = DebugLaunchOptions.tab
        let theme = DebugLaunchOptions.colorScheme
        MxRootTabView(initialTab: tab)
            .preferredColorScheme(theme)
        #else
        MxRootTabView()
        #endif
    }
}

#if DEBUG
/// Parses the Debug-only launch arguments. Exists only in Debug builds.
enum DebugLaunchOptions {
    static var tab: MxTab {
        MxTab(rawValue: ProcessInfo.processInfo.arguments["-mxTab"] ?? "") ?? .alarms
    }

    static var colorScheme: ColorScheme? {
        switch ProcessInfo.processInfo.arguments["-mxTheme"] {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }
}

private extension Array where Element == String {
    /// Returns the value following `flag`, or nil.
    subscript(flag: String) -> String? {
        guard let i = firstIndex(of: flag), i + 1 < count else { return nil }
        return self[i + 1]
    }
}
#endif
