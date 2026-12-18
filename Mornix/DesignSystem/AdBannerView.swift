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
/// on by default in Debug and Release (`SWIFT_ACTIVE_COMPILATION_CONDITIONS`
/// in project.pbxproj). Turn it off from the command line:
///
///     xcodebuild ... SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)'
///
/// Note that this override replaces the whole list, so it also drops `DEBUG`.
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
