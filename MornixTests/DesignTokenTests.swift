import SwiftUI
import Testing
@testable import Mornix

/// Color-token check against DESIGN.md §2.
///
/// Every expected value is transcribed from DESIGN.md; the source line sits
/// next to each row. Resolution goes through `UIColor(named:)`, so this
/// checks the compiled asset catalog, not the JSON on disk.
/// Tolerance: 1/255 per channel (color sets store 3-decimal components).
///
/// "No extra assets" cannot be observed from inside the test bundle; that
/// half of the check lives in `scripts/check-tokens.py`.

struct MxExpectedColor {
    let asset: String
    /// (red, green, blue, alpha) in 0...1
    let light: (CGFloat, CGFloat, CGFloat, CGFloat)
    let dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    /// DESIGN.md line this row was transcribed from.
    let designLine: Int
}

private func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
    (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha)
}

let mxExpectedColors: [MxExpectedColor] = [
    // §2.1 表面与文字
    MxExpectedColor(asset: "MxBackground", light: rgb(0xF7F3EC), dark: rgb(0x121620), designLine: 34),
    MxExpectedColor(asset: "MxSurface", light: rgb(0xFFFDFA), dark: rgb(0x1B2130), designLine: 35),
    MxExpectedColor(asset: "MxSurface2", light: rgb(0xF0EAE0), dark: rgb(0x252C3E), designLine: 36),
    MxExpectedColor(asset: "MxInk", light: rgb(0x2A2622), dark: rgb(0xF1EDE6), designLine: 37),
    MxExpectedColor(asset: "MxInk2", light: rgb(0x66605A), dark: rgb(0xABA59A), designLine: 38),
    MxExpectedColor(asset: "MxInk3", light: rgb(0x756E66), dark: rgb(0x948D83), designLine: 39),
    MxExpectedColor(asset: "MxLine", light: rgb(0xE6DED2), dark: rgb(0x323A4C), designLine: 40),
    // §2.2 强调色
    MxExpectedColor(asset: "MxAccent", light: rgb(0xC9501F), dark: rgb(0xF08A4B), designLine: 47),
    MxExpectedColor(asset: "MxAccentInk", light: rgb(0xA9431A), dark: rgb(0xF6A671), designLine: 48),
    MxExpectedColor(asset: "MxAccentSoft", light: rgb(0xFBEADF), dark: rgb(0x3A2A1F), designLine: 49),
    MxExpectedColor(asset: "MxOnAccent", light: rgb(0xFFFFFF), dark: rgb(0x1A120C), designLine: 50),
    // §2.3 夜幕
    MxExpectedColor(asset: "MxNight", light: rgb(0x1C2842), dark: rgb(0x0F1420), designLine: 57),
    MxExpectedColor(asset: "MxNight2", light: rgb(0x28375A), dark: rgb(0x1B2740), designLine: 58),
    MxExpectedColor(asset: "MxNight3", light: rgb(0x384A78), dark: rgb(0x2A3A5A), designLine: 59),
    MxExpectedColor(asset: "MxNightInk", light: rgb(0xF3EFE8), dark: rgb(0xF3EFE8), designLine: 60),
    MxExpectedColor(asset: "MxDawn", light: rgb(0xFF9B5E), dark: rgb(0xFF9B5E), designLine: 61),
    // §2.4 语义色
    MxExpectedColor(asset: "MxGreen", light: rgb(0x276B43), dark: rgb(0x7BCB9A), designLine: 67),
    MxExpectedColor(asset: "MxGreenSoft", light: rgb(0xE6F2EA), dark: rgb(0x1E3226), designLine: 67),
    MxExpectedColor(asset: "MxRed", light: rgb(0xB3362B), dark: rgb(0xF08578), designLine: 68),
    MxExpectedColor(asset: "MxRedSoft", light: rgb(0xFBE9E5), dark: rgb(0x3A2320), designLine: 68),
    MxExpectedColor(asset: "MxAd", light: rgb(0xF1ECE2), dark: rgb(0x26231C), designLine: 69),
    MxExpectedColor(asset: "MxAdInk", light: rgb(0x4A443B), dark: rgb(0xE4DCCB), designLine: 69),
    MxExpectedColor(asset: "MxAdBadge", light: rgb(0xE3DED4), dark: rgb(0x35322C), designLine: 70),
    // rgba(247,243,236,.92) / rgba(18,22,32,.92)
    MxExpectedColor(asset: "MxTabBg", light: rgb(0xF7F3EC, 0.92), dark: rgb(0x121620, 0.92), designLine: 71),
]

private let channelTolerance: CGFloat = 1.0 / 255.0

private func resolveUIColor(_ asset: String, dark: Bool) -> UIColor {
    let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
    guard let c = UIColor(named: asset, in: Bundle.main, compatibleWith: traits) else {
        fatalError("color set \(asset) did not resolve from the app bundle")
    }
    return c.resolvedColor(with: traits)
}

private func rgba(_ c: UIColor) -> String {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    c.getRed(&r, green: &g, blue: &b, alpha: &a)
    return String(format: "(%.3f, %.3f, %.3f, %.3f)", r, g, b, a)
}

/// Fails with a readable message when `got` is outside ±1/255 of `want`.
private func expectChannel(_ got: CGFloat, _ want: CGFloat, _ what: String) {
    #expect(abs(got - want) <= channelTolerance,
            "\(what): got \(String(format: "%.3f", got)), want \(String(format: "%.3f", want)) ±\(String(format: "%.3f", channelTolerance))")
}

private func expectColor(_ c: MxExpectedColor, dark: Bool) {
    let want = dark ? c.dark : c.light
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    resolveUIColor(c.asset, dark: dark).getRed(&r, green: &g, blue: &b, alpha: &a)
    let what = "\(c.asset) \(dark ? "dark" : "light") (DESIGN.md L\(c.designLine))"
    expectChannel(r, want.0, "\(what) red")
    expectChannel(g, want.1, "\(what) green")
    expectChannel(b, want.2, "\(what) blue")
    expectChannel(a, want.3, "\(what) alpha")
}

@Suite("Design tokens · color")
struct DesignColorTokenTests {
    @Test("all 24 color sets resolve to the designed LIGHT values")
    func lightValues() {
        #expect(mxExpectedColors.count == 24)
        for c in mxExpectedColors { expectColor(c, dark: false) }
    }

    @Test("all 24 color sets resolve to the designed DARK values")
    func darkValues() {
        for c in mxExpectedColors { expectColor(c, dark: true) }
    }

    @Test("AccentColor is identical to MxAccent in light and dark")
    func accentColorMatchesMxAccent() {
        for dark in [false, true] {
            #expect(resolveUIColor("AccentColor", dark: dark).isEqual(resolveUIColor("MxAccent", dark: dark)),
                    "AccentColor differs from MxAccent in \(dark ? "dark" : "light")")
        }
    }

    /// `Color.mxBackground` must be the `MxBackground` asset — property name
    /// and asset name are checked one against the other, per colour.
    @Test("every Color.mx* property resolves to its same-named asset")
    func colorPropertiesResolveToTheirAsset() {
        let pairs: [(String, Color)] = [
            ("MxBackground", .mxBackground), ("MxSurface", .mxSurface), ("MxSurface2", .mxSurface2),
            ("MxInk", .mxInk), ("MxInk2", .mxInk2), ("MxInk3", .mxInk3), ("MxLine", .mxLine),
            ("MxAccent", .mxAccent), ("MxAccentInk", .mxAccentInk), ("MxAccentSoft", .mxAccentSoft),
            ("MxOnAccent", .mxOnAccent),
            ("MxNight", .mxNight), ("MxNight2", .mxNight2), ("MxNight3", .mxNight3),
            ("MxNightInk", .mxNightInk), ("MxDawn", .mxDawn),
            ("MxGreen", .mxGreen), ("MxGreenSoft", .mxGreenSoft),
            ("MxRed", .mxRed), ("MxRedSoft", .mxRedSoft),
            ("MxAd", .mxAd), ("MxAdInk", .mxAdInk), ("MxAdBadge", .mxAdBadge), ("MxTabBg", .mxTabBg),
        ]
        #expect(pairs.count == 24)
        for (asset, color) in pairs {
            for dark in [false, true] {
                // `UIColor(Color)` is a provider-backed colour: `isEqual`
                // compares identity, so compare the resolved components.
                let want = rgba(resolveUIColor(asset, dark: dark))
                let got = rgba(UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)))
                #expect(got == want, "Color property for \(asset) resolved to \(got), asset resolved to \(want) in \(dark ? "dark" : "light")")
            }
        }
    }

    @Test("tokens that must differ between light and dark actually do")
    func lightAndDarkDifferWhereDesigned() {
        let sameInBoth: Set<String> = ["MxNightInk", "MxDawn"]
        for c in mxExpectedColors {
            let l = resolveUIColor(c.asset, dark: false), d = resolveUIColor(c.asset, dark: true)
            if sameInBoth.contains(c.asset) {
                #expect(l.isEqual(d), "\(c.asset) should be the same in light and dark")
            } else {
                #expect(!l.isEqual(d), "\(c.asset) should differ between light and dark")
            }
        }
    }
}
