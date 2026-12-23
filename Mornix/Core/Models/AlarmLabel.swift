import Foundation

/// What to show for an alarm's label (M10-A).
///
/// The label the user typed is shown as typed, in every language: it is the
/// user's own words, never translated. A label that was left empty is not
/// stored as a word at all — it is stored as `""` and shown as "Alarm" in
/// whichever language the app is in *now* (`alarm.defaultLabel`), the way
/// every other piece of text is.
///
/// Before M10-A an empty label was saved as the default text of the moment
/// ("闹钟"), so an alarm made in Simplified Chinese went on showing 闹钟 on a
/// Traditional or English screen — the user's report of 2026-12-23. Old files
/// are read back with that text turned into `""` (`AlarmRecord.init(from:)`),
/// which is what `normalize` is for.
enum AlarmLabel {
    /// The text to show for `label` in `language`.
    ///
    /// - `""` → the language's default ("闹钟" / "鬧鐘" / "Alarm").
    /// - anything else → `label`, as typed.
    static func display(_ label: String, language: MxAppLanguage) -> String {
        label.isEmpty ? defaultText(language) : label
    }

    /// The text to show for `label` in `locale`'s language (English when the
    /// locale is none of the app's).
    static func display(_ label: String, locale: Locale) -> String {
        display(label, language: MxAppLanguage.from(identifier: locale.identifier) ?? .en)
    }

    /// `label` with a stored default text turned into `""`; any other label
    /// is returned untouched (not even trimmed: trimming is `AlarmStore.save`'s
    /// job, on write, and a decode must not rewrite the user's words).
    ///
    /// A file written before M10-A holds the default text where an empty label
    /// was meant — in *some* language, whichever the app was in at the time.
    /// Each of the three is read from the table, not written out here, so a
    /// reworded default follows along.
    ///
    /// The one thing this cannot tell apart: a user who typed "闹钟" as their
    /// label on purpose. It shows the same as the default, so nothing is lost
    /// but the distinction.
    static func normalize(_ label: String) -> String {
        for language in MxAppLanguage.allCases where language != .system {
            if label == defaultText(language) { return "" }
        }
        return label
    }

    /// The default text of `language` from the app's table (`alarm.defaultLabel`).
    ///
    /// Resolved in `Bundle.main`'s table, which for the app target is the app's
    /// own `Localizable.xcstrings`. The widget extension is not given this file
    /// (see `gen-project.py`): it gets the text ready-made in
    /// `MornixAlarmMetadata`, resolved when the alarm was scheduled.
    static func defaultText(_ language: MxAppLanguage) -> String {
        language.string("alarm.defaultLabel", in: .main)
    }
}
