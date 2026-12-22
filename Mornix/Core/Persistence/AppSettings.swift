import Foundation

/// Appearance preference (brief §4.7).
enum AppearancePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    /// Localisation key of the option's name.
    var titleKey: String {
        switch self {
        case .system: "settings.appearance.system"
        case .light: "settings.appearance.light"
        case .dark: "settings.appearance.dark"
        }
    }
}

/// Default values for a new alarm (brief §3.10).
struct AlarmDefaults: Equatable, Sendable {
    /// Snooze on by default.
    var snooze = true
    /// M9-C1: each alarm carries its own snooze length; a new one starts from
    /// the Settings value, and existing alarms keep theirs.
    var snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes
    var sound: AlarmSound = .system
}

/// Everything the Settings page owns (brief §4.7), persisted in `UserDefaults`.
///
/// Stored as plain `String` / `Int` values rather than a `Codable` blob so the
/// values stay readable in the simulator's `UserDefaults` plist while debugging.
@Observable
final class AppSettings {
    private enum Key {
        static let language = "settings.language"
        static let hourCycle = "settings.hourCycle"
        static let appearance = "settings.appearance"
        static let snoozeMinutes = "settings.snoozeMinutes"
    }

    /// Snooze length range, in minutes.
    static let snoozeRange = 1...30
    static let defaultSnoozeMinutes = 9

    /// The snooze lengths the editor's Menu offers, in minutes (M9-C1). The
    /// whole range would be thirty rows; these eight cover the usual choices.
    /// An alarm whose length is not among them still shows its own value,
    /// listed as an extra row.
    static let snoozeChoices = [1, 3, 5, 9, 10, 15, 20, 30]

    private let defaults: UserDefaults

    var language: MxAppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Key.language) }
    }

    var hourCycle: HourCyclePreference {
        didSet { defaults.set(hourCycle.rawValue, forKey: Key.hourCycle) }
    }

    var appearance: AppearancePreference {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) }
    }

    /// Backing store for `snoozeMinutes`. Tracked by Observation, but written
    /// exactly once per change so nothing can recurse.
    @ObservationTracked private var storedSnoozeMinutes = AppSettings.defaultSnoozeMinutes

    /// Default snooze length in minutes, clamped to `snoozeRange`.
    ///
    /// `AppSettings` is `@Observable`, and an `didSet` that assigns to its own
    /// property recurses on such a class: the macro expands the property into a
    /// computed one over a private backing store, so the assignment inside the
    /// observer runs the whole setter again (stack overflow, found in review).
    /// The clamp and the write both happen in the setter of a computed
    /// property instead, and the backing store is written once.
    ///
    /// M1 only clamped and never wrote to `UserDefaults`, so a snooze length
    /// chosen in Settings silently went back to the default on the next launch.
    var snoozeMinutes: Int {
        get { storedSnoozeMinutes }
        set {
            storedSnoozeMinutes = Self.clampSnoozeMinutes(newValue)
            defaults.set(storedSnoozeMinutes, forKey: Key.snoozeMinutes)
        }
    }

    /// Keep a snooze length inside `snoozeRange`.
    private static func clampSnoozeMinutes(_ value: Int) -> Int {
        min(max(value, snoozeRange.lowerBound), snoozeRange.upperBound)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = MxAppLanguage(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .system
        hourCycle = HourCyclePreference(rawValue: defaults.string(forKey: Key.hourCycle) ?? "") ?? .system
        appearance = AppearancePreference(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system
        let stored = defaults.integer(forKey: Key.snoozeMinutes)
        // `0` means "never written". A stored value outside the range (written
        // by an older build or by hand) is clamped rather than trusted.
        storedSnoozeMinutes = Self.clampSnoozeMinutes(stored == 0 ? Self.defaultSnoozeMinutes : stored)
    }

    /// Defaults for a new alarm (brief §3.10).
    var alarmDefaults: AlarmDefaults {
        AlarmDefaults(snooze: true, snoozeMinutes: snoozeMinutes, sound: .system)
    }

    /// The language in effect, given the device's preferred languages.
    func resolvedLanguage(preferredLanguages: [String]) -> MxAppLanguage {
        MxAppLanguage.resolve(language, preferredLanguages: preferredLanguages)
    }

    /// The hour cycle in effect for the given language's locale.
    func resolvedHourCycle(language: MxAppLanguage) -> HourCycle {
        HourCycle.resolve(hourCycle, locale: language.locale)
    }

    /// The SwiftUI color scheme the appearance preference maps onto (`nil` = follow the system).
    var colorSchemeName: String? {
        switch appearance {
        case .system: nil
        case .light: "light"
        case .dark: "dark"
        }
    }
}

/// The time a brand-new alarm starts out with: the **next whole hour**
/// (brief §3.10). Computed with `Calendar`, so it crosses midnight and DST
/// correctly.
enum NewAlarmTime {
    /// `hour` / `minute` of the next whole hour strictly after `now`.
    ///
    /// 08:59 → 09:00, 09:00 → 10:00 (exactly on the hour counts as passed, like
    /// the prototype's `setHours(getHours() + 1, 0, 0, 0)`), 23:30 → 00:00.
    static func nextWholeHour(after now: Date, calendar: Calendar) -> (hour: Int, minute: Int) {
        let thisHour = calendar.date(bySettingHour: calendar.component(.hour, from: now),
                                     minute: 0, second: 0, of: now)!
        let next = calendar.date(byAdding: .hour, value: 1, to: thisHour)!
        let c = calendar.dateComponents([.hour], from: next)
        return (c.hour ?? 0, 0)
    }
}
