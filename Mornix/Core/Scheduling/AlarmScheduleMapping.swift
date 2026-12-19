import AlarmKit
import Foundation

/// `Weekday` is the app's own enum (rawValue 1 = Sunday … 7 = Saturday, like
/// `Calendar`). `Locale.Weekday` is AlarmKit's, and the two do not line up:
/// its raw values are `"sun" … "sat"`, `Locale.Weekday(rawValue: "1")` is
/// `nil`, and it is not `CaseIterable`. A `compactMap` on the raw value would
/// silently produce `weekly([])` — an alarm that never rings. Hence one
/// explicit case per day.
func LocaleWeekday(_ day: Weekday) -> Locale.Weekday {
    switch day {
    case .sunday: .sunday
    case .monday: .monday
    case .tuesday: .tuesday
    case .wednesday: .wednesday
    case .thursday: .thursday
    case .friday: .friday
    case .saturday: .saturday
    }
}

/// All seven days, spelled out (there is no `allCases` on `Locale.Weekday`).
let allLocaleWeekdays: [Locale.Weekday] = [
    .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday,
]

/// A weekday's position in the week, Monday first.
///
/// The order of a `weekly` list does not change when an alarm rings, but a
/// deterministic one keeps `Alarm.Schedule` equality predictable and the unit
/// tests exact. Monday-first is the order the brief's table lists the days in
/// (Mon…Fri for weekdays, Sat–Sun for weekends), so all three repeating kinds
/// follow one rule.
private func weekPosition(_ day: Weekday) -> Int {
    // `Weekday` is numbered 1 = Sunday … 7 = Saturday (Calendar's numbering).
    switch day {
    case .monday: 0
    case .tuesday: 1
    case .wednesday: 2
    case .thursday: 3
    case .friday: 4
    case .saturday: 5
    case .sunday: 6
    }
}

private func inWeekOrder(_ days: Set<Weekday>) -> [Locale.Weekday] {
    days.sorted { weekPosition($0) < weekPosition($1) }.map(LocaleWeekday)
}

/// The AlarmKit schedule of an alarm (brief §3.3).
///
/// - `once` with a `targetDate` → `.fixed(Date)` on that calendar day.
/// - `once` without one → `.relative(…, repeats: .never)`; the system picks
///   the next occurrence.
/// - `daily` → every day of the week.
/// - `weekdays` / `weekends` / `custom` → the selected days.
///
/// `nil` only for a `custom` repeat with nothing selected, which `AlarmStore`
/// already refuses to save; the guard is here so no caller can ever schedule
/// an empty `weekly([])`.
func alarmSchedule(for alarm: AlarmRecord, calendar: Calendar) -> Alarm.Schedule? {
    let time = Alarm.Schedule.Relative.Time(hour: alarm.hour, minute: alarm.minute)
    let days: [Locale.Weekday]
    switch alarm.repeat {
    case .once:
        if let target = alarm.targetDate {
            return .fixed(target.date(hour: alarm.hour, minute: alarm.minute, calendar: calendar))
        }
        return .relative(.init(time: time, repeats: .never))
    case .daily:
        days = allLocaleWeekdays
    case .weekdays:
        days = inWeekOrder(Weekday.workweek)
    case .weekends:
        days = inWeekOrder(Weekday.weekendDays)
    case .custom:
        days = inWeekOrder(alarm.weekdays)
    }
    guard !days.isEmpty else { return nil }
    return .relative(.init(time: time, repeats: .weekly(days)))
}
