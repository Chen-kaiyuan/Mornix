import Foundation
import Testing
@testable import Mornix

/// `AlarmRecord`'s coding (M9-C1).
///
/// Until M9-C1 the record was a synthesised `Codable` with no coding test at
/// all. The per-alarm `snoozeMinutes` made that the one silent risk of the
/// PR: a synthesised `init(from:)` requires the new key, every `alarms.json`
/// written before it fails to decode, and `AlarmStore.load()` turns a file it
/// cannot decode into an **empty list** — the user's alarms would all be
/// gone, with nothing on screen to say why. The custom decoder, and these
/// tests, are what stand between that and a release.
///
/// The JSON below is the shape the app really writes: the keys were read off
/// an encoding of the pre-M9-C1 `AlarmRecord` with the store's own encoder
/// (`.prettyPrinted, .sortedKeys`, `.iso8601` dates).
@Suite("AlarmRecord coding")
struct AlarmRecordCodingTests {
    /// The decoder `AlarmStore` uses.
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    /// The encoder `AlarmStore` uses.
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    /// An `alarms.json` as an M9-C0 build wrote it: every key the synthesised
    /// `Codable` emitted, and no `snoozeMinutes` (the field did not exist).
    private static let oldJSON = """
        [
          {
            "enabled" : true,
            "hour" : 7,
            "id" : "11111111-1111-1111-1111-111111111111",
            "label" : "Work",
            "minute" : 0,
            "rangAt" : "2026-01-05T08:00:00Z",
            "repeat" : "weekdays",
            "snooze" : true,
            "sound" : "system",
            "targetDate" : {
              "day" : 6,
              "month" : 1,
              "year" : 2026
            },
            "weekdays" : [
              3,
              2
            ]
          }
        ]
        """

    private func oldJSON(snoozeMinutes: String) -> String {
        Self.oldJSON.replacingOccurrences(of: "\"sound\" : \"system\",",
                                          with: "\"snoozeMinutes\" : \(snoozeMinutes),\n            \"sound\" : \"system\",")
    }

    private func decode(_ json: String) throws -> [AlarmRecord] {
        try decoder.decode([AlarmRecord].self, from: Data(json.utf8))
    }

    // MARK: - T1: a file written before M9-C1 still decodes

    @Test("T1: a JSON without snoozeMinutes decodes, every field intact, snoozeMinutes at the default")
    func oldJSONDecodes() throws {
        let alarms = try decode(Self.oldJSON)
        #expect(alarms.count == 1)
        let a = try #require(alarms.first)
        #expect(a.id == UUID(uuidString: "11111111-1111-1111-1111-111111111111"))
        #expect(a.hour == 7)
        #expect(a.minute == 0)
        #expect(a.label == "Work")
        #expect(a.repeat == .weekdays)
        #expect(a.weekdays == [.monday, .tuesday])
        #expect(a.targetDate == CalendarDate(year: 2026, month: 1, day: 6))
        #expect(a.enabled == true)
        #expect(a.snooze == true)
        #expect(a.sound == .system)
        #expect(a.rangAt == Date(timeIntervalSince1970: 1767600000), "the ISO-8601 date, to the second")
        // The field the JSON does not have: the default, which is what the
        // alarm snoozed for when it was saved (the global Settings value).
        #expect(a.snoozeMinutes == AppSettings.defaultSnoozeMinutes)
        #expect(a.snoozeMinutes == 9)
    }

    // MARK: - T2: a file this build writes

    @Test("T2: a JSON with snoozeMinutes 15 decodes to 15")
    func newJSONDecodes() throws {
        let alarms = try decode(oldJSON(snoozeMinutes: "15"))
        #expect(alarms.count == 1)
        #expect(alarms.first?.snoozeMinutes == 15)
    }

    // MARK: - T3: out-of-range values are clamped

    @Test("T3: an out-of-range snoozeMinutes is clamped to snoozeRange: 0 → 1, 99 → 30")
    func outOfRangeIsClamped() throws {
        #expect(try decode(oldJSON(snoozeMinutes: "0")).first?.snoozeMinutes == 1)
        #expect(try decode(oldJSON(snoozeMinutes: "99")).first?.snoozeMinutes == 30)
        #expect(try decode(oldJSON(snoozeMinutes: "-5")).first?.snoozeMinutes == 1)
    }

    // MARK: - T4: round trip, and the key set

    /// Every optional field is given a value: the synthesised `encode(to:)`
    /// leaves a `nil` optional out of the JSON altogether, so only a record
    /// with all of them set encodes under the full key set.
    @Test("T4: a record encodes and decodes back to itself, under exactly the CodingKeys")
    func roundTrip() throws {
        let record = AlarmRecord(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
                                 hour: 9, minute: 30, label: "周末 \"quoted\"",
                                 repeat: .custom, weekdays: [.monday, .sunday],
                                 targetDate: CalendarDate(year: 2026, month: 1, day: 6), enabled: false,
                                 snooze: true, snoozeMinutes: 12,
                                 sound: .system, rangAt: Date(timeIntervalSince1970: 1767600000))
        let data = try encoder.encode(record)
        #expect(try decoder.decode(AlarmRecord.self, from: data) == record)

        // Every stored property is in the JSON. The expected set is read off
        // the record by reflection, not written out here: a hand-written list
        // cannot see a field that was added to the struct and left out of
        // `CodingKeys`, and that is exactly the case to catch. The synthesised
        // `encode(to:)` follows `CodingKeys` and drops such a field on save,
        // and it comes back as its default on load — silently, the way a
        // missing decode would. Neither `==` nor a fixed key list notices
        // (both sides see the default); comparing the struct's properties
        // with the file's keys does.
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let properties = Mirror(reflecting: record).children.compactMap(\.label)
        #expect(!properties.isEmpty, "reflection saw no stored properties; this check has gone blind")
        // The sentinel: a field added to `AlarmRecord` fails here on purpose,
        // so whoever adds it reads this test — and adds it to `CodingKeys`
        // and to `init(from:)` in the same change — before bumping the count.
        #expect(properties.count == 12, "fields: \(properties)")
        #expect(Set(properties) == Set(object.keys),
                "not coded: \(Set(properties).subtracting(object.keys).sorted()); unexpected keys: \(Set(object.keys).subtracting(properties).sorted())")
        #expect(object["snoozeMinutes"] as? Int == 12)

        // The other side of the same fact, pinned: a `nil` optional is left
        // out of the file, as it always was — an old file with no
        // `targetDate` / `rangAt` is the normal case, not a corrupt one.
        let bare = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        let bareObject = try #require(JSONSerialization.jsonObject(with: encoder.encode(bare)) as? [String: Any])
        #expect(bareObject["targetDate"] == nil && bareObject["rangAt"] == nil)
        #expect(try decoder.decode(AlarmRecord.self, from: encoder.encode(bare)) == bare)
    }

    // MARK: - T5: the old file, loaded and saved again, loses nothing

    @Test("T5: old JSON → decode → encode → decode gives the same record both times")
    func oldFileSurvivesARoundTrip() throws {
        let first = try decode(Self.oldJSON)
        let again = try decoder.decode([AlarmRecord].self, from: encoder.encode(first))
        #expect(again == first)
        // And the second file is a current one: it has the key.
        let object = try #require(JSONSerialization.jsonObject(with: encoder.encode(first)) as? [[String: Any]])
        #expect(object.first?["snoozeMinutes"] as? Int == AppSettings.defaultSnoozeMinutes)
    }

    // MARK: - T6 (M10-A): a stored default label is read as empty

    /// Before the label change the editor saved the default text where an
    /// empty label was meant, in whatever language the app was in. The user's
    /// phone held two such alarms (both "闹钟", 2026-12-23). Which is which is
    /// decided by the *file*: a bare array predates the change, so there the
    /// word is the app's → `""`; a versioned object postdates it, so there the
    /// word is the user's → kept (the user's ruling of 2026-12-24).
    @Test("T6: in a BARE-ARRAY file a label equal to a default text ('闹钟' / '鬧鐘' / 'Alarm') decodes as empty")
    func storedDefaultLabelDecodesAsEmpty() throws {
        for stored in ["闹钟", "鬧鐘", "Alarm"] {
            let data = Data(Self.oldJSON.replacingOccurrences(of: "\"label\" : \"Work\",", with: "\"label\" : \"\(stored)\",").utf8)
            let alarms = try AlarmFile.decode(data, with: decoder)
            #expect(alarms.first?.label == "", "\(stored) must decode as empty, got '\(alarms.first?.label ?? "nil")'")
        }
    }

    /// The other half: a label that is not a default text is the user's and
    /// is read as written — including one that merely looks like a default.
    @Test("T6b: any other label decodes as written, including one that only looks like a default")
    func otherLabelsDecodeAsWritten() throws {
        for stored in ["Work", "晨会", "闹钟 ", "alarm", "ALARM"] {
            let data = Data(Self.oldJSON.replacingOccurrences(of: "\"label\" : \"Work\",", with: "\"label\" : \"\(stored)\",").utf8)
            let alarms = try AlarmFile.decode(data, with: decoder)
            #expect(alarms.first?.label == stored)
        }
    }

    /// T4 with an empty label — the shape the label change writes — round-trips: `""`
    /// is coded as `""` and comes back as `""` (it is not dropped from the
    /// file the way a `nil` optional is).
    @Test("T7: an empty label is written as an empty string and read back empty")
    func emptyLabelRoundTrips() throws {
        let record = AlarmRecord(id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                                 hour: 7, minute: 0, label: "", repeat: .daily)
        let data = try encoder.encode(record)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["label"] as? String == "", "the key must be in the file, with an empty value")
        #expect(try decoder.decode(AlarmRecord.self, from: data) == record)
    }

    // MARK: - T8–T10: the file's shape (2026-12-24)

    /// What is written now: an object — the version, then the alarms — never
    /// a bare array again. This is what makes T9 possible.
    @Test("T8: the store writes { version: 2, alarms: [...] } — an object, not a bare array")
    func fileIsWrittenVersioned() throws {
        let record = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily)
        let data = try AlarmFile.encode([record], with: encoder)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any],
                                  "the file must be a JSON object")
        #expect(object["version"] as? Int == AlarmFile.currentVersion)
        #expect((object["alarms"] as? [Any])?.count == 1)
        #expect(Set(object.keys) == ["version", "alarms"], "exactly these two keys, sorted: \(object.keys.sorted())")
        #expect(try AlarmFile.decode(data, with: decoder) == [record])
    }

    /// The user's ruling: a typed 闹钟 is a name. In a versioned file the word
    /// is the user's — the editor no longer fills a default in — and is read
    /// back as typed, shown as typed in every language.
    @Test("T9: in a VERSIONED file a label '闹钟' / '鬧鐘' / 'Alarm' is the user's and decodes as written")
    func typedDefaultWordSurvivesInAVersionedFile() throws {
        for typed in ["闹钟", "鬧鐘", "Alarm"] {
            let record = AlarmRecord(id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                                     hour: 7, minute: 0, label: typed, repeat: .daily)
            let data = try AlarmFile.encode([record], with: encoder)
            let back = try AlarmFile.decode(data, with: decoder)
            #expect(back == [record], "\(typed) must come back as typed, got '\(back.first?.label ?? "nil")'")
            #expect(AlarmLabel.display(back[0].label, language: .zhHant) == typed, "and shown as typed, not resolved")
        }
    }

    /// Neither shape — and a version from a later build — is not guessed at.
    /// The caller starts from an empty list rather than read a file as
    /// something it is not (a misread field would be made permanent by the
    /// next write).
    @Test("T10: a file that is neither shape, or has a newer version, throws rather than decodes")
    func unknownShapeOrNewerVersionThrows() throws {
        for junk in ["{}", "{\"alarms\": []}", "{\"version\": \"two\", \"alarms\": []}", "not json"] {
            #expect(throws: (any Error).self, "\(junk)") { try AlarmFile.decode(Data(junk.utf8), with: decoder) }
        }
        let newer = "{\"version\": \(AlarmFile.currentVersion + 1), \"alarms\": []}"
        #expect(throws: (any Error).self, "a file from a later build") { try AlarmFile.decode(Data(newer.utf8), with: decoder) }
    }
}
