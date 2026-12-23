import ActivityKit
import AlarmKit
import Foundation
import Testing
@testable import Mornix

/// `AlarmScheduler`: the write-ahead logic of brief §3.5, driven through a
/// fake so that `AlarmManager.shared` is never touched.
@MainActor
@Suite("AlarmScheduler")
struct AlarmSchedulerTests {
    private let cal = TestClock.calendar()
    /// Fixed "now": Monday 2026-01-05 15:00 New York.
    private let now = TestClock.date(2026, 1, 5, 15, 0)

    private func makeStore(alarms: [AlarmRecord] = []) -> AlarmStore {
        let store = AlarmStore(fileURL: nil, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal)
        alarms.forEach { store.upsert($0) }
        return store
    }

    private func makeScheduler(_ store: AlarmStore, _ fake: FakeAlarmScheduler) -> AlarmScheduler {
        AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 })
    }

    private func draft(hour: Int = 7, _ minute: Int = 0, repeat: AlarmRepeat = .daily,
                       weekdays: Set<Weekday> = [], targetDate: CalendarDate? = nil) -> AlarmDraft {
        AlarmDraft(hour: hour, minute: minute, label: "晨会", repeat: `repeat`, weekdays: weekdays,
                   snooze: true, sound: .system, targetDate: targetDate)
    }

    private func daily(_ id: UUID, enabled: Bool = true) -> AlarmRecord {
        AlarmRecord(id: id, hour: 7, minute: 0, label: "daily", repeat: .daily, enabled: enabled)
    }

    // MARK: - Create (brief §6.1 item 4)

    @Test("saving a new alarm writes the local store, then schedules it")
    func saveSchedules() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        let id = UUID()

        let saved = try await scheduler.save(draft(), id: id)

        #expect(saved?.id == id)
        #expect(store.alarms.count == 1)
        #expect(fake.methods == ["alarms", "schedule"])
        #expect(fake.scheduled[id] != nil)
    }

    @Test("a schedule failure rolls the new alarm back out of the local list")
    func saveFailureRollsBack() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let id = UUID()
        fake.fail("schedule", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.save(draft(), id: id)
        }
        #expect(store.alarms.isEmpty, "a new alarm that could not be scheduled must not stay in the list")
        #expect(scheduler.lastFailure == .failed)
    }

    @Test("a schedule failure on an edited alarm restores the previous record")
    func editFailureRestoresPrevious() async throws {
        let id = UUID()
        let original = daily(id)
        let store = makeStore(alarms: [original])
        let fake = FakeAlarmScheduler()
        fake.fail("schedule", id: id)
        let scheduler = makeScheduler(store, fake)

        var edited = draft(hour: 8)
        edited.label = "renamed"
        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.save(edited, id: id)
        }
        #expect(store.alarm(id: id) == original, "the record must be exactly what it was before the edit")
    }

    // MARK: - M10-A: editing an alarm the system still holds

    /// The user's report, as the device saw it (2026-12-24, probe in the
    /// M10-A report): an alarm saved at 01:04:07, saved again at 01:04:13 —
    /// and the second `schedule` refused with `com.apple.AlarmKit.Alarm
    /// Code=0`, as was every tap on Save after it. The editor stayed open.
    /// `cancel`, then `schedule`, went through.
    ///
    /// The fake refuses a re-schedule of a held id as the real system does
    /// (`refusesToRescheduleHeldAlarm`), so this is red without the cancel.
    @Test("M10-A: editing an alarm the system still holds cancels it first, then schedules")
    func editingAHeldAlarmCancelsBeforeScheduling() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        // The system holds it: the first save put it there.
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        var edited = draft(hour: 8)
        edited.label = "renamed"
        let saved = try await scheduler.save(edited, id: id)

        #expect(saved?.label == "renamed", "the edit is saved")
        #expect(fake.methods == ["alarms", "cancel", "schedule"], "read the list, cancel, schedule — nothing else")
        #expect(fake.scheduled[id] != nil, "the system was given the edited alarm")
        #expect(fake.alarmsList.map(\.id) == [id], "the system holds it once, under the same id")
        #expect(scheduler.lastFailure == nil)
    }

    /// A new alarm is not in the system's list: no cancel is attempted — the
    /// real manager throws on `cancel` for an id it does not hold.
    @Test("M10-A: a new alarm is scheduled without a cancel")
    func newAlarmIsScheduledWithoutCancel() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        try await scheduler.save(draft(), id: UUID())

        #expect(fake.methods == ["alarms", "schedule"])
    }

    /// A one-shot that has run is dropped by the system itself, so an edit of
    /// it finds no such id: scheduled alone, as a new alarm is.
    @Test("M10-A: an alarm the system no longer holds is scheduled without a cancel")
    func alarmTheSystemDroppedIsScheduledWithoutCancel() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        try await scheduler.save(draft(hour: 8), id: id)

        #expect(fake.methods == ["alarms", "schedule"])
    }

    /// The id is held and the cancel is refused: the schedule is not tried on
    /// top of it, the error is reported, and the local edit is rolled back —
    /// a list that says one thing while the system holds another is what the
    /// write-ahead order exists to prevent.
    @Test("M10-A: a refused cancel on a held alarm fails the edit and rolls it back")
    func refusedCancelFailsTheEdit() async throws {
        let id = UUID()
        let original = daily(id)
        let store = makeStore(alarms: [original])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        fake.fail("cancel", id: id)
        let scheduler = makeScheduler(store, fake)

        var edited = draft(hour: 8)
        edited.label = "renamed"
        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.save(edited, id: id)
        }
        #expect(fake.methods == ["alarms", "cancel"], "no schedule after a refused cancel")
        #expect(store.alarm(id: id) == original, "the edit is rolled back")
        #expect(scheduler.lastFailure == .failed)
    }

    /// The list cannot be read: the cancel is tried anyway and its failure
    /// ignored — it may be the "unknown id" refusal — and the schedule's own
    /// outcome is what the caller gets.
    @Test("M10-A: an unreadable list — the cancel is tried, its failure ignored, the schedule decides")
    func unreadableListTriesTheCancelAndLetsTheScheduleDecide() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.fail("alarms")
        let scheduler = makeScheduler(store, fake)

        let saved = try await scheduler.save(draft(hour: 8), id: id)

        #expect(saved != nil, "the cancel's refusal (unknown id) did not fail the save")
        #expect(fake.methods == ["alarms", "cancel", "schedule"])
    }

    @Test("maximumLimitReached keeps the record, switches it off, and reports limitReached")
    func limitReachedKeepsRecord() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let id = UUID()
        fake.fail("schedule", id: id, with: .limitReached)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.limitReached) {
            try await scheduler.save(draft(), id: id)
        }
        let kept = store.alarm(id: id)
        #expect(kept != nil, "the user's alarm must not be deleted")
        #expect(kept?.enabled == false, "but it must be switched off")
        #expect(scheduler.lastFailure == .limitReached)
    }

    @Test("a switched-off alarm is saved without touching the system")
    func savingDisabledAlarmDoesNotSchedule() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id, enabled: false)])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        let saved = try await scheduler.save(draft(hour: 6), id: id)
        #expect(saved?.enabled == false)
        #expect(fake.calls.isEmpty)
    }

    /// M10-A, the failure as the device probe saw it (2026-12-23): a one-time
    /// alarm that rang — switched off by the ring, `rangAt` set — edited and
    /// saved for tomorrow through `scheduler.save`. It returned without an
    /// error (so the editor said "saved" and closed) and never reached the
    /// system: `store.save` kept `enabled == false`, and the `guard` on it
    /// returned early. The alarm did not ring the next day.
    ///
    /// The record before the edit is the one `AlarmRuntimeState.apply` writes
    /// when a one-time alarm rings: `enabled = false`, `rangAt = now`.
    @Test("M10-A: a one-time alarm that rang, saved for tomorrow, is scheduled with the system again")
    func rangAlarmSavedForTomorrowIsScheduled() async throws {
        let id = UUID()
        let rang = AlarmRecord(id: id, hour: 13, minute: 50, label: "", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               enabled: false, rangAt: now)
        let store = makeStore(alarms: [rang])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        // What `commit(targetDate:)` builds after "Set for tomorrow?".
        let saved = try await scheduler.save(draft(hour: 13, 50, repeat: .once,
                                                   targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        #expect(saved?.enabled == true, "the switch came back with the fresh schedule")
        #expect(saved?.rangAt == nil)
        #expect(fake.methods == ["alarms", "schedule"], "it must reach the system — before M10-A this was []")
        #expect(fake.scheduled[id] != nil)
        #expect(scheduler.lastFailure == nil)
    }

    /// The other half, untouched: a one-time alarm the *user* switched off
    /// (`rangAt == nil`) is still saved without a system call.
    @Test("M10-A: a one-time alarm the user switched off is still saved without touching the system")
    func userSwitchedOffOneTimeAlarmIsNotScheduled() async throws {
        let id = UUID()
        let off = AlarmRecord(id: id, hour: 7, minute: 0, label: "", repeat: .once,
                              targetDate: CalendarDate(year: 2026, month: 1, day: 6), enabled: false)
        let store = makeStore(alarms: [off])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        let saved = try await scheduler.save(draft(hour: 7, repeat: .once,
                                                   targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        #expect(saved?.enabled == false)
        #expect(fake.calls.isEmpty)
    }

    /// And if the system refuses the re-schedule, the alarm is put back
    /// exactly as it was — rang and off — and the failure is reported, not
    /// swallowed into a "saved".
    @Test("M10-A: a refused re-schedule of a rang alarm restores the rang record and throws")
    func rangAlarmRescheduleFailureRestoresTheRangRecord() async throws {
        let id = UUID()
        let rang = AlarmRecord(id: id, hour: 7, minute: 0, label: "", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               enabled: false, rangAt: now)
        let store = makeStore(alarms: [rang])
        let fake = FakeAlarmScheduler()
        fake.fail("schedule", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.save(draft(hour: 7, repeat: .once,
                                           targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        }
        #expect(store.alarm(id: id) == rang, "the record must be exactly what it was: rang and off")
        #expect(scheduler.lastFailure == .failed)
    }

    /// The user's ruling of 2026-12-24: a rang one-time alarm turned into a
    /// repeating one comes back on as well — and so reaches the system.
    @Test("M10-A: a one-time alarm that rang, saved as a repeating one, is scheduled with the system")
    func rangAlarmSavedAsRepeatingIsScheduled() async throws {
        let id = UUID()
        let rang = AlarmRecord(id: id, hour: 13, minute: 50, label: "", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               enabled: false, rangAt: now)
        let store = makeStore(alarms: [rang])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        let saved = try await scheduler.save(draft(hour: 13, 50, repeat: .daily), id: id)
        #expect(saved?.enabled == true, "the switch came back on")
        #expect(saved?.repeat == .daily && saved?.targetDate == nil)
        #expect(fake.methods == ["alarms", "schedule"], "it must reach the system")
        #expect(fake.scheduled[id] != nil)
    }

    /// And an alarm that expired without ringing, saved again for tomorrow
    /// through the scheduler, is switched on and scheduled too.
    @Test("M10-A: a one-time alarm that expired without ringing, saved for tomorrow, is scheduled with the system")
    func expiredAlarmSavedForTomorrowIsScheduled() async throws {
        let id = UUID()
        let expired = AlarmRecord(id: id, hour: 7, minute: 0, label: "", repeat: .once,
                                  targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                                  enabled: false, rangAt: nil)
        let store = makeStore(alarms: [expired])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        let saved = try await scheduler.save(draft(hour: 7, repeat: .once,
                                                  targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        #expect(saved?.enabled == true, "expired + off: the switch could not be turned on by hand")
        #expect(fake.methods == ["alarms", "schedule"], "it must reach the system")
        #expect(fake.scheduled[id] != nil)
    }

    @Test("the failure kinds carry their own toast keys")
    func failureKeys() {
        #expect(AlarmScheduler.Failure.failed.messageKey == "toast.scheduleFailed")
        #expect(AlarmScheduler.Failure.limitReached.messageKey == "toast.limitReached")
        #expect(AlarmScheduler.Failure.permissionDenied.messageKey == "toast.permissionDenied")
    }

    // MARK: - Permission gate (brief §5)

    /// A scheduler whose permission answers are scripted by the test.
    private func gatedScheduler(_ store: AlarmStore, _ fake: FakeAlarmScheduler,
                                status: @escaping () -> AlarmAuthorization.Status,
                                request: @escaping () async -> AlarmAuthorization.Status) -> AlarmScheduler {
        AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 },
                       authorization: status, requestAuthorization: request)
    }

    @Test("the first enabled alarm asks for the permission, then schedules")
    func firstSaveRequestsPermission() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        var status = AlarmAuthorization.Status.notDetermined
        var requests = 0
        let scheduler = gatedScheduler(store, fake, status: { status }, request: {
            requests += 1
            status = .authorized
            return .authorized
        })

        _ = try await scheduler.save(draft())

        #expect(requests == 1, "saving an enabled alarm is when the prompt belongs")
        #expect(fake.methods == ["alarms", "schedule"])
        #expect(store.alarms.first?.enabled == true)
    }

    @Test("the refused path: a refused permission rolls the alarm back and names the permission in the toast")
    func refusedPermissionRollsBack() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = gatedScheduler(store, fake, status: { .notDetermined }, request: { .denied })

        await #expect(throws: AlarmScheduler.Failure.permissionDenied) {
            _ = try await scheduler.save(draft())
        }
        #expect(store.alarms.isEmpty, "nothing could be scheduled, so the alarm must not claim to be on")
        #expect(fake.calls.isEmpty, "the system is not asked to schedule without its permission")
        #expect(scheduler.lastFailure == .permissionDenied)
        #expect(scheduler.lastFailure?.messageKey == "toast.permissionDenied")
    }

    @Test("an already refused permission is not asked for again")
    func deniedDoesNotRequest() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        var requests = 0
        let scheduler = gatedScheduler(store, fake, status: { .denied }, request: {
            requests += 1
            return .denied
        })

        await #expect(throws: AlarmScheduler.Failure.permissionDenied) {
            _ = try await scheduler.save(draft())
        }
        #expect(requests == 0, "the system will not prompt again")
        #expect(fake.calls.isEmpty)
    }

    @Test("a switched-on switch with the permission refused goes back to off")
    func refusedPermissionOnSwitch() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id, enabled: false)])
        let fake = FakeAlarmScheduler()
        let scheduler = gatedScheduler(store, fake, status: { .denied }, request: { .denied })

        await #expect(throws: AlarmScheduler.Failure.permissionDenied) {
            try await scheduler.setEnabled(true, id: id)
        }
        #expect(store.alarm(id: id)?.enabled == false)
        #expect(fake.calls.isEmpty)
    }

    @Test("the permission is not asked for when the alarm is saved switched off")
    func disabledSaveDoesNotRequest() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id, enabled: false)])
        let fake = FakeAlarmScheduler()
        var requests = 0
        let scheduler = gatedScheduler(store, fake, status: { .notDetermined }, request: {
            requests += 1
            return .authorized
        })

        _ = try await scheduler.save(draft(hour: 6), id: id)

        #expect(requests == 0)
    }

    // MARK: - Switch (brief §6.1 item 5)

    @Test("switching off cancels in the system")
    func disableCancels() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        try await scheduler.setEnabled(false, id: id)
        #expect(store.alarm(id: id)?.enabled == false)
        // The system's list is read first (an alarm it no longer holds is
        // not cancelled — M9-A), then the alarm is cancelled once.
        #expect(fake.methods.filter { $0 != "alarms" } == ["cancel"])
    }

    @Test("a failed cancel rolls the switch back to on")
    func cancelFailureRollsBack() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        // The system still holds the alarm: only then is cancel called, and
        // only then can its failure roll the switch back (M9-A).
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        fake.fail("cancel", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.setEnabled(false, id: id)
        }
        #expect(store.alarm(id: id)?.enabled == true, "the list must not claim the alarm is off while the system still has it")
    }

    @Test("switching on schedules, and a failure switches it back off")
    func enableSchedules() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id, enabled: false)])
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        try await scheduler.setEnabled(true, id: id)
        #expect(store.alarm(id: id)?.enabled == true)
        #expect(fake.methods == ["alarms", "schedule"])

        // The system already holds this one; make the next schedule call fail
        // and switch it on again from the off state the rollback produced.
        fake.fail("schedule", id: id)
        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.setEnabled(true, id: id)
        }
        #expect(store.alarm(id: id)?.enabled == false, "the switch must go back to off when the system refuses")
        #expect(scheduler.lastFailure == .failed)
    }

    // MARK: - Delete (brief §6.1 item 6, AGENT-GUIDE V5-7)

    @Test("deleting a ringing alarm goes stop → cancel → local delete, in that order")
    func deleteAlertingOrder() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .alerting)]
        // Record the moment the local record disappears, relative to the
        // system calls: the store must still hold it when stop / cancel run.
        var storeCountAtStop: Int?
        var storeCountAtCancel: Int?
        let hook = HookingScheduler(base: fake) { method in
            if method == "stop" { storeCountAtStop = store.alarms.count }
            if method == "cancel" { storeCountAtCancel = store.alarms.count }
        }
        let hooked = AlarmScheduler(store: store, system: hook, strings: { .english }, snoozeMinutes: { 9 })

        try await hooked.delete(id: id)

        #expect(hook.base.methods.filter { $0 != "alarms" } == ["stop", "cancel"])
        #expect(storeCountAtStop == 1, "local record must still exist when stop runs")
        #expect(storeCountAtCancel == 1, "local record must still exist when cancel runs")
        #expect(store.alarm(id: id) == nil, "and be gone only afterwards")
    }

    @Test("deleting a scheduled (not ringing) alarm goes cancel → local delete, with no stop")
    func deleteScheduledOrder() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        try await scheduler.delete(id: id)

        #expect(fake.methods.filter { $0 != "alarms" } == ["cancel"])
        #expect(!fake.methods.contains("stop"))
        #expect(store.alarm(id: id) == nil)
    }

    @Test("a failed stop keeps the local record")
    func deleteStopFailureKeepsRecord() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .alerting)]
        fake.fail("stop", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.delete(id: id)
        }
        #expect(store.alarm(id: id) != nil, "a ringing alarm the system still holds must not vanish from the list")
        #expect(!fake.methods.contains("cancel"), "cancel must not run after stop failed")
    }

    @Test("a failed cancel also keeps the local record")
    func deleteCancelFailureKeepsRecord() async throws {
        let id = UUID()
        let store = makeStore(alarms: [daily(id)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: id, state: .scheduled)]
        fake.fail("cancel", id: id)
        let scheduler = makeScheduler(store, fake)

        await #expect(throws: AlarmScheduler.Failure.failed) {
            try await scheduler.delete(id: id)
        }
        #expect(store.alarm(id: id) != nil)
    }

    // MARK: - Launch reconciliation (brief §6.1 item 7)

    @Test("syncOnLaunch re-schedules an enabled local alarm the system does not have")
    func syncLocalOnly() async throws {
        let a = UUID(), b = UUID()
        let store = makeStore(alarms: [daily(a), daily(b)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: b, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        await scheduler.syncOnLaunch()

        #expect(fake.scheduled[a] != nil, "a is enabled locally but missing from the system")
        #expect(fake.scheduled[b] == nil, "b is in both — nothing to do")
        #expect(!fake.methods.contains("cancel"))
    }

    @Test("syncOnLaunch cancels a system alarm the local list does not have enabled")
    func syncSystemOnly() async throws {
        let a = UUID(), orphan = UUID()
        let store = makeStore(alarms: [daily(a)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [
            FakeSystemAlarm.make(id: a, state: .scheduled),
            FakeSystemAlarm.make(id: orphan, state: .scheduled),
        ]
        let scheduler = makeScheduler(store, fake)

        await scheduler.syncOnLaunch()

        #expect(fake.methods.filter { $0 == "cancel" }.count == 1)
        #expect(fake.calls.contains(.init(method: "cancel", id: orphan)))
        #expect(!fake.methods.contains("schedule"))
    }

    @Test("syncOnLaunch leaves a consistent state alone")
    func syncConsistent() async throws {
        let a = UUID()
        let store = makeStore(alarms: [daily(a)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [FakeSystemAlarm.make(id: a, state: .scheduled)]
        let scheduler = makeScheduler(store, fake)

        await scheduler.syncOnLaunch()

        #expect(fake.methods == ["alarms"])
    }

    @Test("syncOnLaunch never touches an alarm that is live in the system")
    func syncLeavesLiveAlarmsAlone() async throws {
        let ringing = UUID(), snoozing = UUID(), paused = UUID()
        // Locally all three are still "enabled" and absent from the scheduled
        // set — the naive reading would re-schedule or cancel them.
        let store = makeStore(alarms: [daily(ringing), daily(snoozing), daily(paused)])
        let fake = FakeAlarmScheduler()
        fake.alarmsList = [
            FakeSystemAlarm.make(id: ringing, state: .alerting),
            FakeSystemAlarm.make(id: snoozing, state: .countdown, postAlert: 540),
            FakeSystemAlarm.make(id: paused, state: .paused),
        ]
        let scheduler = makeScheduler(store, fake)

        await scheduler.syncOnLaunch()

        #expect(fake.methods == ["alarms"], "live alarms must be neither re-scheduled nor cancelled")
    }

    @Test("syncOnLaunch does not surface a failure as a thrown error")
    func syncSwallowsErrors() async throws {
        let a = UUID()
        let store = makeStore(alarms: [daily(a)])
        let fake = FakeAlarmScheduler()
        fake.fail("schedule", id: a)
        let scheduler = makeScheduler(store, fake)

        await scheduler.syncOnLaunch() // must not throw

        #expect(store.alarm(id: a)?.enabled == true, "a failed reconciliation never changes the user's list")
    }

    @Test("syncOnLaunch reports an enabled local alarm it could not re-schedule, and keeps it")
    func syncReportsStillMissing() async throws {
        let a = UUID(), b = UUID()
        let store = makeStore(alarms: [daily(a), daily(b)])
        let fake = FakeAlarmScheduler()
        fake.fail("schedule", id: a)
        let scheduler = makeScheduler(store, fake)

        let missing = await scheduler.syncOnLaunch()

        #expect(missing == [a], "only the alarm whose re-schedule was refused")
        #expect(fake.scheduled[b] != nil, "b was re-scheduled")
        #expect(store.alarm(id: a) != nil, "the record is never deleted")
        #expect(store.alarm(id: a)?.enabled == true)
    }

    @Test("syncOnLaunch reports nothing missing when every enabled alarm is re-scheduled")
    func syncReportsNothingMissing() async throws {
        let a = UUID()
        let store = makeStore(alarms: [daily(a)])
        let scheduler = makeScheduler(store, FakeAlarmScheduler())

        let missing = await scheduler.syncOnLaunch()

        #expect(missing.isEmpty)
    }

    // MARK: - Configuration

    // `AlarmConfiguration` has initialisers only and no public properties
    // (swiftinterface lines 256-260), so what it was built with cannot be
    // read back from the value. `AlarmScheduler.configurationParts` exposes
    // the inputs the way the scheduler computes them; the tests assert on
    // those, and a separate test pins that `scheduleWithSystem` really hands
    // the system a configuration built from them.
    @Test("the configuration carries the snooze countdown only when the alarm can snooze")
    func configurationSnooze() throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)

        let withSnooze = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily, snooze: true))
        // `postAlert` is a `TimeInterval`; compare like with like.
        // M9-C1: 9 × 60 because the record's default `snoozeMinutes` is 9 —
        // and only because of that: `makeScheduler` also injects 9, but
        // `buildParts` no longer reads the injected value. That the record,
        // not the injection, is what counts is `configurationSnoozeLength`
        // and `AlarmSchedulerSnoozeDurationTests` below.
        #expect(withSnooze.postAlert == TimeInterval(9 * 60))
        #expect(withSnooze.canSnooze)

        let without = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily, snooze: false))
        #expect(without.postAlert == nil)
        #expect(!without.canSnooze)
    }

    /// M9-C1 renamed and re-pointed this test: the length used to come from
    /// the injected Settings value; now the alarm carries its own. The record
    /// says 15 and so must `postAlert` — the injected value is not consulted.
    @Test("the snooze length comes from the alarm, not settings")
    func configurationSnoozeLength() throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 15 })
        let parts = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily,
                                                                       snooze: true, snoozeMinutes: 15))
        #expect(parts.postAlert == TimeInterval(15 * 60))
    }

    @Test("the configuration's metadata is the already-resolved text for the widget")
    func configurationMetadata() throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        let parts = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 30, label: "晨会", repeat: .daily))
        let metadata = parts.attributes.metadata
        #expect(metadata?.label == "晨会")
        #expect(metadata?.hour == 7 && metadata?.minute == 30)
        #expect(metadata?.activityTitle == "Alarm")
        #expect(parts.attributes.presentation.alert.title.key == "晨会", "the card's title is the label, as a literal")
    }

    @Test("a record without a label falls back to the localised 'Alarm'")
    func configurationTitleFallback() throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        let parts = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "", repeat: .daily))
        #expect(parts.attributes.presentation.alert.title.key == "Alarm")
    }

    /// M10-A: an alarm with no label of its own is handed to the widget and
    /// the system card under the default text of the *app's* language,
    /// resolved at scheduling — the widget extension reads no string table of
    /// the app's, so `""` on the wire would show as a blank name.
    @Test("M10-A: an unnamed alarm's metadata label and card title are the default, in the app's language")
    func unnamedAlarmCarriesTheResolvedDefault() throws {
        for (language, expected) in [(MxAppLanguage.en, "Alarm"), (.zhHans, "闹钟"), (.zhHant, "鬧鐘")] {
            let store = makeStore()
            let fake = FakeAlarmScheduler()
            let scheduler = AlarmScheduler(store: store, system: fake, strings: { AlarmSystemStrings.resolve(language: language) },
                                           snoozeMinutes: { 9 })
            let parts = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "", repeat: .daily))
            #expect(parts.attributes.metadata?.label == expected, "\(language): metadata.label")
            #expect(parts.attributes.presentation.alert.title.key == expected, "\(language): the card's title")
            #expect(parts.attributes.metadata?.label.isEmpty == false, "\(language): a blank label would reach the widget")
        }
    }

    /// The other half of M10-A: a typed label is the user's own words and
    /// goes over as typed, whatever the app's language.
    @Test("M10-A: a typed label is handed over as typed, in every language")
    func typedLabelGoesOverAsTyped() throws {
        for language in [MxAppLanguage.en, .zhHans, .zhHant] {
            let store = makeStore()
            let fake = FakeAlarmScheduler()
            let scheduler = AlarmScheduler(store: store, system: fake, strings: { AlarmSystemStrings.resolve(language: language) },
                                           snoozeMinutes: { 9 })
            let parts = try scheduler.configurationParts(for: AlarmRecord(hour: 7, minute: 0, label: "晨会", repeat: .daily))
            #expect(parts.attributes.metadata?.label == "晨会", "\(language)")
            #expect(parts.attributes.presentation.alert.title.key == "晨会", "\(language)")
        }
    }

    /// M9-C2: each of the app's six sounds maps to `AlertSound.named(file)`,
    /// named by the bare file name (`bundleFileName`). `AlertSound` is
    /// `Equatable` and has no public property to read the name back from,
    /// so the comparison is `==` against a `named(_:)` built the same way.
    ///
    /// Limit: `AlarmManager.AlarmConfiguration` has initialisers only (no
    /// `sound` getter), so what the fake receives cannot be read either;
    /// this pins the input the way the scheduler computes it, and
    /// `scheduleHandsOverConfiguration` pins that a configuration is handed
    /// over — built, in `makeConfiguration`, from exactly these parts.
    @Test("each of the six sounds maps to AlertSound.named(<file name>)")
    func configurationSound() throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        for sound in [AlarmSound.dawn, .chime, .birdsong, .sunrise, .cockcrow, .breeze] {
            let file = sound.bundleFileName!
            let parts = try scheduler.configurationParts(
                for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily, sound: sound))
            #expect(parts.sound == ActivityKit.AlertConfiguration.AlertSound.named(file), "\(sound) → named(\"\(file)\")")
            // Not the default, and not another sound's file.
            #expect(parts.sound != .default, "\(sound) must not fall back to the default")
        }
    }

    @Test("scheduleWithSystem hands the system a configuration for exactly this record")
    func scheduleHandsOverConfiguration() async throws {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        let record = AlarmRecord(id: UUID(), hour: 7, minute: 30, label: "晨会", repeat: .daily)
        try await scheduler.scheduleWithSystem(record)
        #expect(fake.methods == ["alarms", "schedule"])
        #expect(fake.scheduled[record.id] != nil)
    }

    @Test("a custom repeat with no weekday is refused before any system call")
    func configurationRefusesEmptyCustom() {
        let store = makeStore()
        let fake = FakeAlarmScheduler()
        let scheduler = makeScheduler(store, fake)
        #expect(throws: AlarmScheduler.Failure.failed) {
            try scheduler.makeConfiguration(for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom, weekdays: []))
        }
    }
}

/// Forwards to a base fake and reports each method name to a hook before the
/// call runs — so a test can observe the local store *during* a sequence.
@MainActor
private final class HookingScheduler: AlarmScheduling {
    let base: FakeAlarmScheduler
    let willCall: (String) -> Void

    init(base: FakeAlarmScheduler, willCall: @escaping (String) -> Void) {
        self.base = base
        self.willCall = willCall
    }

    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws {
        willCall("schedule")
        try await base.schedule(id: id, configuration: configuration)
    }
    func cancel(id: UUID) throws { willCall("cancel"); try base.cancel(id: id) }
    func stop(id: UUID) throws { willCall("stop"); try base.stop(id: id) }
    func pause(id: UUID) throws { willCall("pause"); try base.pause(id: id) }
    func resume(id: UUID) throws { willCall("resume"); try base.resume(id: id) }
    func countdown(id: UUID) throws { willCall("countdown"); try base.countdown(id: id) }
    func alarms() throws -> [Alarm] { try base.alarms() }
    var alarmUpdates: AsyncStream<[Alarm]> { base.alarmUpdates }
    var authorizationState: AlarmManager.AuthorizationState { base.authorizationState }
    func requestAuthorization() async throws -> AlarmManager.AuthorizationState { try await base.requestAuthorization() }
    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> { base.authorizationUpdates }
}
