import AlarmKit
import AppIntents
import Foundation

// The two intents the system attaches to the alarm's buttons. They must be
// compiled into BOTH the app (which names them in the AlarmConfiguration) and
// the widget extension (where the system runs them).
//
// Observed on the simulator, not confirmed on a device (see
// docs/reports/m2-report.md, deviations 3 and 4):
//  - Tapping the system snooze button: the system moves the alarm to
//    `.countdown` FIRST, then calls `SnoozeAlarmIntent.perform()`. Calling
//    `countdown(id:)` from `perform()` throws (the alarm is already counting
//    down), so the body must be a no-op.
//  - Tapping the system stop button: the system stops and removes the alarm
//    BEFORE `StopAlarmIntent.perform()` runs; there is nothing left to stop.

/// Snooze button of the system alarm UI. The system performs the snooze.
struct SnoozeAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Snooze"

    func perform() async throws -> some IntentResult {
        .result()
    }
}

/// Stop button of the system alarm UI. The system performs the stop.
struct StopAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop"

    func perform() async throws -> some IntentResult {
        .result()
    }
}

/// Pause button of the snooze Live Activity. Unlike stop / snooze there is no
/// system-handled button behaviour for pausing, so this one really calls
/// `AlarmManager` (the widget extension cannot reach it directly).
struct PauseAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause"

    @Parameter(title: "Alarm")
    var alarmID: String

    init() { alarmID = "" }

    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) {
            try AlarmManager.shared.pause(id: id)
        }
        return .result()
    }
}

/// Resume button of the paused Live Activity.
struct ResumeAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Resume"

    @Parameter(title: "Alarm")
    var alarmID: String

    init() { alarmID = "" }

    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) {
            try AlarmManager.shared.resume(id: id)
        }
        return .result()
    }
}
