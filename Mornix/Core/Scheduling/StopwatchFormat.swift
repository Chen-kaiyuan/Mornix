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

    /// The elapsed time as a sentence VoiceOver can read aloud, in `locale`
    /// — "3 minutes, 23 seconds" / "3分钟23秒钟".
    ///
    /// The audit flags "03:23.10" as *not human-readable*: a run of digits and
    /// punctuation is announced digit by digit ("zero three two three one
    /// zero"), which is no way to read a time. The system formats the
    /// duration, so the wording follows the app's language with no key of
    /// its own. The hundredths are left out on purpose: they change a
    /// hundred times a second while running, and a screen-reader user gets
    /// the useful part from the seconds.
    static func spoken(_ duration: Duration, locale: Locale) -> String {
        duration.formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide, maximumUnitCount: 2)
                .locale(locale)
        )
    }
}
