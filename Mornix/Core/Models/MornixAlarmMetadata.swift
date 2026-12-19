import AlarmKit
import Foundation

/// What the Live Activity (rendered by the widget extension, in another
/// process) knows about an alarm.
///
/// Compiled into both the app and `MornixWidgets` (see `gen-project.py`), so it
/// may depend on Foundation and AlarmKit only — never on `AlarmRecord`,
/// `MxAppLanguage` or any other app type. Every string is therefore already
/// resolved: `label` is the user's own text; the rest come from the app's
/// string table in the app's selected language, resolved before scheduling.
struct MornixAlarmMetadata: AlarmMetadata {
    /// The alarm's label as typed by the user ("Wake up", "晨会").
    var label: String
    var hour: Int
    var minute: Int

    /// Localised "Alarm" — the Live Activity's title.
    var activityTitle: String
    /// Localised "Snoozing", shown in the countdown state.
    var snoozeTitle: String
    /// Localised "Paused", shown in the paused state.
    var pausedTitle: String
    /// Localised "Pause" / "Resume" button titles.
    var pauseTitle: String
    var resumeTitle: String
}
