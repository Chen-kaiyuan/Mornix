import Foundation

/// The shape of `alarms.json` — the whole file, as against the one alarm
/// `AlarmRecord` codes (M10-A, 2026-12-24).
///
/// Two shapes are read, one is written:
///
/// - **A bare array** — `[ {…}, {…} ]` — every file written before this
///   change. In it a label equal to a default text ("闹钟" / "鬧鐘" / "Alarm")
///   is the *app's* doing: the editor saved the default text of the moment
///   where an empty label was meant. Those are read as `""`, which is what an
///   unnamed alarm has been stored as since the label change; the word is
///   resolved when shown (`AlarmLabel.display`).
/// - **An object with a version** — `{ "version": 2, "alarms": […] }` — every
///   file written from this change on. Its labels are read **as written**,
///   a "闹钟" among them: the editor no longer fills a default in, so a
///   default text in a versioned file was typed by the user, and is the
///   user's (the user's ruling of 2026-12-24: 「闹钟也需要当做起名了」).
///
/// The version is the whole point: without it a typed "闹钟" and a stored one
/// are the same bytes, and the first build of the label change turned the
/// user's own word into "no name" — which is what brought this type about.
enum AlarmFile {
    /// The version written now. 2: the label change (unnamed = `""`, typed
    /// words kept) is the first change that needed to tell its own files from
    /// the ones before it.
    static let currentVersion = 2

    /// The object as coded. Only `version` and `alarms` are looked at on the
    /// way in; `encode` writes exactly these two keys.
    private struct Object: Codable {
        let version: Int
        let alarms: [AlarmRecord]
    }

    /// Read a file of either shape. Throws on anything else — the caller
    /// starts from an empty list.
    static func decode(_ data: Data, with decoder: JSONDecoder) throws -> [AlarmRecord] {
        let top = try JSONSerialization.jsonObject(with: data)
        // The old shape: a bare array. Its default texts are the app's.
        if top is [Any] {
            return try decoder.decode([AlarmRecord].self, from: data)
                .map { alarm in var migrated = alarm; migrated.label = AlarmLabel.normalize(alarm.label); return migrated }
        }
        // The new shape. A version this build does not know is not guessed at:
        // reading a future file as if it were this one could drop a field,
        // and the next write would make that permanent.
        guard let object = try? decoder.decode(Object.self, from: data) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: [], debugDescription: "alarms.json is neither an array nor a versioned object"))
        }
        guard object.version <= currentVersion else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: [], debugDescription: "alarms.json version \(object.version) is newer than this build's \(currentVersion)"))
        }
        return object.alarms
    }

    /// Write the file in the current shape: the version, then the alarms.
    static func encode(_ alarms: [AlarmRecord], with encoder: JSONEncoder) throws -> Data {
        try encoder.encode(Object(version: currentVersion, alarms: alarms))
    }
}
