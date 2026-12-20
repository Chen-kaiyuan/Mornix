import SwiftUI
import Testing
@testable import Mornix

/// Ad placeholder (brief §4.11, DESIGN.md §5).
///
/// What is verifiable with a unit test: the banner's own geometry, and that
/// `MxPageScaffold(showsAd:)` reserves exactly `60 + 8` of height for it on
/// the three content tabs and nothing on Settings — read from the scroll
/// view's real frame in a hosted hierarchy.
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

    /// Height the scaffold's scroll view — the area the page content is laid
    /// out and clipped in — gets when hosted in a container of `containerSize`.
    ///
    /// Since M1 the page content lives in a `ScrollView`, which proposes an
    /// unspecified height to its content; a `GeometryReader` placed *inside*
    /// it therefore reports its own 10pt ideal size and measures nothing. The
    /// scroll view's own frame is what the banner actually takes space from,
    /// so that is what is read, from the real view hierarchy.
    ///
    /// The hosted view sits inside a plain container view of exactly
    /// `containerSize`, not as the window's root view: a window clamps itself
    /// to its screen, which would silently turn a 440×956 container into
    /// whatever the test device happens to be.
    @MainActor
    private func contentHeight(containerSize: CGSize, showsAd: Bool) -> CGFloat {
        let root = MxPageScaffold(titleKey: "tab.alarms", showsAd: showsAd) {
            Color.red.frame(height: 2000)
        }
        .environment(AlarmStore(fileURL: nil))
        .environment(AppSettings(defaults: UserDefaults(suiteName: "mx-tests-adbanner-height")!))
        .environment(ToastCenter())
        .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h24))
        let host = UIHostingController(rootView: root)
        // `init(windowScene:)` is the non-deprecated way to make a window on
        // iOS 26; a test host app always has a foreground scene to borrow.
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return -1
        }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        let box = UIView()
        box.frame = CGRect(origin: .zero, size: containerSize)
        container.view.addSubview(box)
        box.addSubview(host.view)
        host.view.frame = box.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.rootViewController = container
        window.isHidden = false
        container.view.layoutIfNeeded()
        // Give SwiftUI one turn to commit the layout to the hosted view.
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        container.view.layoutIfNeeded()

        func findScrollView(_ view: UIView) -> UIScrollView? {
            if let scroll = view as? UIScrollView { return scroll }
            for sub in view.subviews {
                if let scroll = findScrollView(sub) { return scroll }
            }
            return nil
        }
        guard let scroll = findScrollView(host.view) else { return -1 }
        return scroll.frame.height
    }

    @Test("constants match the design")
    @MainActor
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
            // The title scrolls with the page (DESIGN.md §5), so without a
            // banner the scroll view is the whole column: exactly the
            // container's height. This also guards against the hosting
            // container silently clamping every size to the screen's own.
            #expect(withoutAd == size.height, "\(size): scroll view is \(withoutAd)pt tall without a banner, expected the full \(Int(size.height))pt")
            #if ENABLE_ADS
            #expect(withAd == size.height - 68, "\(size): scroll view is \(withAd)pt tall with the banner, expected \(Int(size.height) - 68)pt")
            #expect(withoutAd - withAd == 68, "\(size): banner reserved \(withoutAd - withAd)pt, expected 68")
            #else
            #expect(withAd == size.height, "\(size): with ads off the banner must reserve nothing (scroll view is \(withAd)pt)")
            #expect(withoutAd - withAd == 0, "\(size): with ads off nothing should be reserved")
            #endif
        }
    }

    // MARK: - Label contrast (AGENT-GUIDE M5 acceptance 3)

    /// The "广告 / Ad" label is `MxAdInk` on the banner's `MxAd` fill. The
    /// ratio is computed from the asset catalogue, for both appearances, and
    /// must reach WCAG AA (4.5:1) — DESIGN.md §3.4 "所有文字对比度 ≥ 4.5:1".
    ///
    /// This test does not touch `AdBannerView`, so it is the same test in a
    /// build with `MX_ADS=0`: the tokens exist whether or not the banner is
    /// compiled, and a token that fell below 4.5 would be wrong in both.
    @Test("the ad label reaches 4.5:1 on the ad fill in both appearances")
    func labelContrast() {
        for dark in [false, true] {
            let ink = TestColor.rgba("MxAdInk", dark: dark)
            let ad = TestColor.rgba("MxAd", dark: dark)
            let ratio = TestColor.contrast(ink, ad)
            #expect(ratio >= 4.5, "\(dark ? "dark" : "light"): MxAdInk on MxAd is \(ratio):1")
        }
    }

    // MARK: - Real tab roots, checked by pixel

    @MainActor
    private func renderedImage(_ view: some View, size: CGSize) -> UIImage {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 1
        return renderer.uiImage!
    }

    /// Fraction of rendered pixels, inside the horizontal band `band`, whose
    /// colour is within `tolerance` of `target`.
    ///
    /// The band restricts the measurement to where the banner can be. The page
    /// at large is not a valid sample: `MxSurface2` (0.941, 0.918, 0.878 light)
    /// lies inside the 2 % tolerance of `MxAd` (0.945, 0.925, 0.886), and since
    /// M1 the Settings page carries `MxSurface2` controls (the stepper
    /// buttons), which would be counted as banner fill.
    @MainActor
    private func pixelFraction(_ image: UIImage, near target: UIColor, tolerance: CGFloat = 0.02,
                               band: Range<Int>? = nil) -> Double {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var tr: CGFloat = 0, tg: CGFloat = 0, tb: CGFloat = 0, ta: CGFloat = 0
        target.getRed(&tr, green: &tg, blue: &tb, alpha: &ta)
        let y0 = band?.lowerBound ?? 0
        let y1 = band?.upperBound ?? h
        var hits = 0
        for y in y0..<y1 {
            for x in 0..<w {
                let i = (y * w + x) * 4
                let r = CGFloat(buf[i]) / 255, g = CGFloat(buf[i + 1]) / 255, b = CGFloat(buf[i + 2]) / 255
                if abs(r - tr) <= tolerance, abs(g - tg) <= tolerance, abs(b - tb) <= tolerance { hits += 1 }
            }
        }
        return Double(hits) / Double(w * (y1 - y0))
    }

    /// The three content tabs render the ad fill (`MxAd`); Settings does not.
    /// `MxAd` differs from the page background (`MxBackground`) in both modes.
    ///
    /// Since M1 the tab roots read `AlarmStore` / `AppSettings` / `ToastCenter`
    /// from the environment, so they are hosted with those attached — the
    /// same objects `MornixApp` injects at the root. Since M2 the alarm views
    /// also need the AlarmKit objects (`m2TestEnvironment`), and since M3
    /// `WorldClockView` / `StopwatchView` are real pages that read
    /// `WorldClockStore` / `Stopwatch` (`m3TestEnvironment`).
    @Test("real tab roots: ad fill appears on three tabs and never on Settings")
    @MainActor
    func realRootsFollowShowsAdRule() {
        let size = CGSize(width: 393, height: 852)
        // `resolvedColor(with:)` is not optional here. `UIColor(named:compatibleWith:)`
        // returns a dynamic colour; asked for its components without resolving it
        // against a trait collection, it answers for the *current* one. The
        // image is always rendered light, so when the test process inherits a
        // dark appearance — a simulator left in dark mode by a screenshot run,
        // or a device in dark mode — the reference came back as the dark `MxAd`
        // and nothing in a light image matched it: measured `(0.149, 0.137, 0.110)`
        // instead of `(0.945, 0.925, 0.886)`, the fill read 0.0 on three pages.
        // `labelContrast` above has always resolved the colour and was never
        // affected.
        let lightTraits = UITraitCollection(userInterfaceStyle: .light)
        let adLight = UIColor(named: "MxAd", in: .main, compatibleWith: lightTraits)!.resolvedColor(with: lightTraits)
        func hosted(_ root: some View) -> some View {
            let store = AlarmStore(fileURL: nil)
            return root
                .m2TestEnvironment(store: store)
                .m3TestEnvironment()
                .environment(store)
                .environment(AppSettings(defaults: UserDefaults(suiteName: "mx-tests-adbanner")!))
                .environment(ToastCenter())
                .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h24))
        }
        // The content pages are measured over the whole page, as in M0: the
        // banner is by far the largest `MxAd`-coloured area on them.
        func adFraction(_ root: some View) -> Double {
            pixelFraction(renderedImage(hosted(root), size: size), near: adLight)
        }
        // Settings is measured where a banner would be: the bottom band of
        // the page. Elsewhere on it, `MxSurface2` controls (the stepper
        // buttons, added in M1) fall inside the colour tolerance of `MxAd`.
        // The height is spelled out: `AdBannerView` does not exist with ads off.
        func bottomBandFraction(_ root: some View) -> Double {
            let bannerHeight = 60
            let band = Int(size.height) - bannerHeight ..< Int(size.height)
            return pixelFraction(renderedImage(hosted(root), size: size), near: adLight, band: band)
        }
        let settings = bottomBandFraction(SettingsView())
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
