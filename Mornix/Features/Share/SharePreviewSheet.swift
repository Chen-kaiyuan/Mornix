import SwiftUI
import UIKit

/// The sheet shown before a card is shared (brief §1 item 4, §4): the exact
/// image, then two actions — **Copy text** and **Share**.
///
    /// The card is rendered once, when the sheet opens, and that one bitmap is
    /// both what is previewed and what the `ShareLink` hands over. Rendered
    /// from the app's language, hour cycle and appearance setting — the
    /// system's colour scheme only when the setting is "follow the system".
    ///
    /// A card taller than the preview box scrolls inside it (AGENT-GUIDE
    /// acceptance 2: "30 圈计次的成绩卡可滚动、不溢出"): the box takes the height
    /// the sheet leaves it, the image inside is full size.
struct SharePreviewSheet: View {
    let kind: ShareCardKind

    @Environment(AppSettings.self) private var settings
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var screenTypeSize
    @Environment(\.dismiss) private var dismiss

    /// The card, rendered once per presentation. `nil` only if the renderer
    /// refused, which it does not for a view of this size.
    @State private var card: ShareCardImage?

    private var language: MxAppLanguage { env.language }

    var body: some View {
        // The sheet's content column. The system insets it by the bottom safe
        // area where there is one (the 18 Pro: 34pt); on a phone without a
        // home indicator (the SE: 0pt) it does not, and the actions ended
        // 14.5pt below the 34pt line every other page keeps its primary
        // controls above (measured at 647.5pt against 633pt). The column is
        // inset here (`MxPageLayout.sheetBottomPadding`, the editor's rule
        // too) so that the actions keep `MxPageLayout.sheetBottomReserve`
        // from the sheet's bottom edge whatever the system inset is.
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.mxLine)
                    .frame(width: 36, height: 5)
                    .padding(.top, MxSpacing.sp2)
                header
                if let card {
                    GeometryReader { proxy in
                        preview(card, width: proxy.size.width, available: proxy.size.height)
                    }
                    // The box between the header and the actions, and no taller than
                    // the brief's ~440. `GeometryReader` is greedy, so the reader
                    // takes exactly what the sheet leaves; the scroll view inside is
                    // then capped at the card's own height (so a short card leaves
                    // the buttons where they are) and at the reader's height (so a
                    // 30-lap card scrolls instead of running under the buttons).
                    .frame(maxHeight: Self.previewMaxHeight)
                    .padding(.horizontal, MxSpacing.sp6)
                    actions(card)
                } else {
                    Spacer()
                }
            }
            .padding(.bottom, MxPageLayout.sheetBottomPadding(systemInset: proxy.safeAreaInsets.bottom))
        }
        .background(Color.mxSurface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        // No identifier on the sheet: a container's identifier would replace
        // its descendants' in the XCUITest tree.
        .task {
            guard card == nil else { return }
            card = kind.rendered(language: language, hourCycle: env.hourCycle,
                                 appearance: kind.appearance(settings: settings, fallback: systemScheme),
                                 screenTypeSize: screenTypeSize)
        }
    }

    /// h56: "Cancel" left, the title centred (DESIGN.md §4.6).
    private var header: some View {
        ZStack {
            MxLocalizedText(key: "share.title")
                // The sheet's own title is on screen, not part of the card
                // image, so it follows the text size like every other
                // `title-sheet`. (Only `ShareCards.swift` stays on `.mxType`.)
                .mxScaledType("title-sheet")
                .foregroundStyle(Color.mxInk)
                .accessibilityIdentifier("mx.share.title")
            HStack {
                Button {
                    dismiss()
                } label: {
                    MxLocalizedText(key: "editor.cancel")
                        .mxScaledFont(size: 17, weight: .regular)
                        .foregroundStyle(Color.mxAccentInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.share.cancel")
                Spacer()
            }
        }
        .frame(height: 56)
        .padding(.horizontal, MxSpacing.sp2 + 2)
    }

    /// The card in the box between the header and the actions.
    ///
    /// Two behaviours, by height (brief §4):
    ///
    /// * A card that fits — or that fits once scaled down, and is still wide
    ///   enough to read (`minReadableWidth`) — is shown **whole**, scaled to
    ///   fit the box (aspect-fit). Nothing is cut.
    /// * A card too tall for that (30 laps: about 2200pt at full width, which
    ///   would shrink to a sliver) is shown at full width and **scrolls**
    ///   inside a box as tall as the space there is — never under the buttons
    ///   (AGENT-GUIDE acceptance 2: "30 圈计次的成绩卡可滚动、不溢出").
    ///
    /// `available` is the height the sheet leaves between the header and the
    /// actions; the box is never taller than `previewMaxHeight`.
    private func preview(_ card: ShareCardImage, width: CGFloat, available: CGFloat) -> some View {
        let boxHeight = min(available, Self.previewMaxHeight)
        let fullHeight = width * card.image.size.height / card.image.size.width
        // The width that makes the whole card `boxHeight` tall.
        let fittedWidth = boxHeight * card.image.size.width / card.image.size.height
        let showsWhole = fullHeight <= boxHeight || fittedWidth >= Self.minReadableWidth
        let cardWidth = showsWhole ? min(width, fittedWidth) : width
        let cardHeight = cardWidth * card.image.size.height / card.image.size.width
        return ScrollView {
            cardImage(card, width: cardWidth, height: cardHeight)
                .frame(width: width)
        }
        .frame(height: showsWhole ? cardHeight : boxHeight)
        .scrollBounceBehavior(.basedOnSize)
    }

    private func cardImage(_ card: ShareCardImage, width: CGFloat, height: CGFloat) -> some View {
        Image(uiImage: card.image)
            .resizable()
            .interpolation(.none)
            // The PNG is 390pt wide with no rounding of its own; the preview
            // clips it to the design's 20pt card radius.
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityLabel(Text(verbatim: card.title(in: language)))
            .accessibilityIdentifier("mx.share.preview")
    }

    /// **Copy text** (secondary) and **Share** (primary) in a row, the sheet's
    /// last item: above them the card, `sp4` apart (never less — the card
    /// scrolls inside its own box rather than running under them).
    private func actions(_ card: ShareCardImage) -> some View {
        HStack(spacing: MxSpacing.sp4) {
            MxDialogButton(title: language.string("share.copyText", in: .main), style: .secondary) {
                UIPasteboard.general.string = kind.text(language: language)
                toast.show("toast.copied")
            }
            .accessibilityIdentifier("mx.share.copy")

            ShareLink(items: [card], preview: { card in
                SharePreview(card.title(in: language), image: card.preview)
            }) {
                MxLocalizedText(key: "share.action")
                    .mxScaledFont(size: 16, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(Color.mxOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color.mxAccent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(MxPressButtonStyle())
            .accessibilityIdentifier("mx.share.submit")
        }
        .padding(.horizontal, MxSpacing.sp6)
        .padding(.vertical, MxSpacing.sp4)
    }

    /// The preview box's ceiling (brief §4: "max height ~440"). The box is
    /// as tall as the card, up to this; a taller card scrolls.
    static let previewMaxHeight: CGFloat = 440

    /// Where "scaled to fit" gives way to "scroll". The brief names both
    /// behaviours but not the line between them; this is the line chosen
    /// (M4 report, Decisions): a card that has to be narrower than this to
    /// fit the box whole is shown at full width and scrolled instead. It is
    /// the point where the card's smallest text, 11pt, would be under 7pt.
    static let minReadableWidth: CGFloat = 240
}
