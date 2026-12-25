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
///
/// Dynamic Type (M6): a `display-*` token follows the system text size up to
/// `DynamicTypeSize.mxDisplayCap` — **the caller wraps this view in
/// `MxCappedDynamicType(cap: .mxDisplayCap)`**, because the cap has to be an
/// ancestor for the metrics below to see it (see `MxDynamicType.swift`). The
/// digits and the AM/PM run each carry their own `@ScaledMetric`, resolved in
/// the same (capped) environment, so their ratio never changes.
struct MxTimeText: View {
    let hour: Int
    let minute: Int
    /// Type token of the digits (DESIGN.md §3), e.g. `display-clock`.
    let token: String

    @Environment(\.mx) private var env
    /// The base sizes are set in `init`; the declarations' defaults only let
    /// the code compile (a property wrapper needs a value at its declaration).
    @ScaledMetric(relativeTo: .body) private var digitSize: CGFloat = 0
    /// The AM/PM run's size, scaled by the same factor as the digits.
    @ScaledMetric(relativeTo: .body) private var periodSize: CGFloat = 0

    init(hour: Int, minute: Int, token: String) {
        self.hour = hour
        self.minute = minute
        self.token = token
        let row = MxTypeScale.row(named: token)!
        _digitSize = ScaledMetric(wrappedValue: row.size, relativeTo: .body)
        _periodSize = ScaledMetric(wrappedValue: Self.periodSize(for: token), relativeTo: .body)
    }

    var body: some View {
        let text = MxText(env)
        let parts = TimeFormat.parts(hour: hour, minute: minute, cycle: text.hourCycle, locale: text.locale)
        let row = MxTypeScale.row(named: token)!
        if let period = parts.period, !parts.periodFirst {
            // The AM/PM run is set smaller than the digits (DESIGN.md §8:
            // 0.55× for the alarm row's 56pt time, 22pt; 17pt elsewhere).
            // Interpolation rather than `Text + Text`, deprecated from iOS 26.
            Text("\(Text(verbatim: parts.digits))\(Text(verbatim: " "))\(Text(verbatim: period).font(.system(size: periodSize, weight: .regular)))")
                .font(.system(size: digitSize, weight: row.swiftUIWeight).monospacedDigit())
                .kerning(row.tracking)
                .mxSingleLine()
        } else {
            Text(verbatim: parts.rendered)
                .font(.system(size: digitSize, weight: row.swiftUIWeight).monospacedDigit())
                .kerning(row.tracking)
                .mxSingleLine()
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

#if DEBUG
/// Test hook (M11): the height `AdBannerView` reserves as if an ad of that
/// height had arrived, or `nil` to follow the SDK for real.
///
/// The banner hides until the SDK delivers an ad, and whether it does is
/// neither fast nor deterministic — so a test that wants to check "an ad of
/// N pt reserves exactly N + 8" cannot wait for one. Set this and the banner
/// behaves as though the ad had arrived, without any request being made.
/// Debug only; the environment key does not exist in a Release build.
private struct MxDebugAdBannerHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var mxDebugAdBannerHeight: CGFloat? {
        get { self[MxDebugAdBannerHeightKey.self] }
        set { self[MxDebugAdBannerHeightKey.self] = newValue }
    }
}

extension View {
    /// Makes every `AdBannerView` below reserve `height` as if an ad had
    /// arrived (Debug only). See `mxDebugAdBannerHeight`.
    func debugAdBannerHeight(_ height: CGFloat?) -> some View {
        environment(\.mxDebugAdBannerHeight, height)
    }
}
#endif
