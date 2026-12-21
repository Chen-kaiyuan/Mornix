#if DEBUG
import AlarmKit
import Foundation

/// A system-alarm value built by decoding — the only way, since `Alarm` has
/// no public initialiser (see the SDK interface). The JSON shape was read off
/// `JSONEncoder().encode(...)` of the real AlarmKit values on the iOS 27.3
/// simulator; every case-carrying enum is a one-key dictionary.
enum SystemAlarmFixture {
    /// - Parameters:
    ///   - postAlert: the snooze countdown's post-alert duration; `nil` leaves
    ///     `countdownDuration` out.
    ///   - weekly: the weekdays of a weekly repeat; `nil` is `.never`.
    static func alarm(id: UUID, state: Alarm.State, postAlert: TimeInterval? = nil,
                      hour: Int = 7, minute: Int = 30, weekly: [Locale.Weekday]? = nil) -> Alarm {
        let repeats: [String: Any] = weekly.map { ["weekly": ["_0": $0.map(\.rawValue)]] } ?? ["never": [:]]
        var alarm: [String: Any] = [
            "id": id.uuidString,
            "state": [stateKey(state): [:]],
            "schedule": ["relative": ["_0": ["time": ["hour": hour, "minute": minute], "repeats": repeats]]],
        ]
        if let postAlert {
            alarm["countdownDuration"] = ["postAlert": postAlert]
        }
        let data = try! JSONSerialization.data(withJSONObject: alarm)
        return try! JSONDecoder().decode(Alarm.self, from: data)
    }

    private static func stateKey(_ state: Alarm.State) -> String {
        switch state {
        case .scheduled: "scheduled"
        case .alerting: "alerting"
        case .countdown: "countdown"
        case .paused: "paused"
        @unknown default: "scheduled"
        }
    }
}

/// The error `IsolatedAlarmScheduling` throws for an id it does not hold —
/// as the real `AlarmManager` throws for `cancel` / `stop` / `pause` /
/// `resume` / `countdown` on an id that is not its own (`AlarmError` only
/// publishes `maximumLimitReached`, so that one cannot be spelled here).
enum IsolatedAlarmError: Error {
    case unknownAlarm(UUID)
}

/// An `AlarmScheduling` that never reaches `AlarmManager` (Debug only).
///
/// It backs the screenshot matrix: a prepared store must not schedule its seed
/// alarms for real, and its reconciliation pass must not cancel the alarms
/// the real app has in the system. It behaves like a tiny system of its own —
/// the list changes with every call and the stream re-emits it — so Stop and
/// Snooze on the ringing page work while capturing.
///
/// Like the real system it refuses `cancel` / `stop` / `pause` / `resume` /
/// `countdown` for an id it does not hold, so a code path that cancels an
/// alarm the system has already dropped fails here the way it does on a
/// device.
@MainActor
final class IsolatedAlarmScheduling: AlarmScheduling {
    /// Every alarm this "system" holds.
    var alarmsList: [Alarm] = [] {
        didSet { alarmContinuation?.yield(alarmsList) }
    }

    var authorizationState: AlarmManager.AuthorizationState = .authorized {
        didSet { authContinuation?.yield(authorizationState) }
    }

    /// How long a snooze countdown started here runs for (the default snooze).
    var snoozeSeconds: TimeInterval = 9 * 60

    /// Ids whose `schedule` is refused, as the real system refuses an alarm
    /// past its limit. `-mxSeed alarm-states` uses it for the row that is
    /// waiting to be scheduled again (待重新调度).
    var refusedIDs: Set<UUID> = []

    private var alarmContinuation: AsyncStream<[Alarm]>.Continuation?
    private var authContinuation: AsyncStream<AlarmManager.AuthorizationState>.Continuation?

    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws {
        if refusedIDs.contains(id) { throw AlarmManager.AlarmError.maximumLimitReached }
        alarmsList.removeAll { $0.id == id }
        alarmsList.append(SystemAlarmFixture.alarm(id: id, state: .scheduled))
    }

    func cancel(id: UUID) throws {
        try requireKnown(id)
        alarmsList.removeAll { $0.id == id }
    }

    /// `stop` keeps the alarm in the list, as `.scheduled`; `cancel` is what
    /// removes it. (Whether the real system still holds an alerting alarm
    /// after `stop` has not been verified on a device; `AlarmScheduler.delete`
    /// reads the list again after the stop, so it is right either way.)
    func stop(id: UUID) throws {
        try requireKnown(id)
        replace(id: id, state: .scheduled)
    }

    func pause(id: UUID) throws { try requireKnown(id); replace(id: id, state: .paused) }

    func resume(id: UUID) throws { try requireKnown(id); replace(id: id, state: .countdown, postAlert: snoozeSeconds) }

    func countdown(id: UUID) throws { try requireKnown(id); replace(id: id, state: .countdown, postAlert: snoozeSeconds) }

    func alarms() throws -> [Alarm] { alarmsList }

    /// A stream that replays the current list, then follows its changes. The
    /// listener subscribes once; a second subscriber replaces the first.
    var alarmUpdates: AsyncStream<[Alarm]> {
        AsyncStream { continuation in
            alarmContinuation?.finish()
            alarmContinuation = continuation
            continuation.yield(alarmsList)
        }
    }

    /// The prompt's answer in this "system": a request made while the state is
    /// `notDetermined` is granted — as if the user tapped Allow — and the
    /// stream follows; any other state is returned unchanged, as the real
    /// system does not prompt twice.
    func requestAuthorization() async throws -> AlarmManager.AuthorizationState {
        if authorizationState == .notDetermined { authorizationState = .authorized }
        return authorizationState
    }

    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> {
        AsyncStream { continuation in
            authContinuation?.finish()
            authContinuation = continuation
            continuation.yield(authorizationState)
        }
    }

    private func requireKnown(_ id: UUID) throws {
        guard alarmsList.contains(where: { $0.id == id }) else { throw IsolatedAlarmError.unknownAlarm(id) }
    }

    private func replace(id: UUID, state: Alarm.State, postAlert: TimeInterval? = nil) {
        alarmsList.removeAll { $0.id == id }
        alarmsList.append(SystemAlarmFixture.alarm(id: id, state: state, postAlert: postAlert))
    }
}
#endif
