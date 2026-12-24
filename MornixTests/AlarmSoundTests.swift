import ActivityKit
import Foundation
import Testing
@testable import Mornix

/// M9-C2: six alarm sounds of the app's own, shipped in
/// `Mornix/Resources/Sounds` and handed to AlarmKit by
/// `AlarmSound.bundleFileName`.
///
/// `AlertSound` is `Equatable` and `Sendable` and has no public property to
/// read a name back from, so a sound is only ever compared with `==`.
@MainActor
@Suite("AlarmSound")
struct AlarmSoundTests {
    private static let ordered: [AlarmSound] = [.system, .dawn, .chime, .birdsong, .sunrise, .cockcrow, .breeze]

    private func makeScheduler() -> AlarmScheduler {
        let store = AlarmStore(fileURL: nil, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: TestClock.calendar())
        return AlarmScheduler(store: store, system: FakeAlarmScheduler(), strings: { .english }, snoozeMinutes: { 9 })
    }

    /// T1: `allCases` is the editor's order — the sound list's rows (a
    /// `Menu` before M10-B) — default first, then the six in the brief's
    /// order — and it is exactly these seven.
    @Test("allCases is the editor's order: the default, then the six")
    func allCasesOrder() {
        #expect(AlarmSound.allCases == Self.ordered)
        #expect(AlarmSound.allCases.count == 7)
    }

    /// T2: every case's `nameKey` follows its raw value, and every case but
    /// `.system` names a bundle file by that raw value, with no extension.
    @Test("nameKey and bundleFileName follow the raw value")
    func nameKeyAndBundleFileName() {
        #expect(AlarmSound.system.nameKey == "sound.system")
        #expect(AlarmSound.system.bundleFileName == nil)
        for sound in [AlarmSound.dawn, .chime, .birdsong, .sunrise, .cockcrow, .breeze] {
            #expect(sound.nameKey == "sound.\(sound.rawValue)", "\(sound) nameKey")
            #expect(sound.bundleFileName == sound.rawValue, "\(sound) bundleFileName")
            // The name carries no extension. That `AlertSound.named` wants it
            // this way is the convention of its sibling `UNNotificationSound`,
            // not something Apple documents — device acceptance item.
            #expect(sound.bundleFileName?.hasSuffix(".caf") == false, "\(sound) must not carry the extension")
        }
    }

    /// T3: the six files are in the app bundle, found the way
    /// `AlertSound.named(_:)` is asked to find them — by the bare name, with
    /// the `caf` extension. The test target runs inside the app process, so
    /// `Bundle.main` is the app's bundle. This is the unit-level evidence
    /// that C2-1 put them there; whether the system plays them is a device
    /// acceptance item (see docs/reports/m9c2-report.md).
    @Test("the six sound files are in the app bundle")
    func sixFilesAreInTheBundle() throws {
        for sound in [AlarmSound.dawn, .chime, .birdsong, .sunrise, .cockcrow, .breeze] {
            let file = try #require(sound.bundleFileName, "\(sound) names no file")
            let url = Bundle.main.url(forResource: file, withExtension: "caf")
            #expect(url != nil, "\(file).caf is not in Bundle.main")
        }
        // `.system` ships no file of its own: the default is the system's.
        #expect(Bundle.main.url(forResource: "system", withExtension: "caf") == nil)
    }

    /// T4: `Codable` is the `String` raw value. An `alarms.json` written
    /// before this milestone carries only `"system"`, and still decodes; a
    /// new value round-trips.
    @Test("old JSON with \"system\" still decodes, and so does a new value")
    func codable() throws {
        func decode(_ json: String) throws -> AlarmSound {
            try JSONDecoder().decode(AlarmSound.self, from: Data(json.utf8))
        }
        #expect(try decode("\"system\"") == .system)
        #expect(try decode("\"cockcrow\"") == .cockcrow)
        #expect(try decode("\"birdsong\"") == .birdsong)
        // A whole record as the app wrote it before M9-C2 (no new keys), and
        // one with a new sound.
        let old = """
        {"id":"11111111-1111-1111-1111-111111111111","hour":7,"minute":0,"label":"Work",
         "repeat":"daily","weekdays":[],"enabled":true,"snooze":true,"sound":"system"}
        """
        let record = try JSONDecoder().decode(AlarmRecord.self, from: Data(old.utf8))
        #expect(record.sound == .system)
        let data = try JSONEncoder().encode(AlarmSound.breeze)
        #expect(String(data: data, encoding: .utf8) == "\"breeze\"")
    }

    /// T5: `.system` is AlarmKit's `.default` — no file is named for it.
    @Test("the system sound maps to AlertSound.default")
    func systemMapsToDefault() throws {
        let parts = try makeScheduler().configurationParts(
            for: AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily, sound: .system))
        #expect(parts.sound == .default)
    }
}
