import SwiftUI

/// Bottom ad-banner placeholder (DESIGN.md §5 "固定底部区").
///
/// M0 scope: a static placeholder only — no ad SDK (product decision #5).
/// M5 will extend this view; it is the single entry point for a future SDK.
///
/// Geometry: height 60, horizontal inset 16, fill `MxAd`, corner radius 14,
/// centered "广告 / Ad" label in `mxMicroInk3` / `mxAdInk`.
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
#if ENABLE_ADS
struct AdBannerView: View {
    static let height: CGFloat = 60
    static let horizontalInset: CGFloat = 16
    static let spacingToTabBar: CGFloat = 8

    var body: some View {
        Text("ad.label")
            // `micro-ink3` has tracking 0, so the plain font is exact.
            .font(.mxMicroInk3)
            .foregroundStyle(Color.mxAdInk)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background(Color.mxAd)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, Self.horizontalInset)
            .accessibilityIdentifier("mx.adBanner")
            .accessibilityLabel(Text("ad.label"))
    }
}
#endif
