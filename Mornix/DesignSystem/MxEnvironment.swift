import SwiftUI

/// What every feature view reads from the environment: the language and hour
/// cycle in effect (brief §4.7 — "制式通过环境值驱动所有时间格式化").
///
/// Both are set at the root from `AppSettings`, so changing a setting in the
/// Settings page re-renders every time string in the app immediately.
struct MxEnvironmentValues {
    var language: MxAppLanguage = .en
    var hourCycle: HourCycle = .h24
}

private struct MxEnvironmentKey: EnvironmentKey {
    static let defaultValue = MxEnvironmentValues()
}

extension EnvironmentValues {
    var mx: MxEnvironmentValues {
        get { self[MxEnvironmentKey.self] }
        set { self[MxEnvironmentKey.self] = newValue }
    }
}

/// Text helpers bound to a language and an hour cycle.
struct MxText {
    let language: MxAppLanguage
    let hourCycle: HourCycle

    var locale: Locale { language.locale }

    /// A localised string from the app's table, in the selected language.
    func string(_ key: String) -> String { language.string(key, in: .main) }

    /// A time of day through `TimeFormat` (brief §4.8).
    func time(_ hour: Int, _ minute: Int) -> String {
        TimeFormat.string(hour: hour, minute: minute, cycle: hourCycle, locale: locale)
    }

    /// Convenience for views: `MxText(environment.mx)`.
    init(_ env: MxEnvironmentValues) {
        language = env.language
        hourCycle = env.hourCycle
    }
}

/// `Text(key)` resolved in the app's selected language.
struct MxLocalizedText: View {
    let key: String
    @Environment(\.mx.language) private var language

    var body: some View {
        Text(language.string(key, in: .main))
    }
}

/// A clock time whose digits and AM/PM are styled separately.
///
/// en 12h: `7:00` + smaller `AM`    zh 12h: `上午 7:00` (one run)    24h: `07:00`
struct MxTimeText: View {
    let hour: Int
    let minute: Int
    /// Type token of the digits (DESIGN.md §3), e.g. `display-clock`.
    let token: String

    @Environment(\.mx) private var env

    var body: some View {
        let text = MxText(env)
        let parts = TimeFormat.parts(hour: hour, minute: minute, cycle: text.hourCycle, locale: text.locale)
        if let period = parts.period, !parts.periodFirst {
            // The AM/PM run is set smaller than the digits (DESIGN.md §8:
            // 0.55× for the alarm row's 56pt time, 22pt; 17pt elsewhere).
            // Interpolation rather than `Text + Text`, deprecated from iOS 26.
            Text("\(Text(verbatim: parts.digits))\(Text(verbatim: " "))\(Text(verbatim: period).font(.system(size: Self.periodSize(for: token), weight: .regular)))")
                .mxType(token)
        } else {
            Text(verbatim: parts.rendered)
                .mxType(token)
        }
    }

    static func periodSize(for token: String) -> CGFloat {
        switch token {
        // 22pt for the alarm row's 56pt time, 36pt for the ringing page's
        // 88pt (the design's `.ring-time small`).
        case "display-clock": 22
        case "display-ring": 36
        // 16.5pt for the world clock's 30pt time: 30 × 0.55 = 16.5
        // (DESIGN.md §8, AM/PM inline at 0.55×). Left at 16.5 rather than
        // rounded: the brief's "≈ 17pt" is the same product rounded for
        // reading, and 16.5 needs no rounding.
        case "display-city": 16.5
        default: 17
        }
    }
}
