import Foundation
import Testing
@testable import Mornix

/// `AlarmPresentation.repeatText`, `statusPill`, `metaText`, `relativeDate`
/// against brief §3.4–§3.6 and §6.1.
@Suite("AlarmPresentation")
struct AlarmPresentationTests {
    private let cal = TestClock.calendar()
    private let zh = TestClock.zh
    private let en = TestClock.en

    private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        TestClock.date(y, mo, d, h, mi)
    }

    private func repeatText(_ alarm: AlarmRecord, now: Date, locale: Locale) -> String {
        AlarmPresentation.repeatText(for: alarm, now: now, calendar: cal, locale: locale)
    }

    private func pill(_ alarm: AlarmRecord, now: Date) -> StatusPill? {
        AlarmPresentation.statusPill(for: alarm, now: now, calendar: cal)
    }

    private func meta(_ alarm: AlarmRecord, now: Date, locale: Locale) -> String {
        AlarmPresentation.metaText(for: alarm, now: now, calendar: cal, locale: locale)
    }

    // MARK: - repeatText: one-time

    @Test("expired one-time alarm reads 'Once · Expired'")
    func expiredOneTime() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once · Expired")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "仅一次 · 已过期")
    }

    @Test("a one-time alarm that rang keeps its date: 'Once · Today'")
    func rangOneTimeKeepsDate() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5), enabled: false,
                            rangAt: at(2026, 1, 5, 7))
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once · Today")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "仅一次 · 今天")
    }

    @Test("switched-off one-time alarm that is NOT expired reads a bare 'Once'")
    func disabledNotExpiredReadsOnce() {
        let a = AlarmRecord(hour: 18, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5), enabled: false)
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "仅一次")
    }

    @Test("switched-off AND expired one-time alarm still reads 'Once · Expired', never a bare 'Once'")
    func disabledAndExpiredReadsExpired() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5), enabled: false)
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once · Expired")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "仅一次 · 已过期")
    }

    @Test("a one-time alarm without a target date reads a bare 'Once'")
    func noTargetDateReadsOnce() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once)
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "仅一次")
    }

    @Test("a one-time alarm at 07:00 is already expired at 10:00 the same day (moment, not date)")
    func expiredIsAboutTheMomentNotTheDate() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once · Expired")
        #expect(repeatText(a, now: at(2026, 1, 5, 6), locale: en) == "Once · Today")
    }

    @Test("an enabled one-time alarm reads 'Once · Today' / 'Once · Tomorrow' / weekday name")
    func enabledOneTimeRelativeDate() {
        let a = AlarmRecord(hour: 18, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "Once · Today")

        let tomorrow = AlarmRecord(hour: 6, minute: 0, label: "x", repeat: .once,
                                   targetDate: CalendarDate(year: 2026, month: 1, day: 6))
        #expect(repeatText(tomorrow, now: at(2026, 1, 5, 10), locale: en) == "Once · Tomorrow")
        #expect(repeatText(tomorrow, now: at(2026, 1, 5, 10), locale: zh) == "仅一次 · 明天")

        // 2026-01-05 is a Monday; Thursday the 8th is farther than tomorrow → short weekday name.
        let far = AlarmRecord(hour: 6, minute: 0, label: "x", repeat: .once,
                              targetDate: CalendarDate(year: 2026, month: 1, day: 8))
        #expect(repeatText(far, now: at(2026, 1, 5, 10), locale: en) == "Once · Thu")
        #expect(repeatText(far, now: at(2026, 1, 5, 10), locale: zh) == "仅一次 · 周四")
    }

    // MARK: - repeatText: repeating

    @Test("the four repeat presets read their designed words")
    func repeatPresets() {
        let now = at(2026, 1, 5, 10)
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily), now: now, locale: en) == "Every day")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekdays), now: now, locale: en) == "Weekdays")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekends), now: now, locale: en) == "Weekends")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily), now: now, locale: zh) == "每天")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekdays), now: now, locale: zh) == "周一至周五")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekends), now: now, locale: zh) == "周六、周日")
    }

    @Test("custom repeat with no weekday reads 'No repeat selected'")
    func customNoWeekday() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom, weekdays: [])
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: en) == "No repeat selected")
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: zh) == "未设置重复")
    }

    @Test("custom repeat lists the picked weekdays with '、' in zh and ', ' in en, in each locale's order")
    func customWeekdaySeparatorAndOrder() {
        // Monday, Wednesday, Saturday, Sunday.
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom,
                            weekdays: [.monday, .wednesday, .saturday, .sunday])
        let now = at(2026, 1, 5, 10)
        // zh: Monday-first; en: Sunday-first.
        #expect(repeatText(a, now: now, locale: zh) == "周一、周三、周六、周日")
        #expect(repeatText(a, now: now, locale: en) == "Sun, Mon, Wed, Sat")
    }

    // MARK: - zh-Hant (M8-C1)
    //
    // With the Hong Kong `Locale` — the underscore spelling, which is what
    // `.zhHant.locale` hands back, so each call runs through the hyphen /
    // underscore round trip of `MxAppLanguage.from(identifier:)`.

    private let hant = Locale(identifier: "zh_HK")

    @Test("zh-Hant repeat presets: 每日 / 平日 / 週末 / 只一次 / 未設定重複")
    func hantRepeatPresets() {
        let now = at(2026, 1, 5, 10)
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily), now: now, locale: hant) == "每日")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekdays), now: now, locale: hant) == "平日")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .weekends), now: now, locale: hant) == "週末")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom, weekdays: []), now: now, locale: hant) == "未設定重複")
        #expect(repeatText(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once), now: now, locale: hant) == "只一次")
    }

    /// One call, three things pinned: the weekday names split by script
    /// (週一, not 周一), the Monday-first order, and the `、` separator.
    @Test("zh-Hant custom repeat reads 週一、週三、週六、周日")
    func hantCustomWeekdays() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom,
                            weekdays: [.monday, .wednesday, .saturday, .sunday])
        #expect(repeatText(a, now: at(2026, 1, 5, 10), locale: hant) == "週一、週三、週六、周日")
    }

    @Test("zh-Hant display order is Monday-first, the same as zh-Hans")
    func hantDisplayOrder() {
        let order = Weekday.displayOrder(locale: hant)
        #expect(order == [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
        #expect(order == Weekday.displayOrder(locale: zh))
        #expect(Weekday.displayOrder(locale: en).first == .sunday, "control: English still starts on Sunday")
    }

    @Test("zh-Hant relative date for a farther one-time alarm reads 週四")
    func hantRelativeWeekday() {
        // 2026-01-05 is a Monday; Thursday the 8th is farther than tomorrow.
        let far = AlarmRecord(hour: 6, minute: 0, label: "x", repeat: .once,
                              targetDate: CalendarDate(year: 2026, month: 1, day: 8))
        #expect(repeatText(far, now: at(2026, 1, 5, 10), locale: hant) == "只一次 · 週四")
    }

    // MARK: - status pill

    @Test("status pill: expired / rang / no-repeat / none")
    func statusPills() {
        let now = at(2026, 1, 5, 10)
        let expired = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                                  targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        #expect(pill(expired, now: now) == .expired)

        let rang = AlarmRecord(hour: 18, minute: 0, label: "x", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               rangAt: at(2026, 1, 5, 9))
        #expect(pill(rang, now: now) == .rang)

        let noRepeat = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom, weekdays: [])
        #expect(pill(noRepeat, now: now) == .noRepeat)

        let plain = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        #expect(pill(plain, now: now) == nil)

        // A one-time alarm with no target date never gets a pill.
        #expect(pill(AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once), now: now) == nil)
    }

    @Test("a one-time alarm that rang shows 'Rang', not 'Expired', even after its time has passed")
    func rangBeatsExpired() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                            enabled: false, rangAt: at(2026, 1, 5, 7))
        #expect(pill(a, now: at(2026, 1, 5, 10)) == .rang)
    }

    // MARK: - metaText

    @Test("metaText repeats 'Expired' nowhere when the pill already carries it")
    func metaTextDoesNotRepeatExpired() {
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                            targetDate: CalendarDate(year: 2026, month: 1, day: 5))
        let now = at(2026, 1, 5, 10)
        #expect(meta(a, now: now, locale: en) == "Once · Default")
        #expect(meta(a, now: now, locale: zh) == "仅一次 · 默认")
    }

    @Test("metaText is repeat description + sound name")
    func metaTextComposition() {
        let now = at(2026, 1, 5, 10)
        let daily = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        #expect(meta(daily, now: now, locale: en) == "Every day · Default")
        #expect(meta(daily, now: now, locale: zh) == "每天 · 默认")

        let rang = AlarmRecord(hour: 18, minute: 0, label: "x", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               rangAt: at(2026, 1, 5, 9))
        // "Rang" is not terminal: the sentence keeps its date.
        #expect(meta(rang, now: now, locale: en) == "Once · Today · Default")
    }

    // MARK: - relativeDate uses the calendar, not seconds

    @Test("relativeDate treats the day after a 23-hour DST day as 'Tomorrow'")
    func relativeDateAcrossDst() {
        let london = TestClock.calendar("Europe/London")
        // 2026-03-29 is 23 hours long in London. 01:00 on the 29th → 01:00 on the 30th is only 23h.
        let now = TestClock.date(2026, 3, 29, 1, 0, zone: "Europe/London")
        let next = TestClock.date(2026, 3, 30, 1, 0, zone: "Europe/London")
        #expect(next.timeIntervalSince(now) == 23 * 3600, "precondition: a 23-hour day")
        #expect(AlarmPresentation.relativeDate(next, now: now, calendar: london, locale: en) == "Tomorrow")
    }
}
