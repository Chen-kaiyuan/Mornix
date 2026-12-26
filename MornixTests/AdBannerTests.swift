import SwiftUI
import Testing
#if ENABLE_ADS
import GoogleMobileAds
#endif
@testable import Mornix

/// Ad banner (brief §4.11, DESIGN.md §5) — since M11 the real Google Mobile
/// Ads SDK banner, replacing the placeholder.
///
/// What changed with the SDK, and what these tests therefore pin down:
///
/// - **The banner has no constant height any more.** An anchored adaptive
///   banner is 50–90pt on today's phones; the SDK decides. What *is* fixed
///   is the contract around it: 16pt inset each side, 8pt to the tab bar,
///   and — the rule the product owner chose — *nothing reserved while there
///   is no ad*.
///
/// So the shape table is:
///
///   state                          banner   page loses
///   ─────────────────────────────  ──────   ──────────
///   no ad (default in a test)       0pt       0
///   ad of N pt arrived             N pt      N + 8
///   build with `MX_ADS=0`         (no type)   0
///
/// "Ad arrived" is driven through `debugAdBannerHeight(_:)`, not through
/// the SDK: whether and when the SDK delivers an ad in a unit test is
/// neither fast nor deterministic, and a layout test must be both.
///
/// What is NOT verifiable here: the banner's position relative to the real
/// tab bar. A hosted view has no `TabView`; `AdBannerUITests` and
/// `scripts/capture-matrix.sh` cover that.
///
/// # The SDK does start in this process
///
/// A unit test's host is the app itself, launched by Xcode with no `-mx*`
/// argument — so `MornixApp.noAdsAtLaunch` is `false` and `start()` runs:
/// the log shows one `[ads] consent info update failed: …` line per test
/// process. That is harmless to these tests (none of them depends on the
/// SDK's state: the layout follows `debugAdBannerHeight`, and the two rule
/// tests are pure functions of a string list), and it is the one place the
/// switch of decision "any `-mx*` argument" deliberately does not reach.

@Suite("Ad banner")
struct AdBannerTests {
    /// The size the banner asks of its parent when it is hosted alone in a
    /// container `containerWidth` wide — the banner's own outer frame, read
    /// from a real view hierarchy.
    ///
    /// `ImageRenderer` did this job until M11 and cannot any more: it returns
    /// `nil` for a view that has no size to draw, and since M11 the banner is
    /// exactly that while it has no ad (0pt — the product rule). So the view
    /// is hosted as `contentHeight` below hosts a page, in a container that
    /// gives it the width and all the height it could want (1000pt), and the
    /// hosted SwiftUI root's frame is read back. That root *is* the banner,
    /// padding to the tab bar included, so its height is what the scaffold's
    /// column is asked for.
    ///
    /// Not read: the SDK's `BannerView` inside. It keeps an intrinsic size of
    /// its own (in pixels on a 2× device) while the SwiftUI view around it is
    /// 0pt, so its frame is not what the page reserves.
    ///
    /// Returns `nil` when the root is not there: the assertions then fail
    /// with a message instead of crashing the run.
    #if ENABLE_ADS
    @MainActor
    private func bannerSize(containerWidth: CGFloat, debugAdHeight: CGFloat? = nil) -> CGSize? {
        let view = hosted(AdBannerView(page: .alarms), debugAdHeight: debugAdHeight)
        let host = UIHostingController(rootView: view)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return nil
        }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        let box = UIView()
        box.frame = CGRect(x: 0, y: 0, width: containerWidth, height: 1000)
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

        // `sizeThatFits(in:)` is the size the SwiftUI root asks for when
        // proposed the container's full size — the banner's own frame,
        // without depending on how many wrapper layers SwiftUI happens to
        // put around its content.
        return host.sizeThatFits(in: CGSize(width: containerWidth, height: 1000))
    }
    #endif

    /// The environment a page with a banner needs: the usual objects plus
    /// the ad client (M11). The client is the shared one, as in the app.
    ///
    /// It does start here — see "The SDK does start in this process" in the
    /// file comment — and the gate is then whatever the SDK makes it: the
    /// consent update *can* end with `canRequestAds == true` on a simulator
    /// (observed 2026-12-26: the banner loaded a sample ad after the
    /// "no form(s) configured" error). So a hosted banner may send a
    /// request. That is harmless to the layout tests — they read the frame
    /// `debugAdBannerHeight` fixes, not the SDK — and `consentGate` sets the
    /// gate itself through `debugSetCanRequestAds(_:)` instead of relying
    /// on which way the SDK happened to settle.
    @MainActor
    private func hosted(_ root: some View, debugAdHeight: CGFloat? = nil,
                        reports: AdReportStore? = nil) -> some View {
        let store = AlarmStore(fileURL: nil)
        return root
            .m2TestEnvironment(store: store)
            .m3TestEnvironment()
            .environment(store)
            .environment(AppSettings(defaults: UserDefaults(suiteName: "mx-tests-adbanner")!))
            .environment(ToastCenter())
            // M12: `AdBannerView` reads the report store; without one in the
            // environment the view traps when it is hosted.
            .environment(reports ?? AdReportStore(defaults: UserDefaults(suiteName: "mx-tests-adbanner-reports")!))
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h24))
            #if ENABLE_ADS
            .environment(MxAdClient.shared)
            #endif
            .debugAdBannerHeight(debugAdHeight)
    }

    /// Height the scaffold's scroll view — the area the page content is laid
    /// out in and clipped to — gets in a container of `containerSize`.
    ///
    /// The scroll view's own frame is what the banner takes space from, read
    /// from the real view hierarchy (a `GeometryReader` *inside* a scroll
    /// view measures nothing; see the history in git).
    ///
    /// The hosted view sits inside a plain container view of exactly
    /// `containerSize`, not as the window's root: a window clamps itself to
    /// its screen, which would silently turn a 440×956 container into
    /// whatever the test device happens to be.
    @MainActor
    private func contentHeight(containerSize: CGSize, adPage: MxAdUnit.Page?,
                               debugAdHeight: CGFloat? = nil) -> CGFloat {
        let root = hosted(MxPageScaffold(titleKey: "tab.alarms", adPage: adPage) {
            Color.red.frame(height: 2000)
        }, debugAdHeight: debugAdHeight)
        let host = UIHostingController(rootView: root)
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

    // MARK: - Constants

    #if ENABLE_ADS
    @Test("constants match the design")
    @MainActor
    func constants() {
        #expect(AdBannerView.horizontalInset == 16)
        #expect(AdBannerView.spacingToTabBar == 8)
    }
    #else
    /// `AdBannerView` does not exist with `MX_ADS=0`, so there are no
    /// constants to read. Kept — disabled, with the reason — so the ads-off
    /// run shows a skip and not a test that passed over an empty body.
    ///
    /// The trait is an argument of `@Test` itself: there is no `@Trait`
    /// attribute in Swift Testing (its macros are `@Test`, `@Suite`, `@Tag`;
    /// checked against the toolchain's `Testing.swiftinterface`).
    @Test("constants match the design", .disabled("no AdBannerView in a build with MX_ADS=0"))
    func constants() {}
    #endif

    /// Every page that may carry a banner names a unit, and no other page
    /// does: `MxAdUnit.Page.allCases` is exactly the three product pages.
    /// This holds with ads off too — the enum is compiled in both builds.
    @Test("exactly three pages carry a banner")
    func threePages() {
        #expect(MxAdUnit.Page.allCases.count == 3)
        #expect(Set(MxAdUnit.live.keys) == Set(MxAdUnit.Page.allCases))
        #expect(Set(MxAdUnit.sample.keys) == Set(MxAdUnit.Page.allCases))
    }

    // MARK: - The SDK is not started under a Debug launch argument

    /// The rule behind `MornixApp.noAdsAtLaunch`: a launch that carries any
    /// `-mx*` Debug argument must not start the ad SDK. The UI tests and the
    /// screenshot matrix depend on it — every one of their launches carries
    /// such an argument, and the consent form `start()` presents would cover
    /// the page they came to see.
    ///
    /// Pinned on every Debug argument the app reads: a new one is added to
    /// the list in the app, not here, and the shape is what is asserted —
    /// `-mx` + a capital letter — so the rule holds for it too.
    @Test("a Debug launch argument keeps the ad SDK from starting")
    func debugArgumentKeepsAdsOff() {
        // Every `-mx*` switch the app reads (MornixApp's launch-argument
        // list), plus the explicit one. Each on its own must be enough.
        let switches = ["-mxTab", "-mxTheme", "-mxAppearance", "-mxLang", "-mxHourCycle", "-mxNow",
                        "-mxSeed", "-mxEditor", "-mxRing", "-mxPermission", "-mxAdBannerHeight", "-mxNoAds"]
        for flag in switches {
            #expect(MornixApp.noAds(in: [flag]), "\(flag) alone must keep the SDK off")
            // The realistic shape: the switch, then its value, among the
            // standard arguments a UI-test launch also carries.
            let launch = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", flag, "value", "-mxTheme", "light"]
            #expect(MornixApp.noAds(in: launch), "\(flag) among other arguments must keep the SDK off")
        }
    }

    /// What must NOT count: a launch with no `-mx*` argument (the app in the
    /// simulator, started by hand — ads on), and standard arguments that
    /// merely look similar (`-AppleLanguages` is in every UI-test launch but
    /// is not a Debug switch of ours; `-mx` in another case is not a switch
    /// of ours either, now or later).
    @Test("only a -mx* switch keeps the ad SDK off")
    func onlyDebugArgumentsKeepAdsOff() {
        #expect(!MornixApp.noAds(in: []), "no arguments: the SDK starts")
        #expect(!MornixApp.noAds(in: ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]), "standard arguments alone do not count")
        #expect(!MornixApp.noAds(in: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]), "a standard argument that is not ours does not count")
        #expect(!MornixApp.noAds(in: ["-mx", "value"]), "`-mx` with nothing after it is not a switch")
        #expect(!MornixApp.noAds(in: ["-mxtab", "alarms"]), "`-mx` + a lowercase letter is not one of our switches")
        #expect(!MornixApp.noAds(in: ["-MXTab", "alarms"]), "the prefix is case-sensitive")
        #expect(!MornixApp.noAds(in: ["-mx-Tab", "alarms"]), "`-mx` + a hyphen is not one of our switches")
    }

    // MARK: - The consent gate: no request without consent (M11)

    #if ENABLE_ADS
    /// Hosts a banner — gate `canRequestAds` as given, in a container
    /// `containerWidth` wide — and returns the SDK view's coordinator after
    /// SwiftUI has committed a layout, so that the test can read whether a
    /// request went out. Same hosting as `bannerSize`, minus the measuring.
    ///
    /// The gate is set through `MxAdClient.debugSetCanRequestAds(_:)` and
    /// put back to `false` on the way out: the client is the shared one, and
    /// a gate left open would reach every banner a later test hosts.
    ///
    /// Returns `nil` when the SDK view is not in the tree (the assertion
    /// then fails with a message instead of crashing the run).
    @MainActor
    private func hostedBanner(containerWidth: CGFloat, canRequestAds: Bool,
                              reports: AdReportStore? = nil,
                              _ body: (MxBannerRepresentable.Coordinator) -> Void) {
        let client = MxAdClient.shared
        client.debugSetCanRequestAds(canRequestAds)
        defer { client.debugSetCanRequestAds(false) }
        let view = hosted(AdBannerView(page: .alarms), reports: reports)
        let host = UIHostingController(rootView: view)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            Issue.record("no window scene: the banner could not be hosted")
            return
        }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        let box = UIView()
        box.frame = CGRect(x: 0, y: 0, width: containerWidth, height: 1000)
        container.view.addSubview(box)
        box.addSubview(host.view)
        host.view.frame = box.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.rootViewController = container
        window.isHidden = false
        container.view.layoutIfNeeded()
        // Give SwiftUI one turn to commit the layout to the hosted view —
        // `updateUIView` runs in that turn, and the request with it.
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        container.view.layoutIfNeeded()

        func findBanner(_ view: UIView) -> BannerView? {
            if let banner = view as? BannerView { return banner }
            for sub in view.subviews {
                if let banner = findBanner(sub) { return banner }
            }
            return nil
        }
        guard let banner = findBanner(host.view), let coordinator = banner.delegate as? MxBannerRepresentable.Coordinator else {
            Issue.record("the SDK banner view was not found in the hosted view")
            return
        }
        body(coordinator)
    }

    /// The rule "no ad request without consent": the banner sends nothing to
    /// the SDK while `canRequestAds` is `false`, and sends once the gate is
    /// open and it has a width. Pinned on both sides of the gate — the shut
    /// side is the one the product rule is about, and mutation D (the gate
    /// deleted) turns it into a request.
    ///
    /// What is read is `hasRequested`, not the layout: with the gate shut the
    /// banner is 0pt either way, and the layout tests cannot tell a request
    /// that was not sent from one that failed.
    ///
    /// Not covered here, and not claimed: the two other guards in
    /// `updateUIView` — "no width, no request" and "no second request in the
    /// same foreground stay". A hosted banner always has a width and its
    /// `scenePhase` never changes, so neither branch is reachable from a
    /// unit test without inventing a system behaviour the host does not
    /// have.
    @Test("no request without consent; one once the gate is open and the banner has a width")
    @MainActor
    func consentGate() {
        // Gate shut: nothing is sent, however wide the banner is.
        for width in [320.0, 375.0, 440.0] {
            hostedBanner(containerWidth: width, canRequestAds: false) { coordinator in
                #expect(!coordinator.hasRequested, "width \(width), gate shut: the banner sent a request to the SDK")
            }
        }
        // Gate open, width laid out: exactly one request, in the first
        // foreground stay.
        for width in [320.0, 375.0, 440.0] {
            hostedBanner(containerWidth: width, canRequestAds: true) { coordinator in
                #expect(coordinator.hasRequested, "width \(width), gate open: the banner sent no request")
                #expect(coordinator.requestedEpoch == 0, "width \(width), gate open: requestedEpoch is \(coordinator.requestedEpoch), expected 0 (the first foreground stay)")
            }
        }
    }
    #else
    /// No SDK in a build with `MX_ADS=0`, so no request to observe. Kept —
    /// disabled, with the reason — so the ads-off run shows a skip and not a
    /// test that passed over an empty body (see `constants`).
    @Test("no request without consent; one once the gate is open and the banner has a width",
          .disabled("no SDK banner in a build with MX_ADS=0"))
    func consentGate() {}
    #endif

    // MARK: - M12: content rating, and the hide

    #if ENABLE_ADS
    /// R1 — every request is capped at parental guidance. The app will be
    /// rated 4+, and Apple's 2.5.18 wants ads appropriate to the age rating;
    /// the SDK's default is no cap. The line sits before
    /// `MobileAds.shared.start()` and nowhere else, so reading the shared
    /// configuration after `start()` ran is reading exactly that line.
    ///
    /// `client.start()` runs the real consent flow too (a network call that
    /// fails in a test host); the rating is read before the function returns
    /// the main actor, so the order does not matter to the assertion.
    @Test("ads are capped at parental guidance")
    @MainActor
    func contentRating() {
        MxAdClient.shared.start()
        #expect(MobileAds.shared.requestConfiguration.maxAdContentRating == .parentalGuidance)
    }

    /// R14 — a page the user reported sends no new request. Hosted with the
    /// gate *open* (so the only thing that can stop a request is the hide)
    /// and a store whose `hiddenPages` holds the page: nothing is sent. Lift
    /// the hide and the same banner sends its one request — the branch is
    /// the hide, not the gate or the width.
    ///
    /// The mutation this guards: `!isHidden` dropped from the first guard of
    /// `updateUIView` turns the first half red.
    @Test("a reported page sends no request")
    @MainActor
    func reportedPageSendsNoRequest() {
        let defaults = UserDefaults(suiteName: "mx-tests-adbanner-reported")!
        defer { defaults.removePersistentDomain(forName: "mx-tests-adbanner-reported") }
        let reports = AdReportStore(defaults: defaults)
        reports.hide(.alarms)

        for width in [320.0, 375.0, 440.0] {
            hostedBanner(containerWidth: width, canRequestAds: true, reports: reports) { coordinator in
                #expect(!coordinator.hasRequested, "width \(width), page reported: the banner sent a request to the SDK")
            }
        }
        // The same store, hide lifted (as a relaunch does): one request.
        reports.debugUnhide(.alarms)
        for width in [320.0, 375.0, 440.0] {
            hostedBanner(containerWidth: width, canRequestAds: true, reports: reports) { coordinator in
                #expect(coordinator.hasRequested, "width \(width), hide lifted: the banner sent no request")
            }
        }
    }
    #else
    /// No SDK configuration and no banner with `MX_ADS=0` — skipped, with
    /// the reason (see `constants`).
    @Test("ads are capped at parental guidance",
          .disabled("no SDK in a build with MX_ADS=0"))
    func contentRating() {}

    @Test("a reported page sends no request",
          .disabled("no banner in a build with MX_ADS=0"))
    func reportedPageSendsNoRequest() {}
    #endif

    // MARK: - Geometry: the banner itself

    #if ENABLE_ADS
    /// What a banner asks of its parent, measured on the banner alone — the
    /// number the scaffold's column sees when it lays the banner out.
    ///
    /// This is the *banner's own* frame, the one thing `reservedHeight`
    /// (which measures a whole page) does not isolate: with no ad the
    /// banner is 0pt tall — the product rule — and with an ad of N pt it is
    /// N + 8, the ad plus the gap it brings to the tab bar.
    ///
    /// What it deliberately does not measure: the SDK view's own frame.
    /// `BannerView` has an intrinsic size the SDK sets (50–64pt by width on
    /// a 2× device, reported in pixels), and it keeps it while the SwiftUI
    /// view around it is 0pt — by design, the view exists for the banner's
    /// whole life so the SDK can load into it. Reading it says nothing about
    /// what the page reserves.
    @Test("banner alone asks for 0 without an ad and ad + 8 with one, as wide as its container")
    @MainActor
    func bannerGeometry() {
        for width in [320.0, 375.0, 393.0, 402.0, 440.0] {
            // No ad: nothing asked of the parent.
            let empty = bannerSize(containerWidth: width)
            #expect(empty != nil, "width \(width): the banner was not found in the hosted view")
            guard let empty else { continue }
            #expect(empty.height <= 0.5, "width \(width): banner is \(empty.height)pt tall with no ad")
            #expect(abs(empty.width - width) <= 0.5, "width \(width): banner is \(empty.width)pt wide, expected its container's \(width)")
            // An ad of each height the SDK may return.
            for ad in [50.0, 60.0, 90.0] {
                let size = bannerSize(containerWidth: width, debugAdHeight: ad)
                #expect(size != nil, "width \(width), ad \(ad): the banner was not found in the hosted view")
                guard let size else { continue }
                #expect(abs(size.height - (ad + 8)) <= 0.5, "width \(width), ad \(ad): banner is \(size.height)pt tall, expected the ad plus the gap (\(ad + 8))")
                #expect(abs(size.width - width) <= 0.5, "width \(width), ad \(ad): banner is \(size.width)pt wide, expected its container's \(width)")
            }
        }
    }
    #else
    /// There is no banner to measure with `MX_ADS=0`. The ads-off shape —
    /// nothing reserved on any page — is asserted by
    /// `AdBannerUITests.testNoAdReservesNothingOnEveryTab`, which runs in
    /// both builds; this keeps the name present in the ads-off run as a
    /// skip rather than an empty pass. (The trait is an argument of `@Test`;
    /// see `constants`.)
    @Test("banner alone asks for 0 without an ad and ad + 8 with one, as wide as its container",
          .disabled("no banner in a build with MX_ADS=0"))
    func bannerGeometry() {}
    #endif

    // MARK: - Geometry: what the page reserves

    /// The page reserves nothing without an ad, and exactly `ad + 8` with
    /// one. Read from the scroll view's real frame on three device sizes.
    @Test("page reserves 0 without an ad and exactly ad + 8 with one")
    @MainActor
    func reservedHeight() {
        for size in [CGSize(width: 320, height: 568), CGSize(width: 393, height: 852), CGSize(width: 440, height: 956)] {
            // A page without a banner (Settings).
            let noPage = contentHeight(containerSize: size, adPage: nil)
            #expect(noPage > 0, "\(size): content height without a page was not measured")
            #expect(noPage == size.height, "\(size): scroll view is \(noPage)pt tall without a banner page, expected the full \(Int(size.height))pt")
            #if ENABLE_ADS
            // A banner page with no ad: identical to no banner at all.
            let noAd = contentHeight(containerSize: size, adPage: .alarms)
            #expect(noAd > 0, "\(size): content height with no ad was not measured")
            #expect(noAd == size.height, "\(size): scroll view is \(noAd)pt tall with a banner that has no ad, expected the full \(Int(size.height))pt — a hole is reserved for an ad that is not there")
            // With an ad of N pt: exactly N + 8 less.
            for ad in [50.0, 60.0, 90.0] {
                let withAd = contentHeight(containerSize: size, adPage: .alarms, debugAdHeight: ad)
                #expect(withAd > 0, "\(size), ad \(ad): content height was not measured")
                #expect(abs(noAd - withAd - (ad + 8)) <= 0.5,
                       "\(size), ad \(ad): banner reserved \(noAd - withAd)pt, expected \(ad + 8)")
            }
            #endif
        }
    }

    // MARK: - Label contrast (AGENT-GUIDE M5 acceptance 3)

    /// The "广告 / Ad" label is `MxAdInk` on the banner's `MxAd` fill. The
    /// ratio is computed from the asset catalogue, for both appearances, and
    /// must reach WCAG AA (4.5:1) — DESIGN.md §3.4 "所有文字对比度 ≥ 4.5:1".
    ///
    /// M11: the real banner shows the SDK's creative, not our label on our
    /// fill — but the "广告 / Ad" accessibility label stays, and the tokens
    /// stay in the catalogue for it. The contrast they reach is still the
    /// one the design promises, so the check stays.
    @Test("the ad label reaches 4.5:1 on the ad fill in both appearances")
    func labelContrast() {
        for dark in [false, true] {
            let ink = TestColor.rgba("MxAdInk", dark: dark)
            let ad = TestColor.rgba("MxAd", dark: dark)
            let ratio = TestColor.contrast(ink, ad)
            #expect(ratio >= 4.5, "\(dark ? "dark" : "light"): MxAdInk on MxAd is \(ratio):1")
        }
    }
}
