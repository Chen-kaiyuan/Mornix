import Foundation
import Testing
@testable import Mornix

/// `OneTimeDateResolution.resolve` against brief §3.7 / §6.1 ("scheme D").
@Suite("OneTimeDateResolution")
struct OneTimeDateResolutionTests {
    private let cal = TestClock.calendar()

    private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        TestClock.date(y, mo, d, h, mi)
    }

    private func resolve(_ h: Int, _ mi: Int, editing: AlarmRecord? = nil, now: Date) -> OneTimeDateResolution {
        OneTimeDateResolution.resolve(hour: h, minute: mi, editing: editing, now: now, calendar: cal)
    }

    @Test("new alarm in the morning, time still ahead today → .today")
    func newAlarmMorningFutureTimeIsToday() {
        let now = at(2026, 1, 5, 8, 30)
        #expect(resolve(9, 0, now: now) == .today(CalendarDate(year: 2026, month: 1, day: 5)))
    }

    @Test("new alarm in the afternoon, time already passed → .needsConfirmation for TOMORROW")
    func newAlarmAfternoonPassedTimeNeedsConfirmation() {
        let now = at(2026, 1, 5, 15, 0)
        #expect(resolve(7, 0, now: now)
                == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 1, day: 6)))
    }

    @Test("editing a one-time alarm already confirmed for tomorrow, time unchanged → .keepExisting, no second prompt")
    func editingConfirmedTomorrowKeepsExisting() {
        let now = at(2026, 1, 5, 15, 0)
        let existing = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                                   targetDate: CalendarDate(year: 2026, month: 1, day: 6))
        #expect(resolve(7, 0, editing: existing, now: now)
                == .keepExisting(CalendarDate(year: 2026, month: 1, day: 6)))
    }

    @Test("editing an expired one-time alarm, time unchanged → .needsConfirmation (must be re-confirmed)")
    func editingExpiredNeedsConfirmationAgain() {
        let now = at(2026, 1, 5, 15, 0)
        let existing = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                                   targetDate: CalendarDate(year: 2026, month: 1, day: 3))
        #expect(resolve(7, 0, editing: existing, now: now)
                == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 1, day: 6)))
    }

    @Test("editing and changing the time is judged by the NEW time")
    func editingWithChangedTimeIsJudgedByNewTime() {
        let now = at(2026, 1, 5, 15, 0)
        // Confirmed for tomorrow 07:00; the user now moves it to 18:00 today → still ahead → .today.
        let existing = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                                   targetDate: CalendarDate(year: 2026, month: 1, day: 6))
        #expect(resolve(18, 0, editing: existing, now: now)
                == .today(CalendarDate(year: 2026, month: 1, day: 5)))
        // Moving it to 06:00 (passed today) with a changed time → confirm again.
        #expect(resolve(6, 0, editing: existing, now: now)
                == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 1, day: 6)))
    }

    @Test("the proposed day is tomorrow across a DST boundary")
    func tomorrowAcrossDst() {
        let london = TestClock.calendar("Europe/London")
        let now = TestClock.date(2026, 3, 28, 23, 30, zone: "Europe/London")   // evening before the jump
        let r = OneTimeDateResolution.resolve(hour: 7, minute: 0, editing: nil, now: now, calendar: london)
        #expect(r == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 3, day: 29)))
    }

    @Test("a time exactly equal to now counts as passed and needs confirmation")
    func exactNowNeedsConfirmation() {
        let now = at(2026, 1, 5, 9, 0)
        #expect(resolve(9, 0, now: now)
                == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 1, day: 6)))
    }

    @Test("editing a REPEATING alarm never yields .keepExisting")
    func editingRepeatingAlarmNeverKeepsExisting() {
        let now = at(2026, 1, 5, 15, 0)
        let existing = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        #expect(resolve(7, 0, editing: existing, now: now)
                == .needsConfirmation(rolledTo: CalendarDate(year: 2026, month: 1, day: 6)))
    }
}
