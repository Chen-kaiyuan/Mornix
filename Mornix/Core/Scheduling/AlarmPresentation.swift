import Foundation

/// A status pill shown on an alarm row (brief §3.5). Derived from alarm state
/// only — never cached (DESIGN.md §9.3 rule 9).
enum StatusPill: Equatable, Sendable {
    /// A one-time alarm whose date+time has passed and which never rang.
    case expired
    /// A one-time alarm that already rang.
    case rang
    /// A `custom` repeat with no weekday selected.
    case noRepeat
    /// An enabled alarm the system no longer holds and could not be
    /// re-scheduled (brief §3.4, last row). Shown from the runtime state, not
    /// derived from the record — `statusPill(for:)` never returns it.
    case unscheduled

    /// Localisation key of the pill's text.
    var titleKey: String {
        switch self {
        case .expired: "pill.expired"
        case .rang: "pill.rang"
        case .noRepeat: "pill.noRepeat"
        case .unscheduled: "pill.unscheduled"
        }
    }

    /// `true` for a pill that carries a terminal state: the meta line then
    /// starts with a bare "Once" so the word is not repeated.
    var isTerminal: Bool { self == .expired }
}

/// Text derived from an alarm's state — the row's repeat description, its
/// status pill and its meta line (brief §3.4–§3.6). Pure functions of
/// (alarm, now, calendar, locale).
enum AlarmPresentation {
    /// The alarm's repeat description.
    ///
    /// For a one-time alarm the checks run in exactly this order (brief §3.4;
    /// reordering them hides "Expired" behind the switched-off branch):
    ///   1. no target date            → "Once"
    ///   2. already rang              → "Once · <relative date>"
    ///   3. target moment ≤ now       → "Once · Expired"
    ///   4. switched off              → "Once"
    ///   5. otherwise                 → "Once · <relative date>"
    static func repeatText(for alarm: AlarmRecord, now: Date, calendar: Calendar, locale: Locale) -> String {
        if alarm.repeat == .once {
            guard let target = alarm.targetDate else { return text("repeat.once", locale) }
            let when = target.date(hour: alarm.hour, minute: alarm.minute, calendar: calendar)
            if alarm.rangAt != nil { return onceWith(relativeDate(when, now: now, calendar: calendar, locale: locale), locale: locale) }
            // ③ is about the moment (date + time), not the date: a 07:00
            // one-time alarm is expired at 10:00 the same day.
            if when <= now { return text("repeat.once.expired", locale) }
            if !alarm.enabled { return text("repeat.once", locale) }
            return onceWith(relativeDate(when, now: now, calendar: calendar, locale: locale), locale: locale)
        }
        switch alarm.repeat {
        case .daily: return text("repeat.daily", locale)
        case .weekdays: return text("repeat.weekdays", locale)
        case .weekends: return text("repeat.weekends", locale)
        case .custom:
            // List the selected weekdays in the locale's order; a custom repeat
            // with nothing selected says so instead of rendering an empty line.
            let names = TimeFormat.shortWeekdayNames(locale: locale)
            let order = Weekday.displayOrder(locale: locale)
            let picked = order.filter { alarm.weekdays.contains($0) }.map { names[$0]! }
            guard !picked.isEmpty else { return text("repeat.none", locale) }
            return picked.joined(separator: MxAppLanguage.usesChineseText(locale: locale) ? "、" : ", ")
        case .once:
            return text("repeat.once", locale)
        }
    }

    /// The row's status pill, if its state calls for one.
    static func statusPill(for alarm: AlarmRecord, now: Date, calendar: Calendar) -> StatusPill? {
        if alarm.repeat == .once {
            if let target = alarm.targetDate,
               target.date(hour: alarm.hour, minute: alarm.minute, calendar: calendar) <= now,
               alarm.rangAt == nil {
                return .expired
            }
            if alarm.rangAt != nil { return .rang }
        }
        if alarm.repeat == .custom && alarm.weekdays.isEmpty { return .noRepeat }
        return nil
    }

    /// The row's meta line: repeat description + sound name.
    ///
    /// When the pill already says "Expired", the line starts with a bare "Once"
    /// so the word is not repeated (brief §3.5).
    static func metaText(for alarm: AlarmRecord, now: Date, calendar: Calendar, locale: Locale) -> String {
        let head = statusPill(for: alarm, now: now, calendar: calendar)?.isTerminal == true
            ? text("repeat.once", locale)
            : repeatText(for: alarm, now: now, calendar: calendar, locale: locale)
        return head + " · " + text(alarm.sound.nameKey, locale)
    }

    /// "Today" / "Tomorrow" / a short weekday name.
    ///
    /// "Same day" is decided by comparing the calendar's year-month-day, never
    /// by dividing a second difference by 86 400 (brief §3.6).
    static func relativeDate(_ date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let target = CalendarDate(date, calendar: calendar)
        let today = CalendarDate(now, calendar: calendar)
        if target == today { return text("date.today", locale) }
        if target == today.addingDays(1, calendar: calendar) { return text("date.tomorrow", locale) }
        // Farther out: the weekday's short name, resolved in the calendar's
        // own zone so the name is the local one.
        let weekday = Weekday(rawValue: calendar.component(.weekday, from: date))!
        return TimeFormat.shortWeekdayNames(locale: locale)[weekday]!
    }

    /// "Once" plus the relative date, joined with the design's separator.
    private static func onceWith(_ relative: String, locale: Locale) -> String {
        text("repeat.once", locale) + " · " + relative
    }

    /// A localised string from the app's table (Foundation only).
    private static func text(_ key: String, _ locale: Locale) -> String {
        MxLocalizedString(key, locale: locale)
    }
}

/// The day a one-time alarm should be saved with (brief §3.7, "scheme D").
enum OneTimeDateResolution: Equatable, Sendable {
    /// The chosen time is still ahead today: save it for today.
    case today(CalendarDate)
    /// Editing a one-time alarm without changing its time, and its confirmed
    /// date is still in the future: keep that date and do not ask again.
    case keepExisting(CalendarDate)
    /// The time has passed today: ask whether to roll it to tomorrow.
    case needsConfirmation(rolledTo: CalendarDate)

    /// Decide which day a one-time alarm goes on when the user saves `hour:minute`.
    ///
    /// - Today at that time is still in the future → `.today`.
    /// - Otherwise, if this edits a one-time alarm whose time is unchanged and
    ///   whose saved date is still ahead → `.keepExisting` (no second prompt).
    /// - Otherwise → `.needsConfirmation`, proposing **tomorrow**.
    static func resolve(hour: Int, minute: Int, editing existing: AlarmRecord?, now: Date,
                        calendar: Calendar) -> OneTimeDateResolution {
        let today = CalendarDate(now, calendar: calendar)
        let todayMoment = today.date(hour: hour, minute: minute, calendar: calendar)
        if todayMoment > now { return .today(today) }

        if let existing, existing.repeat == .once, let target = existing.targetDate,
           existing.hour == hour, existing.minute == minute {
            let saved = target.date(hour: hour, minute: minute, calendar: calendar)
            if saved > now { return .keepExisting(target) }
        }
        return .needsConfirmation(rolledTo: today.addingDays(1, calendar: calendar))
    }
}
