import SwiftUI

/// Shared scaffolding for the four tab root views (brief §4.10).
///
/// Structure: the page background is `MxBackground` (so light *and* dark mode
/// show the designed paper / night colours, not the system default); the
/// title row — the large `mxTitlePage` title at the top-left with the page
/// margin and an optional trailing accessory, as the Alarms page's "+" — and
/// the content scroll together inside one `ScrollView` (DESIGN.md §5: "列表区
/// 可滚动，标题随滚动"); and the ad placeholder, for the three pages that carry
/// one, is a sibling below the scroll view, pinned above the tab bar.
///
/// Settings passes `showsAd: false` (DESIGN.md §5: "设置页无广告位").
struct MxPageScaffold<Content: View, Trailing: View>: View {
    /// Localisation key of the page title, resolved in the app's selected language.
    let titleKey: String
    var showsAd: Bool
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    init(titleKey: String, showsAd: Bool,
         @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() },
         @ViewBuilder content: @escaping () -> Content) {
        self.titleKey = titleKey
        self.showsAd = showsAd
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        // No spacing on the column: the banner must sit flush under the
        // scroll view so that it reserves exactly its own `60 + 8pt`. The
        // title's `sp-2` gap to the content is set on the title row itself.
        VStack(alignment: .leading, spacing: 0) {
            // The page — title row and content — scrolls, as DESIGN.md §5
            // has it ("列表区可滚动，标题随滚动"). Without a scroll view a
            // page taller than the screen was centred in the space left by
            // the title and the ad banner, so its top — the title row — was
            // pushed off-screen (three alarm rows on the 375×667 phone put
            // the title at y = −38).
            //
            // The banner is laid out *below* the scroll view in this column,
            // not as a `safeAreaInset`: a scroll view turns a safe-area inset
            // into scroll range only — its visible area still ran to the
            // bottom of the screen, so an alarm card showed through the 8pt
            // gap between the banner and the tab bar. As a sibling, the
            // banner takes its 60 + 8pt out of the column first, the scroll
            // view's visible area ends at the top of the banner, and content
            // that does not fit is reached by scrolling and stops clear of
            // the opaque banner. That is the M0 rule, "the banner reserves
            // exactly 68pt", held by `AdBannerTests.reservedHeight`.
            //
            // `scrollBounceBehavior(.basedOnSize)` keeps a page that fits
            // (Settings, the empty list) fixed, as it was before.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center) {
                        MxLocalizedText(key: titleKey)
                            .mxType("title-page")
                            .foregroundStyle(Color.mxInk)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("mx.pageTitle")
                        Spacer(minLength: MxSpacing.sp3)
                        trailing()
                    }
                    .padding(.bottom, MxSpacing.sp2)
                    content()
                }
                .padding(.horizontal, MxSpacing.pageMargin)
                .padding(.top, MxSpacing.sp2)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.top)
            #if ENABLE_ADS
            if showsAd {
                AdBannerView()
                    .padding(.bottom, AdBannerView.spacingToTabBar)
            }
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.mxBackground.ignoresSafeArea())
    }
}

extension MxPageScaffold where Trailing == EmptyView {
    init(titleKey: String, showsAd: Bool,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(titleKey: titleKey, showsAd: showsAd, trailing: { EmptyView() }, content: content)
    }
}