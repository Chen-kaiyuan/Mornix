import SwiftUI
import Testing
@testable import Mornix

/// Type scale (DESIGN.md §3) and spacing (§5) checks.
///
/// Expected values are transcribed from DESIGN.md; `designLine` is the line
/// each row comes from. `MxTypeScale.rows` is the single source the `Font.mx*`
/// properties are built from, so checking the table checks every property.

@Suite("Design tokens · type scale")
struct DesignTypeScaleTests {
    /// (token, size, weight, tracking) — DESIGN.md §3, lines 88–102.
    private static let expected: [(String, CGFloat, Int, CGFloat, Int)] = [
        ("display-ring", 88, 300, -2.5, 88),
        ("display-clock", 56, 300, -1.5, 89),
        ("display-clock-sm", 44, 300, -1, 90),
        ("display-city", 30, 300, -0.4, 91),
        ("title-page", 34, 700, -0.4, 92),
        ("title-sheet", 17, 600, -0.4, 93),
        ("title-summary", 28, 600, -0.3, 94),
        ("body", 17, 400, -0.4, 95),
        ("body-strong", 17, 600, -0.3, 96),
        ("label", 15, 400, -0.2, 97),
        ("caption", 13, 400, -0.1, 98),
        ("caption-strong", 13, 600, -0.1, 99),
        ("micro", 12, 400, 0, 100),
        ("micro-ink3", 11, 400, 0, 101),
        ("wheel", 34, 300, -0.5, 102),
    ]

    @Test("the scale has exactly the 15 DESIGN.md rows, in table order")
    func fifteenRowsInOrder() {
        #expect(MxTypeScale.rows.map(\.token) == Self.expected.map(\.0))
    }

    @Test("size, weight and tracking match DESIGN.md §3")
    func sizeWeightTracking() {
        for (token, size, weight, tracking, line) in Self.expected {
            let row = try! #require(MxTypeScale.row(named: token), "missing row \(token)")
            #expect(row.size == size, "\(token) size (DESIGN.md L\(line))")
            #expect(row.weight == weight, "\(token) weight (DESIGN.md L\(line))")
            #expect(row.tracking == tracking, "\(token) tracking (DESIGN.md L\(line))")
        }
    }

    @Test("each Font.mx* property is built from its own row")
    func propertiesMapToTheirRows() {
        let pairs: [(String, Font)] = [
            ("display-ring", .mxDisplayRing), ("display-clock", .mxDisplayClock),
            ("display-clock-sm", .mxDisplayClockSm), ("display-city", .mxDisplayCity),
            ("title-page", .mxTitlePage), ("title-sheet", .mxTitleSheet),
            ("title-summary", .mxTitleSummary), ("body", .mxBody), ("body-strong", .mxBodyStrong),
            ("label", .mxLabel), ("caption", .mxCaption), ("caption-strong", .mxCaptionStrong),
            ("micro", .mxMicro), ("micro-ink3", .mxMicroInk3), ("wheel", .mxWheel),
        ]
        #expect(pairs.count == 15)
        for (token, actual) in pairs {
            #expect(actual == Font.mx(token), "Font property for \(token) is not built from row \(token)")
        }
    }

    @Test("weight maps to the SwiftUI weight of the same name")
    func weightMapping() {
        let cases: [(Int, Font.Weight)] = [(300, .light), (400, .regular), (500, .medium), (600, .semibold), (700, .bold)]
        for (numeric, ui) in cases {
            let row = MxTypeRow(token: "t", size: 17, weight: numeric, lineHeight: 1, tracking: 0, designLine: 0)
            #expect(Font.system(size: 17, weight: row.swiftUIWeight).monospacedDigit()
                    == Font.system(size: 17, weight: ui).monospacedDigit())
        }
    }

    // MARK: - Rendered measurement (proves size and tracking really apply)

    /// Rendered at 8x, so sizes are quantised to 1/8 pt. That quantum is the
    /// resolution of every width comparison below (see `quantum`).
    private static let renderScale: CGFloat = 8
    private static let quantum: CGFloat = 1 / renderScale

    @MainActor
    private func renderedSize(_ view: some View) -> CGSize {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = Self.renderScale
        return renderer.uiImage!.size
    }

    /// Width of `text` set in the given row via `.mxType` (font + tracking).
    @MainActor
    private func trackedWidth(_ row: MxTypeRow, _ text: String) -> CGFloat {
        renderedSize(Text(verbatim: text).mxType(row.token)).width
    }

    /// Width of the same text with the same font but WITHOUT tracking.
    @MainActor
    private func untrackedWidth(_ row: MxTypeRow, _ text: String) -> CGFloat {
        renderedSize(Text(verbatim: text).font(row.font)).width
    }

    @MainActor
    private func width(_ text: String, size: CGFloat, weight: Font.Weight) -> CGFloat {
        renderedSize(Text(verbatim: text).font(Font.system(size: size, weight: weight).monospacedDigit())).width
    }

    /// The point size really reaches the renderer: the same string set in the
    /// row's font is exactly as wide as `Font.system(size:weight:)` with the
    /// designed numbers, and changes when the size does.
    @Test("rendered text uses the designed point size and weight")
    @MainActor
    func renderedSizeMatchesDesignedNumbers() {
        for (token, size, weight, _, line) in Self.expected {
            let row = MxTypeScale.row(named: token)!
            for sample in ["0", "00:00"] {
                let got = untrackedWidth(row, sample)
                let want = width(sample, size: size, weight: row.swiftUIWeight)
                #expect(abs(got - want) <= 2 * Self.quantum, "\(token) \(sample): \(got) vs \(want) (DESIGN.md L\(line))")
                // one step away from the designed size must differ
                #expect(abs(got - width(sample, size: size + 1, weight: row.swiftUIWeight)) > 2 * Self.quantum,
                        "\(token) \(sample): size \(size) is indistinguishable from \(size + 1) (DESIGN.md L\(line))")
            }
            // weight really applies: the same size in a different weight differs
            let other: Font.Weight = weight == 700 ? .regular : .bold
            #expect(abs(untrackedWidth(row, "00:00") - width("00:00", size: size, weight: other)) > 2 * Self.quantum,
                    "\(token): weight \(weight) is indistinguishable from \(other) (DESIGN.md L\(line))")
        }
    }

    /// SwiftUI's `.kerning(t)` adds `t` after every glyph, so the tracked
    /// width must differ from the untracked one by exactly `t * glyphCount`.
    /// Measured against the same SwiftUI `Text`, so no tolerance is needed.
    @Test("tracking shifts the rendered width by exactly tracking × glyphs")
    @MainActor
    func trackingIsExact() {
        for (token, _, _, tracking, line) in Self.expected {
            let row = MxTypeScale.row(named: token)!
            for sample in ["0", "00:00", "00:00:00"] {
                // Two independently rendered widths → up to two quanta of rounding.
                let delta = trackedWidth(row, sample) - untrackedWidth(row, sample)
                let want = tracking * CGFloat(sample.count)
                #expect(abs(delta - want) <= 2 * Self.quantum,
                        "\(token) '\(sample)': tracking shifted width by \(delta), expected \(want) (DESIGN.md L\(line))")
            }
        }
    }

    @Test("negative tracking tightens and zero tracking changes nothing")
    @MainActor
    func trackingDirection() {
        for (token, _, _, tracking, line) in Self.expected {
            let row = MxTypeScale.row(named: token)!
            let delta = trackedWidth(row, "00:00") - untrackedWidth(row, "00:00")
            if tracking < 0 {
                #expect(delta <= tracking * 5 + 2 * Self.quantum, "\(token) should be tighter by ~\(tracking * 5), got \(delta) (DESIGN.md L\(line))")
            } else {
                #expect(delta == 0, "\(token) has zero tracking and must not change width (DESIGN.md L\(line))")
            }
        }
    }

    @Test("digits are monospaced in every row")
    @MainActor
    func monospacedDigits() {
        for (token, _, _, tracking, line) in Self.expected {
            let narrow = trackedWidth(MxTypeScale.row(named: token)!, "1")
            let wide = trackedWidth(MxTypeScale.row(named: token)!, "0")
            #expect(abs(narrow - wide) <= 2 * Self.quantum, "\(token): '1' is \(narrow) wide but '0' is \(wide) (DESIGN.md L\(line))")
        }
    }
}

@Suite("Design tokens · spacing")
struct DesignSpacingTests {
    /// DESIGN.md §5, lines 182–190.
    private static let expected: [(String, CGFloat, Int)] = [
        ("sp1", 4, 182), ("sp2", 8, 183), ("sp3", 10, 184), ("sp4", 12, 185), ("sp5", 14, 186),
        ("sp6", 16, 187), ("sp7", 20, 188), ("sp8", 24, 189), ("sp10", 32, 190),
    ]

    @Test("sp-1 … sp-10 match DESIGN.md §5")
    func spacingValues() {
        let actual: [(String, CGFloat)] = [
            ("sp1", MxSpacing.sp1), ("sp2", MxSpacing.sp2), ("sp3", MxSpacing.sp3),
            ("sp4", MxSpacing.sp4), ("sp5", MxSpacing.sp5), ("sp6", MxSpacing.sp6),
            ("sp7", MxSpacing.sp7), ("sp8", MxSpacing.sp8), ("sp10", MxSpacing.sp10),
        ]
        #expect(actual.count == 9)
        for ((name, got), (wantName, want, line)) in zip(actual, Self.expected) {
            #expect(name == wantName)
            #expect(got == want, "\(name) should be \(want) (DESIGN.md L\(line)), got \(got)")
        }
    }

    @Test("page margins are 20 / 16")
    func pageMargins() {
        #expect(MxSpacing.pageMargin == 20)
        #expect(MxSpacing.pageMarginNarrow == 16)
    }
}
