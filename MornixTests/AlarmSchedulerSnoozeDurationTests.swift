import Foundation
import Testing
@testable import Mornix

/// M9-C1: the snooze length a scheduled alarm gets is the alarm's own
/// (`AlarmRecord.snoozeMinutes`), not the Settings value injected into
/// `AlarmScheduler.init`.
///
/// Why this is the PR's one core line: AlarmKit's `AlarmManager.countdown(id:)`
/// takes no duration; the length is fixed once, by
/// `AlarmConfiguration.countdownDuration.postAlert`, when the alarm is
/// scheduled — in `buildParts`. Until M9-C1 that line read the injected
/// global value, so every alarm snoozed alike.
///
/// A file of its own, like `AlarmSchedulerDeleteTests`: the scheduler suite
/// is already organised by brief section, and this is one change to one
/// line, easiest to review on its own.
@MainActor
@Suite("AlarmScheduler snooze duration")
struct AlarmSchedulerSnoozeDurationTests {
    private let cal = TestClock.calendar()

    private func makeStore() -> AlarmStore {
        AlarmStore(fileURL: nil, now: { TestClock.date(2026, 1, 5, 15, 0) }, calendar: cal)
    }

    private func record(snooze: Bool = true, snoozeMinutes: Int) -> AlarmRecord {
        AlarmRecord(hour: 7, minute: 0, label: "x", repeat: .daily, snooze: snooze,
                    snoozeMinutes: snoozeMinutes)
    }

    /// The injected value of every one of these tests: 9, the default. A
    /// scheduler that still read it would give 540 for every alarm here.
    private func makeScheduler(_ store: AlarmStore, injected: Int = 9) -> AlarmScheduler {
        AlarmScheduler(store: store, system: FakeAlarmScheduler(), strings: { .english },
                       snoozeMinutes: { injected })
    }

    // MARK: - T6

    @Test("T6: postAlert is the alarm's own length — 15 min → 900 s — not the injected 9 min")
    func postAlertIsTheAlarmsOwnLength() throws {
        let scheduler = makeScheduler(makeStore())
        let parts = try scheduler.configurationParts(for: record(snoozeMinutes: 15))
        #expect(parts.postAlert == 900)
        #expect(parts.postAlert != 540, "540 is the injected 9 × 60; the alarm says 15")
        #expect(parts.canSnooze)
        // The injected value is not consulted at all: whatever it is, the
        // same alarm gives the same `postAlert`. (The parameter stays on
        // `init` so its 69 call sites do not move.)
        for injected in [1, 30] {
            let other = makeScheduler(makeStore(), injected: injected)
            #expect(try other.configurationParts(for: record(snoozeMinutes: 15)).postAlert == 900,
                    "injected \(injected): the Settings value leaked into the alarm's length")
        }
    }

    // MARK: - T7

    @Test("T7: an alarm without snooze gets no postAlert, whatever its length")
    func noSnoozeMeansNoPostAlert() throws {
        let scheduler = makeScheduler(makeStore())
        for minutes in [1, 9, 15, 30] {
            let parts = try scheduler.configurationParts(for: record(snooze: false, snoozeMinutes: minutes))
            #expect(parts.postAlert == nil, "snooze off, length \(minutes)")
            #expect(!parts.canSnooze, "snooze off, length \(minutes)")
        }
    }

    // MARK: - T8

    @Test("T8: two alarms on one scheduler, one injected value, each keeps its own length")
    func twoAlarmsKeepTheirOwnLengths() throws {
        let scheduler = makeScheduler(makeStore())
        let a = try scheduler.configurationParts(for: record(snoozeMinutes: 5))
        let b = try scheduler.configurationParts(for: record(snoozeMinutes: 30))
        #expect(a.postAlert == 300)
        #expect(b.postAlert == 1800)
        #expect(a.postAlert != b.postAlert)
    }
}
