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

            VStack(spacing: 0) {
                MxLocalizedText(key: titleKey)
                    .mxType("title-sheet")
                    .foregroundStyle(Color.mxInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, MxSpacing.sp1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("mx.confirm.title")
                Text(message)
                    .mxType("caption")
                    .foregroundStyle(Color.mxInk2)
                    .multilineTextAlignment(.center)
                    .padding(.top, MxSpacing.sp2 - 2)
                    .padding(.bottom, MxSpacing.sp6)
                    .accessibilityIdentifier("mx.confirm.message")
                buttons
            }
            .padding(MxSpacing.sp7)
            // clamp(300, screen − 32, 340): no narrower than 300, no wider than 340.
            .frame(minWidth: Self.minWidth, maxWidth: Self.maxWidth)
            .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color(red: 26 / 255, green: 22 / 255, blue: 18 / 255).opacity(0.22),
                    radius: 24, y: 16)
            .padding(.horizontal, MxSpacing.sp6)
        }
        .transition(.scale(scale: 0.96).combined(with: .opacity))
    }

    /// `clamp(300px, 100vw − 32px, 340px)` — 270 would truncate the English
    /// "Choose again" at 16pt (DESIGN.md §9.2 item 7).
    static let minWidth: CGFloat = 300
    static let maxWidth: CGFloat = 340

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
                .font(.system(size: 16, weight: style == .secondary ? .regular : .semibold))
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

/// Press state of the design's filled buttons: `opacity .72` + `scale(.97)`
/// (DESIGN.md §4.1), 120 ms. Disabled controls keep their size.
struct MxPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
