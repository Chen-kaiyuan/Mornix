import Foundation

/// The seven weekdays, in `Calendar`'s numbering (1 = Sunday … 7 = Saturday).
///
/// Deliberately not `Locale.Weekday`: that type exists for AlarmKit, and M2
/// converts at the `AlarmKit` boundary (brief §3.2).
enum Weekday: Int, CaseIterable, Codable, Hashable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    /// Monday … Friday.
    static let workweek: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    /// Saturday and Sunday.
    static let weekendDays: Set<Weekday> = [.saturday, .sunday]

    /// The weekdays in display order: Monday-first for Chinese (both scripts,
    /// the same order), Sunday-first for en (the prototype's `weekdayOrder()`).
    static func displayOrder(locale: Locale) -> [Weekday] {
        if MxAppLanguage.usesChineseText(locale: locale) {
            return [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
        }
        return [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
    }
}

/// How an alarm repeats (brief §3.2). `weekdays` is only consulted for `.custom`.
enum AlarmRepeat: String, Codable, CaseIterable, Sendable {
    case once
    case daily
    case weekdays
    case weekends
    case custom

    /// The weekday set a non-`custom` repeat implies. Empty for `.once`, `.daily`.
    var impliedWeekdays: Set<Weekday> {
        switch self {
        case .weekdays: Weekday.workweek
        case .weekends: Weekday.weekendDays
        case .once, .daily, .custom: []
        }
    }

    /// Localisation key of the repeat's name ("Every day", "Weekdays", …).
    var titleKey: String {
        switch self {
        case .once: "repeat.once"
        case .daily: "repeat.daily"
        case .weekdays: "repeat.weekdays"
        case .weekends: "repeat.weekends"
        case .custom: "repeat.custom"
        }
    }
}

/// A calendar date (year / month / day) with no time and no time zone — the
/// `targetDate` of a one-time alarm (brief §3.2).
///
/// Equality and ordering are on the three fields, so two `CalendarDate`s are
/// equal whenever they name the same day, regardless of which `Calendar`
/// produced them.
struct CalendarDate: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The calendar date of `date` in `calendar`.
    init(_ date: Date, calendar: Calendar) {
        let p = calendar.dateComponents([.year, .month, .day], from: date)
        // Calendar always fills these three components for a finite Date.
        self.init(year: p.year ?? 0, month: p.month ?? 0, day: p.day ?? 0)
    }

    /// The `hour:minute` on this calendar date, in `calendar`'s time zone.
    func date(hour: Int, minute: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(
            timeZone: calendar.timeZone, year: year, month: month, day: day,
            hour: hour, minute: minute, second: 0))!
    }

    /// The day `n` calendar days away. Goes through `Calendar`, never through
    /// seconds arithmetic (brief §3.3: `Date + 86400 * n` is off by a day on a
    /// DST transition).
    func addingDays(_ n: Int, calendar: Calendar) -> CalendarDate {
        // Noon avoids the "02:30 does not exist" spring-forward gap.
        let noon = date(hour: 12, minute: 0, calendar: calendar)
        return CalendarDate(calendar.date(byAdding: .day, value: n, to: noon)!, calendar: calendar)
    }

    static func < (lhs: CalendarDate, rhs: CalendarDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

/// The alarm's sound. `.system` is the iOS default; the other six are the
/// app's own files in `Resources/Sounds` (see SOUNDS-LICENSE.md).
enum AlarmSound: String, Codable, CaseIterable, Sendable {
    case system
    case dawn, chime, birdsong, sunrise, cockcrow, breeze

    /// Localisation key of the name shown in the row meta line and the picker.
    var nameKey: String { "sound.\(rawValue)" }

    /// The bundle file `AlertSound.named(_:)` refers to; `nil` for `.system`.
    var bundleFileName: String? { self == .system ? nil : rawValue }
}

/// One alarm (brief §3.2, AGENT-GUIDE §2.1 闹钟模型). A plain value type.
struct AlarmRecord: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var hour: Int
    var minute: Int
    var label: String
    var `repeat`: AlarmRepeat
    var weekdays: Set<Weekday>
    var targetDate: CalendarDate?
    var enabled: Bool
    var snooze: Bool
    /// How long one snooze lasts, in minutes. Fixed when the alarm is scheduled
    /// (AlarmKit's countdown takes no duration), so the ringing page and the
    /// system card both follow this value.
    var snoozeMinutes: Int
    var sound: AlarmSound
    /// When a one-time alarm last rang. `nil` = never rang, or re-scheduled.
    var rangAt: Date?

    init(id: UUID = UUID(), hour: Int, minute: Int, label: String,
         repeat: AlarmRepeat, weekdays: Set<Weekday> = [], targetDate: CalendarDate? = nil,
         enabled: Bool = true, snooze: Bool = true, snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes,
         sound: AlarmSound = .system,
         rangAt: Date? = nil) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.label = label
        self.`repeat` = `repeat`
        self.weekdays = weekdays
        self.targetDate = targetDate
        self.enabled = enabled
        self.snooze = snooze
        self.snoozeMinutes = snoozeMinutes
        self.sound = sound
        self.rangAt = rangAt
    }

    /// The keys as the synthesised `Codable` wrote them before M9-C1 (read off
    /// a real encoding of the then-`AlarmRecord`): `encode(to:)` stays
    /// synthesised and must keep producing exactly these.
    private enum CodingKeys: String, CodingKey {
        case id, hour, minute, label, `repeat`, weekdays, targetDate
        case enabled, snooze, snoozeMinutes, sound, rangAt
    }

    /// Decodes an `alarms.json` written by any version of the app (M9-C1).
    ///
    /// The synthesised `init(from:)` would require `snoozeMinutes`, so every
    /// alarm saved before M9-C1 would fail to decode — and a file that fails
    /// to decode loads as an empty list. A file without the key is an old one:
    /// its alarms snoozed for the Settings default, which is what they keep
    /// doing. A value outside `snoozeRange` (hand-edited) is clamped, as
    /// `AppSettings` clamps its own.
    ///
    /// The label is decoded **as written**. Whether a stored "闹钟" was the
    /// app's doing or the user's is a question about the *file*, not the
    /// alarm — a bare array was written before the label change and holds the
    /// default text where an empty label was meant; a file with a version
    /// marker was written after it and holds the user's words. That is
    /// decided once, for the whole file, in `AlarmStore.load()`
    /// (`AlarmFile`); by the time a single record is decoded the answer is
    /// known and `normalize` has been applied or not.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        hour = try c.decode(Int.self, forKey: .hour)
        minute = try c.decode(Int.self, forKey: .minute)
        label = try c.decode(String.self, forKey: .label)
        `repeat` = try c.decode(AlarmRepeat.self, forKey: .repeat)
        weekdays = try c.decode(Set<Weekday>.self, forKey: .weekdays)
        targetDate = try c.decodeIfPresent(CalendarDate.self, forKey: .targetDate)
        enabled = try c.decode(Bool.self, forKey: .enabled)
        snooze = try c.decode(Bool.self, forKey: .snooze)
        snoozeMinutes = Self.clamp(try c.decodeIfPresent(Int.self, forKey: .snoozeMinutes)
                                   ?? AppSettings.defaultSnoozeMinutes)
        sound = try c.decode(AlarmSound.self, forKey: .sound)
        rangAt = try c.decodeIfPresent(Date.self, forKey: .rangAt)
    }

    /// Keep a snooze length inside `AppSettings.snoozeRange`.
    private static func clamp(_ value: Int) -> Int {
        min(max(value, AppSettings.snoozeRange.lowerBound), AppSettings.snoozeRange.upperBound)
    }

    /// `true` once a one-time alarm has rung and has not been re-scheduled.
    var hasRung: Bool { rangAt != nil }
}
