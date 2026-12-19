import AlarmKit
import Foundation
import Testing
@testable import Mornix

/// `Weekday` → `Locale.Weekday` and the five repeats → `Alarm.Schedule`
/// (brief §3.3, §6.1 items 1–3).
@Suite("Alarm schedule mapping")
struct AlarmScheduleMappingTests {
    private let cal = TestClock.calendar()

    private func record(_ repeat: AlarmRepeat, hour: Int = 7, minute: Int = 30,
                        weekdays: Set<Weekday> = [], targetDate: CalendarDate? = nil) -> AlarmRecord {
        AlarmRecord(hour: hour, minute: minute, label: "x", repeat: `repeat`, weekdays: weekdays,
                    targetDate: targetDate, enabled: true)
    }

    // MARK: - Weekday mapping, one per day

    @Test("Weekday maps onto Locale.Weekday one-to-one, all seven days")
    func weekdayMapping() {
        #expect(LocaleWeekday(.sunday) == .sunday)
        #expect(LocaleWeekday(.monday) == .monday)
        #expect(LocaleWeekday(.tuesday) == .tuesday)
        #expect(LocaleWeekday(.wednesday) == .wednesday)
        #expect(LocaleWeekday(.thursday) == .thursday)
        #expect(LocaleWeekday(.friday) == .friday)
        #expect(LocaleWeekday(.saturday) == .saturday)
    }

    @Test("Locale.Weekday raw values are strings and cannot be built from Calendar numbering")
    func localeWeekdayRawValues() {
        // The trap the brief warns about: this is what a naive conversion
        // would do, and it silently yields nil.
        #expect(Locale.Weekday(rawValue: "1") == nil)
        #expect(Locale.Weekday(rawValue: "sunday") == nil)
        #expect(Locale.Weekday.sunday.rawValue == "sun")
    }

    @Test("the seven mapped days are all distinct")
    func weekdayMappingIsDistinct() {
        let mapped = Weekday.allCases.map(LocaleWeekday)
        #expect(Set(mapped).count == 7)
    }

    // MARK: - The five repeats

    @Test("daily is a weekly recurrence over all seven distinct days")
    func daily() {
        guard case .relative(let rel)? = alarmSchedule(for: record(.daily), calendar: cal) else {
            Issue.record("daily must be a relative schedule")
            return
        }
        guard case .weekly(let days) = rel.repeats else {
            Issue.record("daily must repeat weekly")
            return
        }
        #expect(days.count == 7)
        #expect(Set(days).count == 7)
        #expect(rel.time == .init(hour: 7, minute: 30))
    }

    @Test("weekdays is Monday to Friday, in week order")
    func weekdays() {
        let schedule = alarmSchedule(for: record(.weekdays), calendar: cal)
        #expect(schedule == .relative(.init(time: .init(hour: 7, minute: 30),
                                           repeats: .weekly([.monday, .tuesday, .wednesday, .thursday, .friday]))))
    }

    @Test("weekends is Saturday and Sunday")
    func weekends() {
        let schedule = alarmSchedule(for: record(.weekends), calendar: cal)
        #expect(schedule == .relative(.init(time: .init(hour: 7, minute: 30),
                                           repeats: .weekly([.saturday, .sunday]))))
    }

    @Test("custom lists the selected days in week order, Monday and Friday")
    func customOrder() {
        // Declared in the reverse of week order on purpose: the output must
        // not depend on how the set iterates.
        let schedule = alarmSchedule(for: record(.custom, weekdays: [.friday, .monday]), calendar: cal)
        #expect(schedule == .relative(.init(time: .init(hour: 7, minute: 30),
                                           repeats: .weekly([.monday, .friday]))))
    }

    @Test("custom with nothing selected yields nil, never an empty weekly")
    func customEmpty() {
        #expect(alarmSchedule(for: record(.custom, weekdays: []), calendar: cal) == nil)
    }

    @Test("once with a target date is a fixed date on that calendar day")
    func onceWithTargetDate() {
        let schedule = alarmSchedule(for: record(.once, targetDate: CalendarDate(year: 2026, month: 1, day: 8)),
                                     calendar: cal)
        #expect(schedule == .fixed(TestClock.date(2026, 1, 8, 7, 30)))
    }

    @Test("once without a target date is relative and never repeating")
    func onceWithoutTargetDate() {
        let schedule = alarmSchedule(for: record(.once), calendar: cal)
        #expect(schedule == .relative(.init(time: .init(hour: 7, minute: 30), repeats: .never)))
    }

    // MARK: - London, spring-forward day (brief §3.6)

    @Test("a fixed date is built in the store's calendar: 07:00 London on the spring-forward day")
    func fixedDateUsesStoreCalendar() {
        let london = TestClock.calendar("Europe/London")
        // 2026-03-29 is the day the UK clocks go forward (01:00 → 02:00 GMT).
        let schedule = alarmSchedule(for: record(.once, hour: 7, minute: 0,
                                                 targetDate: CalendarDate(year: 2026, month: 3, day: 29)),
                                     calendar: london)
        guard case .fixed(let date)? = schedule else {
            Issue.record("once with a target date must be fixed")
            return
        }
        #expect(london.component(.hour, from: date) == 7)
        #expect(london.component(.minute, from: date) == 0)
        #expect(CalendarDate(date, calendar: london) == CalendarDate(year: 2026, month: 3, day: 29))
    }
}
