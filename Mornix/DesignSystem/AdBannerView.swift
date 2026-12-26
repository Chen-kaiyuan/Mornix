import SwiftUI
#if ENABLE_ADS
import GoogleMobileAds
#endif

/// The bottom ad banner — the single entry point of the ad SDK (M11).
///
/// The first release shipped this as a static placeholder (AGENT-GUIDE §2,
/// decision 5, "首版不接 AdMob"); M11 replaces the placeholder with the
/// Google Mobile Ads SDK's banner view behind the same product contract.
/// Everything the contract fixes is unchanged:
///
/// Geometry: horizontal inset 16, corner radius 14, `spacingToTabBar` 8
/// below it — the gap is this view's own padding, and it goes with the ad.
/// The "广告 / Ad" accessibility label stays — an ad has to be
/// recognisable as one.
///
/// # What M11 changes: the height is no longer fixed
///
/// The placeholder was always 60pt. A real anchored adaptive banner is
/// 50–90pt tall on today's phones: the SDK picks the height from the width
/// it is given, and may return a different one with a later creative. So the
/// banner no longer has a constant height; it has a *reserved height*:
///
/// - **Before an ad has arrived, and after one failed to load: nothing.**
///   The view is 0pt tall and the page gets the whole column back. That is
///   the product rule "hide on load failure" (decision ②A), and it applies
///   to the time before the first ad too — a grey box waiting for an ad is
///   the hole the rule forbids just as much as a failed one is.
/// - **While an ad shows: the ad's own height, plus the 8pt gap.**
///
/// The consequence for the page is a layout change the moment an ad arrives:
/// the scroll view shrinks by the banner's height. That is deliberate and
/// preferable to the alternative (reserving a fixed 60pt whether or not
/// there is an ad). The ringing flow, the editor and Settings never show a
/// banner and are not affected.
///
/// # Why the load state lives here, not in `MxAdClient`
///
/// Each of the three pages has its own `AdBannerView`, and they load on
/// their own. A shared "loaded" flag would let the page whose banner is
/// still waiting reserve space for an ad it does not have. So `isLoaded` and
/// `adHeight` are this view's own `@State`.
///
/// # Compile switch
///
/// The whole type is wrapped in `#if ENABLE_ADS`, driven by the build
/// setting `MX_ADS` (`SWIFT_ACTIVE_COMPILATION_CONDITIONS = ...
/// $(MX_ADS_$(MX_ADS))` in project.pbxproj). Turn it off with
///
///     xcodebuild ... MX_ADS=0
///
/// and the type does not exist, `MxPageScaffold` reserves nothing, and —
/// because the `import` is inside the same `#if` — the SDK's types are not
/// compiled at all. Do NOT override `SWIFT_ACTIVE_COMPILATION_CONDITIONS`
/// for this: the definition lives at project level, so `'$(inherited)'` has
/// nothing to inherit and leaves `ENABLE_ADS` in place.
///
/// # Product rules that bind this integration
///
/// Decisions of the project owner (AGENT-GUIDE §2, DESIGN.md §7):
///
/// - **Fixed bottom banner only.** No splash, no interstitial, no rewarded.
/// - **Three pages, and no others** — the pages `MxPageScaffold(adPage:)`
///   names, plus the Alarms page's own scaffold. Never Settings,
///   the editor, the permission flow or the ringing flow. `MxAdUnit.Page`
///   lists the three; a new page cannot pick a banner up by accident.
/// - **Hide on load failure, without affecting any core function.** No
///   retry UI, no error message.
/// - **No ad request without consent.** The request is made only while
///   `MxAdClient.canRequestAds` is `true`.
///
/// # M12: the ⓘ, and the hide
///
/// Apple 2.5.18 also wants the user able to see the ad's targeting
/// information and to report an ad, in the app. The banner SDK offers no
/// entry point for a banner, so the view carries its own: a 44pt ⓘ on the
/// ad's top-right corner (`mx.adInfo`), protruding upward so it takes no
/// row of the page column and covers no pixel of the ad. It opens
/// `AdInfoPanel`.
///
/// Confirming a report hides the banner **on that page** for the rest of the
/// process (`AdReportStore.hiddenPages`, in memory only — a relaunch lifts
/// it). The hide reuses this view's "no ad" path: the first clause of
/// `adHeightToShow`, so the banner is 0pt, the gap 0, the ⓘ gone. While
/// hidden, `updateUIView` sends no new request.
#if ENABLE_ADS
struct AdBannerView: View {
    /// Which page's unit this banner requests. Every banner is created with
    /// it; there is no default, so a page cannot forget to name itself.
    let page: MxAdUnit.Page

    static let horizontalInset: CGFloat = 16
    static let spacingToTabBar: CGFloat = 8

    /// Whether the SDK has delivered an ad to this banner. `false` until it
    /// has and again after a failure: the view's height follows it.
    @State private var isLoaded = false

    /// The loaded ad's height in points, as the SDK reports it.
    @State private var adHeight: CGFloat = 0

    /// M12: `responseInfo.loadedAdNetworkResponseInfo.adNetworkClassName`
    /// of the loaded ad — the only per-ad information the SDK gives a
    /// banner, and the only one a report records. `nil` until an ad has
    /// arrived, and when the SDK names no network.
    @State private var adNetwork: String?

    /// M12: whether the ad-information panel is up. The state is this
    /// view's, not the ⓘ's — see the `.sheet` at the end of `body`.
    @State private var isShowingPanel = false

    /// Bumped on every return to the foreground. A failed banner is 0pt
    /// tall, and the SDK's auto-refresh only runs for a visible one — so
    /// each return is the one new chance a failed banner gets.
    @State private var foregroundEpoch = 0
    @Environment(\.scenePhase) private var scenePhase

    @Environment(MxAdClient.self) private var client
    /// M12: the page's banner disappears from the tree the moment the user
    /// reports the ad on it (`hiddenPages`), until the app is relaunched.
    @Environment(AdReportStore.self) private var reports
    #if DEBUG
    /// Test hook: a banner height to show as if an ad had arrived, without
    /// the SDK delivering one. `nil` in the app; the tests set it through
    /// `debugAdBannerHeight(_:)`. Bypasses the SDK entirely — the real
    /// banner is still created and still requests, but what the page
    /// reserves follows this value, deterministically.
    @Environment(\.mxDebugAdBannerHeight) private var debugHeight: CGFloat?
    #endif

    /// Whether the user reported an ad on this page, and the banner is
    /// hidden for the rest of the process (M12).
    private var isHidden: Bool {
        reports.hiddenPages.contains(page)
    }

    /// The height of the ad itself — the part with the rounded corners and
    /// the `mx.adBanner` identity — or `0` when there is none.
    private var adHeightToShow: CGFloat {
        // The hide outranks everything, the Debug height included: it is the
        // user's explicit action, and the UI tests observe it under a
        // `-mxAdBannerHeight` launch (they never get a real ad).
        if isHidden { return 0 }
        #if DEBUG
        if let debugHeight { return debugHeight }
        #endif
        return isLoaded ? adHeight : 0
    }

    /// The gap between the ad and the tab bar while an ad shows, and `0`
    /// while there is none — so that nothing at all is reserved then.
    private var gapToTabBar: CGFloat {
        adHeightToShow > 0 ? Self.spacingToTabBar : 0
    }

    var body: some View {
        // The width is read after the horizontal inset, so the SDK sizes the
        // ad for the width it will actually get. `GeometryReader` proposes
        // its own size to the child, which is why the frame below — not the
        // reader — sets the height.
        GeometryReader { proxy in
            MxBannerRepresentable(page: page,
                                  width: proxy.size.width,
                                  canRequestAds: client.canRequestAds,
                                  isHidden: isHidden,
                                  foregroundEpoch: foregroundEpoch,
                                  isLoaded: $isLoaded,
                                  adHeight: $adHeight,
                                  adNetwork: $adNetwork)
        }
        // The ad's own height — 0pt until there is an ad. The frame comes
        // before the clip and the identity, so both cover the ad and only
        // the ad: `mx.adBanner` measures `ad`, and the page loses `ad + 8`.
        .frame(height: adHeightToShow)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityIdentifier("mx.adBanner")
        .accessibilityLabel(Text("ad.label"))
        // M12: the ⓘ on the ad's top-right corner, attached to the ad frame
        // (before the gap and the inset, so its corner is the ad's corner)
        // and shifted up by its own height: its bottom edge meets the ad's
        // top edge, it covers no pixel of the ad (Google forbids obscuring
        // an ad, even partly), and it takes no row of the page column. It
        // is not adjacent to the tab bar or to any other control. Only
        // while an ad shows: with none there is nothing to attach it to.
        // The overlay is outside `mx.adBanner`, so the two frames do not
        // intersect.
        .overlay(alignment: .topTrailing) {
            if adHeightToShow > 0 {
                AdInfoButton { isShowingPanel = true }
                    .offset(y: -Self.infoButtonSize)
            }
        }
        // The gap below the ad. It is a padding on the ad, switched off with
        // it — not a constant padding on the view (which kept 8pt reserved
        // while the banner was 0pt: the hole the rule forbids, caught by
        // `AdBannerTests.reservedHeight`), and not the scaffold's business.
        .padding(.bottom, gapToTabBar)
        .padding(.horizontal, Self.horizontalInset)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { foregroundEpoch += 1 }
        }
        // The panel is presented from *this* view, not from the ⓘ. A
        // confirmed report hides the banner, and with it the ⓘ — the
        // overlay's `if` takes it out of the tree. A sheet presented from a
        // view that leaves the tree is dismissed with it, and the
        // confirmation that replaces section ③ would never be seen. This
        // view stays for the page's whole life (0pt, but here).
        .sheet(isPresented: $isShowingPanel) {
            AdInfoPanel(page: page, adNetwork: adNetwork)
        }
    }

    /// The ⓘ's hit area, 44 × 44 (DESIGN.md §8: touch targets ≥ 44×44).
    static let infoButtonSize: CGFloat = 44
}

/// The ⓘ on the banner: a real `Button` whose 44pt frame is the tappable
/// area and whose glyph is small, so that it does not read as part of the
/// ad. It asks its owner to present `AdInfoPanel`.
private struct AdInfoButton: View {
    let action: () -> Void

    @Environment(\.mx.language) private var language

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Color.mxInk2)
                .frame(width: AdBannerView.infoButtonSize, height: AdBannerView.infoButtonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(language.string("ad.info.button", in: .main))
        .accessibilityIdentifier("mx.adInfo")
    }
}

/// The SDK's `BannerView` in the SwiftUI tree, and the delegate that follows
/// its load state.
///
/// The UIKit view exists for the whole life of the banner — also while it is
/// 0pt tall and waiting for its first ad — because the SDK loads *into* a
/// view and reports back through that view's delegate. What is hidden is its
/// SwiftUI frame, not the view.
///
/// Not `private`: its `Coordinator` carries the one thing a test can read
/// about the consent gate — `hasRequested` — and the SDK's `BannerView` is
/// what the test finds in the hosted tree (`banner.delegate`). Internal to
/// the module; nothing outside it can name the type.
struct MxBannerRepresentable: UIViewRepresentable {
    let page: MxAdUnit.Page
    let width: CGFloat
    let canRequestAds: Bool
    /// M12: the user reported an ad on this page; the banner is 0pt and
    /// must send no new request until the app is relaunched.
    let isHidden: Bool
    /// Counts the returns to the foreground, so that a banner whose request
    /// failed gets one more — see `updateUIView`.
    let foregroundEpoch: Int
    @Binding var isLoaded: Bool
    @Binding var adHeight: CGFloat
    /// M12: the loaded ad's network, for the report record.
    @Binding var adNetwork: String?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeInvalid)
        banner.delegate = context.coordinator
        banner.adUnitID = MxAdUnit.id(for: page)
        // A creative must not draw outside the 14pt rounded clip SwiftUI
        // applies; the SDK's view is opaque where it has an ad.
        banner.clipsToBounds = true
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        // The request waits for three things: a width to size the ad by, the
        // consent gate open, and the page not reported. `updateUIView` runs
        // on every state change of the parent, so whichever arrives last
        // triggers it.
        //
        // A page that is reported (M12) sends nothing more from here. An ad
        // already loaded stays in the `BannerView` but is not shown — the
        // view is 0pt — and the SDK's auto-refresh keeps running for it;
        // that is accepted (the hide ends with the process anyway).
        guard width > 0, canRequestAds, !isHidden else { return }
        // Once per foreground stay. While an ad shows, the console's
        // auto-refresh is the only retry there is — a second `load` from
        // here would stack requests. But the auto-refresh runs only for a
        // banner that is *visible*, and a failed banner is 0pt tall, so a
        // failure would otherwise hide it for good. Each return to the
        // foreground (`foregroundEpoch`) is one new chance, bounded by the
        // user's own app switches instead of a timer of ours.
        guard coordinator.requestedEpoch != foregroundEpoch, !isLoaded else { return }
        coordinator.requestedEpoch = foregroundEpoch
        // The deprecated call is the deliberate choice (project owner,
        // 2026-12-24): the anchored adaptive size caps the height at 15% of
        // the screen, where its replacement (`largeAnchoredAdaptiveBanner`)
        // allows up to 20%. The SDK still supports it in 13.13.
        banner.adSize = currentOrientationAnchoredAdaptiveBanner(width: width)
        banner.load(Request())
    }

    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        var parent: MxBannerRepresentable
        /// The foreground epoch of the last request sent.
        var requestedEpoch = -1

        init(_ parent: MxBannerRepresentable) { self.parent = parent }

        /// Whether this banner has ever sent a request to the SDK — the
        /// observable form of the rule "no ad request without consent"
        /// (M11). Read by `AdBannerTests.consentGate`, together with
        /// `requestedEpoch`, which it also asserts the value of (the first
        /// foreground stay): "sent exactly one, and it was this one".
        ///
        /// It is `false` after the banner has been hosted with the gate
        /// shut, and `true` from the first `load` on — also after a failed
        /// one, since a request was still made.
        var hasRequested: Bool { requestedEpoch >= 0 }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            parent.isLoaded = true
            parent.adHeight = cgSize(for: bannerView.adSize).height
            // M12: the one fact about the ad itself that a report may store.
            parent.adNetwork = bannerView.responseInfo?.loadedAdNetworkResponseInfo?.adNetworkClassName
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            // Hide. The SDK's auto-refresh may try again while the banner is
            // in the tree; the next foreground stay surely does.
            parent.isLoaded = false
            parent.adNetwork = nil
        }
    }
}
#endif
