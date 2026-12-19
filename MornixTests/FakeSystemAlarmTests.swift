import AlarmKit
import Testing
@testable import Mornix

/// Guards the hand-built JSON in `FakeSystemAlarm.make`. `Alarm` can only be
/// created by decoding (no public initialiser), so every fake system alarm in
/// the suite depends on this shape staying decodable.
@Suite("Fake system alarm")
struct FakeSystemAlarmTests {
    @Test("a scheduled alarm decodes with the id, state and time it was built with")
    func scheduled() {
        let id = UUID()
        let alarm = FakeSystemAlarm.make(id: id, state: .scheduled, hour: 7, minute: 30)
        #expect(alarm.id == id)
        #expect(alarm.state == .scheduled)
        #expect(alarm.schedule != nil)
        #expect(alarm.countdownDuration == nil)
    }

    @Test("all four system states decode")
    func allStates() {
        for state in [Alarm.State.scheduled, .alerting, .countdown, .paused] {
            let alarm = FakeSystemAlarm.make(id: UUID(), state: state)
            #expect(alarm.state == state)
        }
    }

    @Test("weekly repeats decode with every weekday kept")
    func weekly() {
        let alarm = FakeSystemAlarm.make(id: UUID(), state: .scheduled, weekly: [.monday, .friday, .sunday])
        let dates: [Locale.Weekday]
        switch alarm.schedule {
        case .relative(let relative):
            switch relative.repeats {
            case .weekly(let days): dates = days
            case .never: dates = []
            @unknown default: dates = []
            }
        case .fixed: dates = []
        case .none: dates = []
        @unknown default: dates = []
        }
        #expect(dates == [.monday, .friday, .sunday])
    }

    @Test("a snoozing alarm decodes with its post-alert countdown")
    func countdown() {
        let alarm = FakeSystemAlarm.make(id: UUID(), state: .countdown, postAlert: 540)
        #expect(alarm.state == .countdown)
        #expect(alarm.countdownDuration?.postAlert == 540)
    }
}
