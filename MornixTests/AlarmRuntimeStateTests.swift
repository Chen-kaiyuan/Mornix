import AlarmKit
import Foundation
import Testing
@testable import Mornix

/// `AlarmRuntimeState`: folding `alarmUpdates` snapshots into live state and
/// local write-back decisions (brief §6.1 item 8).
@MainActor
@Suite("AlarmRuntimeState")
struct AlarmRuntimeStateTests {
    private let cal = TestClock.calendar()
    /// Fixed "now": Monday 2026-01-05 15:00 New York.
    private let now = TestClock.date(2026, 1, 5, 15, 0)

    private func record(_ id: UUID, _ repeat: AlarmRepeat, enabled: Bool = true,
                        weekdays: Set<Weekday> = []) -> AlarmRecord {
        AlarmRecord(id: id, hour: 7, minute: 0, label: "x", repeat: `repeat`, weekdays: weekdays, enabled: enabled)
    }

    // MARK: - Live state

    @Test("a ringing alarm shows as alerting")
    func alerting() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)], local: [], now: now)
        #expect(runtime.state(of: id) == .alerting)
        #expect(runtime.isAlerting)
        #expect(runtime.alertingIDs == [id])
        #expect(plan.records.isEmpty, "no local record, nothing to write")
        #expect(plan.liveUnknownIDs == [id], "but the ringing page still needs the id")
    }

    @Test("an alarm that left the snapshot is no longer live")
    func clearsWhenGone() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)], local: [], now: now)
        #expect(runtime.isAlerting)
        _ = runtime.apply(system: [], local: [], now: now)
        #expect(!runtime.isAlerting)
        #expect(runtime.state(of: id) == nil)
    }

    @Test("alertingIDs is sorted by id so the ringing page does not jump between alarms")
    func alertingOrderIsStable() {
        let runtime = AlarmRuntimeState()
        let ids = (0..<3).map { _ in UUID() }
        _ = runtime.apply(system: ids.map { FakeSystemAlarm.make(id: $0, state: .alerting) }, local: [], now: now)
        #expect(runtime.alertingIDs == ids.sorted { $0.uuidString < $1.uuidString })
    }

    // MARK: - One-time alarm that rang (brief §6.1 item 8)

    @Test("a one-time alarm that rings gets rangAt and is switched off")
    func onceRang() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)],
                                 local: [record(id, .once)], now: now)
        #expect(plan.records.count == 1)
        #expect(plan.records.first?.rangAt == now)
        #expect(plan.records.first?.enabled == false)
    }

    @Test("a repeating alarm that rings is left as it is")
    func repeatingRang() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)],
                                 local: [record(id, .daily)], now: now)
        #expect(plan.records.isEmpty, "a daily alarm must stay on after ringing")
    }

    @Test("a one-time alarm is not stamped twice")
    func onceRangNotTwice() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)],
                                 local: [record(id, .once)], now: now)
        let rang = plan.records[0]
        // The alarm snoozes and the snapshot is re-emitted: already switched
        // off and stamped, so there is nothing more to write.
        let again = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .countdown, postAlert: 540)],
                                  local: [rang], now: now.addingTimeInterval(1))
        #expect(again.records.isEmpty)
        #expect(rang.rangAt == now, "rangAt keeps the time of the first alerting pass")
    }

    @Test("a record the list shows as on but the system does not hold is not deleted")
    func missingFromSystemIsKept() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [], local: [record(id, .daily)], now: now)
        #expect(plan.records.isEmpty)
        #expect(plan.cancelIDs.isEmpty)
        #expect(plan.liveUnknownIDs.isEmpty)
    }

    // MARK: - Snooze / pause

    @Test("a snoozing alarm carries the fire date")
    func snoozing() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .countdown, postAlert: 540)],
                          local: [record(id, .daily)], now: now)
        #expect(runtime.state(of: id) == .snoozing(fireDate: now.addingTimeInterval(540)))
        #expect(!runtime.isAlerting)
    }

    @Test("the snooze fire date is fixed the first time the countdown is seen")
    func snoozeFireDateIsFixed() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .countdown, postAlert: 540)],
                          local: [], now: now)
        // 120 s later the system still reports the full configured duration
        // (it carries no start time), so re-deriving would push the fire date out.
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .countdown, postAlert: 540)],
                          local: [], now: now.addingTimeInterval(120))
        #expect(runtime.state(of: id) == .snoozing(fireDate: now.addingTimeInterval(540)),
                "must not slide later by the 120 s that passed")
    }

    @Test("a paused alarm shows as paused")
    func paused() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .paused)], local: [], now: now)
        #expect(runtime.state(of: id) == .paused)
        #expect(!runtime.isAlerting)
        #expect(plan.liveUnknownIDs == [id])
    }

    // MARK: - Self-healing (brief §3.4)

    @Test("a system alarm the list has switched off is cancelled again")
    func selfHeal() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .scheduled)],
                                 local: [record(id, .daily, enabled: false)], now: now)
        #expect(plan.cancelIDs == [id])
    }

    @Test("a system alarm the list does not have at all is cancelled")
    func selfHealUnknown() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .scheduled)], local: [], now: now)
        #expect(plan.cancelIDs == [id])
    }

    @Test("a system alarm the list has switched on is left alone")
    func consistentLeavesAlone() {
        let id = UUID()
        let runtime = AlarmRuntimeState()
        let plan = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .scheduled)],
                                 local: [record(id, .daily)], now: now)
        #expect(plan.cancelIDs.isEmpty)
    }

    // MARK: - Listener

    @Test("the listener writes back the record and cancels the orphan")
    func listenerAppliesPlan() {
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let fake = FakeAlarmScheduler()
        let id = UUID()
        let orphanID = UUID()
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
        let runtime = AlarmRuntimeState()
        store.upsert(record(id, .once))
        fake.alarmsList = [
            FakeSystemAlarm.make(id: id, state: .alerting),
            FakeSystemAlarm.make(id: orphanID, state: .scheduled),
        ]
        let listener = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)

        listener.handle(fake.alarmsList)

        let written = store.alarm(id: id)
        #expect(written?.rangAt == now)
        #expect(written?.enabled == false)
        #expect(runtime.isAlerting)
        #expect(fake.calls.contains(.init(method: "cancel", id: orphanID)), "the orphan is cancelled through the scheduler")
    }

    @Test("the listener stamps rangAt with the store's clock, not the wall clock")
    func listenerUsesStoreClock() {
        // The store's clock is pinned to 2026; the wall clock is not.
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let fake = FakeAlarmScheduler()
        let id = UUID()
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
        let runtime = AlarmRuntimeState()
        store.upsert(record(id, .once))
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .alerting)]
        let listener = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)

        listener.handle(fake.alarmsList)

        #expect(store.alarm(id: id)?.rangAt == now)
    }

    // MARK: - Waiting to be scheduled again (brief §3.4, last row)

    @Test("an alarm the re-schedule was refused for is marked, and its record is kept")
    func unscheduledAfterRefresh() async {
        let a = UUID(), b = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let fake = FakeAlarmScheduler()
        fake.fail("schedule", id: a)
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
        let runtime = AlarmRuntimeState()
        store.upsert(record(a, .daily))
        store.upsert(record(b, .daily))
        let listener = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)

        await listener.refresh()

        #expect(runtime.isUnscheduled(a), "a could not be re-scheduled")
        #expect(!runtime.isUnscheduled(b), "b was re-scheduled")
        #expect(store.alarm(id: a) != nil, "the record is never deleted")
        #expect(store.alarm(id: a)?.enabled == true, "and stays switched on")
    }

    @Test("a stream snapshot alone never marks an alarm as waiting")
    func snapshotDoesNotMark() {
        // The scheduler writes locally first; the snapshot that arrives before
        // the system call completes shows the alarm as missing. It must not
        // be read as "the system dropped it".
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let scheduler = AlarmScheduler(store: store, system: FakeAlarmScheduler(), strings: { .english }, snoozeMinutes: { 9 })
        let runtime = AlarmRuntimeState()
        store.upsert(record(id, .daily))
        let listener = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)

        listener.handle([])

        #expect(!runtime.isUnscheduled(id))
    }

    @Test("the mark clears once a full read finds the alarm scheduled again")
    func unscheduledClears() async {
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { self.now }, calendar: cal)
        let fake = FakeAlarmScheduler()
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
        let runtime = AlarmRuntimeState()
        store.upsert(record(id, .daily))
        let listener = AlarmUpdateListener(store: store, scheduler: scheduler, runtime: runtime)
        runtime.noteUnscheduled([id])

        await listener.refresh()

        #expect(!runtime.isUnscheduled(id), "the alarm was re-scheduled, so it is no longer waiting")
    }
}
