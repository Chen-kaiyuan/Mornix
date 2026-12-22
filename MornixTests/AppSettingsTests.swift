import Foundation
import Testing
@testable import Mornix

/// `AppSettings` persists every setting (brief M2 review; `AppSettings` had no
/// tests before this). Each test gets its own `UserDefaults` suite so the real
/// settings and the other tests are never touched.
@MainActor
@Suite("AppSettings")
struct AppSettingsTests {
    /// A `UserDefaults` isolated from `.standard` and from every other test.
    private func isolatedDefaults() -> UserDefaults {
        let name = "AppSettingsTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    // MARK: - Defaults

    @Test("a fresh instance starts from the designed defaults")
    func freshDefaults() {
        let settings = AppSettings(defaults: isolatedDefaults())
        #expect(settings.language == .system)
        #expect(settings.hourCycle == .system)
        #expect(settings.appearance == .system)
        #expect(settings.snoozeMinutes == AppSettings.defaultSnoozeMinutes)
        #expect(settings.snoozeMinutes == 9)
    }

    // MARK: - Defaults for a new alarm (M9-C1)

    /// The Settings row is "Default snooze": since M9-C1 its whole meaning is
    /// the length a new alarm starts out with. It follows the setting — a
    /// hard-coded 9 would make the row do nothing.
    @Test("T11: alarmDefaults.snoozeMinutes follows the Settings value")
    func alarmDefaultsFollowSnoozeMinutes() {
        let settings = AppSettings(defaults: isolatedDefaults())
        #expect(settings.alarmDefaults.snoozeMinutes == AppSettings.defaultSnoozeMinutes)
        settings.snoozeMinutes = 20
        #expect(settings.alarmDefaults.snoozeMinutes == 20)
        settings.snoozeMinutes = 5
        #expect(settings.alarmDefaults.snoozeMinutes == 5)
        // The rest of the defaults are unchanged by it.
        #expect(settings.alarmDefaults.snooze == true)
        #expect(settings.alarmDefaults.sound == .system)
    }

    // MARK: - Persistence across instances

    @Test("every setting survives a new instance reading the same defaults")
    func persistsAcrossInstances() {
        let defaults = isolatedDefaults()
        let first = AppSettings(defaults: defaults)
        first.language = .zhHans
        first.hourCycle = .h24
        first.appearance = .dark
        first.snoozeMinutes = 15

        let second = AppSettings(defaults: defaults)
        #expect(second.language == .zhHans)
        #expect(second.hourCycle == .h24)
        #expect(second.appearance == .dark)
        // The regression this guards: M1 clamped `snoozeMinutes` in `didSet`
        // but never wrote it, so 15 came back as the default 9 after a relaunch.
        #expect(second.snoozeMinutes == 15)
    }

    @Test("snooze length is written to the store the moment it is set")
    func snoozeMinutesIsWrittenImmediately() {
        let defaults = isolatedDefaults()
        let settings = AppSettings(defaults: defaults)
        settings.snoozeMinutes = 20
        #expect(defaults.integer(forKey: "settings.snoozeMinutes") == 20)
    }

    // MARK: - Clamping

    @Test("a snooze length outside the range is clamped to 1...30")
    func clampsOutOfRangeValues() {
        let settings = AppSettings(defaults: isolatedDefaults())
        settings.snoozeMinutes = 0
        #expect(settings.snoozeMinutes == 1)
        settings.snoozeMinutes = -5
        #expect(settings.snoozeMinutes == 1)
        settings.snoozeMinutes = 31
        #expect(settings.snoozeMinutes == 30)
        settings.snoozeMinutes = 999
        #expect(settings.snoozeMinutes == 30)
    }

    @Test("the boundaries themselves are kept")
    func keepsBoundaryValues() {
        let settings = AppSettings(defaults: isolatedDefaults())
        settings.snoozeMinutes = 1
        #expect(settings.snoozeMinutes == 1)
        settings.snoozeMinutes = 30
        #expect(settings.snoozeMinutes == 30)
    }

    @Test("a clamped value is what gets persisted, not the raw one")
    func persistsClampedValue() {
        let defaults = isolatedDefaults()
        AppSettings(defaults: defaults).snoozeMinutes = 100
        #expect(defaults.integer(forKey: "settings.snoozeMinutes") == 30)
        #expect(AppSettings(defaults: defaults).snoozeMinutes == 30)
    }

    @Test("a stored value outside the range is clamped when read back")
    func clampsOnRead() {
        let defaults = isolatedDefaults()
        defaults.set(99, forKey: "settings.snoozeMinutes")
        #expect(AppSettings(defaults: defaults).snoozeMinutes == 30)
    }

    @Test("an unknown stored enum value falls back to `.system`")
    func unknownEnumFallsBack() {
        let defaults = isolatedDefaults()
        defaults.set("klingon", forKey: "settings.language")
        defaults.set("25", forKey: "settings.hourCycle")
        defaults.set("sepia", forKey: "settings.appearance")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.language == .system)
        #expect(settings.hourCycle == .system)
        #expect(settings.appearance == .system)
    }
}
