import AlarmKit
import Foundation

/// The slice of `AlarmManager` the scheduling logic depends on.
///
/// `AlarmManager` cannot be instantiated (`@_hasMissingDesignatedInitializers`
/// in the SDK interface; only `.shared` exists), so it cannot be replaced in
/// unit tests. `AlarmScheduler` therefore talks to this protocol; the app
/// injects `AlarmKitScheduler` (which forwards to `AlarmManager.shared`) and
/// the tests inject a fake that never touches AlarmKit (brief §3.1 ①).
@MainActor
protocol AlarmScheduling: AnyObject {
    /// Schedule (or re-schedule) the alarm with the given id. Throws on
    /// failure; `AlarmManager.AlarmError.maximumLimitReached` is one case the
    /// scheduler treats specially.
    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws

    /// Remove a scheduled alarm that is not ringing.
    func cancel(id: UUID) throws
    /// Silence a ringing alarm and remove it.
    func stop(id: UUID) throws
    /// Pause a snooze countdown.
    func pause(id: UUID) throws
    /// Continue a paused countdown.
    func resume(id: UUID) throws
    /// Move a ringing alarm into its snooze countdown.
    func countdown(id: UUID) throws

    /// Every alarm the system currently holds for this app.
    func alarms() throws -> [Alarm]

    /// The system's alarm list, re-emitted in full on every change.
    var alarmUpdates: AsyncStream<[Alarm]> { get }

    /// The current authorization state.
    var authorizationState: AlarmManager.AuthorizationState { get }
    /// Ask the user for permission. Returns the resulting state; throws when
    /// the request itself fails.
    func requestAuthorization() async throws -> AlarmManager.AuthorizationState
    /// The authorization state, re-emitted on every change.
    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> { get }
}

/// The production implementation: every call forwards to `AlarmManager.shared`.
///
/// This and `AlarmScheduler` are the only files in the app that mention
/// `AlarmManager` outside the two `LiveActivityIntent`s, which the system runs
/// in a different process and which must reach the manager on their own.
///
/// On `@concurrent`: `AlarmManager.schedule` is annotated `@concurrent`, so it
/// always leaves the caller's isolation domain, and Swift 6 checks that
/// everything handed to it is safe to send there. `AlarmManager` and
/// `AlarmConfiguration` are SDK types that are not `Sendable` (the latter
/// holds `any LiveActivityIntent` and a `Color`), so the check cannot pass
/// however this class is isolated. The manager is the process-wide `shared`
/// singleton that the SDK itself hands out, and the configuration is a fresh
/// value the caller drops the moment it is passed, so neither is ever touched
/// from two domains at once; the two transfers are marked `nonisolated(unsafe)`
/// below for that reason and no other.
final class AlarmKitScheduler: AlarmScheduling {
    private nonisolated(unsafe) let manager: AlarmManager

    /// `AlarmManager` has no public initializer; `.shared` is the only source.
    init(manager: AlarmManager = .shared) {
        self.manager = manager
    }

    func schedule(id: UUID, configuration: AlarmManager.AlarmConfiguration<MornixAlarmMetadata>) async throws {
        nonisolated(unsafe) let configuration = configuration
        _ = try await manager.schedule(id: id, configuration: configuration)
    }

    func cancel(id: UUID) throws { try manager.cancel(id: id) }
    func stop(id: UUID) throws { try manager.stop(id: id) }
    func pause(id: UUID) throws { try manager.pause(id: id) }
    func resume(id: UUID) throws { try manager.resume(id: id) }
    func countdown(id: UUID) throws { try manager.countdown(id: id) }

    func alarms() throws -> [Alarm] { try manager.alarms }

    var authorizationState: AlarmManager.AuthorizationState { manager.authorizationState }

    func requestAuthorization() async throws -> AlarmManager.AuthorizationState {
        try await manager.requestAuthorization()
    }

    var authorizationUpdates: AsyncStream<AlarmManager.AuthorizationState> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                for await state in manager.authorizationUpdates { continuation.yield(state) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// The manager's sequence is `AsyncSequence<[Alarm], Never>`; it is
    /// bridged into an `AsyncStream` so the protocol has a concrete type a
    /// fake can build by hand.
    var alarmUpdates: AsyncStream<[Alarm]> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                for await alarms in manager.alarmUpdates {
                    continuation.yield(alarms)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
