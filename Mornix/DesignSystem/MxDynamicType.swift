import SwiftUI

/// Dynamic Type (M6, DESIGN.md §8): the three rules of the type scale, in
/// one file.
///
///   Rule 1 — `display-ring`, `display-clock`, `display-clock-sm`,
///   `display-city`: follow the system text size up to 1.5×, then stay fixed.
///   A `@ScaledMetric` font inside `MxCappedDynamicType(cap: .accessibility1)`.
///
///   Rule 2 — every other row (`title-*`, `body`, `body-strong`, `label`,
///   `caption`, `caption-strong`, `micro`, `micro-ink3`): follow the system
///   text size without a limit. A `@ScaledMetric` font, no cap.
///
///   Rule 3 — `wheel`: never scales. The fixed `Font.mxWheel`, unchanged.
///
///   Icons — an `Image(systemName:)` keeps its fixed `.font(.system(size:))`.
///   An SF Symbol is not text: its accessible name is the enclosing
///   control's `accessibilityLabel`, which VoiceOver reads at the user's own
///   size, and the glyphs sit in fixed 44pt hit frames (the "+" circle, the
///   stepper buttons, the chevrons). A glyph that grew with the text size
///   would outgrow those frames. Listed site by site in the M6 report.
///
/// `Font` is a value and `@ScaledMetric` is a view property, so the scaled
/// path is a *view modifier* (`mxScaledType`, `mxScaledFont`) and not a
/// `Font.mx*` property. `Font.mx(…)` / `.mxType(_:)` stay the fixed,
/// image-safe path: `ImageRenderer` (the share cards) and the token tests
/// keep using them.
///
/// Why the cap is a container and not a modifier on the text: `@ScaledMetric`
/// resolves when the owning view's `body` is evaluated, from the environment
/// *above* that view. A `.dynamicTypeSize(…)` modifier applied at or below
/// the view is too late — measured, the clamp did nothing (brief §2.2, probes
/// D and F). Only an ancestor that reads `\.dynamicTypeSize` and rewrites it
/// for its subtree clamps (probe G). That ancestor is `MxCappedDynamicType`.
struct MxCappedDynamicType<Content: View>: View {
    /// The largest text size the subtree is typeset for.
    let cap: DynamicTypeSize
    @Environment(\.dynamicTypeSize) private var current
    @ViewBuilder let content: () -> Content

    var body: some View {
        content().environment(\.dynamicTypeSize, min(current, cap))
    }
}

extension DynamicTypeSize {
    /// The cap of rule 1. `.accessibility1` (AXM) scales the body text style
    /// to 1.55× — the nearest step to the design's 1.5× (measured table in
    /// the M6 report). Sizes above it render the display digits unchanged.
    static let mxDisplayCap: DynamicTypeSize = .accessibility1
}

/// Applies one row's font, scaled with Dynamic Type, and its letter-spacing.
struct MxScaledTypeModifier: ViewModifier {
    let row: MxTypeRow
    /// The base size is set in `init`; the declaration's default only lets the
    /// memberwise initialiser compile.
    @ScaledMetric(relativeTo: .body) private var scaledSize: CGFloat = 0

    init(row: MxTypeRow) {
        self.row = row
        _scaledSize = ScaledMetric(wrappedValue: row.size, relativeTo: .body)
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: scaledSize, weight: row.swiftUIWeight).monospacedDigit())
            .kerning(row.tracking)
    }
}

/// A font of a given base size and weight that scales with Dynamic Type —
/// the path for the fonts that bypass the type scale (`.font(.system(size:))`),
/// so the rendered size at `.large` is unchanged and it grows afterwards.
struct MxScaledFont: ViewModifier {
    let weight: Font.Weight
    let monospacedDigit: Bool
    /// The base size is set in `init`; the declaration's default only lets the
    /// memberwise initialiser compile.
    @ScaledMetric(relativeTo: .body) private var scaledSize: CGFloat = 0

    init(size: CGFloat, weight: Font.Weight, monospacedDigit: Bool = false) {
        self.weight = weight
        self.monospacedDigit = monospacedDigit
        _scaledSize = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    func body(content: Content) -> some View {
        let base = Font.system(size: scaledSize, weight: weight)
        content.font(monospacedDigit ? base.monospacedDigit() : base)
    }
}

extension View {
    /// Typeset `content` in one row of the DESIGN.md §3 scale, including its
    /// letter-spacing, **scaled with Dynamic Type**. The on-screen twin of
    /// `.mxType(_:)`, which stays fixed (images, tests).
    ///
    /// A display row follows the system size without a limit here; rule 1's
    /// cap is applied by wrapping the call site in `MxCappedDynamicType`.
    func mxScaledType(_ token: String) -> some View {
        modifier(MxScaledTypeModifier(row: MxTypeScale.row(named: token)!))
    }

    /// A font of base `size` that follows the system text size. Replaces
    /// `.font(.system(size: weight:))` on screen; at `.large` it renders
    /// exactly the same.
    func mxScaledFont(size: CGFloat, weight: Font.Weight, monospacedDigit: Bool = false) -> some View {
        modifier(MxScaledFont(size: size, weight: weight, monospacedDigit: monospacedDigit))
    }

    /// One line, never wrapped; wider than its container, it shrinks as a
    /// whole (down to 0.6) instead of breaking at a space.
    ///
    /// For a time that is digits and an AM/PM run in one `Text`: at
    /// `.accessibility1` on the SE the ringing page's "7:30 AM" — 88 × 1.55pt
    /// digits — was wider than the page, and SwiftUI broke the line at the
    /// space, leaving "AM" alone on a second line under the "7" (measured,
    /// the M6 report §Layout obligations). A time is read as one token; the
    /// design's rule for a button label (single line, `minimumScaleFactor`)
    /// is the right one here too.
    func mxSingleLine(minimumScaleFactor: CGFloat = 0.6) -> some View {
        lineLimit(1)
            .minimumScaleFactor(minimumScaleFactor)
    }
}
