import SwiftUI

/// The dashed empty-state card (DESIGN.md §4.2 "空状态"). It is shown instead
/// of the summary card while the list is empty (brief §4.1).
struct AlarmEmptyStateView: View {
    var body: some View {
        VStack(spacing: MxSpacing.sp1) {
            MxLocalizedText(key: "empty.title")
                .mxScaledType("body")
                .foregroundStyle(Color.mxInk2)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("mx.alarms.emptyTitle")
            MxLocalizedText(key: "empty.hint")
                .mxScaledType("caption")
                .foregroundStyle(Color.mxInk2)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("mx.alarms.emptyHint")
        }
        .padding(.vertical, MxSpacing.sp10 + 2)
        .padding(.horizontal, MxSpacing.sp7)
        .frame(maxWidth: .infinity)
        .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            // 1.5pt dashed `line` — the one card in the design that has a border.
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(Color.mxLine)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.alarms.emptyCard")
    }
}
