import SwiftUI

/// One row of the type scale table in DESIGN.md §3.
///
/// `designLine` is the DESIGN.md line the row was transcribed from, so the
/// token tests can point at the exact source of every expected value.
struct MxTypeRow: Sendable, Equatable {
    /// CSS token name, e.g. `display-ring`.
    let token: String
    /// Size in pt (the DESIGN.md px value is used as pt).
    let size: CGFloat
    /// Numeric weight: 300 / 400 / 500 / 600 / 700.
    let weight: Int
    /// Line-height as a unitless multiplier.
    let lineHeight: CGFloat
    /// Letter-spacing in pt.
    let tracking: CGFloat
    /// DESIGN.md line this row comes from.
    let designLine: Int

    var swiftUIWeight: Font.Weight {
        switch weight {
        case 300: .light
        case 400: .regular
        case 500: .medium
        case 600: .semibold
        case 700: .bold
        default: preconditionFailure("unsupported weight \(weight)")
        }
    }

    /// Font family, size and weight — without tracking, because SwiftUI's
    /// `Font` has no `kerning` (it is a `View` / `Text` modifier).
    var font: Font {
        Font.system(size: size, weight: swiftUIWeight).monospacedDigit()
    }

    /// A view modifier applying the font *and* its letter-spacing.
    var modifier: MxTypeModifier { MxTypeModifier(row: self) }
}

/// Applies `row.font`, `row.tracking` (via `.kerning`) and monospaced digits.
struct MxTypeModifier: ViewModifier {
    let row: MxTypeRow

    func body(content: Content) -> some View {
        content
            .font(row.font)
            .kerning(row.tracking)
    }
}

extension View {
    /// Typeset `content` with one row of the DESIGN.md §3 scale, including
    /// its letter-spacing, at the row's **fixed** size. This is the
    /// image-safe path (share cards, `ImageRenderer`) and what the token
    /// tests measure. On-screen views use `mxScaledType(_:)`
    /// (`MxDynamicType.swift`), the twin that follows Dynamic Type.
    func mxType(_ token: String) -> some View {
        modifier(MxTypeScale.row(named: token)!.modifier)
    }
}

/// DESIGN.md §3 type scale, in table order.
enum MxTypeScale {
    static let rows: [MxTypeRow] = [
        MxTypeRow(token: "display-ring", size: 88, weight: 300, lineHeight: 1.0, tracking: -2.5, designLine: 88),
        MxTypeRow(token: "display-clock", size: 56, weight: 300, lineHeight: 1.0, tracking: -1.5, designLine: 89),
        MxTypeRow(token: "display-clock-sm", size: 44, weight: 300, lineHeight: 1.0, tracking: -1, designLine: 90),
        MxTypeRow(token: "display-city", size: 30, weight: 300, lineHeight: 1.1, tracking: -0.4, designLine: 91),
        MxTypeRow(token: "title-page", size: 34, weight: 700, lineHeight: 1.15, tracking: -0.4, designLine: 92),
        MxTypeRow(token: "title-sheet", size: 17, weight: 600, lineHeight: 1.3, tracking: -0.4, designLine: 93),
        MxTypeRow(token: "title-summary", size: 28, weight: 600, lineHeight: 1.15, tracking: -0.3, designLine: 94),
        MxTypeRow(token: "body", size: 17, weight: 400, lineHeight: 1.4, tracking: -0.4, designLine: 95),
        MxTypeRow(token: "body-strong", size: 17, weight: 600, lineHeight: 1.3, tracking: -0.3, designLine: 96),
        MxTypeRow(token: "label", size: 15, weight: 400, lineHeight: 1.35, tracking: -0.2, designLine: 97),
        MxTypeRow(token: "caption", size: 13, weight: 400, lineHeight: 1.4, tracking: -0.1, designLine: 98),
        MxTypeRow(token: "caption-strong", size: 13, weight: 600, lineHeight: 1.3, tracking: -0.1, designLine: 99),
        MxTypeRow(token: "micro", size: 12, weight: 400, lineHeight: 1.35, tracking: 0, designLine: 100),
        MxTypeRow(token: "micro-ink3", size: 11, weight: 400, lineHeight: 1.3, tracking: 0, designLine: 101),
        MxTypeRow(token: "wheel", size: 34, weight: 300, lineHeight: 1.0, tracking: -0.5, designLine: 102),
    ]

    static func row(named token: String) -> MxTypeRow? {
        rows.first { $0.token == token }
    }
}

/// Mornix type scale — DESIGN.md §3.
///
/// One static property per row of the table. Pixel values are used as points,
/// every style has `.monospacedDigit()` so ticking digits do not jitter.
///
/// `Font` cannot carry letter-spacing in SwiftUI, so these properties hold
/// family + size + weight only. Apply tracking with `.mxType("token")`, which
/// sets both the font and its `.kerning()`; use it for every row except
/// `micro` / `micro-ink3` (tracking 0).
extension Font {
    /// `display-ring` 88/300 — ringing screen time.
    static let mxDisplayRing = MxTypeScale.row(named: "display-ring")!.font
    /// `display-clock` 56/300 — alarm row time, stopwatch (no hours).
    static let mxDisplayClock = MxTypeScale.row(named: "display-clock")!.font
    /// `display-clock-sm` 44/300 — stopwatch (≥ 1 hour).
    static let mxDisplayClockSm = MxTypeScale.row(named: "display-clock-sm")!.font
    /// `display-city` 30/300 — world clock time.
    static let mxDisplayCity = MxTypeScale.row(named: "display-city")!.font
    /// `title-page` 34/700 — page titles.
    static let mxTitlePage = MxTypeScale.row(named: "title-page")!.font
    /// `title-sheet` 17/600 — sheet and confirmation titles.
    static let mxTitleSheet = MxTypeScale.row(named: "title-sheet")!.font
    /// `title-summary` 28/600 — summary card time.
    static let mxTitleSummary = MxTypeScale.row(named: "title-summary")!.font
    /// `body` 17/400 — settings rows, field values, button text.
    static let mxBody = MxTypeScale.row(named: "body")!.font
    /// `body-strong` 17/600 — city names, alarm labels (bold).
    static let mxBodyStrong = MxTypeScale.row(named: "body-strong")!.font
    /// `label` 15/400 — alarm labels, lap table content.
    static let mxLabel = MxTypeScale.row(named: "label")!.font
    /// `caption` 13/400 — info rows, summary countdown.
    static let mxCaption = MxTypeScale.row(named: "caption")!.font
    /// `caption-strong` 13/600 — active tab label, summary heading.
    static let mxCaptionStrong = MxTypeScale.row(named: "caption-strong")!.font
    /// `micro` 12/400 — tz offset, table header, toast, copyright.
    static let mxMicro = MxTypeScale.row(named: "micro")!.font
    /// `micro-ink3` 11/400 — field captions, the ad identifier.
    static let mxMicroInk3 = MxTypeScale.row(named: "micro-ink3")!.font
    /// `wheel` 34/300 — time picker wheel digits.
    static let mxWheel = MxTypeScale.row(named: "wheel")!.font

    /// Look a row up by CSS token name.
    static func mx(_ token: String) -> Font {
        guard let row = MxTypeScale.row(named: token) else {
            preconditionFailure("unknown type token \(token)")
        }
        return row.font
    }
}
