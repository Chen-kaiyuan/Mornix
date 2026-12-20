import SwiftUI

/// The bottom ad banner — the single entry point for a future ad SDK.
///
/// Today it is a static placeholder: the first release ships without an ad
/// SDK (AGENT-GUIDE §2, decision 5). M5 changes nothing about how it looks
/// or behaves; it names the seam an SDK integration will plug into.
///
/// Geometry: height 60, horizontal inset 16, fill `MxAd`, corner radius 14,
/// centred "广告 / Ad" label in `mxMicroInk3` / `mxAdInk` (DESIGN.md §5
/// "固定底部区").
///
/// Compile switch: the whole type is wrapped in `#if ENABLE_ADS`. The flag is
/// on by default in Debug and Release. It is driven by the build setting
/// `MX_ADS` (`SWIFT_ACTIVE_COMPILATION_CONDITIONS = ... $(MX_ADS_$(MX_ADS))`
/// in project.pbxproj). Turn it off from the command line:
///
///     xcodebuild ... MX_ADS=0
///
/// Do NOT override `SWIFT_ACTIVE_COMPILATION_CONDITIONS` for this: the
/// definition lives at project level, so `'$(inherited)'` has nothing to
/// inherit and leaves `ENABLE_ADS` in place. See scripts/gen-project.py.
///
/// With the flag off the type does not exist, `MxPageScaffold` reserves
/// nothing, and the page content grows by exactly the banner's `60 + 8pt`
/// while the tab bar stays where it is (measured: `AdBannerUITests`,
/// `docs/reports/m5-report.md`).
///
/// # The seam for an SDK integration
///
/// **What to replace: `PlaceholderLabel`, and nothing else.** It is the one
/// view an integration swaps for the SDK's banner view. Everything around it
/// is the product contract and must not change:
///
/// - the outer `frame(height: Self.height)` — 60pt. A banner is fixed at the
///   bottom of the page and never grows with its creative.
/// - the `horizontalInset` — 16pt on either side.
/// - the `spacingToTabBar` — 8pt, applied by `MxPageScaffold` *below* this
///   view. The banner never moves the tab bar (see below).
/// - the `#if ENABLE_ADS` wrapping. A build with `MX_ADS=0` must compile
///   without the SDK's types at all.
/// - the accessibility identifier `mx.adBanner` and the `ad.label`
///   accessibility label: the UI tests, the screenshot checkers and the
///   "never on these pages" acceptance all locate the banner by them.
///
/// # Product rules that bind any integration
///
/// These are decisions of the project owner (AGENT-GUIDE §2, DESIGN.md §7);
/// an SDK integration implements them, it does not reopen them.
///
/// - **Fixed bottom banner only.** No splash, no interstitial and no
///   rewarded ad anywhere in the app.
/// - **Three pages, and no others.** Alarms, World Clock and Stopwatch — the
///   pages `MxPageScaffold(showsAd: true)` is used on. Never on Settings
///   (`showsAd: false`), and never in the alarm editor, the permission flow
///   or the ringing flow: none of those is built on `MxPageScaffold`, so
///   they cannot pick the banner up by accident — an integration must not
///   add it to them by hand either. DESIGN.md §7 Don'ts 4 and 5.
/// - **Hide on load failure, without affecting any core function.** A
///   banner that fails to load is simply absent: the placeholder must not
///   show in its place, the space is given back to the page, and alarms,
///   scheduling and ringing must work identically whether an ad loaded,
///   failed or never will. There is no retry UI and no error message.
/// - **No tracking identifier without a consent gate.** Any identifier used
///   for advertising (IDFA, the SDK's own app-usage tokens) is read only
///   after the user has consented through a purpose-built prompt. Consent
///   is deliberately *not* implemented here; it is part of the integration
///   and a precondition of it.
/// - **The "广告 / Ad" label stays visible for a real ad.** Advertisements
///   have to be recognisable as such by law and by store policy; the label
///   is not a placeholder artefact to be removed with the placeholder.
#if ENABLE_ADS
struct AdBannerView: View {
    static let height: CGFloat = 60
    static let horizontalInset: CGFloat = 16
    static let spacingToTabBar: CGFloat = 8

    var body: some View {
        PlaceholderLabel()
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background(Color.mxAd)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, Self.horizontalInset)
            .accessibilityIdentifier("mx.adBanner")
            .accessibilityLabel(Text("ad.label"))
    }

    /// What the banner shows until an ad SDK is integrated: the "广告 / Ad"
    /// label, centred on the banner's fill.
    ///
    /// **This is the replacement point for an SDK integration** — swap this
    /// view for the SDK's banner view and leave the rest of `body` as it is
    /// (see the type comment). Its font and colour are the placeholder's
    /// own: a real ad brings its creative, and the "广告 / Ad" label it must
    /// keep is part of that integration.
    private struct PlaceholderLabel: View {
        var body: some View {
            Text("ad.label")
                // `micro-ink3`, scaled with Dynamic Type (rule 2): the label
                // must stay legible — an ad has to be recognisable as one.
                // `micro-ink3` has tracking 0, so the font alone is exact.
                // It fits: the largest size is ~31pt in the fixed 60pt banner.
                .mxScaledType("micro-ink3")
                .foregroundStyle(Color.mxAdInk)
        }
    }
}
#endif
