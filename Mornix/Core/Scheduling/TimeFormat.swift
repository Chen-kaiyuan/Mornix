import Foundation

/// The 12 / 24-hour preference (brief §4.7). `.system` follows the locale.
enum HourCyclePreference: String, Codable, CaseIterable, Sendable {
    case system
    case h12 = "12"
    case h24 = "24"

    /// Localisation key of the option's name on the Settings page.
    var titleKey: String {
        switch self {
        case .system: "settings.hourCycle.system"
        case .h12: "settings.hourCycle.12"
        case .h24: "settings.hourCycle.24"
        }
    }
}

/// Which cycle a view actually renders with, once `.system` is resolved.
enum HourCycle: Sendable {
    case h12
    case h24

    /// Resolve `preference` against `locale`: an explicit choice wins; `.system`
    /// asks the locale, the way `DateFormatter` does.
    static func resolve(_ preference: HourCyclePreference, locale: Locale) -> HourCycle {
        switch preference {
        case .h12: .h12
        case .h24: .h24
        case .system: resolveSystem(locale)
        }
    }

    /// What the locale itself prefers.
    static func resolveSystem(_ locale: Locale) -> HourCycle {
        switch locale.hourCycle {
        case .zeroToEleven, .oneToTwelve: .h12
        case .zeroToTwentyThree, .oneToTwentyFour: .h24
        @unknown default: .h24
        }
    }
}

/// One point of truth for every formatted clock time in the app (brief §4.8).
///
/// No feature may build a `DateFormatter` for a time of day: everything goes
/// through `parts(hour:minute:cycle:locale:)` and its friends.
enum TimeFormat {
    /// A formatted time of day, split so a view can typeset the period smaller.
    ///
    /// - 24h, any language: `07:00`, `15:05`, `00:00`, `12:30`
    /// - zh 12h: `上午 7:00`, `下午 3:05`
    /// - en 12h: `7:00 AM`, `12:30 PM`
    struct Parts: Equatable, Sendable {
        /// The digits: `7:00`, `12:30`, `07:00`.
        let digits: String
        /// `AM` / `PM` (en) or `上午` / `下午` (zh) in 12-hour mode; `nil` in 24-hour mode.
        let period: String?
        /// `true` when the period goes in front of the digits (zh: `上午 7:00`).
        let periodFirst: Bool
        /// The hour on a 0–23 scale, regardless of the cycle.
        let hour24: Int
        /// The minute, 0–59.
        let minute: Int

        /// The parts joined the way they read: `7:00 AM`, `上午 7:00`, `07:00`.
        var rendered: String {
            guard let period else { return digits }
            return periodFirst ? "\(period) \(digits)" : "\(digits) \(period)"
        }
    }

    static func parts(hour: Int, minute: Int, cycle: HourCycle, locale: Locale) -> Parts {
        let h = ((hour % 24) + 24) % 24
        let m = ((minute % 60) + 60) % 60
        let zh = MxAppLanguage.usesChineseText(locale: locale)
        switch cycle {
        case .h24:
            return Parts(digits: String(format: "%02d:%02d", h, m), period: nil,
                         periodFirst: false, hour24: h, minute: m)
        case .h12:
            let hour12 = h % 12 == 0 ? 12 : h % 12
            let digits = String(format: "%d:%02d", hour12, m)
            let period = zh ? (h < 12 ? "上午" : "下午") : (h < 12 ? "AM" : "PM")
            return Parts(digits: digits, period: period, periodFirst: zh, hour24: h, minute: m)
        }
    }

    /// A real instant in a given time zone (the world clock, M3): the hour and
    /// minute on that zone's wall clock, through the same `parts` as every
    /// other time in the app.
    ///
    /// The calendar is forced to gregorian with its `timeZone` set, so the
    /// components come from the city's wall clock regardless of the device's
    /// calendar or region settings.
    static func parts(for date: Date, in timeZone: TimeZone, cycle: HourCycle, locale: Locale) -> Parts {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        return parts(hour: c.hour ?? 0, minute: c.minute ?? 0, cycle: cycle, locale: locale)
    }

    /// Whether an AM/PM column is shown at all (24-hour mode has none).
    static func showsPeriod(cycle: HourCycle) -> Bool { cycle == .h12 }

    static func string(hour: Int, minute: Int, cycle: HourCycle, locale: Locale) -> String {
        parts(hour: hour, minute: minute, cycle: cycle, locale: locale).rendered
    }

    /// A real instant, for the summary card (its time comes from a `Date`, not
    /// from an alarm's wall-clock fields).
    static func string(for date: Date, cycle: HourCycle, locale: Locale, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return string(hour: c.hour ?? 0, minute: c.minute ?? 0, cycle: cycle, locale: locale)
    }

    /// The period column's two values in order.
    static func periodOptions(locale: Locale) -> [String] {
        MxAppLanguage.usesChineseText(locale: locale) ? ["上午", "下午"] : ["AM", "PM"]
    }

    /// Short weekday names: zh-Hans `周日…周六`; zh-Hant `周日 週一…週六` (Apple's
    /// Hong Kong wording keeps 周 in 周日 and writes 週 for the other six); en
    /// `Sun…Sat`.
    static func shortWeekdayNames(locale: Locale) -> [Weekday: String] {
        switch MxAppLanguage.from(identifier: locale.identifier) {
        case .zhHans:
            return [.sunday: "周日", .monday: "周一", .tuesday: "周二", .wednesday: "周三",
                    .thursday: "周四", .friday: "周五", .saturday: "周六"]
        case .zhHant:
            return [.sunday: "周日", .monday: "週一", .tuesday: "週二", .wednesday: "週三",
                    .thursday: "週四", .friday: "週五", .saturday: "週六"]
        case .system, .en, .none:
            break
        }
        // Calendar.shortWeekdaySymbols is indexed by `Weekday.rawValue` (1 = Sunday).
        let symbols = Calendar(identifier: .gregorian).shortWeekdaySymbols
        return Dictionary(uniqueKeysWithValues: Weekday.allCases.map { ($0, symbols[$0.rawValue - 1]) })
    }

    /// How long until `date`, as the summary card shows it — the prototype's
    /// `${h} 小时 ${m} 分钟后` / `in ${h}h ${m}m`. Rounds to the nearest minute,
    /// minimum 1 (so an alarm a few seconds away never reads "in 0m").
    static func countdown(to date: Date, from now: Date, locale: Locale) -> String {
        let minutes = max(1, Int((date.timeIntervalSince(now) / 60).rounded()))
        let h = minutes / 60
        let m = minutes % 60
        switch MxAppLanguage.from(identifier: locale.identifier) {
        case .zhHans:
            return (h > 0 ? "\(h) 小时 " : "") + "\(m) 分钟后"
        case .zhHant:
            return (h > 0 ? "\(h) 小時 " : "") + "\(m) 分鐘後"
        case .system, .en, .none:
            break
        }
        return "in " + (h > 0 ? "\(h)h " : "") + "\(m)m"
    }
}
