import Foundation
import Testing
@testable import Mornix

/// `AlarmStore`: save rules, the toggle guard, JSON persistence and deletion
/// (brief §3.8, §3.9, §4.6, §6.1 "存储与保存").
@Suite("AlarmStore")
struct AlarmStoreTests {
    private let cal = TestClock.calendar()
    /// Fixed "now": Monday 2026-01-05 15:00 New York.
    private let now = TestClock.date(2026, 1, 5, 15, 0)

    private func makeStore(fileURL: URL? = nil) -> AlarmStore {
        AlarmStore(fileURL: fileURL, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal)
    }

    private func tempFile() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mornix-tests-\(UUID().uuidString)", isDirectory: true)
        return dir.appendingPathComponent("alarms.json")
    }

    private func draft(hour: Int, _ minute: Int = 0, repeat: AlarmRepeat = .daily,
                       weekdays: Set<Weekday> = [], targetDate: CalendarDate? = nil,
                       label: String = "晨会") -> AlarmDraft {
        AlarmDraft(hour: hour, minute: minute, label: label, repeat: `repeat`, weekdays: weekdays,
                   snooze: true, sound: .system, targetDate: targetDate)
    }

    // MARK: - Save rules

    @Test("a new alarm is saved switched on")
    func newAlarmIsEnabled() {
        let store = makeStore()
        let saved = store.save(draft(hour: 7))
        #expect(saved?.enabled == true)
        #expect(store.alarms.count == 1 && store.alarms[0].enabled == true)
    }

    @Test("saving an edited alarm that was switched off leaves it switched off")
    func editingDisabledAlarmStaysDisabled() {
        let store = makeStore()
        let first = store.save(draft(hour: 7))!
        #expect(store.setEnabled(false, id: first.id))

        var edited = draft(hour: 8)
        edited.label = "renamed"
        let second = store.save(edited, id: first.id)
        #expect(second?.id == first.id)
        #expect(second?.enabled == false, "editing must not rewrite the switch state")
        #expect(second?.label == "renamed")
        #expect(store.alarms.count == 1)
    }

    // MARK: - M10-A: a one-time alarm that rang, edited and saved again

    /// The record as `AlarmRuntimeState.apply` leaves a one-time alarm that
    /// rang: switched off, `rangAt` set. (The switch refuses to turn it back
    /// on — `rangCannotBeEnable` — so this shape can only come from ringing.)
    private func rangOff(_ id: UUID, hour: Int = 7, minute: Int = 0) -> AlarmRecord {
        AlarmRecord(id: id, hour: hour, minute: minute, label: "x", repeat: .once,
                    targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                    enabled: false, rangAt: TestClock.date(2026, 1, 5, 7))
    }

    /// M10-A — seen on the device with a probe on 2026-12-23, while tracing
    /// the user's 「已存在的闹钟改设置后保存不了」 (the probe showed a save that
    /// *succeeds* on this path; whether it is the path the user took is not
    /// known — a defect either way): editing an alarm that rang and
    /// confirming "Set for tomorrow?" said "saved" and closed the editor —
    /// and left the switch off, so nothing was scheduled and the alarm would
    /// not have rung. The save is a fresh schedule; the switch must come
    /// back with it.
    @Test("M10-A: a one-time alarm that rang, saved again for tomorrow, is switched back on")
    func rangAlarmSavedForTomorrowIsEnabledAgain() {
        let store = makeStore()
        let id = UUID()
        store.upsert(rangOff(id))
        #expect(store.alarm(id: id)?.enabled == false)

        // The draft `commit(targetDate:)` builds after "Set for tomorrow?".
        let again = store.save(draft(hour: 7, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        #expect(again?.enabled == true, "the alarm was given a fresh schedule; it must be switched on to ring")
        #expect(again?.rangAt == nil, "the save is a fresh schedule")
        #expect(again?.targetDate == CalendarDate(year: 2026, month: 1, day: 6))
        #expect(store.alarm(id: id)?.enabled == true)
    }

    /// The same through the other door: the time is moved to one still ahead
    /// today, so no dialog comes up and the save goes straight through.
    @Test("M10-A: a one-time alarm that rang, moved to a time still ahead today, is switched back on")
    func rangAlarmMovedToTodayIsEnabledAgain() {
        let store = makeStore()
        let id = UUID()
        store.upsert(rangOff(id))
        let again = store.save(draft(hour: 18, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 5)), id: id)
        #expect(again?.enabled == true)
        #expect(store.nextAlarm()?.alarm.id == id, "it rings again: 18:00 today is ahead of the frozen 15:00")
    }

    /// The rule does not reach a switch the *user* turned off: a one-time
    /// alarm that never rang, switched off by hand, stays off through an
    /// edit — the brief's 「编辑不改写用户未碰的字段：开关状态」.
    @Test("M10-A: a one-time alarm the USER switched off (never rang) stays off through an edit")
    func userSwitchedOffAlarmStaysOff() {
        let store = makeStore()
        let first = store.save(draft(hour: 7, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 6)))!
        #expect(store.setEnabled(false, id: first.id))
        let again = store.save(draft(hour: 7, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: first.id)
        #expect(again?.enabled == false, "rangAt is nil: the user turned this one off, and editing keeps it so")
        #expect(again?.rangAt == nil)
    }

    /// The edge of the ruling, pinned so it is known and not silent: a
    /// one-time alarm the *user* switched off, then left until its moment
    /// passed, is the same shape as "expired, never rang" (`rangAt == nil`,
    /// moment past, off) — nothing tells the two apart. So saving an edit of
    /// it switches it on too. Ruled acceptable by the user on 2026-12-24
    /// (「都自动打开」).
    @Test("M10-A: a one-time alarm the USER switched off whose moment has passed, comes back on — same shape as expired")
    func userSwitchedOffAlarmWhoseMomentPassedComesBackOn() {
        let store = makeStore()
        // Saved for today 07:00; "now" is today 15:00, so the moment is past.
        let first = store.save(draft(hour: 7, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 5)))!
        #expect(store.setEnabled(false, id: first.id))
        #expect(store.blockedReason(for: first.id) == .expired, "the app calls this expired, and refuses to switch it on")
        #expect(!store.setEnabled(true, id: first.id), "which is why editing is the only way to use it again")
        let again = store.save(draft(hour: 7, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: first.id)
        #expect(again?.enabled == true, "same shape as expired: the save switches it on")
        #expect(again?.targetDate == CalendarDate(year: 2026, month: 1, day: 6))
    }

    /// A repeating alarm the user switched off stays off too — the new rule
    /// is about `rangAt`, which only a one-time alarm ever has.
    @Test("M10-A: a switched-off repeating alarm stays off through an edit (unchanged)")
    func switchedOffRepeatingAlarmStaysOff() {
        let store = makeStore()
        let first = store.save(draft(hour: 7, repeat: .daily))!
        #expect(store.setEnabled(false, id: first.id))
        let again = store.save(draft(hour: 8, repeat: .daily), id: first.id)
        #expect(again?.enabled == false)
    }

    /// The user's ruling of 2026-12-24 (「都自动打开」): a rang one-time alarm
    /// turned into a repeating one comes back on as well — the ring, not
    /// the user, switched it off, whatever it is saved as next.
    ///
    /// The record's confirmed date is *still ahead* (the `blocked` seed's
    /// "Rang" row), so it is the ring alone that makes the alarm
    /// unswitchable — a mutation that scopes the rule to a save as one-time
    /// is caught here and nowhere else.
    @Test("M10-A: a one-time alarm that rang, turned into a repeating one, is switched back on too")
    func rangAlarmTurnedRepeatingIsEnabledAgain() {
        let store = makeStore()
        let id = UUID()
        store.upsert(AlarmRecord(id: id, hour: 7, minute: 0, label: "x", repeat: .once,
                                 targetDate: CalendarDate(year: 2026, month: 1, day: 6),
                                 enabled: false, rangAt: TestClock.date(2026, 1, 5, 7)))
        #expect(store.blockedReason(for: id) == .rang, "rang outranks expired: this is the rang shape")
        let again = store.save(draft(hour: 7, repeat: .daily), id: id)
        #expect(again?.enabled == true, "rang + off: the ring switched it off, so the save switches it back on")
        #expect(again?.rangAt == nil)
        #expect(store.alarm(id: id)?.enabled == true)
    }

    /// The other shape the user ruled on: a one-time alarm that expired
    /// without ringing and is off, saved again (after "Set for tomorrow?"),
    /// comes back on. `-mxSeed blocked`'s "Expired" row is this shape.
    @Test("M10-A: a one-time alarm that expired without ringing, saved again, is switched back on")
    func expiredAlarmSavedAgainIsEnabledAgain() {
        let store = makeStore()
        let id = UUID()
        store.upsert(AlarmRecord(id: id, hour: 7, minute: 0, label: "x", repeat: .once,
                                 targetDate: CalendarDate(year: 2026, month: 1, day: 3),
                                 enabled: false, rangAt: nil))
        let again = store.save(draft(hour: 7, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: id)
        #expect(again?.enabled == true, "expired + off: the switch could not be turned on by hand")
        #expect(store.alarm(id: id)?.enabled == true)
    }

    @Test("saving clears rangAt (a save is a fresh schedule)")
    func savingClearsRangAt() {
        let store = makeStore()
        let rang = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .once,
                               targetDate: CalendarDate(year: 2026, month: 1, day: 5),
                               enabled: false, rangAt: TestClock.date(2026, 1, 5, 7))
        store.upsert(rang)
        #expect(store.alarm(id: rang.id)?.rangAt != nil)

        let saved = store.save(draft(hour: 7, repeat: .once,
                                     targetDate: CalendarDate(year: 2026, month: 1, day: 6)), id: rang.id)
        #expect(saved?.rangAt == nil)
        #expect(store.alarm(id: rang.id)?.rangAt == nil)
    }

    @Test("a custom repeat with no weekday is not saved")
    func customWithNoWeekdayIsNotSaved() {
        let store = makeStore()
        #expect(store.save(draft(hour: 7, repeat: .custom, weekdays: [])) == nil)
        #expect(store.alarms.isEmpty)
    }

    /// M10-A: an unnamed alarm is stored as `""`, not as the default word.
    /// The editor hands over whatever the field holds; whitespace alone is
    /// the trim's `""`. (Before M10-A the editor filled in the default text
    /// of the moment, which froze an unnamed alarm in one language.)
    @Test("M10-A: an empty or whitespace label is saved as an empty string, never as the default word")
    func emptyLabelIsSavedEmpty() {
        let store = makeStore()
        #expect(store.save(draft(hour: 7, label: ""))?.label == "")
        #expect(store.save(draft(hour: 8, label: "   \n"))?.label == "")
        #expect(store.save(draft(hour: 9, label: "闹钟"))?.label == "闹钟", "a typed default word is still the user's text")
        #expect(store.alarms.map(\.label) == ["", "", "闹钟"])
    }

    @Test("a 'weekdays' repeat derives Monday–Friday; 'weekends' derives Sat+Sun; 'once'/'daily' derive none")
    func weekdaysDerivedFromRepeatType() {
        let store = makeStore()
        let weekdays = store.save(draft(hour: 7, repeat: .weekdays, weekdays: [.sunday]))!
        #expect(weekdays.weekdays == Weekday.workweek, "the stray Sunday is replaced by the derived set")
        let weekends = store.save(draft(hour: 8, repeat: .weekends))!
        #expect(weekends.weekdays == Weekday.weekendDays)
        #expect(store.save(draft(hour: 9, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 6)))?.weekdays == [])
        #expect(store.save(draft(hour: 10, repeat: .daily))?.weekdays == [])
    }

    @Test("a repeating alarm never keeps a target date")
    func repeatingAlarmHasNoTargetDate() {
        let store = makeStore()
        let saved = store.save(draft(hour: 7, repeat: .daily, targetDate: CalendarDate(year: 2026, month: 1, day: 9)))
        #expect(saved?.targetDate == nil)
    }

    @Test("the list is sorted by time of day ascending")
    func listSortedByTime() {
        let store = makeStore()
        _ = store.save(draft(hour: 18))
        _ = store.save(draft(hour: 6, 30))
        _ = store.save(draft(hour: 7))
        #expect(store.alarms.map(\.hour) == [6, 7, 18])
    }

    // MARK: - Toggle guard (brief §3.9)

    @Test("an expired one-time alarm cannot be switched on; it stays off")
    func expiredCannotBeEnabled() {
        let store = makeStore()
        let a = store.save(draft(hour: 7, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 5)))!
        // It was saved "on" but 07:00 today has passed by 15:00; switch it off, then try on.
        store.upsert(AlarmRecord(id: a.id, hour: 7, minute: 0, label: "x", repeat: .once,
                                 targetDate: a.targetDate, enabled: false))
        #expect(!store.setEnabled(true, id: a.id))
        #expect(store.alarm(id: a.id)?.enabled == false, "the switch must not flip")
        #expect(store.blockedReason(for: a.id) == .expired)
    }

    @Test("a one-time alarm that already rang cannot be switched on")
    func rangCannotBeEnabled() {
        let store = makeStore()
        let a = store.save(draft(hour: 7, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 6)))!
        store.upsert(AlarmRecord(id: a.id, hour: 7, minute: 0, label: "x", repeat: .once,
                                 targetDate: a.targetDate, enabled: false, rangAt: TestClock.date(2026, 1, 5, 9)))
        #expect(!store.setEnabled(true, id: a.id))
        #expect(store.alarm(id: a.id)?.enabled == false)
        #expect(store.blockedReason(for: a.id) == .rang)
    }

    @Test("a custom repeat with no weekday cannot be switched on")
    func noWeekdayCannotBeEnabled() {
        let store = makeStore()
        let a = AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .custom, weekdays: [], enabled: false)
        store.upsert(a)
        #expect(!store.setEnabled(true, id: a.id))
        #expect(store.alarm(id: a.id)?.enabled == false)
        #expect(store.blockedReason(for: a.id) == .noRingTime)
    }

    @Test("an alarm with a next occurrence switches on and off normally")
    func normalAlarmToggles() {
        let store = makeStore()
        let a = store.save(draft(hour: 18))!
        #expect(store.setEnabled(false, id: a.id))
        #expect(store.alarm(id: a.id)?.enabled == false)
        #expect(store.blockedReason(for: a.id) == nil)
        #expect(store.setEnabled(true, id: a.id))
        #expect(store.alarm(id: a.id)?.enabled == true)
    }

    // MARK: - Persistence

    @Test("alarms round-trip through JSON unchanged")
    func jsonRoundTrip() {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = makeStore(fileURL: url)
        _ = store.save(draft(hour: 7, repeat: .weekdays))
        _ = store.save(draft(hour: 18, 30, repeat: .custom, weekdays: [.monday, .sunday], label: "周末  alarm \"quoted\""))
        let once = store.save(draft(hour: 6, 15, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 6)))!
        store.upsert(AlarmRecord(id: once.id, hour: 6, minute: 15, label: "x", repeat: .once,
                                 targetDate: once.targetDate, enabled: false, snooze: false,
                                 rangAt: TestClock.date(2026, 1, 5, 6, 15)))

        let reloaded = makeStore(fileURL: url)
        #expect(reloaded.alarms == store.alarms)
    }

    @Test("a corrupt alarms.json falls back to an empty list and does not crash")
    func corruptFileFallsBackToEmpty() {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? "{ this is not json".data(using: .utf8)!.write(to: url)

        let store = AlarmStore(fileURL: url, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal)
        #expect(store.alarms.isEmpty)
        // And the store still works afterwards: the next save replaces the bad file.
        #expect(store.save(draft(hour: 7)) != nil)
        #expect(AlarmStore(fileURL: url, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal).alarms.count == 1)
    }

    @Test("a missing file starts empty; a deleted file is recreated on the next save")
    func missingFileStartsEmpty() {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = makeStore(fileURL: url)
        #expect(store.alarms.isEmpty)
        _ = store.save(draft(hour: 7))
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: - Deletion keeps list and summary in sync

    @Test("deleting an alarm removes its row and moves the summary to the next alarm")
    func deleteSyncsListAndSummary() {
        let store = makeStore()
        let first = store.save(draft(hour: 18))!
        let second = store.save(draft(hour: 19))!
        #expect(store.nextAlarm()?.alarm.id == first.id)

        store.delete(id: first.id)
        #expect(store.alarms.map(\.id) == [second.id])
        #expect(store.nextAlarm()?.alarm.id == second.id)

        store.delete(id: second.id)
        #expect(store.alarms.isEmpty)
        #expect(store.nextAlarm() == nil, "summary must report no next alarm once the list is empty")
    }

    @Test("deleting an unknown id is a no-op")
    func deleteUnknownId() {
        let store = makeStore()
        _ = store.save(draft(hour: 7))
        store.delete(id: UUID())
        #expect(store.alarms.count == 1)
    }

    // MARK: - Summary

    @Test("nextAlarm picks the soonest occurrence among all enabled alarms")
    func nextAlarmPicksSoonest() {
        let store = makeStore()
        let evening = store.save(draft(hour: 18))!
        let later = store.save(draft(hour: 19))!
        let tomorrow = store.save(draft(hour: 7, repeat: .once, targetDate: CalendarDate(year: 2026, month: 1, day: 6)))!
        #expect(store.nextAlarm()?.alarm.id == evening.id, "18:00 today is sooner than 19:00 today and 07:00 tomorrow")
        store.delete(id: evening.id)
        #expect(store.nextAlarm()?.alarm.id == later.id, "19:00 today is still sooner than 07:00 tomorrow")
        store.delete(id: later.id)
        #expect(store.nextAlarm()?.alarm.id == tomorrow.id)
    }

    // MARK: - Snooze length (M9-C1)

    @Test("T9: save writes the draft's snooze length into the record")
    func saveCarriesSnoozeMinutes() {
        let store = makeStore()
        var withLength = draft(hour: 7)
        withLength.snoozeMinutes = 12
        let saved = store.save(withLength)
        #expect(saved?.snoozeMinutes == 12)
        #expect(store.alarm(id: saved?.id ?? UUID())?.snoozeMinutes == 12, "the stored record, not just the return value")
    }

    @Test("T10: a draft without a snooze length saves the default, 9")
    func saveDefaultsSnoozeMinutes() {
        let store = makeStore()
        let saved = store.save(draft(hour: 7))
        #expect(saved?.snoozeMinutes == AppSettings.defaultSnoozeMinutes)
        #expect(saved?.snoozeMinutes == 9)
    }
}
