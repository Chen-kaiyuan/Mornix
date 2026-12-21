import Foundation
import Testing
@testable import Mornix

/// `TimeFormat` (brief §4.8 / §6.1) and the "next whole hour" default (§6.2).
@Suite("TimeFormat and new-alarm default time")
struct TimeFormatTests {
    private let zh = TestClock.zh
    private let en = TestClock.en

    // MARK: - TimeFormat

    @Test("zh 12-hour: 上午 7:00 / 下午 3:05")
    func zhTwelveHour() {
        #expect(TimeFormat.string(hour: 7, minute: 0, cycle: .h12, locale: zh) == "上午 7:00")
        #expect(TimeFormat.string(hour: 15, minute: 5, cycle: .h12, locale: zh) == "下午 3:05")
    }

    @Test("en 12-hour: 7:00 AM / 12:30 PM")
    func enTwelveHour() {
        #expect(TimeFormat.string(hour: 7, minute: 0, cycle: .h12, locale: en) == "7:00 AM")
        #expect(TimeFormat.string(hour: 12, minute: 30, cycle: .h12, locale: en) == "12:30 PM")
    }

    @Test("24-hour in both languages: 07:00 / 15:05")
    func twentyFourHour() {
        for locale in [zh, en] {
            #expect(TimeFormat.string(hour: 7, minute: 0, cycle: .h24, locale: locale) == "07:00")
            #expect(TimeFormat.string(hour: 15, minute: 5, cycle: .h24, locale: locale) == "15:05")
        }
    }

    @Test("midnight and noon boundaries: 0 → 12 AM, 12 → 12 PM, 24h keeps 00:00 / 12:00")
    func midnightAndNoon() {
        #expect(TimeFormat.string(hour: 0, minute: 0, cycle: .h12, locale: en) == "12:00 AM")
        #expect(TimeFormat.string(hour: 0, minute: 0, cycle: .h12, locale: zh) == "上午 12:00")
        #expect(TimeFormat.string(hour: 12, minute: 0, cycle: .h12, locale: en) == "12:00 PM")
        #expect(TimeFormat.string(hour: 12, minute: 0, cycle: .h12, locale: zh) == "下午 12:00")
        #expect(TimeFormat.string(hour: 0, minute: 0, cycle: .h24, locale: en) == "00:00")
        #expect(TimeFormat.string(hour: 12, minute: 0, cycle: .h24, locale: en) == "12:00")
        #expect(TimeFormat.string(hour: 23, minute: 59, cycle: .h24, locale: en) == "23:59")
    }

    @Test("parts split digits and period so a view can typeset AM/PM smaller")
    func partsSplit() {
        let p = TimeFormat.parts(hour: 15, minute: 5, cycle: .h12, locale: en)
        #expect(p.digits == "3:05")
        #expect(p.period == "PM")
        #expect(p.periodFirst == false)
        #expect(p.rendered == "3:05 PM")
        #expect(p.hour24 == 15 && p.minute == 5)

        let z = TimeFormat.parts(hour: 7, minute: 0, cycle: .h12, locale: zh)
        #expect(z.periodFirst == true)
        #expect(z.rendered == "上午 7:00")

        let none = TimeFormat.parts(hour: 7, minute: 0, cycle: .h24, locale: en)
        #expect(none.period == nil)
        #expect(none.rendered == "07:00")
    }

    @Test("an AM/PM column is shown only in 12-hour mode")
    func showsPeriod() {
        #expect(TimeFormat.showsPeriod(cycle: .h12))
        #expect(!TimeFormat.showsPeriod(cycle: .h24))
    }

    @Test("period options and short weekday names per language")
    func periodAndWeekdayNames() {
        #expect(TimeFormat.periodOptions(locale: zh) == ["上午", "下午"])
        #expect(TimeFormat.periodOptions(locale: en) == ["AM", "PM"])

        let zhNames = TimeFormat.shortWeekdayNames(locale: zh)
        #expect(zhNames[.monday] == "周一" && zhNames[.sunday] == "周日" && zhNames[.saturday] == "周六")
        let enNames = TimeFormat.shortWeekdayNames(locale: en)
        #expect(enNames[.sunday] == "Sun" && enNames[.monday] == "Mon" && enNames[.saturday] == "Sat")
    }

    @Test("countdown reads '13 小时 47 分钟后' / 'in 13h 47m', with a minimum of one minute")
    func countdown() {
        let now = TestClock.date(2026, 1, 5, 16, 13)
        let later = now.addingTimeInterval(13 * 3600 + 47 * 60)
        #expect(TimeFormat.countdown(to: later, from: now, locale: zh) == "13 小时 47 分钟后")
        #expect(TimeFormat.countdown(to: later, from: now, locale: en) == "in 13h 47m")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(5 * 60 + 20), from: now, locale: en) == "in 5m")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(10), from: now, locale: en) == "in 1m")
    }

    // MARK: - zh-Hant (M8-C1)
    //
    // The same calls with a Hong Kong `Locale`. Every zh-Hans assertion above
    // stays as it was, on `zh_CN`; this is the second script of the same
    // language, with its own weekday and countdown words.

    /// `zh_HK`: Apple spells a `Locale` identifier with an underscore, and
    /// `.zhHant.locale` is exactly this — so these calls go through the
    /// hyphen / underscore round trip the app's Foundation layer relies on.
    private let hant = Locale(identifier: "zh_HK")

    @Test("zh-Hant 12-hour: 上午 7:00 / 下午 3:05 — the same glyphs as zh-Hans, period first")
    func hantTwelveHour() {
        #expect(TimeFormat.string(hour: 7, minute: 0, cycle: .h12, locale: hant) == "上午 7:00")
        #expect(TimeFormat.string(hour: 15, minute: 5, cycle: .h12, locale: hant) == "下午 3:05")
        let p = TimeFormat.parts(hour: 7, minute: 0, cycle: .h12, locale: hant)
        #expect(p.periodFirst == true)
        #expect(p.period == "上午" && p.digits == "7:00")
        #expect(TimeFormat.periodOptions(locale: hant) == ["上午", "下午"])
    }

    @Test("zh-Hant short weekday names: 周日 週一 週二 週三 週四 週五 週六")
    func hantWeekdayNames() {
        let names = TimeFormat.shortWeekdayNames(locale: hant)
        #expect(names[.sunday] == "周日")
        #expect(names[.monday] == "週一")
        #expect(names[.tuesday] == "週二")
        #expect(names[.wednesday] == "週三")
        #expect(names[.thursday] == "週四")
        #expect(names[.friday] == "週五")
        #expect(names[.saturday] == "週六")
        #expect(Set(names.values) == ["周日", "週一", "週二", "週三", "週四", "週五", "週六"])
    }

    @Test("zh-Hant countdown: 13 小時 47 分鐘後 / 47 分鐘後")
    func hantCountdown() {
        let now = TestClock.date(2026, 1, 5, 16, 13)
        let later = now.addingTimeInterval(13 * 3600 + 47 * 60)
        #expect(TimeFormat.countdown(to: later, from: now, locale: hant) == "13 小時 47 分鐘後")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(47 * 60), from: now, locale: hant) == "47 分鐘後")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(10), from: now, locale: hant) == "1 分鐘後", "the one-minute minimum")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(60 * 60), from: now, locale: hant) == "1 小時 0 分鐘後")
    }

    /// The zh-Hans words are what they were, next to the zh-Hant ones: the
    /// split is by script, not by a language test that both pass.
    @Test("control: zh-Hans keeps 周一 and 分钟后 next to the zh-Hant words")
    func hansKeepsItsOwnWords() {
        #expect(TimeFormat.shortWeekdayNames(locale: zh)[.monday] == "周一")
        let now = TestClock.date(2026, 1, 5, 16, 13)
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(13 * 3600 + 47 * 60), from: now, locale: zh) == "13 小时 47 分钟后")
        #expect(TimeFormat.countdown(to: now.addingTimeInterval(47 * 60), from: now, locale: zh) == "47 分钟后")
    }

    @Test("hour cycle: an explicit setting beats the locale; system follows the locale")
    func hourCycleResolution() {
        #expect(HourCycle.resolve(.h12, locale: Locale(identifier: "en_GB")) == .h12)
        #expect(HourCycle.resolve(.h24, locale: en) == .h24)
        #expect(HourCycle.resolve(.system, locale: en) == .h12)
        #expect(HourCycle.resolve(.system, locale: Locale(identifier: "zh_CN")) == .h24)
    }

    // MARK: - Next whole hour (brief §6.2)

    @Test("default time is the next whole hour: 08:59 → 09:00, 09:00 → 10:00, 23:30 → 00:00")
    func nextWholeHour() {
        let cal = TestClock.calendar()
        func next(_ h: Int, _ mi: Int, _ s: Int = 0) -> (hour: Int, minute: Int) {
            let now = TestClock.date(2026, 1, 5, h, mi).addingTimeInterval(TimeInterval(s))
            return NewAlarmTime.nextWholeHour(after: now, calendar: cal)
        }
        #expect(next(8, 59) == (9, 0))
        #expect(next(9, 0) == (10, 0))
        #expect(next(23, 30) == (0, 0))
        #expect(next(9, 0, 0) == (10, 0), "exactly on the hour counts as passed")
        #expect(next(9, 0, 30) == (10, 0))
        #expect(next(8, 59, 59) == (9, 0))
    }

    @Test("next whole hour crosses a DST change at the right wall-clock hour")
    func nextWholeHourAcrossDst() {
        let london = TestClock.calendar("Europe/London")
        // 2026-03-29 00:30 London → the next whole hour is 01:00? No: 01:00 does not exist
        // (clocks jump 01:00 → 02:00), so the next whole hour that exists is 02:00.
        let now = TestClock.date(2026, 3, 29, 0, 30, zone: "Europe/London")
        #expect(NewAlarmTime.nextWholeHour(after: now, calendar: london) == (2, 0))
    }
}
