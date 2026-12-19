import SwiftUI

/// The in-app "night" ringing page (brief §4, DESIGN.md §5 "响铃页", the
/// design's `#ring-sheet`): full screen `night`, the time in `display-ring`
/// `dawn`, the label, a note, and two buttons — Snooze and Stop — 56 below
/// the time block. The whole page is one `alertdialog`; nothing on it is an ad.
///
/// It is shown by a `fullScreenCover` while an alarm is `alerting` and the app
/// is in the foreground (the system draws its own card otherwise).
struct AlarmRingingView: View {
    /// What the page shows for one ringing alarm.
    struct Model: Equatable, Identifiable {
        var id: UUID
        /// `nil` when the alarm's time is unknown (its local record is gone).
        var hour: Int?
        var minute: Int?
        var label: String
        /// The repeat line under the label ("周一至周五" / "仅一次").
        var note: String
        var canSnooze: Bool
        var snoozeMinutes: Int
    }

    let model: Model
    let onStop: () -> Void
    let onSnooze: () -> Void

    @Environment(\.mx) private var env

    private var text: MxText { MxText(env) }

    var body: some View {
        ZStack {
            // 夜幕底 — the one forced-dark page; `mxNight` is `#1C2842` in both
            // appearances (DESIGN.md §2.3).
            Color.mxNight.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                MxLocalizedText(key: "ring.brand")
                    .font(.system(size: 11, weight: .semibold))
                    .kerning(3)
                    .foregroundStyle(Color.mxDawn)
                    .accessibilityHidden(true)
                time
                    .padding(.top, 22)
                Text(verbatim: model.label)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.mxNightInk)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
                    .accessibilityIdentifier("mx.ring.label")
                Text(verbatim: model.note)
                    .mxType("caption")
                    .foregroundStyle(Color.mxNightInk)
                    .padding(.top, 6)
                    .accessibilityIdentifier("mx.ring.note")
                actions
                    .padding(.top, 56)
                MxLocalizedText(key: "ring.noAds")
                    .mxType("micro")
                    .foregroundStyle(Color.mxNightInk)
                    .padding(.top, 28)
                    .accessibilityIdentifier("mx.ring.noAds")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, MxSpacing.sp8)
            .padding(.vertical, 28)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    /// The time: `display-ring` (88/300, −2.5) in `dawn`, the AM/PM run set
    /// smaller (the design's `.ring-time small`). Left out when the time is
    /// unknown — the page then shows the label only.
    @ViewBuilder
    private var time: some View {
        if let hour = model.hour, let minute = model.minute {
            MxTimeText(hour: hour, minute: minute, token: "display-ring")
                .foregroundStyle(Color.mxDawn)
                .accessibilityIdentifier("mx.ring.time")
        }
    }

    /// Two equal columns (`minmax(0,1fr)`, gap 12). When the alarm cannot
    /// snooze, Stop takes the whole row (the design's `.solo`).
    private var actions: some View {
        let columns = model.canSnooze
            ? [GridItem(.flexible(), spacing: MxSpacing.sp4), GridItem(.flexible(), spacing: MxSpacing.sp4)]
            : [GridItem(.flexible(), spacing: MxSpacing.sp4)]
        return LazyVGrid(columns: columns, spacing: MxSpacing.sp4) {
            if model.canSnooze {
                button(
                    title: String(format: text.string("ring.snooze"), model.snoozeMinutes),
                    fill: Color.mxNight2, fg: Color.mxDawn, id: "mx.ring.snooze", action: onSnooze)
            }
            button(title: text.string("ring.stop"), fill: Color.mxDawn, fg: Color.mxNight,
                   id: "mx.ring.stop", action: onStop)
        }
        // Centred, and never wider than a comfortable button pair.
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }

    /// h52, radius 16, 17pt semibold, one line (DESIGN.md §5, V5-2).
    private func button(title: String, fill: Color, fg: Color, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(fg)
                .padding(.horizontal, MxSpacing.sp3)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier(id)
    }
}

#Preview("Ring · zh · 24h") {
    var mx = MxEnvironmentValues()
    mx.language = .zhHans
    mx.hourCycle = .h24
    return AlarmRingingView(
        model: .init(id: UUID(), hour: 7, minute: 30, label: "起床", note: "周一至周五",
                     canSnooze: true, snoozeMinutes: 9),
        onStop: {}, onSnooze: {})
        .environment(\.mx, mx)
}

#Preview("Ring · en · 12h · no snooze") {
    var mx = MxEnvironmentValues()
    mx.language = .en
    mx.hourCycle = .h12
    return AlarmRingingView(
        model: .init(id: UUID(), hour: 7, minute: 30, label: "Wake up", note: "Once",
                     canSnooze: false, snoozeMinutes: 9),
        onStop: {}, onSnooze: {})
        .environment(\.mx, mx)
}
