import SwiftUI

/// Shared scaffolding for the four tab root views (brief §4.10).
///
/// Structure: the page background is `MxBackground` (so light *and* dark mode
/// show the designed paper / night colours, not the system default), the
/// large `mxTitlePage` title sits at the top-left with the page margin, and
/// the ad placeholder — for the three pages that carry one — is pinned above
/// the tab bar with a `safeAreaInset`.
///
/// Settings passes `showsAd: false` (DESIGN.md §5: "设置页无广告位").
struct MxPageScaffold<Content: View>: View {
    let titleKey: LocalizedStringKey
    var showsAd: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            Text(titleKey)
                .mxType("title-page")
                .foregroundStyle(Color.mxInk)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mx.pageTitle")
            content()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MxSpacing.pageMargin)
        .padding(.top, MxSpacing.sp2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            #if ENABLE_ADS
            if showsAd {
                AdBannerView()
                    .padding(.bottom, AdBannerView.spacingToTabBar)
            }
            #endif
        }
        .background(Color.mxBackground.ignoresSafeArea())
    }
}
