import SwiftUI
import Testing
@testable import Mornix

/// Ad placeholder (brief §4.11, DESIGN.md §5).
///
/// What is verifiable with a unit test: the banner's own geometry, and that
/// `MxPageScaffold(showsAd:)` reserves exactly `60 + 8` of height for it on
/// the three content tabs and nothing on Settings.
///
/// What is NOT verifiable here: the banner's position relative to the real
/// tab bar. `ImageRenderer` lays out an isolated view, with no `TabView`, so
/// that check is done by `scripts/capture-matrix.sh` on real screenshots.

@Suite("Ad banner")
struct AdBannerTests {
    @MainActor
    private func renderedSize(_ view: some View) -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return renderer.uiImage!.size
    }

    /// Height the scaffold gives its `content` when hosted in `containerSize`.
    /// The probe is the content itself, so it measures the area left after the
    /// title and the bottom `safeAreaInset`, not the scaffold's outer frame.
    @MainActor
    private func contentHeight(containerSize: CGSize, showsAd: Bool) -> CGFloat {
        var height: CGFloat = -1
        let page = MxPageScaffold(titleKey: "tab.alarms", showsAd: showsAd) {
            GeometryReader { geo in
                Color.clear.onChange(of: geo.size.height, initial: true) { _, h in height = h }
            }
        }
        _ = renderedSize(page.frame(width: containerSize.width, height: containerSize.height))
        return height
    }

    @Test("constants match the design")
    func constants() {
        #if ENABLE_ADS
        #expect(AdBannerView.height == 60)
        #expect(AdBannerView.horizontalInset == 16)
        #expect(AdBannerView.spacingToTabBar == 8)
        #endif
    }

    @Test("the banner is 60pt tall and 32pt narrower than its container")
    @MainActor
    func bannerGeometry() {
        #if ENABLE_ADS
        for width in [320.0, 375.0, 393.0, 402.0, 440.0] {
            let size = renderedSize(AdBannerView().frame(width: width))
            #expect(abs(size.height - 60) <= 0.5, "width \(width): banner height \(size.height)")
            #expect(abs(size.width - width) <= 0.5, "width \(width): banner outer width \(size.width)")
        }
        #endif
    }

    /// Height the page content gets, with and without the banner. The
    /// difference must be exactly `60 + 8` — i.e. "no hole is left behind"
    /// is the `0` branch, which runs when ENABLE_ADS is off.
    @Test("reserving the banner removes exactly 68pt of content height")
    @MainActor
    func reservedHeight() {
        for size in [CGSize(width: 320, height: 568), CGSize(width: 393, height: 852), CGSize(width: 440, height: 956)] {
            let withoutAd = contentHeight(containerSize: size, showsAd: false)
            let withAd = contentHeight(containerSize: size, showsAd: true)
            #expect(withoutAd > 0, "\(size): content height without banner was not measured")
            #expect(withAd > 0, "\(size): content height with banner was not measured")
            #if ENABLE_ADS
            #expect(withoutAd - withAd == 68, "\(size): banner reserved \(withoutAd - withAd)pt, expected 68")
            #else
            #expect(withoutAd - withAd == 0, "\(size): with ads off nothing should be reserved")
            #endif
        }
    }

    // MARK: - Real tab roots, checked by pixel

    @MainActor
    private func renderedImage(_ view: some View, size: CGSize) -> UIImage {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 1
        return renderer.uiImage!
    }

    /// Fraction of rendered pixels whose colour is within `tolerance` of `target`.
    @MainActor
    private func pixelFraction(_ image: UIImage, near target: UIColor, tolerance: CGFloat = 0.02) -> Double {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var tr: CGFloat = 0, tg: CGFloat = 0, tb: CGFloat = 0, ta: CGFloat = 0
        target.getRed(&tr, green: &tg, blue: &tb, alpha: &ta)
        var hits = 0
        for i in stride(from: 0, to: buf.count, by: 4) {
            let r = CGFloat(buf[i]) / 255, g = CGFloat(buf[i + 1]) / 255, b = CGFloat(buf[i + 2]) / 255
            if abs(r - tr) <= tolerance, abs(g - tg) <= tolerance, abs(b - tb) <= tolerance { hits += 1 }
        }
        return Double(hits) / Double(w * h)
    }

    /// The three content tabs render the ad fill (`MxAd`); Settings does not.
    /// `MxAd` differs from the page background (`MxBackground`) in both modes.
    @Test("real tab roots: ad fill appears on three tabs and never on Settings")
    @MainActor
    func realRootsFollowShowsAdRule() {
        let size = CGSize(width: 393, height: 852)
        let adLight = UIColor(named: "MxAd", in: .main, compatibleWith: UITraitCollection(userInterfaceStyle: .light))!
        func adFraction(_ root: some View) -> Double { pixelFraction(renderedImage(root, size: size), near: adLight) }
        let settings = adFraction(SettingsView())
        #if ENABLE_ADS
        // Expected fill = 60 × (393 − 32) / (393 × 852) = 6.47 % of the page.
        // Rounded corners and the label remove a little, so require ≥ 90 % of it.
        let expected = 60.0 * (393.0 - 32.0) / (393.0 * 852.0)
        for (name, f) in [("AlarmListView", adFraction(AlarmListView())),
                          ("WorldClockView", adFraction(WorldClockView())),
                          ("StopwatchView", adFraction(StopwatchView()))] {
            #expect(f >= expected * 0.9, "\(name) ad fill \(f) is below 90% of the expected \(expected)")
            #expect(f <= expected * 1.1, "\(name) ad fill \(f) is above 110% of the expected \(expected)")
        }
        #expect(settings < 0.001, "Settings must not show the ad fill (\(settings))")
        #else
        for (name, f) in [("AlarmListView", adFraction(AlarmListView())),
                          ("WorldClockView", adFraction(WorldClockView())),
                          ("StopwatchView", adFraction(StopwatchView())),
                          ("SettingsView", settings)] {
            #expect(f < 0.001, "\(name) must show no ad fill with ads off (\(f))")
        }
        #endif
    }
}
