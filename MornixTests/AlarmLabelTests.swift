import Foundation
import Testing
@testable import Mornix

/// `AlarmLabel`: what an alarm's label shows, and how an old file's label is
/// read back (M10-A — the user's report of 2026-12-23: an alarm made in
/// Simplified Chinese went on showing 闹钟 on a Traditional screen).
///
/// The rule: a label the user typed is theirs and is shown as typed, in every
/// language. A label left empty is not stored as a word at all — it is stored
/// as `""`, and the word is looked up when shown, in the language the app is
/// in at that moment. The strings come from the app's real table (the tests
/// run in the app's host process), so this is the same text the screen shows.
@Suite("AlarmLabel")
struct AlarmLabelTests {
    // MARK: - display

    @Test("an empty label shows the default, in each of the app's languages")
    func emptyShowsTheDefaultInEachLanguage() {
        #expect(AlarmLabel.display("", language: .en) == "Alarm")
        #expect(AlarmLabel.display("", language: .zhHans) == "闹钟")
        #expect(AlarmLabel.display("", language: .zhHant) == "鬧鐘")
        // The three differ pairwise: a screen in one language can tell.
        let texts = [AlarmLabel.display("", language: .en), AlarmLabel.display("", language: .zhHans),
                     AlarmLabel.display("", language: .zhHant)]
        #expect(Set(texts).count == 3, "the defaults must not collapse: \(texts)")
    }

    @Test("the default label is the same text the editor's placeholder and the key promise")
    func defaultTextComesFromTheTable() {
        for language in [MxAppLanguage.en, .zhHans, .zhHant] {
            #expect(AlarmLabel.defaultText(language) == language.string("alarm.defaultLabel", in: .main))
            #expect(!AlarmLabel.defaultText(language).isEmpty, "\(language)")
        }
    }

    @Test("a typed label is shown as typed, in every language")
    func typedLabelIsShownAsTyped() {
        for language in [MxAppLanguage.en, .zhHans, .zhHant] {
            #expect(AlarmLabel.display("Wake up", language: language) == "Wake up")
            #expect(AlarmLabel.display("晨会", language: language) == "晨会")
        }
    }

    @Test("display(_:locale:) follows the locale's language, and falls back to English")
    func displayFollowsTheLocale() {
        #expect(AlarmLabel.display("", locale: Locale(identifier: "en_US")) == "Alarm")
        #expect(AlarmLabel.display("", locale: Locale(identifier: "zh_CN")) == "闹钟")
        // `zh_HK` is what `.zhHant.locale` is: the underscore spelling.
        #expect(AlarmLabel.display("", locale: Locale(identifier: "zh_HK")) == "鬧鐘")
        #expect(AlarmLabel.display("Gym", locale: Locale(identifier: "zh_HK")) == "Gym")
        #expect(AlarmLabel.display("", locale: Locale(identifier: "fr_FR")) == "Alarm", "an unsupported language falls back to English")
    }

    // MARK: - normalize (reading an old file)

    /// The file the user's phone held (2026-12-23): two alarms, each with the
    /// Simplified default as its label, written before M10-A.
    @Test("each language's stored default text is read back as empty")
    func storedDefaultsAreReadAsEmpty() {
        #expect(AlarmLabel.normalize("闹钟") == "")
        #expect(AlarmLabel.normalize("鬧鐘") == "")
        #expect(AlarmLabel.normalize("Alarm") == "")
        #expect(AlarmLabel.normalize("") == "")
    }

    @Test("a typed label survives normalize untouched — even one that looks like the default")
    func typedLabelSurvivesNormalize() {
        #expect(AlarmLabel.normalize("晨会") == "晨会")
        #expect(AlarmLabel.normalize("Wake up") == "Wake up")
        // Not trimmed, not case-folded: a decode must not rewrite the user's
        // words. ("闹钟 " with a trailing space was a typed label, kept.)
        #expect(AlarmLabel.normalize("闹钟 ") == "闹钟 ")
        #expect(AlarmLabel.normalize("alarm") == "alarm")
        #expect(AlarmLabel.normalize("ALARM") == "ALARM")
        #expect(AlarmLabel.normalize("  ") == "  ")
    }

    /// The whole path an old file takes: `AlarmStore` loads the real JSON
    /// shape — a bare array, so the stored default text is the app's and is
    /// read as `""` — and the screen text comes out in the language the app
    /// is in, not the one the file was written in. Then the file is written
    /// once (a save) and comes out in the versioned shape, from which a
    /// "闹钟" is read as the user's word.
    @Test("the user's old file loads with both labels empty, and shows in whichever language")
    func oldFileLoadsAndShowsInEachLanguage() throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("mornix-tests-label-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("alarms.json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let json = """
            [
              { "enabled": false, "hour": 13, "id": "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA", "label": "闹钟",
                "minute": 50, "rangAt": "2026-12-23T05:50:06Z", "repeat": "once", "snooze": true,
                "snoozeMinutes": 9, "sound": "system", "targetDate": { "day": 23, "month": 12, "year": 2026 },
                "weekdays": [] },
              { "enabled": true, "hour": 8, "id": "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB", "label": "闹钟",
                "minute": 0, "repeat": "once", "snooze": true, "snoozeMinutes": 9, "sound": "system",
                "targetDate": { "day": 24, "month": 12, "year": 2026 }, "weekdays": [] }
            ]
            """
        try Data(json.utf8).write(to: file)

        let store = AlarmStore(fileURL: file, now: { TestClock.date(2026, 12, 23, 21, 8) }, calendar: TestClock.calendar())
        #expect(store.alarms.count == 2, "both alarms must load")
        for alarm in store.alarms {
            #expect(alarm.label == "", "the stored default is read as empty: \(alarm.label)")
            #expect(AlarmLabel.display(alarm.label, language: .zhHant) == "鬧鐘")
            #expect(AlarmLabel.display(alarm.label, language: .en) == "Alarm")
            #expect(AlarmLabel.display(alarm.label, language: .zhHans) == "闹钟")
        }
        // Everything else on the record is untouched.
        #expect(store.alarms.map(\.hour) == [8, 13])
        #expect(store.alarms.map(\.enabled) == [true, false])
        let rang = store.alarms[1].rangAt
        // 2026-12-23T05:50:06Z, from `date -u -j -f` (not worked out by hand).
        #expect(rang == Date(timeIntervalSince1970: 1_798_005_006), "rangAt: \(String(describing: rang))")
        #expect(store.alarms[0].targetDate == CalendarDate(year: 2026, month: 12, day: 24))

        // The migration leaves a mark: the next write of the file — here a
        // save — is a versioned object, from which a "闹钟" is read back as
        // the user's word.
        let id = store.alarms[0].id
        let saved = store.save(AlarmDraft(hour: 8, minute: 0, label: "闹钟", repeat: .once, weekdays: [],
                                          snooze: true, sound: .system,
                                          targetDate: CalendarDate(year: 2026, month: 12, day: 24)), id: id)
        #expect(saved?.label == "闹钟", "a typed 闹钟 is the user's name (ruling of 2026-12-24)")
        let written = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(written["version"] as? Int == AlarmFile.currentVersion, "the file is versioned after the first write")
        let again = AlarmStore(fileURL: file, now: { TestClock.date(2026, 12, 23, 21, 8) }, calendar: TestClock.calendar())
        #expect(again.alarm(id: id)?.label == "闹钟", "and the typed word survives the round trip through the file")
        #expect(again.alarms.count == 2)
    }

    // MARK: - the ring page, the card, the widget

    @Test("the ringing page's label follows the page's language for an unnamed alarm")
    @MainActor
    func ringingPageFollowsTheLanguage() {
        let cal = TestClock.calendar()
        let now = TestClock.date(2026, 1, 5, 15, 0)
        let id = UUID()
        let store = AlarmStore(fileURL: nil, now: { now }, calendar: cal)
        store.upsert(AlarmRecord(id: id, hour: 7, minute: 30, label: "", repeat: .daily, enabled: true))
        let runtime = AlarmRuntimeState()
        _ = runtime.apply(system: [FakeSystemAlarm.make(id: id, state: .alerting)], local: store.alarms, now: now)

        let hant = AlarmRinging.model(runtime: runtime, store: store, locale: MxAppLanguage.zhHant.locale,
                                      fallbackTitle: "鬧鐘")
        let en = AlarmRinging.model(runtime: runtime, store: store, locale: TestClock.en, fallbackTitle: "Alarm")
        #expect(hant?.label == "鬧鐘")
        #expect(en?.label == "Alarm")
    }
}
