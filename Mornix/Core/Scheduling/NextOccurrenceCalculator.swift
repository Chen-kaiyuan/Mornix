import Foundation

/// When an alarm will next ring — a pure function of the alarm and "now"
/// (brief §3.3). Mirrors the prototype's `nextOccurrence` rule for rule.
///
/// All date arithmetic goes through `Calendar`; there is no `Date + 86400 * n`
/// anywhere in this file.
enum NextOccurrenceCalculator {
    /// The next time `alarm` rings after `now`, or `nil` when it never will
    /// again under its current state (switched off, a one-time alarm that
    /// already rang, an expired one-time alarm, or a custom repeat with no
    /// weekday selected).
    ///
    /// A time exactly equal to `now` counts as passed (the prototype compares
    /// `candidate > now`).
    static func nextOccurrence(of alarm: AlarmRecord, now: Date, calendar: Calendar) -> Date? {
        // 1. A switched-off alarm has no next occurrence.
        guard alarm.enabled else { return nil }

        // 2–4. One-time alarms.
        if alarm.repeat == .once {
            // A one-time alarm that already rang has no next occurrence, even if
            // its nominal time is still in the future.
            if alarm.rangAt != nil { return nil }
            let day = alarm.targetDate ?? CalendarDate(now, calendar: calendar)
            let candidate = day.date(hour: alarm.hour, minute: alarm.minute, calendar: calendar)
            return candidate > now ? candidate : nil
        }

        // 5–6. Repeating alarms: the first day within 8 days whose weekday
        // matches (every day for `.daily`) and whose time is still in the
        // future. Days are stepped with `Calendar`, so a DST transition in
        // between never shifts the wall-clock time.
        let maxDays = alarm.repeat == .daily ? 1 : 8
        let wanted = alarm.repeat == .custom ? alarm.weekdays : alarm.repeat.impliedWeekdays
        var day = CalendarDate(now, calendar: calendar)
        for offset in 0...maxDays {
            if offset > 0 { day = day.addingDays(1, calendar: calendar) }
            let candidate = day.date(hour: alarm.hour, minute: alarm.minute, calendar: calendar)
            let weekday = Weekday(rawValue: calendar.component(.weekday, from: candidate))!
            let matches = alarm.repeat == .daily || wanted.contains(weekday)
            if matches && candidate > now { return candidate }
        }
        return nil
    }
}
