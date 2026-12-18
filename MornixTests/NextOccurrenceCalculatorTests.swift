import Foundation
import Testing
@testable import Mornix

/// `NextOccurrenceCalculator.nextOccurrence` against brief §3.3 / §6.1.
///
/// Every case pins "now" and uses a DST zone. 2026-01-05 is a Monday,
/// 2026-01-09 a Friday (America/New_York).
@Suite("NextOccurrenceCalculator")
struct NextOccurrenceCalculatorTests {
    private let cal = TestClock.calendar()
    private let zone = "America/New_York"

    private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        TestClock.date(y, mo, d, h, mi, zone: zone)
    }

    /// Asserts that `result` is the local wall-clock `y-mo-d h:mi` in the test
    /// calendar's zone (America/New_York).
    private func expect(_ result: Date?, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) {
        let wanted = String(format: "%04d-%02d-%02d %02d:%02d", y, mo, d, h, mi)
        let c = result.map { cal.dateComponents([.year, .month, .day, .hour, .minute], from: $0) }
        let got = c.map { String(format: "%04d-%02d-%02d %02d:%02d", $0.year!, $0.month!, $0.day!, $0.hour!, $0.minute!) }
            ?? "nil"
        #expect(got == wanted, "next occurrence is \(got), expected \(wanted) (\(zone))")
    }

    // MARK: - Rule 1: switched off

    @Test("a switched-off alarm has no next occurrence")
    func disabledAlarmReturnsNil() {
        let alarm = AlarmRecord(hour: 9, minute: 0, label: "x", repeat: .daily, enabled: false)
        #expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 8), calendar: cal) == nil)
    }

    // MARK: - Rule 2: one-time, already rang

    @Test("a one-time alarm that already rang has no next occurrence, even if its time is still ahead")
    func rangOneTimeReturnsNilEvenInTheFuture() {
        let target = CalendarDate(year: 2026, month: 1, day: 5)
        let alarm = AlarmRecord(hour: 15, minute: 0, label: "x", repeat: .once, targetDate: target,
                                rangAt: at(2026, 1, 5, 14))
        #expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal) == nil)
    }

    // MARK: - Rule 3: one-time with a target date

    @Test("one-time alarm with today's target date and a future time rings today")
    func oneTimeTodayFutureTime() {
        let alarm = AlarmRecord(hour: 18, minute: 30, label: "x", repeat: .once,
                                targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal),
               2026, 1, 5, 18, 30)
    }

    @Test("one-time alarm with today's target date and a passed time has no next occurrence")
    func oneTimeTodayPassedTime() {
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                                targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        #expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal) == nil)
    }

    @Test("one-time alarm with tomorrow's target date rings tomorrow at that time")
    func oneTimeTomorrow() {
        let alarm = AlarmRecord(hour: 6, minute: 15, label: "x", repeat: .once,
                                targetDate: CalendarDate(year: 2026, month: 1, day: 6))
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 22), calendar: cal),
               2026, 1, 6, 6, 15)
    }

    // MARK: - Rule 4: one-time without a target date

    @Test("one-time alarm without a target date and a passed time today has no next occurrence")
    func oneTimeNoTargetPassedToday() {
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once)
        #expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal) == nil)
    }

    @Test("one-time alarm without a target date and a future time rings today")
    func oneTimeNoTargetStillAhead() {
        let alarm = AlarmRecord(hour: 19, minute: 0, label: "x", repeat: .once)
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal),
               2026, 1, 5, 19)
    }

    // MARK: - Rule 5: daily

    @Test("a daily alarm whose time passed today rings tomorrow")
    func dailyPassedTodayRingsTomorrow() {
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 10), calendar: cal),
               2026, 1, 6, 7)
    }

    @Test("a daily alarm whose time is still ahead rings today")
    func dailyStillAheadRingsToday() {
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 6), calendar: cal),
               2026, 1, 5, 7)
    }

    // MARK: - Rule 6: weekday-bound repeats

    @Test("weekdays alarm at 07:00 on Friday 18:00 rings next Monday")
    func weekdaysOnFridayEveningRingsMonday() {
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekdays)
        // 2026-01-09 is a Friday.
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 9, 18), calendar: cal),
               2026, 1, 12, 7)
    }

    @Test("weekends alarm on a Monday rings the coming Saturday")
    func weekendsOnMondayRingsSaturday() {
        let alarm = AlarmRecord(hour: 8, minute: 0, label: "x", repeat: .weekends)
        // 2026-01-05 is a Monday.
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 12), calendar: cal),
               2026, 1, 10, 8)
    }

    @Test("custom alarm with only Wednesday, on a Thursday, rings next Wednesday (crosses the week)")
    func customWednesdayOnThursdayRingsNextWednesday() {
        let alarm = AlarmRecord(hour: 9, minute: 0, label: "x", repeat: .custom, weekdays: [.wednesday])
        // 2026-01-08 is a Thursday.
        expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 8, 12), calendar: cal),
               2026, 1, 14, 9)
    }

    @Test("custom alarm with no weekday selected has no next occurrence")
    func customNoWeekdayReturnsNil() {
        let alarm = AlarmRecord(hour: 9, minute: 0, label: "x", repeat: .custom, weekdays: [])
        #expect(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 8, 12), calendar: cal) == nil)
    }

    @Test("a time exactly equal to now counts as passed")
    func exactNowCountsAsPassed() {
        let alarm = AlarmRecord(hour: 9, minute: 0, label: "x", repeat: .daily)
        let result = NextOccurrenceCalculator.nextOccurrence(of: alarm, now: at(2026, 1, 5, 9), calendar: cal)
        expect(result, 2026, 1, 6, 9)
    }

    // MARK: - Daylight-saving time

    @Test("DST spring-forward day in London: a daily 07:00 alarm is 07:00 local, not shifted by an hour")
    func londonSpringForwardDailyAlarmIsAtLocalTime() throws {
        let london = TestClock.calendar("Europe/London")
        // 2026-03-29: clocks jump 01:00 → 02:00. `now` is before the jump.
        let now = TestClock.date(2026, 3, 29, 0, 30, zone: "Europe/London")
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        let got = try #require(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: now, calendar: london))
        let c = london.dateComponents([.month, .day, .hour, .minute], from: got)
        #expect(c.month == 3 && c.day == 29 && c.hour == 7 && c.minute == 0, "got \(got) = \(c)")
        // 07:00 BST is 06:00 UTC. Second arithmetic from midnight (00:00 UTC) would give 07:00 UTC.
        let utc = Calendar(identifier: .gregorian).dateComponents(in: TimeZone(identifier: "UTC")!, from: got)
        #expect(utc.hour == 6, "07:00 BST must be 06:00 UTC, got \(utc.hour!) UTC")
    }

    @Test("DST fall-back eve in New York: a daily alarm rings at the right local time the day after")
    func newYorkFallBackEveDailyAlarmIsAtLocalTime() throws {
        let ny = TestClock.calendar("America/New_York")
        // 2026-11-01: clocks fall back 02:00 → 01:00. `now` is the evening before.
        let now = TestClock.date(2026, 10, 31, 23, 0, zone: "America/New_York")
        let alarm = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        let got = try #require(NextOccurrenceCalculator.nextOccurrence(of: alarm, now: now, calendar: ny))
        let c = ny.dateComponents([.month, .day, .hour, .minute], from: got)
        #expect(c.month == 11 && c.day == 1 && c.hour == 7 && c.minute == 0, "got \(got) = \(c)")
        // 07:00 EST is 12:00 UTC. A 9-hour day would be wrong: Oct 31 23:00 EDT is 03:00 UTC,
        // + 9h of second arithmetic = 12:00 UTC by luck, so also check the offset really changed.
        #expect(ny.timeZone.secondsFromGMT(for: got) == -5 * 3600, "Nov 1 07:00 must be EST (-5h)")
        #expect(ny.timeZone.secondsFromGMT(for: now) == -4 * 3600, "Oct 31 23:00 must be EDT (-4h)")
    }
}
