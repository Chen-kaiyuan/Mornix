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
        for (token, _, _, _, line) in Self.expected {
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

    /// The compact margin reaches the page (DESIGN.md §8: 16 up to 375pt,
    /// 20 from 376pt). A real `MxPageScaffold` is hosted in a container of
    /// each width and the title's leading inset is measured from the pixels
    /// of the laid-out hierarchy — the first column of the page title that
    /// differs from the page background.
    ///
    /// Neither of the brief's two suggested ways works, so this is a third:
    /// the `mx.pageTitle` accessibility identifier is not exposed on any
    /// UIKit view (SwiftUI keeps it in its own accessibility tree), and
    /// `ImageRenderer` renders a page whose root is the `GeometryReader` of
    /// `MxPageScaffold` as bare background. `UIHostingController` is the
    /// layout path of the app, so its committed hierarchy is what is read.
    @Test("the page margin is 16 at 375pt and 20 at 402pt")
    @MainActor
    func pageMarginFollowsTheWidth() {
        for (width, margin) in [(375.0, 16.0), (402.0, 20.0)] {
            let got = titleInset(width: width)
            #expect(got >= margin && got <= margin + 1,
                    "at \(Int(width))pt the title's ink starts \(got)pt from the edge, expected \(Int(margin))pt")
        }
    }

    /// The distance from the container's leading edge to the first ink of
    /// the page title, in points, when the scaffold is hosted in a container
    /// `width` points wide.
    ///
    /// Rendered at 1x on purpose. At a finer scale the reading depends on the
    /// device, not on the layout: the title's first glyph, `A`, is drawn with
    /// anti-aliasing around its text origin, and where the first column
    /// dark enough to count as ink falls is a matter of the bitmap's scale
    /// and the screen's. Measured on one 3x device (M4 review probe):
    /// 1x → 16.0 / 20.0, 2x → 15.5 / 19.5, 3x → 15.67 / 19.67; the same
    /// 2x bitmap on a 2x device (the M3 run) read 16.5 / 20.5. The margin
    /// itself is right in every case (`MxPageLayout.pageMargin(forWidth:)`
    /// is a pure value and `pageMargins` tests it); only the reading moved.
    /// At 1x a pixel is a whole point, so the first ink column is the
    /// origin's own pixel and the reading is `margin` exactly, whatever the
    /// screen.
    ///
    /// The assertion keeps its `margin … margin + 1` window.
    @MainActor
    private func titleInset(width: CGFloat) -> CGFloat {
        let root = MxPageScaffold(titleKey: "tab.alarms", showsAd: false) { Color.red.frame(height: 40) }
            .environment(AlarmStore(fileURL: nil))
            .environment(AppSettings(defaults: UserDefaults(suiteName: "mx-tests-page-margin")!))
            .environment(ToastCenter())
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h24))
        let host = UIHostingController(rootView: root)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return -1
        }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        let box = UIView()
        box.frame = CGRect(x: 0, y: 0, width: width, height: 600)
        container.view.addSubview(box)
        box.addSubview(host.view)
        host.view.frame = box.bounds
        window.rootViewController = container
        window.isHidden = false
        container.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        container.view.layoutIfNeeded()
        guard host.view.frame.width == width else { return -2 }
        // 1x, so the reading does not move with the device's scale (see the
        // doc comment): measured 16.0 / 20.0 on a 3x device.
        let scale: CGFloat = 1
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format)
            .image { _ in host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true) }
        guard let cg = image.cgImage else { return -3 }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
            let i = (y * w + x) * 4
            return (Int(buf[i]), Int(buf[i + 1]), Int(buf[i + 2]))
        }
        // The page background, from the top-left corner of the rendered page.
        let bg = pixel(0, 0)
        // Rows that hold ink, top down; the first run of them is the title.
        var inkRows: [Int] = []
        for y in 0..<h {
            for x in 0..<w where abs(pixel(x, y).0 - bg.0) + abs(pixel(x, y).1 - bg.1) + abs(pixel(x, y).2 - bg.2) > 60 {
                inkRows.append(y)
                break
            }
        }
        guard let top = inkRows.first else { return -4 }
        // The title band ends at the first gap of more than 4px (2pt).
        var bottom = top
        for y in inkRows where y >= top && y - bottom <= 4 { bottom = y }
        // The leftmost ink in the title band, skipping the first 2px of each
        // column of the band's top/bottom edge rows (anti-aliasing of the
        // band boundary is not an issue here: ink is ink).
        var left = w
        for y in top...bottom {
            for x in 0..<w where abs(pixel(x, y).0 - bg.0) + abs(pixel(x, y).1 - bg.1) + abs(pixel(x, y).2 - bg.2) > 60 {
                left = min(left, x)
                break
            }
        }
        return CGFloat(left) / scale
    }
}

@Suite("Design · the confirm dialog's height")
struct ConfirmDialogHeightTests {
    /// The column the card's top and bottom edges are read down: 45pt from
    /// the screen's left edge. The dialog is 375pt wide and the card at most
    /// 340 (`MxConfirmDialog.maxWidth`), so the card's left edge is at 17.5
    /// and its 22pt corner ends at 39.5 — x = 45 is on the card's straight
    /// edge, in the 20pt of padding above the title and below the buttons,
    /// where nothing but the card's fill is drawn.
    private static let probeX = 45

    /// The column the primary button is read down: its centre. The card is
    /// 340pt wide, its 300pt of content split 144 / 12 / 144, so the right
    /// button spans 173–317 on the screen and x = 265 is its middle, clear
    /// of its 14pt corner.
    private static let buttonX = 265

    /// The dimmed page below the scrim: `MxBackground` under 32% black.
    private static func isPage(_ p: (Int, Int, Int)) -> Bool {
        p.0 < 200 && abs(p.0 - p.1) <= 6 && abs(p.1 - p.2) <= 8
    }

    /// `MxAccent` #C9501F, the primary button's fill — or its like under the
    /// card's shadow-darkened lower part, matched within 12.
    private static func isAccent(_ p: (Int, Int, Int)) -> Bool {
        abs(p.0 - 201) <= 12 && abs(p.1 - 80) <= 12 && abs(p.2 - 31) <= 12
    }

    /// A 1x rendering of `view` in a 375 × `height` container: its height in
    /// points and a pixel reader. `ImageRenderer` draws the settled layout;
    /// at 1x a pixel is a point.
    @MainActor
    private func rendered<V: View>(_ view: V, height: CGFloat) -> (height: Int, pixel: (Int, Int) -> (Int, Int, Int)) {
        let renderer = ImageRenderer(content: view
            .frame(width: 375, height: height)
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h12)))
        renderer.scale = 1
        guard let cg = renderer.uiImage?.cgImage else {
            Issue.record("the view did not render")
            return (0, { _, _ in (0, 0, 0) })
        }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let reader: (Int, Int) -> (Int, Int, Int) = { x, y in
            let i = (y * w + x) * 4
            return (Int(buf[i]), Int(buf[i + 1]), Int(buf[i + 2]))
        }
        return (h, reader)
    }

    @MainActor
    private func dialog(message: String) -> some View {
        MxConfirmDialog(titleKey: "confirm.tomorrow.title", message: message,
                        cancelKey: "confirm.again", confirmKey: "confirm.tomorrow",
                        style: .affirmative, onConfirm: {}, onCancel: {})
            .background(Color.mxBackground)
    }

    /// The card in a screen-sized rendering: the first and last rows on
    /// which the probe column is *not* the dimmed page — the card's own
    /// fill, whatever the shadow does to its colour — between the page
    /// above and the page below, read down `probeX`. The card is centred
    /// and leaves at least `maxHeightReserve` of page above and below, so
    /// the first non-page row from the top is its top edge and the first
    /// from the bottom its bottom edge.
    @MainActor
    private func card(_ message: String, screenHeight: CGFloat)
        -> (top: Int, bottom: Int, screen: Int, pixel: (Int, Int) -> (Int, Int, Int))? {
        let r = rendered(dialog(message: message), height: screenHeight)
        let x = Self.probeX
        guard let top = (0..<r.height).first(where: { !Self.isPage(r.pixel(x, $0)) }),
              let bottom = (0..<r.height).last(where: { !Self.isPage(r.pixel(x, $0)) }) else { return nil }
        return (top, bottom, r.height, r.pixel)
    }

    /// A message far too long for the screen. The card is capped at the
    /// screen less `MxConfirmDialog.maxHeightReserve` above and below, and
    /// the primary button — which never scrolls — is whole, its bottom 20pt
    /// (the card's padding) above the card's bottom edge.
    @Test("a card too tall for the screen is capped and keeps its buttons")
    @MainActor
    func tallCardIsCappedAndKeepsItsButtons() {
        let long = Array(repeating: "This alarm's time has already passed today.", count: 40).joined(separator: " ")
        for screen in [300, 667] {
            guard let c = card(long, screenHeight: CGFloat(screen)) else {
                Issue.record("no card found in the rendering at \(screen)pt")
                continue
            }
            let reserve = Int(MxConfirmDialog.maxHeightReserve)
            #expect(c.screen == screen, "the container is \(c.screen)pt tall, expected \(screen)")
            // It does not fit, so it takes all the space it is allowed.
            #expect(c.top == reserve, "at \(screen)pt: the card starts at \(c.top)pt, expected the \(reserve)pt reserve")
            #expect(c.bottom == screen - 1 - reserve,
                    "at \(screen)pt: the card ends at \(c.bottom)pt, expected \(screen - 1 - reserve)pt (the \(reserve)pt reserve)")
            let accent = (c.top...c.bottom).filter { Self.isAccent(c.pixel(Self.buttonX, $0)) }
            guard let first = accent.first, let last = accent.last else {
                Issue.record("at \(screen)pt: no primary button found down its centre in the capped card")
                continue
            }
            #expect(last - first + 1 >= 42, "at \(screen)pt: the primary button is \(last - first + 1)pt tall, expected ~44")
            #expect(abs((c.bottom - last) - 20) <= 1,
                    "at \(screen)pt: the primary button ends \(c.bottom - last)pt above the card's bottom edge, expected the 20pt padding")
        }
    }

    /// The same dialog with a message that fits: the card is as tall as its
    /// content on every screen, centred, far below the cap — the layout
    /// every size of the matrix produces, where nothing scrolls.
    @Test("a card that fits is as tall as its content on every screen")
    @MainActor
    func fittingCardIsNotCapped() {
        let short = "7:00 AM has already passed today."
        var height: Int?
        for screen in [220, 400, 667] {
            guard let c = card(short, screenHeight: CGFloat(screen)) else {
                Issue.record("no card found in the rendering at \(screen)pt")
                continue
            }
            let h = c.bottom - c.top + 1
            if let height {
                #expect(h == height, "at \(screen)pt: the card is \(h)pt tall, but \(height)pt at the previous screen size")
            }
            height = h
            // Centred: as far from the top of the screen as from the bottom.
            #expect(abs(c.top - (screen - 1 - c.bottom)) <= 1,
                    "at \(screen)pt: \(c.top)pt above the card, \(screen - 1 - c.bottom)pt below")
            let reserve = Int(MxConfirmDialog.maxHeightReserve)
            #expect(h < screen - 2 * reserve, "at \(screen)pt: the card is \(h)pt tall against a \(screen - 2 * reserve)pt cap")
        }
    }
}
