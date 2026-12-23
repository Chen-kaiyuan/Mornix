import Foundation
import Observation
import os

/// What the editor collects before saving (brief §3.8).
struct AlarmDraft: Equatable, Sendable {
    var hour: Int
    var minute: Int
    var label: String
    var `repeat`: AlarmRepeat
    var weekdays: Set<Weekday>
    var snooze: Bool
    var snoozeMinutes: Int = AppSettings.defaultSnoozeMinutes
    var sound: AlarmSound
    /// The day a one-time alarm goes on; `nil` for a repeating alarm.
    var targetDate: CalendarDate?
}

/// The alarm collection: the single owner of every add / update / delete and
/// of persistence (brief §3.2, §4.6).
///
/// Storage is one JSON file (`Application Support/Mornix/alarms.json`), read on
/// init and rewritten after every mutation. A corrupt file must not crash: the
/// store starts empty and logs through `os_log`.
///
/// `now` is injected so the business rules that depend on "the current time"
/// (the toggle-on guard, the one-time date resolution) are testable, and so
/// the screenshot matrix can freeze the clock.
@Observable
final class AlarmStore {
    /// All alarms, sorted by time of day ascending (brief §4.1).
    private(set) var alarms: [AlarmRecord] = []

    /// The store's clock and calendar, read on every use so a frozen test clock
    /// still works across a long test.
    let now: () -> Date
    let calendar: Calendar

    private let fileURL: URL?
    private let logger = Logger(subsystem: "com.mornix.app", category: "alarms")
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    /// - Parameters:
    ///   - fileURL: where the JSON lives; `nil` disables persistence (tests).
    ///   - now: the clock; defaults to `Date.now`.
    ///   - calendar: the calendar for all date arithmetic; defaults to the device's.
    init(fileURL: URL?, now: @escaping () -> Date = { Date.now }, calendar: Calendar = .current) {
        self.fileURL = fileURL
        self.now = now
        self.calendar = calendar
        load()
    }

    /// The store the app uses: `Application Support/Mornix/alarms.json`.
    static func live() -> AlarmStore {
        AlarmStore(fileURL: defaultFileURL())
    }

    static func defaultFileURL() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        return base.appendingPathComponent("Mornix", isDirectory: true).appendingPathComponent("alarms.json")
    }

    // MARK: - Reading

    func alarm(id: UUID) -> AlarmRecord? { alarms.first { $0.id == id } }

    /// The alarm that rings next and when, or `nil` when no alarm is active.
    func nextAlarm() -> (alarm: AlarmRecord, date: Date)? {
        alarms
            .compactMap { a in
                NextOccurrenceCalculator.nextOccurrence(of: a, now: now(), calendar: calendar).map { (a, $0) }
            }
            .min { $0.1 < $1.1 }
    }

    // MARK: - Mutating

    /// Insert or replace an alarm as given. The editor goes through `save`
    /// instead, which applies the business rules; this is the raw primitive.
    func upsert(_ record: AlarmRecord) {
        if let i = alarms.firstIndex(where: { $0.id == record.id }) {
            alarms[i] = record
        } else {
            alarms.append(record)
        }
        sortAndPersist()
    }

    /// Delete an alarm. Deleting a missing id is a no-op.
    func delete(id: UUID) {
        alarms.removeAll { $0.id == id }
        persist()
    }

    /// Flip the switch. Returns `false` **without changing anything** when the
    /// alarm cannot be switched on (brief §3.9).
    @discardableResult
    func setEnabled(_ enabled: Bool, id: UUID) -> Bool {
        guard var record = alarm(id: id) else { return false }
        guard enabled else {
            record.enabled = false
            upsert(record)
            return true
        }
        // Switching ON: an alarm with no next occurrence must not silently
        // become "on" — the user would wait for a ring that never comes.
        var probe = record
        probe.enabled = true
        guard NextOccurrenceCalculator.nextOccurrence(of: probe, now: now(), calendar: calendar) != nil else {
            return false
        }
        record.enabled = true
        upsert(record)
        return true
    }

    /// Why an alarm cannot be switched on (brief §3.9), for the toast.
    func blockedReason(for id: UUID) -> BlockedToggleReason? {
        guard let record = alarm(id: id), !record.enabled else { return nil }
        var probe = record
        probe.enabled = true
        guard NextOccurrenceCalculator.nextOccurrence(of: probe, now: now(), calendar: calendar) == nil
        else { return nil }
        if record.repeat == .once {
            return record.rangAt != nil ? .rang : .expired
        }
        return .noRingTime
    }

    /// Why a switched-off alarm refuses to be switched on (brief §3.9).
    enum BlockedToggleReason: Equatable, Sendable {
        /// A one-time alarm that already rang.
        case rang
        /// A one-time alarm whose date has passed.
        case expired
        /// A custom repeat with no weekday selected.
        case noRingTime

        /// Localisation key of the toast text.
        var messageKey: String {
            switch self {
            case .rang: "toast.cannotEnable.rang"
            case .expired: "toast.cannotEnable.expired"
            case .noRingTime: "toast.cannotEnable.noTime"
            }
        }
    }

    // MARK: - Save rules (brief §3.8)

    /// Apply the save rules to a draft and write the result. Returns `nil` —
    /// and changes nothing — for a `custom` repeat with no weekday selected.
    ///
    /// Rules: `enabled` is taken from the existing alarm, or `true` for a new
    /// one (editing never rewrites the switch); `rangAt` is cleared (a save is a
    /// fresh schedule); `weekdays` is derived from the repeat type unless the
    /// repeat is `custom`.
    ///
    /// The one exception to "editing never rewrites the switch" (M10-A): a
    /// one-time alarm that rang and was switched off *by that* — which is the
    /// only way a one-time alarm with `rangAt` set can be off, since the
    /// switch refuses to turn one on (`blockedReason` = `.rang`) — is
    /// switched back on when it is saved as a one-time alarm again. Such a
    /// save gives it a fresh schedule (`rangAt` cleared, a date still ahead:
    /// today's, or tomorrow's through the "Set for tomorrow?" dialog), and a
    /// schedule with the switch off is not scheduled at all — the user was
    /// told "saved" and the alarm would not have rung (seen on the device
    /// with a probe, 2026-12-23: saved, `lastFailure == nil`, the id absent
    /// from the system's list). A switch the *user* turned off
    /// (`rangAt == nil`) is left alone, as before.
    func save(_ draft: AlarmDraft, id: UUID = UUID()) -> AlarmRecord? {
        guard draft.repeat != .custom || !draft.weekdays.isEmpty else { return nil }
        let existing = alarm(id: id)
        var weekdays = draft.weekdays
        if draft.repeat != .custom { weekdays = draft.repeat.impliedWeekdays }
        let record = AlarmRecord(
            id: id,
            hour: draft.hour, minute: draft.minute,
            label: draft.label.trimmingCharacters(in: .whitespacesAndNewlines),
            repeat: draft.repeat, weekdays: weekdays,
            targetDate: draft.repeat == .once ? draft.targetDate : nil,
            enabled: Self.enabledAfterSave(existing: existing, draft: draft),
            snooze: draft.snooze, snoozeMinutes: draft.snoozeMinutes, sound: draft.sound, rangAt: nil)
        upsert(record)
        return record
    }

    /// The switch an alarm has after `save` (see the rules there).
    static func enabledAfterSave(existing: AlarmRecord?, draft: AlarmDraft) -> Bool {
        guard let existing else { return true }
        if !existing.enabled, existing.rangAt != nil, draft.repeat == .once { return true }
        return existing.enabled
    }

    // MARK: - Persistence

    /// Time of day ascending; the id breaks ties so the order never shuffles.
    private static func earlier(_ lhs: AlarmRecord, _ rhs: AlarmRecord) -> Bool {
        (lhs.hour, lhs.minute, lhs.id.uuidString) < (rhs.hour, rhs.minute, rhs.id.uuidString)
    }

    private func sortAndPersist() {
        alarms.sort(by: Self.earlier)
        persist()
    }

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        do {
            alarms = try decoder.decode([AlarmRecord].self, from: data).sorted(by: Self.earlier)
        } catch {
            // A corrupt file must not take the app down: start empty and log.
            alarms = []
            logger.error("alarms.json is unreadable, starting from an empty list: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func persist() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(alarms).write(to: fileURL, options: .atomic)
        } catch {
            logger.error("alarms.json could not be written: \(error.localizedDescription, privacy: .public)")
        }
    }
}
