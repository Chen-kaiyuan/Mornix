import Foundation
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
