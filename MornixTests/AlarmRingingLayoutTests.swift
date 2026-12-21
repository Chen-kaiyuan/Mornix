import Foundation
import SwiftUI
import Testing
@testable import Mornix

/// The ringing page's Snooze button on the narrow phone (M8-C1, brief §4
/// item 6): does "延遲響鬧 N 分鐘" fit, and at what scale?
///
/// This is the *in-app page's* button, `ring.snooze`, which keeps the full
/// Apple-HK term 延遲響鬧 in the ruled draft. (The system card / Live
/// Activity / Widget button, `alarm.activity.snoozeButton`, is a different
/// key and reads the two-character 延遲 by the user's ruling — see
/// `LocalizationTests.systemSnoozeButtonIsShort`.)
///
/// The button label is one line with `minimumScaleFactor(0.5)`: it shrinks to
/// half size before it is cut. Shrunk is acceptable; cut is not — the brief
/// says to stop and report a cut label at the default text size, not to
/// redesign. The two are told apart by measurement:
///
///   * the label's *intrinsic* width — how wide the text is when nothing
///     constrains it, set in the button's own type (17pt semibold, scaled
///     font), through `UIHostingController.sizeThatFits`, the app's layout
///     path — not `ImageRenderer`, which lays text out off-screen and has
///     hidden a regression before (the M7b report);
///   * the width the button *offers* the label — a value of the page's fixed
///     layout (`offeredWidth`), which `RingButtonGeometryUITests` checks
///     against the real button's frame, the only place a SwiftUI view's frame
///     can be read from a test.
///
/// `offered / intrinsic` is the scale the label is drawn at (capped at 1).
/// At or above 0.5 the label is whole, just smaller; below 0.5 SwiftUI has
/// run out of room and cuts it.
@MainActor
@Suite("AlarmRinging.layout")
struct AlarmRingingLayoutTests {
    /// The iPhone SE (3rd generation) of this machine: 750 × 1334px at 2×,
    /// i.e. 375 × 667pt. The brief says "SE 320"; that width is measured too
    /// (`hantSnoozeButtonAt320`), so both readings are on record.
    private static let seWidth: CGFloat = 375
    private static let narrowWidth: CGFloat = 320

    /// The ringing page's fixed layout, from `AlarmRingingView`: the page's
    /// horizontal padding (`MxSpacing.sp8` = 24 — the token's number is not
    /// its value), the two-column grid's gap (`sp4` = 12), and the label's
    /// own horizontal padding inside the button (`sp3` = 10).
    ///
    /// Cross-checked against the real button's frame by
    /// `RingButtonGeometryUITests`: on the 375pt SE the Snooze button
    /// measures 157.5 × 52 at x = 24, which is exactly this arithmetic.
    private static let pagePad: CGFloat = 24
    private static let gap: CGFloat = 12
    private static let labelPad: CGFloat = 10
    /// The grid never grows past this (`AlarmRingingView.actions`).
    private static let maxGrid: CGFloat = 420

    /// The Snooze button's title, as the page builds it.
    private func snoozeTitle(_ language: MxAppLanguage, minutes: Int = 9) -> String {
        String(format: language.string("ring.snooze", in: .main), minutes)
    }

    /// How wide a one-line label is when nothing constrains it, in the
    /// button's own type (the page's scaled 17pt semibold) at a text size.
    private func intrinsicWidth(_ title: String, typeSize: DynamicTypeSize = .large) -> CGFloat {
        let host = UIHostingController(rootView: AnyView(
            Text(title)
                .mxScaledFont(size: 17, weight: .semibold)
                .lineLimit(1)
                .fixedSize()
                .environment(\.dynamicTypeSize, typeSize)))
        return host.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude,
                                            height: CGFloat.greatestFiniteMagnitude)).width
    }

    /// The width the Snooze button gives its label on a `width`-wide phone:
    /// the grid (the page less its padding, at most 420) split in two equal
    /// columns less the gap, less the label's own padding on each side.
    private func offeredWidth(_ width: CGFloat) -> CGFloat {
        let grid = min(width - 2 * Self.pagePad, Self.maxGrid)
        return (grid - Self.gap) / 2 - 2 * Self.labelPad
    }

    /// The scale the label is drawn at: 1 when it fits, the shrink ratio
    /// otherwise.
    private func scale(of title: String, on width: CGFloat, typeSize: DynamicTypeSize = .large) -> (intrinsic: CGFloat, offered: CGFloat, scale: CGFloat) {
        let intrinsic = intrinsicWidth(title, typeSize: typeSize)
        let offered = offeredWidth(width)
        return (intrinsic, offered, min(1, offered / intrinsic))
    }

    // MARK: - The button fits at the default text size

    /// The measurement the brief asks for: "延遲響鬧 9 分鐘" on the 375pt SE,
    /// default text size. The strict claim is only that the label is whole
    /// (scale ≥ 0.5); the numbers themselves go into the report.
    @Test("zh-Hant: 延遲響鬧 9 分鐘 fits the Snooze button on the 375pt SE at the default text size, uncut")
    func hantSnoozeButtonFitsSE() {
        let title = snoozeTitle(.zhHant)
        #expect(title == "延遲響鬧 9 分鐘")
        let m = scale(of: title, on: Self.seWidth)
        print("M8C1-RING zh-Hant 375pt: title=\"\(title)\" intrinsic=\(m.intrinsic) offered=\(m.offered) scale=\(String(format: "%.3f", m.scale))")
        #expect(m.scale >= 0.5, "\"\(title)\" needs scale \(String(format: "%.3f", m.scale)), below the button's 0.5 floor: it is cut")
        // And it does not shrink at all: the zh-Hant label is the longest of
        // the three, and still narrower than the column.
        #expect(m.scale == 1, "the label shrinks to \(String(format: "%.3f", m.scale))")
    }

    /// The three languages side by side, so the zh-Hant number has its
    /// neighbours (a fraction alone says little).
    @Test("the Snooze label's scale on the 375pt SE at the default text size, in all three languages")
    func snoozeScaleAllLanguages() {
        for language in [MxAppLanguage.zhHant, .zhHans, .en] {
            let title = snoozeTitle(language)
            let m = scale(of: title, on: Self.seWidth)
            print("M8C1-RING \(language.rawValue) 375pt: title=\"\(title)\" intrinsic=\(m.intrinsic) offered=\(m.offered) scale=\(String(format: "%.3f", m.scale))")
            #expect(m.scale >= 0.5, "\(language.rawValue): \"\(title)\" needs scale \(String(format: "%.3f", m.scale)), below the 0.5 floor")
        }
    }

    /// The longest label the page can show — the Settings allow up to 30.
    @Test("zh-Hant: the longest label, 延遲響鬧 30 分鐘, still fits on the 375pt SE")
    func hantLongestSnoozeFitsSE() {
        let title = snoozeTitle(.zhHant, minutes: 30)
        #expect(title == "延遲響鬧 30 分鐘")
        let m = scale(of: title, on: Self.seWidth)
        print("M8C1-RING zh-Hant 375pt 30min: title=\"\(title)\" intrinsic=\(m.intrinsic) offered=\(m.offered) scale=\(String(format: "%.3f", m.scale))")
        #expect(m.scale >= 0.5, "the 30-minute label needs scale \(String(format: "%.3f", m.scale)), below the 0.5 floor")
    }

    /// The width the brief names (320pt). On record for the report, as a
    /// measurement on this machine — not a claim about a device it does not
    /// have; if the label is cut there, this test says so instead of hiding
    /// it behind a number.
    @Test("zh-Hant: 延遲響鬧 9 分鐘 at 320pt")
    func hantSnoozeButtonAt320() {
        let title = snoozeTitle(.zhHant)
        let m = scale(of: title, on: Self.narrowWidth)
        print("M8C1-RING zh-Hant 320pt: title=\"\(title)\" intrinsic=\(m.intrinsic) offered=\(m.offered) scale=\(String(format: "%.3f", m.scale))")
        #expect(m.scale >= 0.5, "at 320pt the label needs scale \(String(format: "%.3f", m.scale)), below the 0.5 floor: it is cut")
    }

    // MARK: - Controls: the measurement has teeth

    /// The measurement can tell a label that is cut from one that is not:
    /// the same label with six more characters needs a scale under 0.5 on
    /// the SE — so a passing `hantSnoozeButtonFitsSE` means something.
    @Test("control: a label too long for the button is measured as cut")
    func controlAlongLabelMeasuresCut() {
        let tooLong = "延遲響鬧 30 分鐘之後再次響鬧提醒起床"
        let m = scale(of: tooLong, on: Self.seWidth)
        print("M8C1-RING control 375pt: title=\"\(tooLong)\" intrinsic=\(m.intrinsic) offered=\(m.offered) scale=\(String(format: "%.3f", m.scale))")
        #expect(m.scale < 0.5, "the control label must measure as cut, or the fit tests prove nothing")
    }

    /// The arithmetic `offeredWidth` rests on: a wider phone stops mattering
    /// once the grid reaches its 420pt cap, and the two columns are equal.
    @Test("control: the offered width follows the page's fixed layout")
    func controlOfferedWidthArithmetic() {
        // 375 − 2×24 = 327; (327 − 12) / 2 = 157.5; less 2×10 → 137.5
        #expect(offeredWidth(375) == 137.5)
        #expect(offeredWidth(320) == 110)
        // At and past 468pt the grid is capped at 420: (420 − 12) / 2 − 20 = 184.
        #expect(offeredWidth(468) == 184)
        #expect(offeredWidth(600) == 184)
        // The intrinsic width is measured, not assumed: it grows with the
        // text size, and the zh-Hant label is wider than the zh-Hans one.
        let title = snoozeTitle(.zhHant)
        #expect(intrinsicWidth(title, typeSize: .accessibility1) > intrinsicWidth(title, typeSize: .large))
        #expect(intrinsicWidth(title) > intrinsicWidth(snoozeTitle(.zhHans)))
    }
}
