import AlarmKit
import Foundation
@testable import Mornix

/// A system alarm for the tests — the app's own `SystemAlarmFixture` (Debug
/// only), which is where the JSON shape lives and is documented.
///
/// `Alarm` has no public memberwise initialiser (`@_hasMissingDesignatedInitializers`
/// on the manager, and only `init(from:)` on the value), so the fake decodes
/// the JSON the framework itself produces.
enum FakeSystemAlarm {
    static func make(id: UUID, state: Alarm.State, postAlert: TimeInterval? = nil,
                     hour: Int = 7, minute: Int = 0, weekly: [Locale.Weekday]? = nil) -> Alarm {
        SystemAlarmFixture.alarm(id: id, state: state, postAlert: postAlert,
                                 hour: hour, minute: minute, weekly: weekly)
    }
}

/// Every error the fake can be told to throw.
enum FakeSystemError: Error {
    case generic
    case limitReached
    /// `schedule` for an id the system already holds; raised by the fake
    /// itself when `refusesToRescheduleHeldAlarm` is on. The real system
    /// throws `com.apple.AlarmKit.Alarm Code=0`, which carries no more
    /// information than that.
    case alreadyScheduled
}

/// The fake `AlarmScheduling` of brief §6.2. Records every call as
/// `(method, id)` in order, can be told per id to throw or succeed, and feeds
/// `alarmUpdates` / `authorizationUpdates` by hand. It never touches
/// `AlarmManager.shared`.
///
/// Like the real system (and `IsolatedAlarmScheduling`), it throws
/// `IsolatedAlarmError.unknownAlarm` for `cancel` / `stop` / `pause` /
/// `resume` / `countdown` on an id that is not in `alarmsList`: put the alarm
/// in the list (or `schedule` it) first.
@MainActor
final class FakeAlarmScheduler: AlarmScheduling {
    /// One recorded call.
    struct Call: Equatable {
        let method: String
        let id: UUID?
    }

    private(set) var calls: [Call] = []
    /// The alarm list the fake answers `alarms()` with, and the stream's
    /// current snapshot.
    var alarmsList: [Alarm] = []
    /// What `stop` does to the alarm. `false` (the default): the alarm stays
    /// in `alarmsList` as `.scheduled` — the system still holds it. `true`:
    /// `stop` removes it, as a system that drops an alarm once it is stopped
    /// would. Which one the real system does has not been verified on a
    /// device, so the scheduler must be right in both.
    var stopRemovesFromSystem = false
    /// Whether `schedule` refuses an id the system already holds, as the real
    /// system does (seen on the device 2026-12-24, probe in the M10-A report:
    /// `com.apple.AlarmKit.Alarm Code=0` for an alarm scheduled six seconds
    /// earlier; `cancel`, then `schedule`, went through). `false` = the
    /// permissive behaviour the fake had before, which let every test of an
    /// edit pass while the real app could not save one.
    var refusesToRescheduleHeldAlarm = true
    /// Which calls should throw, per id. A key of `nil` matches every id.
    private var failures: [String: [UUID?: FakeSystemError]] = [:]

    /// The configuration handed to the last `schedule` call, by id.
    private(set) var scheduled: [UUID: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>] = [:]

    // Streams
    private var alarmContinuation: AsyncStream<[Alarm]>.Continuation?
    private var authContinuation: AsyncStream<AlarmManager.AuthorizationState>.Continuation?
    private(set) var alarmStream: AsyncStream<[Alarm]>!
    private(set) var authStream: AsyncStream<AlarmManager.AuthorizationState>!

    var authorizationState: AlarmManager.AuthorizationState = .notDetermined
    /// What `requestAuthorization()` answers.
    var requestResult: AlarmManager.AuthorizationState = .authorized
    var requestThrows = false
    private(set) var requestCount = 0

    init() {
        alarmStream = AsyncStream { alarmContinuation = $0 }
        authStream = AsyncStream { authContinuation = $0 }
    }

    // MARK: - Test control

    /// Make calls to `method` on `id` throw `error`. `id == nil` = every id.
    func fail(_ method: String, id: UUID? = nil, with error: FakeSystemError = .generic) {
        failures[method, default: [:]][id] = error
    }

    /// Everything the fake recorded, as `"method id"` strings.
    var recorded: [String] {
        calls.map { call in call.id.map { "\(call.method) \($0)" } ?? call.method }
    }

    /// Just the methods, in order — for asserting call order.
    var methods: [String] { calls.map(\.method) }

    func yieldAlarms(_ alarms: [Alarm]) { alarmContinuation?.yield(alarms) }
    func yieldAuthorization(_ state: AlarmManager.AuthorizationState) { authContinuation?.yield(state) }

    private func shouldFail(_ method: String, id: UUID?) -> FakeSystemError? {
        if let id, let e = failures[method]?[id] { return e }
        return failures[method]?[nil]
    }

    private func note(_ method: String, id: UUID?) {
        calls.append(Call(method: method, id: id))
    }

    /// The real manager's refusal of an id it does not hold.
    private func requireKnown(_ id: UUID) throws {
        guard alarmsList.contains(where: { $0.id == id }) else { throw IsolatedAlarmError.unknownAlarm(id) }
    }

    private func check(_ method: String, id: UUID?) throws {
        if let error = shouldFail(method, id: id) {
            switch error {
            case .generic: throw FakeSystemError.generic
            case .limitReached: throw AlarmManager.AlarmError.maximumLimitReached
            case .alreadyScheduled: throw FakeSystemError.alreadyScheduled
            }
        }
    }

    // MARK: - AlarmScheduling

    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws {
        note("schedule", id: id)
        try check("schedule", id: id)
        if refusesToRescheduleHeldAlarm, alarmsList.contains(where: { $0.id == id }) {
            throw FakeSystemError.alreadyScheduled
        }
        scheduled[id] = configuration
        alarmsList.removeAll { $0.id == id }
        alarmsList.append(FakeSystemAlarm.make(id: id, state: .scheduled))
    }

    func cancel(id: UUID) throws {
        note("cancel", id: id)
        try check("cancel", id: id)
        try requireKnown(id)
        alarmsList.removeAll { $0.id == id }
    }

    func stop(id: UUID) throws {
        note("stop", id: id)
        try check("stop", id: id)
        try requireKnown(id)
        if stopRemovesFromSystem {
            alarmsList.removeAll { $0.id == id }
        } else {
            alarmsList.removeAll { $0.id == id }
            alarmsList.append(FakeSystemAlarm.make(id: id, state: .scheduled))
        }
    }

    func pause(id: UUID) throws {
        note("pause", id: id)
        try check("pause", id: id)
        try requireKnown(id)
    }

    func resume(id: UUID) throws {
        note("resume", id: id)
        try check("resume", id: id)
        try requireKnown(id)
    }

    func countdown(id: UUID) throws {
        note("countdown", id: id)
        try check("countdown", id: id)
        try requireKnown(id)
    }

    func alarms() throws -> [Alarm] {
        note("alarms", id: nil)
        try check("alarms", id: nil)
        return alarmsList
    }

    var alarmUpdates: AsyncStream<[Alarm]> { alarmStream }

    func requestAuthorization() async throws -> AlarmManager.AuthorizationState {
        note("requestAuthorization", id: nil)
        requestCount += 1
        if requestThrows { throw FakeSystemError.generic }
        authorizationState = requestResult
        return requestResult
    }

    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> { authStream }
}
