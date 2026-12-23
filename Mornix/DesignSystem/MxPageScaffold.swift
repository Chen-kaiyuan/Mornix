import SwiftUI

/// Page-level layout rules that depend on the width (DESIGN.md §8).
enum MxPageLayout {
    /// The widest page that gets the compact margin (DESIGN.md §8:
    /// `compact | 320–375 | 页面边距 16`).
    static let compactWidthLimit: CGFloat = 375

    /// The page margin for a page `width` points wide: 16 up to and
    /// including 375pt, 20 from 376pt up.
    static func pageMargin(forWidth width: CGFloat) -> CGFloat {
        // `pageMarginNarrow` is an untyped `Int` constant; the margin is
        // spelled as a `CGFloat` here so callers never have to convert it.
        width <= compactWidthLimit ? CGFloat(MxSpacing.pageMarginNarrow) : MxSpacing.pageMargin
    }

    /// How far the last control of a bottom sheet's content column sits
    /// above the sheet's bottom edge: the home indicator's 34pt (DESIGN.md
    /// §4.4: the tab bar is "h84, 34 of it the safe area"), the line every
    /// page keeps its primary controls above. The design does not change
    /// with the device, so neither does this.
    static let sheetBottomReserve: CGFloat = 34

    /// The bottom padding of a sheet's content column:
    /// `sheetBottomReserve` less whatever the system has already inset —
    /// 34 on a phone with a home indicator, so nothing to add; 0 on the SE,
    /// so the whole reserve.
    static func sheetBottomPadding(systemInset: CGFloat) -> CGFloat {
        max(0, sheetBottomReserve - systemInset)
    }
}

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
        // The page margin follows the width the scaffold is given
        // (DESIGN.md §8: 16 on compact widths, 20 otherwise). This is the
        // one place the width is read: the pages themselves are width-
        // agnostic, and nothing below has to ask.
        //
        // `GeometryReader` is greedy in both axes and top-left-aligns its
        // child, so the frame below restates the scaffold's own semantics
        // (fill the proposal, content leading at the top) instead of
        // inheriting the reader's. `AdBannerTests.reservedHeight` and
        // `DesignSpacingTests.pageMarginFollowsTheWidth` hold this in place.
        GeometryReader { proxy in
            page(margin: MxPageLayout.pageMargin(forWidth: proxy.size.width))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.mxBackground.ignoresSafeArea())
    }

    /// The scaffold proper, at a settled margin.
    private func page(margin: CGFloat) -> some View {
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
                    MxPageTitleRow(titleKey: titleKey, trailing: trailing)
                    content()
                }
                .padding(.horizontal, margin)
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
        // The column fills what it is given, with its content at the top:
        // the frame `GeometryReader` would otherwise impose is top-left
        // alignment at the child's ideal size, which would let the scroll
        // view collapse and leave the banner in the middle of the page.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension MxPageScaffold where Trailing == EmptyView {
    init(titleKey: String, showsAd: Bool,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(titleKey: titleKey, showsAd: showsAd, trailing: { EmptyView() }, content: content)
    }
}