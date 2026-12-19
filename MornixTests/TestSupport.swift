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

/// A colour of the app's asset catalogue, resolved for one appearance, and
/// the WCAG 2.x contrast between two of them. In the test support so that
/// every milestone can assert a text colour's readability the same way
/// (M3: the stopwatch hundredths; M6: the accessibility pass).
enum TestColor {
    /// (red, green, blue, alpha), each 0...1, of the color set `asset` as
    /// it renders in the light or the dark appearance.
    static func rgba(_ asset: String, dark: Bool) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        guard let c = UIColor(named: asset, in: Bundle.main, compatibleWith: traits) else {
            fatalError("color set \(asset) did not resolve from the app bundle")
        }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }

    /// WCAG 2.x relative luminance of an opaque colour (the alpha is not
    /// part of the formula; pass colours that are already composited).
    static func luminance(_ c: (CGFloat, CGFloat, CGFloat, CGFloat)) -> Double {
        func channel(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(Double(c.0)) + 0.7152 * channel(Double(c.1)) + 0.0722 * channel(Double(c.2))
    }

    /// WCAG 2.x contrast ratio of `a` over `b`: 1 … 21. Symmetric.
    static func contrast(_ a: (CGFloat, CGFloat, CGFloat, CGFloat),
                         _ b: (CGFloat, CGFloat, CGFloat, CGFloat)) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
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

    /// The M3 environment objects, for a view hosted outside the app tree.
    ///
    /// `WorldClockStore` seeds the four default cities on first use, so the
    /// hosted world clock page is the default 4-city page. Both objects are
    /// given throwaway defaults in a suite that is emptied first, as the
    /// logic tests do: the hosted page must not show what an earlier test
    /// or an earlier run left behind.
    @MainActor
    func m3TestEnvironment() -> some View {
        func freshDefaults(_ prefix: String) -> UserDefaults {
            let name = "\(prefix)-\(UUID().uuidString)"
            let d = UserDefaults(suiteName: name)!
            d.removePersistentDomain(forName: name)
            return d
        }
        return environment(WorldClockStore(defaults: freshDefaults("mx-tests-m3-host-clock")))
            .environment(Stopwatch(defaults: freshDefaults("mx-tests-m3-host-stopwatch")))
    }
}
