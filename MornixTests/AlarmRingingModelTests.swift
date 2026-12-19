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
                        _ repeat: AlarmRepeat = .weekdays, snooze: Bool = true) -> AlarmRecord {
        AlarmRecord(id: id, hour: hour, minute: minute, label: label, repeat: `repeat`, weekdays: [],
                    enabled: true, snooze: snooze)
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
                                   snoozeMinutes: 9, fallbackTitle: "Alarm") == nil)
    }

    @Test("a ringing alarm shows its time, label, repeat and snooze length")
    func showsRecord() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       snoozeMinutes: 9, fallbackTitle: "Alarm")
        #expect(model?.id == id)
        #expect(model?.hour == 7)
        #expect(model?.minute == 30)
        #expect(model?.label == "Wake up")
        #expect(model?.note == "Weekdays", "the repeat line, in the page's language")
        #expect(model?.canSnooze == true)
        #expect(model?.snoozeMinutes == 9)
    }

    @Test("the snooze length is the Settings value, not a constant")
    func snoozeLengthFromSettings() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       snoozeMinutes: 15, fallbackTitle: "Alarm")
        #expect(model?.snoozeMinutes == 15)
    }

    @Test("an alarm without snooze offers no snooze button")
    func noSnooze() {
        let id = UUID()
        let (store, runtime) = ringing([record(id, snooze: false)])
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       snoozeMinutes: 9, fallbackTitle: "Alarm")
        #expect(model?.canSnooze == false)
        #expect(model?.snoozeMinutes == 9, "the length is still passed; only the button is hidden")
    }

    @Test("the note follows the locale: the same alarm reads differently in Chinese")
    func noteIsLocalised() {
        let id = UUID()
        let (store, runtime) = ringing([record(id)])
        let en = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                    snoozeMinutes: 9, fallbackTitle: "Alarm")
        let zh = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "zh_CN"),
                                    snoozeMinutes: 9, fallbackTitle: "闹钟")
        #expect(en?.note == "Weekdays")
        #expect(zh?.note == "周一至周五", "repeat.weekdays in the string table, not a paraphrase")
        #expect(en?.note != zh?.note)
    }

    @Test("a ringing alarm whose local record is gone: no invented time, no snooze, the fallback title")
    func missingRecord() {
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)], local: [], now: now)
        let model = AlarmRinging.model(runtime: runtime, store: store, locale: Locale(identifier: "en_US"),
                                       snoozeMinutes: 9, fallbackTitle: "Alarm")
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
                                       snoozeMinutes: 9, fallbackTitle: "Alarm")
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
                                   snoozeMinutes: 9, fallbackTitle: "Alarm") == nil)
    }
}
