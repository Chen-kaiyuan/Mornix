import Foundation
import SwiftUI
@testable import Mornix

/// Fixed clocks and calendars for the logic tests (brief §6.1).
///
/// Every test passes an explicit `now` and a `Calendar` in a zone that HAS
/// daylight-saving time (America/New_York or Europe/London), never UTC —
/// second-arithmetic bugs are invisible in UTC.
enum TestClock {
    static func calendar(_ zone: String = "America/New_York") -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        return c
    }

    /// A local wall-clock time in the calendar's zone.
    static func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 12, _ mi: Int = 0,
                     zone: String = "America/New_York") -> Date {
        calendar(zone).date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    static let zh = Locale(identifier: "zh_CN")
    static let en = Locale(identifier: "en_US")
}

/// The AlarmKit-backed objects a feature view reads from the environment
/// (M2), on a fake system that never reaches `AlarmManager`.
///
/// `@Environment(SomeObservable.self)` traps when the object is missing, so a
/// view hosted on its own (`ImageRenderer`, a bare `UIHostingController`) must
/// be given them — as the app's root does.
@MainActor
enum TestAlarmEnvironment {
    static func make(store: AlarmStore) -> (authorization: AlarmAuthorization,
                                            scheduler: AlarmScheduler,
                                            runtime: AlarmRuntimeState) {
        let fake = FakeAlarmScheduler()
        return (
            AlarmAuthorization(system: fake),
            AlarmScheduler(store: store, system: fake, strings: { .english }, snoozeMinutes: { 9 }),
            AlarmRuntimeState()
        )
    }
}

extension View {
    /// The M2 environment objects, for a view hosted outside the app tree.
    @MainActor
    func m2TestEnvironment(store: AlarmStore) -> some View {
        let env = TestAlarmEnvironment.make(store: store)
        return environment(env.authorization)
            .environment(env.scheduler)
            .environment(env.runtime)
    }
}
