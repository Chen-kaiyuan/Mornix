import Foundation

/// The stopwatch's time display (brief §5.4): `mm:ss.cc` under an hour,
/// `h:mm:ss.cc` from an hour up. The switch is unconditional.
enum StopwatchFormat {
    /// A formatted elapsed time, split so the view can colour the
    /// hundredths apart from the rest.
    struct Parts: Equatable, Sendable {
        /// `mm:ss` or `h:mm:ss`.
        let main: String
        /// The two hundredth digits, without the dot.
        let hundredths: String
        /// The whole string: `mm:ss.cc` / `h:mm:ss.cc`.
        var rendered: String { "\(main).\(hundredths)" }
        /// Whether the `h:mm:ss.cc` form is used (one hour or more).
        let hasHours: Bool
    }

    /// The elapsed time, to the hundredth of a second.
    ///
    /// Hundredths are truncated, not rounded — a stopwatch shows what has
    /// passed, and the display never runs ahead of the real time. The
    /// hundredth is `attoseconds / 1e16`: one hundredth is 10 ms = 1e16
    /// attoseconds, and `attoseconds` is always below 1e18, so the
    /// quotient is 0…99.
    static func parts(_ duration: Duration) -> Parts {
        let c = duration.components
        let seconds = c.seconds
        let cc = Int(c.attoseconds / 10_000_000_000_000_000)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        let hasHours = h > 0
        let main = hasHours
            ? "\(h):\(String(format: "%02d", m)):\(String(format: "%02d", s))"
            : String(format: "%02d:%02d", m, s)
        return Parts(main: main, hundredths: String(format: "%02d", cc), hasHours: hasHours)
    }

    /// The whole formatted string.
    static func string(_ duration: Duration) -> String {
        parts(duration).rendered
    }
}
