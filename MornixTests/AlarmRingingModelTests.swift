import Foundation
import Testing
@testable import Mornix

/// `AlarmRinging.model`: what the ringing page shows for the ringing alarm
/// (brief §3.4 `alerting` row, §4 ringing page).
@MainActor
@Suite("AlarmRinging.model")
struct AlarmRingingModelTests {
    private let cal = TestClock.calendar()
    /// Fixed "now": Monday 2026-01-05 15:00 New York.
    private let now = TestClock.date(2026, 1, 5, 15, 0)

    private func record(_ id: UUID, hour: Int = 7, minute: Int = 30, label: String = "Wake up",
                        _ repeat: AlarmRepeat = .weekdays, snooze: Bool = true,
                        snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes) -> AlarmRecord {
        AlarmRecord(id: id, hour: hour, minute: minute, label: label, repeat: `repeat`, weekdays: [],
                    enabled: true, snooze: snooze, snoozeMinutes: snoozeMinutes)
    }

    private func ringing(_ alarms: [AlarmRecord]) -> (store: AlarmStore, runtime: AlarmRuntimeState) {
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        alarms.forEach { store.upsert($0) }
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: alarms.map { FakeSystemAlarm.make(id: $0.id, state: .alerting) },
                          local: store.alarms, now: now)
        return (store, runtime)
    }

    @Test("nothing rings: no page")
    func silent() {
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let runtime = AlarmRuntimeState()
        #expect(AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                   fallbackTitle: "Alarm") == nil)
    }

    @Test("a ringing alarm shows its time, label, repeat and snooze length")
    func showsRecord() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       fallbackTitle: "Alarm")
        #expect(model?.id == id)
        #expect(model?.hour == 7)
        #expect(model?.minute == 30)
        #expect(model?.label == "Wake up")
        #expect(model?.note == "Weekdays", "the repeat line, in the page's language")
        #expect(model?.canSnooze == true)
        #expect(model?.snoozeMinutes == 9)
    }

    /// M9-C1: the length on the page is the alarm's own, read from its record
    /// — not the Settings value, which the model no longer takes. 15 is not
    /// the default (9), so a model that fell back to the default would fail.
    @Test("the snooze length is the alarm's own, not the Settings value")
    func snoozeLengthFromRecord() {
        let id = UUID()
        let alarm = record(id, snoozeMinutes: 15)
        let (store, runtime) = ringing([alarm])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       fallbackTitle: "Alarm")
        #expect(model?.snoozeMinutes == 15)
        #expect(model?.snoozeMinutes == alarm.snoozeMinutes)
    }

    @Test("an alarm without snooze offers no snooze button")
    func noSnooze() {
        let id = UUID()
        let (store, runtime) = ringing([record(id, snooze: false)])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       fallbackTitle: "Alarm")
        #expect(model?.canSnooze == false)
        #expect(model?.snoozeMinutes == 9, "the length is still passed; only the button is hidden")
    }

    @Test("the note follows the locale: the same alarm reads differently in Chinese")
    func noteIsLocalised() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let en = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                    fallbackTitle: "Alarm")
        let zh = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "zh_CN"),
                                    fallbackTitle: "闹钟")
        #expect(en?.note == "Weekdays")
        #expect(zh?.note == "周一至周五", "repeat.weekdays in the string table, not a paraphrase")
        #expect(en?.note != zh?.note)
    }

    /// M8-C1: the note in Traditional Chinese — 平日 is the ruled Hong Kong
    /// word for "weekdays" (Apple's own zh-HK Clock wording), and the locale
    /// is `.zhHant.locale` (`zh_HK`, underscore spelling): the round trip
    /// `MxLocalizedString` → `from(identifier:)` must land on zh-Hant, or
    /// this would read 周一至周五 (Simplified) or "Weekdays" (English).
    @Test("the note in Traditional Chinese is 平日, from the zh-Hant table")
    func noteIsTraditionalChinese() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let locale = MxAppLanguage.zhHant.locale
        #expect(locale.identifier == "zh_HK")
        let hant = AlarmRinging.model(runtime: runtime, store: store, locale: locale,
                                      fallbackTitle: "鬧鐘")
        #expect(hant?.note == "平日", "repeat.weekdays in zh-Hant, not a paraphrase")
        #expect(hant?.canSnooze == true)
        #expect(hant?.snoozeMinutes == 9)
        #expect(hant?.label == "Wake up", "the label is the user's own text, never localised")
        // Distinct from both the Simplified and the English reading.
        let hans = AlarmRinging.model(runtime: runtime, store: store, locale: MxAppLanguage.zhHans.locale,
                                      fallbackTitle: "闹钟")
        #expect(hans?.note == "周一至周五")
        #expect(hant?.note != hans?.note)
    }

    /// M8-C1: every repeat kind's note in Traditional Chinese, straight from
    /// the zh-Hant table — the words the ringing page and the alarm row show
    /// under the label.
    @Test("every repeat kind reads with its zh-Hant word")
    func everyRepeatInTraditionalChinese() {
        let locale = MxAppLanguage.zhHant.locale
        func note(_ repeat: AlarmRepeat, weekdays: Set<Weekday> = []) -> String {
            AlarmPresentation.repeatText(for: AlarmRecord(id: UUID(), hour: 7, minute: 30, label: "x", repeat: `repeat`,
                                                          weekdays: weekdays, enabled: true, snooze: true),
                                         now: now, calendar: cal, locale: locale)
        }
        #expect(note(.daily) == "每日")
        #expect(note(.weekdays) == "平日")
        #expect(note(.weekends) == "週末")
        #expect(note(.once) == "只一次")
        #expect(note(.custom) == "未設定重複", "a custom repeat with no weekday selected")
        // A custom repeat with weekdays: the short weekday names split by
        // script (週一, not 周一), Monday-first, joined with `、`.
        #expect(note(.custom, weekdays: [.monday, .wednesday, .saturday, .sunday]) == "週一、週三、週六、周日",
                "the locale is \(locale.identifier), the underscore spelling")
    }

    @Test("a ringing alarm whose local record is gone: no invented time, no snooze, the fallback title")
    func missingRecord() {
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)], local: [], now: now)
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       fallbackTitle: "Alarm")
        #expect(model?.id == id)
        #expect(model?.hour == nil, "the system's Alarm carries no time; none is invented")
        #expect(model?.minute == nil)
        #expect(model?.label == "Alarm")
        #expect(model?.note == "")
        #expect(model?.canSnooze == false, "whether this alarm may snooze is no longer known")
    }

    @Test("with two alarms ringing the page shows the first in the stable id order")
    func multipleRinging() {
        let a = UUID(), b = UUID()
        let (store, runtime) = ringing([record(a, label: "A"), record(b, label: "B")])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       fallbackTitle: "Alarm")
        let first = [a, b].sorted { $0.uuidString < $1.uuidString }[0]
        #expect(model?.id == first)
    }

    @Test("a snoozing alarm does not bring the page up")
    func snoozingIsNotRinging() {
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        store.upsert(record(id))
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .countdown, postAlert: 540)],
                          local: store.alarms, now: now)
        #expect(AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                   fallbackTitle: "Alarm") == nil)
    }
}
