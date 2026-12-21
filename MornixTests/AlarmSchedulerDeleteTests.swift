import AlarmKit
import Foundation
import Testing
@testable import Mornix

/// `AlarmScheduler.delete` and the switch-off half of `setEnabled` against a
/// system that does not hold the alarm (M9-A, Bug 1).
///
/// On a device the real `AlarmManager` throws on `cancel` / `stop` for an id
/// it does not hold. A one-shot alarm that has run is removed by the system
/// itself, so an unconditional `cancel` made deleting it impossible. The
/// system's absence is the success case here: nothing to cancel, the local
/// record goes.
///
/// The fake throws `IsolatedAlarmError.unknownAlarm` for an id it does not
/// hold — as the real system does — so the pre-fix scheduler fails these
/// tests instead of passing on a fake that silently succeeded.
@MainActor
@Suite("AlarmScheduler delete when the system does not hold the alarm")
struct AlarmSchedulerDeleteTests {
    private let cal = TestClock.calendar()

    private func makeStore(alarms: [AlarmRecord] = []) -> AlarmStore {
        let store = AlarmStore(fileURL: nil, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal)
        alarms.forEach { store.upsert($0) }
        return store
    }

    private func makeScheduler(_ store: AlarmStore, _ fake: FakeAlarmScheduler) -> AlarmScheduler {
        AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
    }

    private func daily(_ id: UUID, enabled: Bool = true) -> AlarmRecord {
        AlarmRecord(id: id, hour: 7, minute: 0, label: "daily", repeat: .daily, enabled: enabled)
    }

    /// Everything the fake was asked to do, with the `alarms` reads left out.
    private func systemCalls(_ fake: FakeAlarmScheduler) -> [String] {
        fake.methods.filter { $0 != "alarms" }
    }

    // MARK: - delete

    /// The Bug 1 case: the one-shot alarm has run, the system has dropped it,
    /// the local record is still there. `cancel` must not be called at all —
    /// the real system would throw — and the record must go.
    @Test("deleting an alarm the system does not hold succeeds without calling cancel")
    func deleteAbsentFromSystem() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        try await scheduler.delete(id: id)

        #expect(store.alarm(id: id) == nil, "the local record must be deleted")
        #expect(!fake.methods.contains("cancel"), "cancel must not be called for an id the system does not hold")
        #expect(!fake.methods.contains("stop"))
        #expect(systemCalls(fake).isEmpty, "no system call but the list read")
        #expect(scheduler.lastFailure == nil)
    }

    @Test("deleting an alarm the system holds scheduled goes cancel → local delete, once")
    func deleteScheduled() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        try await scheduler.delete(id: id)

        #expect(systemCalls(fake) == ["cancel"], "cancel exactly once")
        #expect(!fake.methods.contains("stop"), "a scheduled alarm is not stopped")
        #expect(store.alarm(id: id) == nil)
        #expect(fake.alarmsList.isEmpty, "and it is gone from the system too")
    }

    @Test("deleting a ringing alarm the system holds goes stop → cancel → local delete")
    func deleteAlerting() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .alerting)]
        let scheduler = makeScheduler(store, fake)

        try await scheduler.delete(id: id)

        #expect(systemCalls(fake) == ["stop", "cancel"], "stop first, then cancel, in that order (AGENT-GUIDE V5-7)")
        #expect(store.alarm(id: id) == nil)
        #expect(fake.alarmsList.isEmpty)
    }

    @Test("a cancel that throws keeps the local record and throws failed (unchanged behaviour)")
    func cancelFailureKeepsRecord() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        fake.fail("cancel", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.delete(id: id)
        }
        #expect(store.alarm(id: id) != nil, "the record must stay when the system still holds the alarm")
        #expect(scheduler.lastFailure == .failed)
    }

    // MARK: - setEnabled(false)

    @Test("switching off an alarm the system does not hold succeeds without calling cancel")
    func disableAbsentFromSystem() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        try await scheduler.setEnabled(false, id: id)

        #expect(store.alarm(id: id)?.enabled == false)
        #expect(!fake.methods.contains("cancel"), "cancel must not be called for an id the system does not hold")
        #expect(systemCalls(fake).isEmpty)
    }

    @Test("switching off an alarm the system holds calls cancel")
    func disableScheduled() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        try await scheduler.setEnabled(false, id: id)

        #expect(store.alarm(id: id)?.enabled == false)
        #expect(systemCalls(fake) == ["cancel"])
    }

    // MARK: - The list that cannot be read

    /// `alarms()` failing (`nil`) is not evidence that the system does not
    /// have the alarm, so the cancel is still tried: the conservative reading.
    @Test("an unreadable system list still cancels, and a throwing cancel still keeps the record")
    func unreadableListStaysConservative() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let base = FakeAlarmScheduler()
        let fake = UnreadableListScheduler(base: base)
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.delete(id: id)
        }
        #expect(base.methods.contains("cancel"), "with the list unreadable, cancel must still be attempted")
        #expect(store.alarm(id: id) != nil, "the record stays: the system may still hold the alarm")
    }
}

/// Forwards to the base fake but fails every `alarms()` read — the scheduler
/// sees `nil`, as it does when the real `alarms()` throws.
@MainActor
private final class UnreadableListScheduler: AlarmScheduling {
    let base: FakeAlarmScheduler

    init(base: FakeAlarmScheduler) { self.base = base }

    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws {
        try await base.schedule(id: id, configuration: configuration)
    }
    func cancel(id: UUID) throws { try base.cancel(id: id) }
    func stop(id: UUID) throws { try base.stop(id: id) }
    func pause(id: UUID) throws { try base.pause(id: id) }
    func resume(id: UUID) throws { try base.resume(id: id) }
    func countdown(id: UUID) throws { try base.countdown(id: id) }
    func alarms() throws -> [Alarm] { throw FakeSystemError.generic }
    var alarmUpdates: AsyncStream<[Alarm]> { base.alarmUpdates }
    var authorizationState: AlarmManager.AuthorizationState { base.authorizationState }
    func requestAuthorization() async throws -> AlarmManager.AuthorizationState { try await base.requestAuthorization() }
    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> { base.authorizationUpdates }
}
