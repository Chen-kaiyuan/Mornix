import Foundation
import SwiftUI
import Testing
@testable import Mornix

/// The contrast every text of the ringing page must reach.
///
/// An addition: the M1 token tests (`DesignColorTokenTests`) keep their
/// 24-colour table and their assertions untouched. M2 adds no colour — the
/// page uses the night set of DESIGN.md §2.3 as it stands.
@Suite("Design tokens · ringing page (M2)")
struct RingingColorTokenTests {
    private func resolve(_ asset: String, dark: Bool) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        guard let c = UIColor(named: asset, in: Bundle.main, compatibleWith: traits) else {
            fatalError("color set \(asset) did not resolve from the app bundle")
        }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }

    /// WCAG relative luminance and contrast ratio.
    private func contrast(_ a: (CGFloat, CGFloat, CGFloat, CGFloat),
                          _ b: (CGFloat, CGFloat, CGFloat, CGFloat)) -> Double {
        func lum(_ c: (CGFloat, CGFloat, CGFloat, CGFloat)) -> Double {
            func f(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * f(Double(c.0)) + 0.7152 * f(Double(c.1)) + 0.0722 * f(Double(c.2))
        }
        let la = lum(a), lb = lum(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// The ringing page is laid out in the light appearance (its night colours
    /// are the light set in both system appearances), so the page's own
    /// colours are the light ones.
    @Test("every text of the ringing page reaches 4.5:1 on its background")
    func ringingPageContrast() {
        let night = resolve("MxNight", dark: false)
        let night2 = resolve("MxNight2", dark: false)
        let dawn = resolve("MxDawn", dark: false)
        let ink = resolve("MxNightInk", dark: false)
        let floor = 4.5
        #expect(contrast(dawn, night) >= floor, "time on night")
        #expect(contrast(ink, night) >= floor, "label, note and footer on night")
        #expect(contrast(dawn, night2) >= floor, "snooze title on its button")
        #expect(contrast(night, dawn) >= floor, "stop title on its button")
    }

    /// `MxNight3` is for lines and secondary *elements* (DESIGN.md §2.3), and
    /// is not readable as text on the night page. If it ever were, it could
    /// take a secondary text role; until then the page's texts are `MxNightInk`.
    @Test("MxNight3 is not a text colour on night")
    func night3IsNotText() {
        let night = resolve("MxNight", dark: false)
        let night3 = resolve("MxNight3", dark: false)
        #expect(contrast(night3, night) < 4.5)
    }

    /// The night set is one fixed set: the light and the dark value of every
    /// colour the ringing page and the Live Activity use are the same, which
    /// is what lets the page be laid out in the light appearance whatever the
    /// system's.
    @Test("the night text and dawn colours are the same in both appearances")
    func nightSetIsFixed() {
        for asset in ["MxNightInk", "MxDawn"] {
            #expect(resolve(asset, dark: false) == resolve(asset, dark: true), "\(asset) differs between appearances")
        }
    }
}
