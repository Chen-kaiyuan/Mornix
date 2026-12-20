import SwiftUI

/// The in-app centred confirmation dialog (DESIGN.md §4.6 "Alert（居中确认）",
/// §9.2 item 7). Used for "Set for tomorrow?" and "Delete Alarm?" — never the
/// system `confirmationDialog`.
///
/// It is presented as an overlay on the editor sheet, which is the SwiftUI
/// counterpart of the prototype's stacked `#confirm-sheet`: the sheet below
/// stays visible but dimmed.
struct MxConfirmDialog: View {
    /// Which button sits on the right (the action that confirms).
    enum Style {
        /// Filled accent button: an affirmative action ("Set for tomorrow").
        case affirmative
        /// Soft red button: a destructive action ("Delete").
        case destructive
    }

    let titleKey: String
    /// The body text. Already localised and formatted (it may carry a time).
    let message: String
    let cancelKey: String
    let confirmKey: String
    let style: Style
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @Environment(\.mx.language) private var language

    var body: some View {
        ZStack {
            // Scrim (DESIGN.md §4.6): the page behind stays visible but dimmed.
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onCancel() }
                .accessibilityHidden(true)

            // The card, as tall as its content, and no taller than the space
            // the screen leaves it (`maxHeightReserve` above and below the
            // safe areas). `ViewThatFits` measures the first child — the
            // card as it has always been — against that space and shows it
            // whenever it fits: at every size the matrix captures, the
            // layout below is the one `main` shipped, to the pixel. Only a
            // card too tall for the screen takes the second child, where the
            // title and the message scroll and the two buttons stay put
            // (`scrollingCard`). The comparison is on the height only; the
            // width is the same in both.
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    texts
                    buttons
                }
                .padding(MxSpacing.sp7)
                // clamp(300, screen − 32, 340): no narrower than 300, no wider than 340.
                .frame(minWidth: Self.minWidth, maxWidth: Self.maxWidth)
                .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: Color(red: 26 / 255, green: 22 / 255, blue: 18 / 255).opacity(0.22),
                        radius: 24, y: 16)

                scrollingCard
            }
            .padding(.horizontal, MxSpacing.sp6)
            .padding(.vertical, Self.maxHeightReserve)
        }
        .mxTransition(.scale(scale: 0.96).combined(with: .opacity), reduced: .opacity)
    }

    /// The title over the message. A `ViewBuilder`, not a container, so that
    /// in the card that fits they sit in the card's own `VStack` exactly as
    /// they did before the card could scroll.
    @ViewBuilder
    private var texts: some View {
        MxLocalizedText(key: titleKey)
            .mxScaledType("title-sheet")
            .foregroundStyle(Color.mxInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, MxSpacing.sp1)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("mx.confirm.title")
        Text(message)
            .mxScaledType("caption")
            .foregroundStyle(Color.mxInk2)
            .multilineTextAlignment(.center)
            .padding(.top, MxSpacing.sp2 - 2)
            .padding(.bottom, MxSpacing.sp6)
            .accessibilityIdentifier("mx.confirm.message")
    }

    /// The card for a screen too short for it whole: the title and the
    /// message scroll inside the space the buttons leave; the buttons never
    /// move, so the user always sees what the dialog asks and can always
    /// answer it. The text keeps its centred alignment across the card's
    /// full width, as it has when nothing scrolls.
    private var scrollingCard: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    texts
                }
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            buttons
        }
        .padding(MxSpacing.sp7)
        .frame(minWidth: Self.minWidth, maxWidth: Self.maxWidth)
        .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(red: 26 / 255, green: 22 / 255, blue: 18 / 255).opacity(0.22),
                radius: 24, y: 16)
    }

    /// `clamp(300px, 100vw − 32px, 340px)` — 270 would truncate the English
    /// "Choose again" at 16pt (DESIGN.md §9.2 item 7).
    static let minWidth: CGFloat = 300
    static let maxWidth: CGFloat = 340

    /// The least space between the card and the top and the bottom of the
    /// safe area. DESIGN.md §4.6 gives the alert no outer margin, so this is
    /// chosen: `sp8` (24pt) — the page's own 20pt margin plus 4, enough that
    /// the scrim stays tappable (it cancels) above and below a card at its
    /// tallest, and that the card's 24pt-radius shadow has room to fade
    /// inside the screen. The card's height is therefore at most the safe
    /// area's height less 48pt: 599pt on the SE, 730pt on the 18 Pro.
    static let maxHeightReserve: CGFloat = MxSpacing.sp8

    private var buttons: some View {
        HStack(spacing: MxSpacing.sp4) {
            MxDialogButton(title: language.string(cancelKey, in: .main), style: .secondary) {
                onCancel()
            }
            .accessibilityIdentifier("mx.confirm.cancel")

            MxDialogButton(title: language.string(confirmKey, in: .main),
                           style: style == .destructive ? .destructive : .primary) {
                onConfirm()
            }
            .accessibilityIdentifier("mx.confirm.ok")
        }
    }
}

/// One button of the confirm dialog: h44, radius 14, 16pt, single line, and
/// two of them always equally wide (the design's `minmax(0,1fr)`).
struct MxDialogButton: View {
    enum Style: Equatable {
        /// `MxAccent` fill, `MxOnAccent` text.
        case primary
        /// `MxSurface` fill with a `MxLine` stroke, `MxInk` text.
        case secondary
        /// `MxRedSoft` fill, `MxRed` text.
        case destructive
    }

    let title: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .mxScaledFont(size: 16, weight: style == .secondary ? .regular : .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    if style == .secondary {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.mxLine, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(MxPressButtonStyle())
    }

    private var fill: Color {
        switch style {
        case .primary: Color.mxAccent
        case .secondary: Color.mxSurface
        case .destructive: Color.mxRedSoft
        }
    }

    private var foreground: Color {
        switch style {
        case .primary: Color.mxOnAccent
        case .secondary: Color.mxInk
        case .destructive: Color.mxRed
        }
    }
}
