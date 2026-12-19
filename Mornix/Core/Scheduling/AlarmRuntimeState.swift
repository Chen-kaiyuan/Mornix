import AlarmKit
import Foundation
import Observation

/// The system's view of one alarm, reduced to what the app shows (brief §3.4).
///
/// A projection of `AlarmManager.alarmUpdates`, kept in memory only: it is
/// re-derived from the system whenever the app launches, so it is deliberately
/// not part of `AlarmRecord` and not persisted.
enum AlarmLiveState: Equatable, Sendable {
    /// Ringing now.
    case alerting
    /// In its snooze countdown; `fireDate` is when it rings again.
    case snoozing(fireDate: Date)
    /// Countdown paused by the user; nothing rings until it is resumed.
    case paused
}

/// What one pass of `alarmUpdates` (or one launch / foreground read of
/// `AlarmManager.alarms`) decided about the local list (brief §3.4). The
/// decisions are returned rather than applied so that the logic is a pure
/// function of (system alarms, local alarms, previous runtime state, now) and
/// can be tested without a store.
struct AlarmSyncPlan: Equatable {
    /// Local records to write back, by id. A one-time alarm that rang gets
    /// `rangAt` set and is switched off; a repeating one is left alone.
    var records: [AlarmRecord] = []
    /// A system alarm the local list does not have, or has switched off,
    /// while the system still holds it `scheduled` — an earlier cancel must
    /// have failed. It is cancelled again (self-healing, brief §3.4).
    var cancelIDs: [UUID] = []
    /// A system alarm that is live (alerting / snoozing / paused) but whose
    /// local record is gone. Nothing is done about it — the record cannot be
    /// brought back — but the ringing page still needs its id.
    var liveUnknownIDs: [UUID] = []
}

/// The in-memory, observable cache of the system's alarm state (brief §3.4),
/// owned outside `AlarmStore` so that AlarmKit never enters the store.
///
/// It holds only what the system says; the local writes a sync pass calls for
/// are returned to the caller, who applies them through the store.
@MainActor
@Observable
final class AlarmRuntimeState {
    /// Live state by alarm id. An alarm that is merely `scheduled` has no
    /// entry — that is the normal case and needs no UI.
    private(set) var live: [UUID: AlarmLiveState] = [:]

    /// The alarm ids that are ringing now, in a stable order.
    var alertingIDs: [UUID] {
        live.filter { $0.value == .alerting }.map(\.key).sorted { $0.uuidString < $1.uuidString }
    }

    var isAlerting: Bool { !alertingIDs.isEmpty }

    func state(of id: UUID) -> AlarmLiveState? { live[id] }

    /// Enabled local alarms the last full read of the system did not hold
    /// (brief §3.4, last row): the user deleted them at the system level, or
    /// the system dropped them. The record is kept and the row says it is
    /// waiting to be scheduled again — `syncOnLaunch` re-schedules it.
    ///
    /// Only a full read (launch, return to the foreground) sets this, and only
    /// with the alarms the re-schedule was refused for. A snapshot off the
    /// stream is not used: the scheduler writes the local list first and the
    /// system second, and the snapshot that arrives in between would wrongly
    /// mark the alarm.
    private(set) var unscheduledIDs: Set<UUID> = []

    func isUnscheduled(_ id: UUID) -> Bool { unscheduledIDs.contains(id) }

    /// Set by the listener from what `AlarmScheduler.syncOnLaunch` returns.
    func noteUnscheduled(_ ids: Set<UUID>) { unscheduledIDs = ids }

    func clear() {
        live = [:]
        unscheduledIDs = []
    }

    /// Fold one full system snapshot into the runtime state and decide what
    /// the local list should do about it.
    ///
    /// `alarmUpdates` emits the complete list every time, so an id missing
    /// from `system` is no longer live. A snooze `fireDate` is fixed the
    /// first time the countdown is seen (the system's `Alarm` carries only the
    /// duration, not the start, so it cannot be re-derived later) and is kept
    /// for as long as the alarm stays in `.countdown`.
    func apply(system: [Alarm], local: [AlarmRecord], now: Date) -> AlarmSyncPlan {
        var plan = AlarmSyncPlan()
        var next: [UUID: AlarmLiveState] = [:]
        let localByID = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })

        for alarm in system {
            switch alarm.state {
            case .scheduled:
                // Normal. But if the list does not have it switched on, an
                // earlier cancel failed — cancel it again.
                if localByID[alarm.id]?.enabled != true { plan.cancelIDs.append(alarm.id) }
            case .alerting:
                next[alarm.id] = .alerting
                if let record = localByID[alarm.id], record.`repeat` == .once, record.rangAt == nil || record.enabled {
                    var rang = record
                    rang.rangAt = now
                    rang.enabled = false
                    plan.records.append(rang)
                }
                if localByID[alarm.id] == nil { plan.liveUnknownIDs.append(alarm.id) }
            case .countdown:
                if case .snoozing(let existing)? = live[alarm.id], existing > now {
                    // Keep the first, more accurate estimate.
                    next[alarm.id] = .snoozing(fireDate: existing)
                } else {
                    next[alarm.id] = .snoozing(fireDate: now.addingTimeInterval(alarm.countdownDuration?.postAlert ?? 0))
                }
                if localByID[alarm.id] == nil { plan.liveUnknownIDs.append(alarm.id) }
            case .paused:
                next[alarm.id] = .paused
                if localByID[alarm.id] == nil { plan.liveUnknownIDs.append(alarm.id) }
            @unknown default:
                // A state this build does not know. Treated as "not live" —
                // the app will not show a ringing page for something it
                // cannot interpret, and will not touch the local record.
                break
            }
        }

        // A one-time alarm that rang and has left the system (stopped) keeps
        // its `rangAt` from the alerting pass; nothing to do here. A record
        // the list shows as enabled but the system does not hold is NOT
        // deleted — `syncOnLaunch` re-schedules it instead.
        live = next
        return plan
    }
}
