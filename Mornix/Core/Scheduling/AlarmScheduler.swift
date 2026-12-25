import ActivityKit
import AlarmKit
import Foundation
import Observation
import os
import SwiftUI

/// Localised text handed to AlarmKit for the system-side UI (the system card
/// and the Live Activity), resolved by the caller in the app's language.
struct AlarmSystemStrings: Equatable, Sendable {
    var language: MxAppLanguage
    /// "Alarm" / "闹钟" — fallback title of the system card and the Live Activity.
    var activityTitle: String
    /// "Snoozing" / "贪睡中" — countdown state title.
    var snoozeTitle: String
    /// "Paused" / "已暂停" — paused state title.
    var pausedTitle: String
    /// Button titles for the Live Activity.
    var pauseTitle: String
    var resumeTitle: String
    /// The snooze button on the system card ("Snooze").
    var snoozeButton: String
    /// The stop button of the iOS 26.0 fallback presentation.
    var stopTitle: String

    static func resolve(language: MxAppLanguage) -> AlarmSystemStrings {
        AlarmSystemStrings(
            language: language,
            activityTitle: language.string("alarm.activity.title", in: .main),
            snoozeTitle: language.string("alarm.activity.snoozing", in: .main),
            pausedTitle: language.string("alarm.activity.paused", in: .main),
            pauseTitle: language.string("alarm.activity.pause", in: .main),
            resumeTitle: language.string("alarm.activity.resume", in: .main),
            snoozeButton: language.string("alarm.activity.snoozeButton", in: .main),
            stopTitle: language.string("alarm.activity.stopButton", in: .main))
    }

    /// For tests and previews: English.
    static let english = AlarmSystemStrings(
        language: .en, activityTitle: "Alarm", snoozeTitle: "Snoozing", pausedTitle: "Paused",
        pauseTitle: "Pause", resumeTitle: "Resume", snoozeButton: "Snooze", stopTitle: "Stop")
}

/// AlarmKit's `AlarmPresentation` (the system alarm UI), spelled with its
/// module name: the app has its own `enum AlarmPresentation` (M1, the row
/// text helpers), and inside this module the unqualified name resolves to
/// that one.
private typealias KitPresentation = AlarmKit.AlarmPresentation
private typealias KitAlert = AlarmKit.AlarmPresentation.Alert

/// `LocalizedStringResource` values for the system-side UI (brief §3.2).
///
/// Route B of the brief: the string is resolved by the app (`MxAppLanguage.string`)
/// in the app's language and handed to AlarmKit as a literal. Whether route A
/// (`LocalizedStringResource(key, table: nil, locale: …, bundle: .main)`) shows
/// the app's language on the system card is verified separately on the
/// simulator; see docs/reports/m2-report.md for what was observed.
enum MornixAlarmText {
    private static func literal(_ s: String) -> LocalizedStringResource {
        LocalizedStringResource(stringLiteral: s)
    }

    /// The system card's title: the alarm's label, or the default text of the
    /// app's language (`AlarmLabel.display`).
    static func title(_ record: AlarmRecord, strings s: AlarmSystemStrings) -> LocalizedStringResource {
        literal(AlarmLabel.display(record.label, language: s.language))
    }

    static func snoozeButton(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.snoozeButton) }
    static func stopButton(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.stopTitle) }
    static func countdownTitle(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.snoozeTitle) }
    static func pauseButton(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.pauseTitle) }
    static func pausedTitle(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.pausedTitle) }
    static func resumeButton(_ s: AlarmSystemStrings) -> LocalizedStringResource { literal(s.resumeTitle) }
}

/// Every AlarmKit call the app makes, and the write-ahead logic around them
/// (brief §3.5): the local store is written first, the system second, and a
/// system failure rolls the local write back.
///
/// `AlarmStore` (M1) keeps owning the JSON file; this class calls it, never
/// the other way round. All AlarmKit access goes through `AlarmScheduling`, so
/// the unit tests drive the same code with a fake and never touch
/// `AlarmManager.shared`.
@MainActor
@Observable
final class AlarmScheduler {
    /// The outcome of an operation that talked to the system and failed.
    enum Failure: Error, Equatable {
        /// The system refused (invalid input, …). The local write has been
        /// rolled back.
        case failed
        /// The app hit the system's per-app alarm limit. The record is kept,
        /// switched off, and the user is told to delete some alarms.
        case limitReached
        /// The alarm permission is off, so nothing was scheduled. The local
        /// write has been rolled back and the user is sent to Settings.
        case permissionDenied

        /// Localisation key of the toast.
        var messageKey: String {
            switch self {
            case .failed: "toast.scheduleFailed"
            case .limitReached: "toast.limitReached"
            case .permissionDenied: "toast.permissionDenied"
            }
        }
    }

    private let store: AlarmStore
    private let system: any AlarmScheduling
    private let strings: () -> AlarmSystemStrings
    /// The Settings snooze length, in minutes (`AppSettings`).
    ///
    /// Since M9-C1 `buildParts` no longer reads it — each alarm's
    /// `snoozeMinutes` is what is scheduled — but the init parameter stays so
    /// that the 69 call sites do not change.
    private let snoozeMinutes: () -> Int
    /// The alarm permission, and the way to ask for it (brief §5). Injected
    /// as closures so the scheduler never holds the `AlarmAuthorization`
    /// object; tests substitute them to drive the refused path.
    private let authorization: () -> AlarmAuthorization.Status
    private let requestAuthorization: () async -> AlarmAuthorization.Status
    private let logger = Logger(subsystem: "xyz.mornix.app", category: "scheduler")

    /// The last system failure, for the UI to show as a toast. Set by the
    /// throwing methods; the UI clears it after showing it.
    private(set) var lastFailure: Failure?

    /// `authorization` / `requestAuthorization` default to "already granted",
    /// which is what a caller that never schedules an alarm needs.
    init(store: AlarmStore, system: any AlarmScheduling,
         strings: @escaping () -> AlarmSystemStrings, snoozeMinutes: @escaping () -> Int,
         authorization: @escaping () -> AlarmAuthorization.Status = { .authorized },
         requestAuthorization: @escaping () async -> AlarmAuthorization.Status = { .authorized }) {
        self.store = store
        self.system = system
        self.strings = strings
        self.snoozeMinutes = snoozeMinutes
        self.authorization = authorization
        self.requestAuthorization = requestAuthorization
    }

    // MARK: - Create / edit

    /// Save a draft and schedule it (brief §3.5). Local first: `store.save`
    /// runs, then the system call. On a system failure the local list is
    /// restored — a new alarm is removed, an edited one put back as it was —
    /// and `.failed` is thrown.
    ///
    /// `maximumLimitReached` is the one failure that keeps the record: the
    /// alarm stays in the list, switched off, and `.limitReached` is thrown so
    /// the caller shows the specific toast.
    ///
    /// Returns `nil` — and throws nothing — when the store refuses the draft
    /// (a `custom` repeat with no weekday).
    @discardableResult
    func save(_ draft: AlarmDraft, id: UUID = UUID()) async throws -> AlarmRecord? {
        let before = store.alarm(id: id)
        guard let saved = store.save(draft, id: id) else { return nil }
        guard saved.enabled else { return saved }
        do {
            try await scheduleAuthorized(saved)
        } catch {
            if isLimitReached(error) {
                // Keep the record; only the switch goes off.
                store.setEnabled(false, id: saved.id)
                lastFailure = .limitReached
                throw Failure.limitReached
            }
            let failure = markFailed(error)
            restore(before, id: saved.id)
            throw failure
        }
        return saved
    }

    /// Switch an alarm on or off and mirror it in the system. Switching on
    /// schedules; switching off cancels. A failed system call puts the local
    /// switch back and throws, so the list never claims an alarm is off while
    /// the system still has it (or the reverse).
    func setEnabled(_ enabled: Bool, id: UUID) async throws {
        guard store.setEnabled(enabled, id: id) else { return }
        if enabled {
            guard let record = store.alarm(id: id) else { return }
            do {
                try await scheduleAuthorized(record)
            } catch {
                if isLimitReached(error) {
                    store.setEnabled(false, id: id)
                    lastFailure = .limitReached
                    throw Failure.limitReached
                }
                store.setEnabled(false, id: id)
                let failure = markFailed(error)
                logger.error("schedule failed, switch rolled back to off: \(String(describing: error), privacy: .public)")
                throw failure
            }
        } else {
            do {
                // The real system throws on `cancel` for an id it does not
                // hold; an alarm it no longer has is already off there. A
                // list that cannot be read is not evidence it is gone: the
                // cancel is tried, as `delete` does.
                let list = try? system.alarms()
                if list == nil || list?.contains(where: { $0.id == id }) == true {
                    try system.cancel(id: id)
                }
            } catch {
                store.setEnabled(true, id: id)
                logger.error("cancel failed, switch rolled back to on: \(String(describing: error), privacy: .public)")
                lastFailure = .failed
                throw Failure.failed
            }
        }
    }

    /// Delete an alarm (AGENT-GUIDE §2.2 V5-7). When it is ringing the system
    /// is told to stop it first, then to cancel it, and only then is the local
    /// record removed — deleting locally first would strand a ringing alarm
    /// the app could no longer match on next launch. If a system call fails
    /// the local record stays and `.failed` is thrown. An alarm the system
    /// does not hold is simply deleted locally: the real `AlarmManager`
    /// throws on `cancel` for an id it does not own, and a one-shot alarm
    /// that has run is removed by the system itself.
    ///
    /// A list that cannot be read (`nil`) is not evidence that the alarm is
    /// gone: the cancel is tried, and its failure is what the caller sees.
    ///
    /// Whether the system still holds an alerting alarm *after* `stop` has
    /// not been verified on a device, so the list is read again after the
    /// stop rather than either way assumed.
    func delete(id: UUID) async throws {
        let list = try? system.alarms()
        let systemAlarm = list?.first { $0.id == id }
        do {
            if systemAlarm?.state == .alerting {
                try system.stop(id: id)
                // stop 后系统是否仍持有该 id 未在真机验证：重新读，不假设任何一边。
                let afterStop = try? system.alarms()
                if afterStop?.contains(where: { $0.id == id }) != false { try system.cancel(id: id) }
            } else if systemAlarm != nil || list == nil {
                // 读失败按「系统可能有」处理：照旧 cancel，让它的失败来说话。
                try system.cancel(id: id)
            }
            // 系统列表里确实没有（且读成功）→ 不调 cancel，直接删本地。
        } catch {
            logger.error("delete: system call failed, keeping the local record: \(String(describing: error), privacy: .public)")
            lastFailure = .failed
            throw Failure.failed
        }
        store.delete(id: id)
    }

    // MARK: - System calls used by the ringing page

    /// Stop a ringing alarm from the in-app ringing page. Unlike the system
    /// card's button (which the system handles itself before the intent runs)
    /// this has to call the manager. `true` when the system took it.
    @discardableResult
    func stopRinging(id: UUID) -> Bool {
        do {
            try system.stop(id: id)
            return true
        } catch {
            logger.error("stop failed: \(String(describing: error), privacy: .public)")
            lastFailure = .failed
            return false
        }
    }

    /// Snooze from the in-app ringing page: the alarm is `alerting`, so
    /// `countdown(id:)` is the call to make. Unlike the system card's snooze
    /// button, nothing has moved the alarm yet when this runs. `true` when the
    /// system took it. (Observed on the simulator only; not confirmed on a
    /// device — see docs/reports/m2-report.md.)
    @discardableResult
    func snoozeRinging(id: UUID) -> Bool {
        do {
            try system.countdown(id: id)
            return true
        } catch {
            logger.error("countdown failed: \(String(describing: error), privacy: .public)")
            lastFailure = .failed
            return false
        }
    }

    /// Clear the stored failure after the UI has shown it.
    func acknowledgeFailure() { lastFailure = nil }

    /// The system's alarm stream, for the listener. Every AlarmKit call still
    /// goes through this class: the stream is the one thing a caller must
    /// iterate itself.
    var alarmUpdates: AsyncStream<[Alarm]> { system.alarmUpdates }

    /// The system's current alarm list, for the `alarmUpdates` listener's
    /// launch / foreground refresh. `nil` when it cannot be read.
    func systemAlarms() -> [Alarm]? { try? system.alarms() }

    /// Cancel an alarm the list does not have switched on but the system still
    /// holds scheduled — an earlier cancel must have failed (brief §3.4
    /// self-healing). Failures are logged, not surfaced: the next sync pass
    /// simply tries again.
    func cancelOrphan(id: UUID) {
        do {
            try system.cancel(id: id)
        } catch {
            logger.error("self-heal cancel failed for \(id): \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - Launch reconciliation (brief §3.5)

    /// Make the system agree with the local list (brief §3.5): an enabled local
    /// alarm the system no longer has is re-scheduled; a system alarm the local
    /// list does not have (or has switched off) is cancelled. Run on launch and
    /// whenever the app comes back to the foreground — the app is suspended in
    /// the background and does not receive `alarmUpdates` while suspended
    /// (observed on the simulator).
    ///
    /// Returns the ids of the enabled local alarms that are still not in the
    /// system after the pass: the ones the re-schedule was refused for. The
    /// caller shows them as waiting to be scheduled again; nothing is deleted.
    @discardableResult
    func syncOnLaunch() async -> Set<UUID> {
        let systemAlarms: [Alarm]
        do {
            systemAlarms = try system.alarms()
        } catch {
            logger.error("syncOnLaunch: could not read system alarms: \(String(describing: error), privacy: .public)")
            return []
        }
        let byID = Dictionary(systemAlarms.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        // An alarm in countdown / paused / alerting is live; never touch it
        // from a reconciliation pass.
        let liveIDs = Set(systemAlarms.filter { $0.state != .scheduled }.map(\.id))

        var stillMissing: Set<UUID> = []
        for record in store.alarms where record.enabled {
            if byID[record.id] == nil, !liveIDs.contains(record.id) {
                do {
                    try await scheduleWithSystem(record)
                } catch {
                    logger.error("syncOnLaunch: could not re-schedule \(record.id): \(String(describing: error), privacy: .public)")
                    stillMissing.insert(record.id)
                }
            }
        }
        let localEnabled = Set(store.alarms.filter(\.enabled).map(\.id))
        for alarm in systemAlarms where alarm.state == .scheduled && !localEnabled.contains(alarm.id) {
            do {
                try system.cancel(id: alarm.id)
            } catch {
                logger.error("syncOnLaunch: could not cancel \(alarm.id): \(String(describing: error), privacy: .public)")
            }
        }
        return stillMissing
    }

    // MARK: - Internals

    /// Schedule `record`, asking for the permission first when it has not been
    /// decided yet (brief §5: the prompt is shown the first time an enabled
    /// alarm is saved, never on launch). A refusal throws before the system is
    /// called, so the caller rolls the local write back.
    private func scheduleAuthorized(_ record: AlarmRecord) async throws {
        var status = authorization()
        if status == .notDetermined {
            status = await requestAuthorization()
        }
        guard status == .authorized else { throw Failure.permissionDenied }
        try await scheduleWithSystem(record)
    }

    /// Build the AlarmKit configuration of `record` and schedule it.
    ///
    /// An alarm the system still holds is **cancelled first**. Seen on the
    /// device (2026-12-24, iPhone 15 Pro, iOS 26.6.1; probe in
    /// `docs/reports/m10a-report.md`): `schedule` for an id already in the
    /// system's list throws `com.apple.AlarmKit.Alarm Code=0` — an alarm
    /// saved, then saved again six seconds later, was refused, and so was
    /// every later tap on Save. `cancel`, then `schedule`, went through. So
    /// this is what an edit has to do, and the user's 「改设置后保存不了」
    /// was this refusal: the editor stayed open on it.
    ///
    /// The real manager throws on `cancel` for an id it does not hold (seen
    /// on the device 2026-12-21), so the cancel is made only where it can
    /// succeed:
    ///  - the id is in the system's list → cancel, then schedule;
    ///  - the list was read and has no such id → schedule alone (a new alarm,
    ///    or one the system dropped itself — a one-shot that has run);
    ///  - the list could not be read → cancel is tried and its failure
    ///    ignored, as `setEnabled` does: the schedule's own outcome is what
    ///    the caller is told.
    /// A cancel that throws when the id *is* held is not swallowed: nothing
    /// would be scheduled then, and the caller rolls the local write back.
    func scheduleWithSystem(_ record: AlarmRecord) async throws {
        let configuration = try makeConfiguration(for: record)
        if let held = try? system.alarms() {
            if held.contains(where: { $0.id == record.id }) {
                // Known to be held: the cancel must succeed, or nothing would
                // be scheduled in its place.
                try system.cancel(id: record.id)
            }
        } else {
            // The list could not be read: try the cancel, and let the
            // schedule speak for itself either way.
            try? system.cancel(id: record.id)
        }
        try await system.schedule(id: record.id, configuration: configuration)
    }

    /// The inputs of an alarm's configuration, inspectable (the
    /// `AlarmConfiguration` itself is not: it has initialisers only).
    struct ConfigurationParts {
        let schedule: Alarm.Schedule
        let attributes: AlarmAttributes<MornixAlarmMetadata>
        /// `postAlert` of the snooze countdown; `nil` when the alarm cannot snooze.
        let postAlert: TimeInterval?
        /// `.default` for `AlarmSound.system`, `named(file)` for the app's own.
        let sound: ActivityKit.AlertConfiguration.AlertSound
        var canSnooze: Bool { postAlert != nil }
    }

    func configurationParts(for record: AlarmRecord) throws -> ConfigurationParts {
        try buildParts(for: record)
    }

    /// The AlarmKit configuration of an alarm: schedule, presentation and the
    /// snooze countdown.
    ///
    /// Two SDK constraints, both observed on the simulator (not confirmed on a
    /// device):
    ///  - A `countdown` / `paused` presentation without a `countdownDuration`
    ///    is rejected with `invalidInput`, so both are only supplied when the
    ///    alarm can snooze.
    ///  - `AlarmPresentation.Alert(title:secondaryButton:secondaryButtonBehavior:)`
    ///    needs iOS 26.1; 26.0 falls back to the deprecated `stopButton:`
    ///    initialiser.
    func makeConfiguration(for record: AlarmRecord) throws -> AlarmManager.AlarmConfiguration<MornixAlarmMetadata> {
        let parts = try buildParts(for: record)
        return AlarmManager.AlarmConfiguration(
            countdownDuration: parts.postAlert.map { Alarm.CountdownDuration(preAlert: nil, postAlert: $0) },
            schedule: parts.schedule,
            attributes: parts.attributes,
            stopIntent: StopAlarmIntent(),
            secondaryIntent: parts.canSnooze ? SnoozeAlarmIntent() : nil,
            sound: parts.sound)
    }

    private func buildParts(for record: AlarmRecord) throws -> ConfigurationParts {
        guard let schedule = alarmSchedule(for: record, calendar: store.calendar) else {
            throw Failure.failed
        }
        let s = strings()
        let metadata = MornixAlarmMetadata(
            label: AlarmLabel.display(record.label, language: s.language),
            hour: record.hour, minute: record.minute,
            activityTitle: s.activityTitle, snoozeTitle: s.snoozeTitle, pausedTitle: s.pausedTitle,
            pauseTitle: s.pauseTitle, resumeTitle: s.resumeTitle)
        let title = MornixAlarmText.title(record, strings: s)
        let postAlert: TimeInterval? = record.snooze ? TimeInterval(record.snoozeMinutes * 60) : nil
        let alert: KitAlert
        if #available(iOS 26.1, *) {
            alert = KitAlert(
                title: title,
                secondaryButton: record.snooze ? AlarmButton(
                    text: MornixAlarmText.snoozeButton(s), textColor: .white, systemImageName: "zzz") : nil,
                secondaryButtonBehavior: record.snooze ? .countdown : nil)
        } else {
            alert = KitAlert(
                title: title,
                stopButton: AlarmButton(text: MornixAlarmText.stopButton(s), textColor: .white, systemImageName: "xmark"),
                secondaryButton: record.snooze ? AlarmButton(
                    text: MornixAlarmText.snoozeButton(s), textColor: .white, systemImageName: "zzz") : nil,
                secondaryButtonBehavior: record.snooze ? .countdown : nil)
        }
        let presentation: KitPresentation
        if record.snooze {
            presentation = KitPresentation(
                alert: alert,
                countdown: KitPresentation.Countdown(
                    title: MornixAlarmText.countdownTitle(s),
                    pauseButton: AlarmButton(text: MornixAlarmText.pauseButton(s), textColor: .white, systemImageName: "pause.fill")),
                paused: KitPresentation.Paused(
                    title: MornixAlarmText.pausedTitle(s),
                    resumeButton: AlarmButton(text: MornixAlarmText.resumeButton(s), textColor: .white, systemImageName: "play.fill")))
        } else {
            presentation = KitPresentation(alert: alert)
        }
        let attributes = AlarmAttributes(presentation: presentation, metadata: metadata, tintColor: Color.mxAccent)
        let sound: ActivityKit.AlertConfiguration.AlertSound = record.sound.bundleFileName.map { ActivityKit.AlertConfiguration.AlertSound.named($0) } ?? .default
        return ConfigurationParts(schedule: schedule, attributes: attributes, postAlert: postAlert, sound: sound)
    }

    private func restore(_ before: AlarmRecord?, id: UUID) {
        if let before {
            store.upsert(before)
        } else {
            store.delete(id: id)
        }
    }

    private func markFailed(_ error: any Error) -> Failure {
        // A thrown error while the permission is off is the refused path of
        // brief §5: nothing could have been scheduled. Say so, so the toast
        // sends the user to Settings instead of "try again".
        if authorization() != .authorized { return markPermissionDenied() }
        lastFailure = .failed
        logger.error("schedule failed, local change rolled back: \(String(describing: error), privacy: .public)")
        return .failed
    }

    private func markPermissionDenied() -> Failure {
        lastFailure = .permissionDenied
        logger.error("schedule refused: alarm permission is not granted")
        return .permissionDenied
    }

    private func isLimitReached(_ error: any Error) -> Bool {
        if case AlarmManager.AlarmError.maximumLimitReached = error { return true }
        return false
    }
}
