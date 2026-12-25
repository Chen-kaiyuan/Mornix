import AlarmKit
import Foundation
import Observation
import os
import UIKit

/// The app's alarm permission, as the Settings page shows it (brief §5).
///
/// The state comes from the `authorizationUpdates` stream — never polled, never
/// read once on appear. The stream emits the current value as soon as it is
/// subscribed, so `state` is correct from the first frame after `start()`.
///
/// "Needs to go to Settings" is not a fourth state: it is how `denied` is
/// presented, because requesting again does nothing once the user has refused.
@MainActor
@Observable
final class AlarmAuthorization {
    /// The three `AuthorizationState` cases, which is all the SDK has.
    enum Status: Equatable, Sendable {
        case notDetermined, denied, authorized

        init(_ state: AlarmManager.AuthorizationState) {
            switch state {
            case .notDetermined: self = .notDetermined
            case .denied: self = .denied
            case .authorized: self = .authorized
            @unknown default:
                // A state this build does not know. Treating it as a refusal
                // is the safe reading: the app will not schedule against a
                // permission it cannot interpret, and offers Settings.
                self = .denied
            }
        }

        /// Localisation key of the row's state text.
        var titleKey: String {
            switch self {
            case .notDetermined: "settings.permission.notDetermined"
            case .denied: "settings.permission.denied"
            case .authorized: "settings.permission.authorized"
            }
        }

        /// Whether the only thing the user can do is open the system Settings
        /// app (the brief's "需去系统设置" presentation of `denied`).
        var needsSystemSettings: Bool { self == .denied }

        /// Whether the app may ask the system for permission.
        var canRequest: Bool { self == .notDetermined }
    }

    private(set) var state: Status = .notDetermined
    private let system: any AlarmScheduling
    private var updatesTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "xyz.mornix.app", category: "auth")

    /// Set when a `request()` threw or came back without the permission; the
    /// UI shows it as a toast and clears it.
    private(set) var lastFailure: Bool = false

    init(system: any AlarmScheduling) {
        self.system = system
    }

    /// Begin following `authorizationUpdates`. Idempotent.
    func start() {
        guard updatesTask == nil else { return }
        state = Status(system.authorizationState)
        let stream = system.authorizationUpdates
        updatesTask = Task { @MainActor [weak self] in
            for await next in stream {
                self?.state = Status(next)
            }
        }
    }

    /// Ask the system for permission. Does nothing when the user has already
    /// refused — the system will not prompt again; the row's button then goes
    /// to Settings instead.
    @discardableResult
    func request() async -> Status {
        guard state == .notDetermined else { return state }
        do {
            state = Status(try await system.requestAuthorization())
        } catch {
            // Observed on the simulator: with no UI to show the prompt the
            // request fails outright. Treat it as a refusal.
            logger.error("requestAuthorization failed: \(String(describing: error), privacy: .public)")
            state = .denied
            lastFailure = true
        }
        return state
    }

    func acknowledgeFailure() { lastFailure = false }

    /// Open this app's page in the Settings app (`UIApplication.openSettingsURLString`).
    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// Wires the two AlarmKit streams into the app's state (brief §3.4): the
/// authorization stream into `AlarmAuthorization`, the alarm stream into
/// `AlarmRuntimeState` plus the local writes a sync pass calls for.
///
/// It owns no state of its own beyond the tasks, so it is not observable.
@MainActor
final class AlarmUpdateListener {
    private let store: AlarmStore
    private let scheduler: AlarmScheduler
    private let runtime: AlarmRuntimeState
    private var task: Task<Void, Never>?
    private let logger = Logger(subsystem: "xyz.mornix.app", category: "updates")

    init(store: AlarmStore, scheduler: AlarmScheduler, runtime: AlarmRuntimeState) {
        self.store = store
        self.scheduler = scheduler
        self.runtime = runtime
    }

    /// Start following `alarmUpdates`. Idempotent.
    func start() {
        guard task == nil else { return }
        let stream = scheduler.alarmUpdates
        task = Task { @MainActor [weak self] in
            for await alarms in stream {
                self?.handle(alarms)
            }
        }
    }

    /// Apply one full snapshot from the stream.
    func handle(_ alarms: [Alarm]) {
        let plan = runtime.apply(system: alarms, local: store.alarms, now: store.now())
        for record in plan.records { store.upsert(record) }
        // Self-healing: the list says off (or does not know the alarm) but the
        // system still holds it scheduled — an earlier cancel failed.
        for id in plan.cancelIDs { scheduler.cancelOrphan(id: id) }
    }

    /// Re-read the system after a launch or a return to the foreground. The
    /// app is suspended in the background and misses `alarmUpdates` meanwhile
    /// (observed on the simulator), so the streams' last snapshot is stale.
    func refresh() async {
        guard let alarms = scheduler.systemAlarms() else { return }
        handle(alarms)
        runtime.noteUnscheduled(await scheduler.syncOnLaunch())
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
