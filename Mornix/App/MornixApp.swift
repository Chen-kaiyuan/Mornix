import SwiftUI

@main
struct MornixApp: App {
    /// The app's single instance of each observable model, created once and
    /// handed to the tree through the environment.
    private let store = AlarmStore.live()
    private let settings = AppSettings()
    private let toast = ToastCenter()

    var body: some Scene {
        WindowGroup {
            rootContent
        }
    }

    /// Debug-only launch arguments used by the screenshot matrix:
    ///
    ///   -mxTab alarms|clock|stopwatch|settings   initial tab
    ///   -mxTheme light|dark                      forced color scheme
    ///   -mxLang zh|en                            app language (Settings value)
    ///   -mxHourCycle 12|24                       hour cycle (Settings value)
    ///   -mxNow <ISO-8601>                        frozen "now" for the whole app
    ///   -mxSeed <name>                           a prepared set of alarms
    ///   -mxEditor <state>                        open the editor in that state
    ///
    /// The reading code is compiled out in Release, so the arguments have no
    /// effect there.
    @ViewBuilder
    private var rootContent: some View {
        #if DEBUG
        let store = DebugLaunchOptions.store ?? store
        let settings = DebugLaunchOptions.settings ?? settings
        let tab = DebugLaunchOptions.tab
        let theme = DebugLaunchOptions.colorScheme
        #else
        let tab = MxTab.alarms
        let theme: ColorScheme? = nil
        #endif
        rootTree(store: store, settings: settings, initialTab: tab)
            .preferredColorScheme(theme ?? Self.colorScheme(from: settings.appearance))
    }

    /// The appearance preference as a SwiftUI color scheme. Lives here, in
    /// the UI layer: `AppSettings` is Foundation-only (brief §3.1).
    static func colorScheme(from appearance: AppearancePreference) -> ColorScheme? {
        switch appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    /// The tab view with every environment object and value attached, inside
    /// the toast host (which puts a message above the tab bar and ad banner).
    private func rootTree(store: AlarmStore, settings: AppSettings, initialTab: MxTab) -> some View {
        MxToastHost {
            MxRootTabView(initialTab: initialTab)
        }
        .environment(store)
        .environment(settings)
        .environment(toast)
        .environment(\.mx, mxValues(settings))
        .environment(\.locale, mxValues(settings).language.locale)
    }

    private func mxValues(_ settings: AppSettings) -> MxEnvironmentValues {
        let language = settings.resolvedLanguage(preferredLanguages: Locale.preferredLanguages)
        return MxEnvironmentValues(language: language,
                                   hourCycle: settings.resolvedHourCycle(language: language))
    }
}

#if DEBUG
/// Parses the Debug-only launch arguments. Exists only in Debug builds.
enum DebugLaunchOptions {
    static var tab: MxTab {
        MxTab(rawValue: ProcessInfo.processInfo.arguments["-mxTab"] ?? "") ?? .alarms
    }

    /// The editor state to open on launch: new | edit | custom |
    /// confirmTomorrow | confirmDelete.
    static var editor: String? {
        ProcessInfo.processInfo.arguments["-mxEditor"]
    }

    static var colorScheme: ColorScheme? {
        switch ProcessInfo.processInfo.arguments["-mxTheme"] {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private static var frozenNow: Date? {
        ProcessInfo.processInfo.arguments["-mxNow"].flatMap(ISO8601DateFormatter().date(from:))
    }

    /// A store with a frozen clock (`-mxNow`) and, with `-mxSeed three`, three
    /// prepared alarms: one enabled, one switched off, one expired.
    static var store: AlarmStore? {
        guard frozenNow != nil || ProcessInfo.processInfo.arguments["-mxSeed"] != nil else { return nil }
        let now = frozenNow ?? Date.now
        let store = AlarmStore(fileURL: nil, now: { now }, calendar: .current)
        let seed = ProcessInfo.processInfo.arguments["-mxSeed"] ?? ""
        if let alarms = DebugSeeds.alarms(named: seed, now: now, calendar: .current) {
            alarms.forEach { store.upsert($0) }
        }
        return store
    }

    /// Settings with the `-mxLang` / `-mxHourCycle` overrides applied, on
    /// throwaway defaults so the matrix never reads (or writes) the user's.
    static var settings: AppSettings? {
        guard language != nil || hourCycle != nil else { return nil }
        let defaults = UserDefaults(suiteName: "mx-matrix-\(UUID().uuidString)")!
        if let language { defaults.set(language.rawValue, forKey: "settings.language") }
        if let hourCycle { defaults.set(hourCycle.rawValue, forKey: "settings.hourCycle") }
        return AppSettings(defaults: defaults)
    }

    static var language: MxAppLanguage? {
        switch ProcessInfo.processInfo.arguments["-mxLang"] {
        case "zh": .zhHans
        case "en": .en
        default: nil
        }
    }

    static var hourCycle: HourCyclePreference? {
        switch ProcessInfo.processInfo.arguments["-mxHourCycle"] {
        case "12": .h12
        case "24": .h24
        default: nil
        }
    }
}

/// Prepared alarm sets for the screenshot matrix (Debug only).
enum DebugSeeds {
    /// The alarms of the named set, or `nil` for an unknown / empty name.
    static func alarms(named name: String, now: Date, calendar: Calendar) -> [AlarmRecord]? {
        switch name {
        case "three": three(now: now, calendar: calendar)
        case "neutral": neutral(now: now, calendar: calendar)
        default: []
        }
    }

    /// Three alarms as of `now`: "Work" 07:00 weekdays (enabled, rings
    /// tomorrow or Monday), "Weekend" 09:30 weekends (switched off), and a
    /// one-time alarm whose date has passed (expired pill).
    static func three(now: Date, calendar: Calendar) -> [AlarmRecord] {
        let today = CalendarDate(now, calendar: calendar)
        return [
            AlarmRecord(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                        hour: 7, minute: 0, label: "Work", repeat: .weekdays, enabled: true),
            AlarmRecord(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                        hour: 9, minute: 30, label: "Weekend", repeat: .weekends, enabled: false),
            AlarmRecord(id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                        hour: 18, minute: 15, label: "Call", repeat: .once,
                        targetDate: today.addingDays(-2, calendar: calendar), enabled: false),
        ]
    }

    /// Two alarms, both switched off: the summary card's neutral state.
    static func neutral(now: Date, calendar: Calendar) -> [AlarmRecord] {
        [
            AlarmRecord(id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                        hour: 6, minute: 45, label: "Work", repeat: .weekdays, enabled: false),
            AlarmRecord(id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
                        hour: 21, minute: 0, label: "Weekend", repeat: .daily, enabled: false),
        ]
    }
}
#endif

private extension Array where Element == String {
    /// Returns the value following `flag`, or nil.
    subscript(flag: String) -> String? {
        guard let i = firstIndex(of: flag), i + 1 < count else { return nil }
        return self[i + 1]
    }
}

