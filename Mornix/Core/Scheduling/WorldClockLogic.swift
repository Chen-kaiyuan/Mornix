import Foundation

/// How a city's calendar day relates to the user's (brief §3.3).
enum DayRelation: Equatable, Sendable {
    case today
    case tomorrow
    case yesterday
    /// Neither of those: the city's short date is shown instead. Carries the
    /// day difference, for tests and for the log.
    case other(Int)

    /// Localisation key of the relation's word.
    var titleKey: String {
        switch self {
        case .today: "clock.today"
        case .tomorrow: "clock.tomorrow"
        case .yesterday: "clock.yesterday"
        case .other: ""
        }
    }
}

/// The world clock's arithmetic (M3, brief §3–4): the offset text, the day
/// difference between two zones, and the list order. Pure functions of an
/// instant and a set of zones — nothing here reads the clock, so every rule
/// is unit-tested against fixed instants.
enum WorldClockLogic {
    /// One city as the list shows it at one instant.
    struct Row: Identifiable, Equatable {
        let city: City
        /// The city's position in the user's list: the tie-break of the sort.
        let index: Int
        /// The city's wall-clock time.
        let time: TimeFormat.Parts
        let day: DayRelation
        /// The day's text: `今天 / Today`, `明天 / Tomorrow`,
        /// `昨天 / Yesterday`, or the city's short date.
        let dayText: String
        /// `UTC`, `GMT+8` / `+8h`, `GMT−5` / `−5h`, `GMT+5:30` / `+5:30h`.
        let offset: String

        var id: String { city.tz }

        /// Minutes since the city's midnight: the sort key.
        var minutesOfDay: Int { time.hour24 * 60 + time.minute }
    }

    /// The offset text for an offset in seconds (brief §4.2). The seconds
    /// come from `TimeZone.secondsFromGMT(for:)` — the only source, so
    /// daylight saving is always right.
    ///
    /// The negative sign is U+2212 `−` (DESIGN.md typography), never ASCII.
    static func offsetLabel(seconds: Int, language: MxAppLanguage) -> String {
        if seconds == 0 { return "UTC" }
        let sign = seconds < 0 ? "\u{2212}" : "+"
        let magnitude = abs(seconds)
        let hours = magnitude / 3600
        let minutes = (magnitude % 3600) / 60
        let mm = String(format: "%02d", minutes)
        switch language {
        case .zhHans, .zhHant, .system:
            return minutes == 0 ? "GMT\(sign)\(hours)" : "GMT\(sign)\(hours):\(mm)"
        case .en:
            return minutes == 0 ? "\(sign)\(hours)h" : "\(sign)\(hours):\(mm)h"
        }
    }

    /// `offsetLabel(seconds:language:)` for a zone at an instant.
    static func offsetLabel(for timeZone: TimeZone, at date: Date, language: MxAppLanguage) -> String {
        offsetLabel(seconds: timeZone.secondsFromGMT(for: date), language: language)
    }

    /// How many calendar days the date in `timeZone` is ahead of the date in
    /// `reference` at the same instant: −1, 0, +1 …
    ///
    /// Both wall-clock dates are turned into UTC midnights and divided — the
    /// one approach a probe found reliable. A `startOfDay` difference and an
    /// `ordinality(of: .day, …)` difference across two zones both always
    /// come out 0 (brief §3.3).
    static func dayDifference(of timeZone: TimeZone, from reference: TimeZone, at date: Date) -> Int {
        let city = utcMidnight(of: date, in: timeZone)
        let home = utcMidnight(of: date, in: reference)
        return Int((city.timeIntervalSince(home) / 86400).rounded())
    }

    /// The day relation of a city to the user's today (brief §3.3):
    /// `今天 / Today`, `明天 / Tomorrow`, `昨天 / Yesterday`, or — for any
    /// other difference — the city's short date.
    static func dayRelation(of timeZone: TimeZone, from reference: TimeZone, at date: Date) -> DayRelation {
        switch dayDifference(of: timeZone, from: reference, at: date) {
        case 0: .today
        case 1: .tomorrow
        case -1: .yesterday
        case let diff: .other(diff)
        }
    }

    /// The short date a city shows when its day is neither today, tomorrow
    /// nor yesterday: `Jun 9` / `6月9日` — the city's own date, in the city's
    /// zone (brief §3.3).
    static func shortDate(at date: Date, in timeZone: TimeZone, locale: Locale) -> String {
        var style = Date.FormatStyle().month(.abbreviated).day()
        style.locale = locale
        // Set as a property: `.timeZone(_)` takes a name-width symbol, and
        // `Date.FormatStyle` has no `timeZoneName:` argument.
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// Every row of the world clock at one instant, sorted by wall-clock time
    /// ascending — the earliest first (brief §4.1). Cities at the same
    /// minute keep the order they were added in: Swift's `sort` is not
    /// stable, so the original index is the explicit second key.
    static func rows(for cities: [City], at date: Date, reference: TimeZone,
                     cycle: HourCycle, locale: Locale) -> [Row] {
        let language = MxAppLanguage.from(identifier: locale.identifier) ?? .en
        let made: [Row] = cities.enumerated().map { index, city in
            let zone = TimeZone(identifier: city.tz) ?? reference
            let day = dayRelation(of: zone, from: reference, at: date)
            return Row(city: city, index: index,
                       time: TimeFormat.parts(for: date, in: zone, cycle: cycle, locale: locale),
                       day: day,
                       dayText: dayTitle(day, zone: zone, at: date, locale: locale),
                       offset: offsetLabel(for: zone, at: date, language: language))
        }
        return made.sorted { a, b in
            a.minutesOfDay != b.minutesOfDay ? a.minutesOfDay < b.minutesOfDay : a.index < b.index
        }
    }

    /// The text of the day relation: the localised word, or the city's short
    /// date when the difference is neither 0 nor ±1.
    static func dayTitle(_ day: DayRelation, zone: TimeZone, at date: Date, locale: Locale) -> String {
        let language = MxAppLanguage.from(identifier: locale.identifier) ?? .en
        let key = day.titleKey
        if !key.isEmpty {
            return language.string(key, in: .main)
        }
        return shortDate(at: date, in: zone, locale: locale)
    }

    /// The cities matching a search query (brief §4.4): aliases, English
    /// name and `tz`, case-insensitive, with the query trimmed. A blank
    /// query matches the whole catalogue.
    static func search(_ query: String, in cities: [City]) -> [City] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return cities }
        return cities.filter { city in
            city.aliases.lowercased().contains(q)
                || city.nameEn.lowercased().contains(q)
                || city.tz.lowercased().contains(q)
        }
    }

    /// The wall-clock date of `date` in `timeZone`, as a UTC midnight.
    private static func utcMidnight(of date: Date, in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc.date(from: c)!
    }
}
