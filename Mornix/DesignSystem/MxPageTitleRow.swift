import SwiftUI

/// The title row of a page: the large `title-page` title at the top-left, an
/// optional trailing accessory — the Alarms page's "+" — and the row's `sp-2`
/// gap to the content below it.
///
/// Extracted from `MxPageScaffold` (M9-C3) so that a page whose content is
/// not a `ScrollView` can have the same title row: the Alarms page is a
/// `List` now, and its title is the list's first row, so that it still
/// scrolls with the page (DESIGN.md §5: "列表区可滚动，标题随滚动"). The
/// scaffold renders it through this view unchanged.
///
/// The row brings no margin of its own beyond the `sp-2` gap below it: the
/// page margin and the gap above the title are the caller's to give — the
/// scaffold adds them to the column it lays out, and the Alarms page sets
/// them as its list row insets (`AlarmListView.list(margin:)`).
struct MxPageTitleRow<Trailing: View>: View {
    /// Localisation key of the page title, resolved in the app's selected language.
    let titleKey: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        // The title row: the title and its trailing accessory on
        // one line while they fit. At an enlarged text size the
        // title's single-line width can exceed what the accessory
        // leaves, and a `Text` squeezed to less than a word breaks
        // *inside* the word — measured on the SE at
        // `.accessibility3`, "World Clock" came out "Worl / d /
        // Cloc / k", four lines that pushed the list off screen.
        // So when the two do not fit side by side, the accessory
        // drops under the title and the title keeps the full width,
        // wrapping between words only. The default-size layout
        // (title and "+" on one line) is the first alternative and
        // is unchanged.
        //
        //
        // The first alternative's title is held to one line: a
        // `Text` may otherwise shrink to its longest *word* and
        // still "fit", which is exactly the break this avoids.
        //
        // The second takes the whole width and wraps between
        // words. Past the sizes this milestone is judged at, a
        // single word can outgrow even that — measured on the SE
        // at `.accessibility5`, "Stopwatch" (one word, wider than
        // the 343pt content) broke as "Stopwa / tch" and pushed
        // the page's controls off screen — so the title there may
        // shrink to half size before it is cut. It is the page's
        // name, not content: a smaller title costs less than a
        // page that cannot be used.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center) {
                title.lineLimit(1).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: MxSpacing.sp3)
                trailing()
            }
            VStack(alignment: .leading, spacing: MxSpacing.sp4) {
                title.lineLimit(2).minimumScaleFactor(0.5)
                trailing()
            }
        }
        .padding(.bottom, MxSpacing.sp2)
    }

    /// The page title: the large `title-page` at the top-left, a header for
    /// assistive technology.
    private var title: some View {
        MxLocalizedText(key: titleKey)
            .mxScaledType("title-page")
            .foregroundStyle(Color.mxInk)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("mx.pageTitle")
    }
}

extension MxPageTitleRow where Trailing == EmptyView {
    init(titleKey: String) {
        self.init(titleKey: titleKey, trailing: { EmptyView() })
    }
}
