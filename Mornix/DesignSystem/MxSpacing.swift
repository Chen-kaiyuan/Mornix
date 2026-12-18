import Foundation

/// Mornix spacing scale — DESIGN.md §5.
///
/// Base unit 4. Allowed values: 4 / 8 / 10 / 12 / 14 / 16 / 20 / 24 / 32.
/// One constant per `sp-N` token; `pageMargin` values are the horizontal
/// page insets (20, or 16 on narrow screens ≤ 375pt).
enum MxSpacing {
    /// `sp-1` 4 — icon/text gap.
    static let sp1: CGFloat = 4
    /// `sp-2` 8 — title to subtitle.
    static let sp2: CGFloat = 8
    /// `sp-3` 10 — between cards.
    static let sp3: CGFloat = 10
    /// `sp-4` 12 — between buttons.
    static let sp4: CGFloat = 12
    /// `sp-5` 14 — card vertical padding.
    static let sp5: CGFloat = 14
    /// `sp-6` 16 — card horizontal padding.
    static let sp6: CGFloat = 16
    /// `sp-7` 20 — page horizontal margin.
    static let sp7: CGFloat = 20
    /// `sp-8` 24 — between sections.
    static let sp8: CGFloat = 24
    /// `sp-10` 32 — empty-state padding, space above the stopwatch digits.
    static let sp10: CGFloat = 32

    /// Page left/right margin on regular widths.
    static let pageMargin: CGFloat = 20
    /// Page left/right margin on compact widths (≤ 375pt).
    static let pageMarginNarrow = 16
}
