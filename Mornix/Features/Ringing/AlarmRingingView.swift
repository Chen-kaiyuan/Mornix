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
    /// `.compact` when the phone is on its side: the page switches to the
    /// landscape arrangement (DESIGN.md §8 line 268).
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var text: MxText { MxText(env) }

    var body: some View {
        ZStack {
            // 夜幕底 — the one forced-dark page; `mxNight` is `#1C2842` in both
            // appearances (DESIGN.md §2.3).
            Color.mxNight.ignoresSafeArea()
            if verticalSizeClass == .compact {
                landscape
            } else {
                portrait
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    /// The upright page, as designed (DESIGN.md §5): brand, time, label,
    /// note, the buttons 56 below.
    ///
    /// DESIGN.md §172 also puts a "no ads" note under the buttons. It was
    /// built (M2) and is gone since M10-A: the user ruled it off on the
    /// device (2026-12-23, 「响铃的页面，要去掉红框内容」). The line was a
    /// statement about the page, not a part of it; the page is no ad either
    /// way (DESIGN.md §246).
    private var portrait: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            brand
            time(token: "display-ring")
                .padding(.top, 22)
            label
            note
            actions
                .padding(.top, 56)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MxSpacing.sp8)
        .padding(.vertical, 28)
    }

    /// Landscape (DESIGN.md §8 line 268): the time on the left, the buttons
    /// on the right, side by side.
    ///
    /// An SE on its side is 667 × 375pt — the upright stack needs about 470.
    /// The left column keeps the reading order brand, time, label, note, left
    /// aligned; the right column stacks Snooze over Stop, each the full width
    /// of its column, because two side-by-side buttons beside a 136pt time
    /// would not fit across.
    ///
    /// The time is `display-ring` (88pt) whenever the height takes it, and
    /// `display-clock` (56pt) when it does not: `ViewThatFits` measures the
    /// left column and keeps the first that fits, so the choice follows the
    /// window and not a hard-coded height. (The measured sizes on the SE are
    /// in the M6 report, §Landscape.)
    private var landscape: some View {
        HStack(alignment: .center, spacing: MxSpacing.sp6) {
            ViewThatFits(in: .vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    brand
                    time(token: "display-ring")
                        .padding(.top, 22)
                    label
                    note
                }
                VStack(alignment: .leading, spacing: 0) {
                    brand
                    time(token: "display-clock")
                        .padding(.top, 22)
                    label
                    note
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The buttons only: the "no ads" note that used to sit under them
            // is gone (see `portrait`).
            VStack(spacing: MxSpacing.sp4) {
                actionButtons
            }
            // Never wider than a comfortable column of buttons.
            .frame(maxWidth: 260)
        }
        .padding(.horizontal, MxSpacing.sp8)
        .padding(.vertical, MxSpacing.sp4)
    }

    /// The brand word, shown in the app's language since M9-B
    /// (簡醒 / 简醒 / MORNIX). Decorative: the page's alert already says it
    /// is an alarm, so it is hidden from assistive technology.
    private var brand: some View {
        MxLocalizedText(key: "ring.brand")
            .mxScaledFont(size: 11, weight: .semibold)
            .kerning(3)
            .foregroundStyle(Color.mxDawn)
            .accessibilityHidden(true)
    }

    private var label: some View {
        Text(verbatim: model.label)
            .mxScaledFont(size: 22, weight: .semibold)
            .foregroundStyle(Color.mxNightInk)
            .multilineTextAlignment(.center)
            .padding(.top, 14)
            .accessibilityIdentifier("mx.ring.label")
    }

    private var note: some View {
        Text(verbatim: model.note)
            .mxScaledType("caption")
            .foregroundStyle(Color.mxNightInk)
            .padding(.top, 6)
            .accessibilityIdentifier("mx.ring.note")
    }

    /// The time: `display-ring` (88/300, −2.5) in `dawn`, the AM/PM run set
    /// smaller (the design's `.ring-time small`). Left out when the time is
    /// unknown — the page then shows the label only.
    @ViewBuilder
    private func time(token: String) -> some View {
        if let hour = model.hour, let minute = model.minute {
            // Rule 1: `display-ring` follows the text size up to the cap, then
            // stays fixed — 88pt × 1.55 already fills most of an SE's width.
            MxCappedDynamicType(cap: .mxDisplayCap) {
                MxTimeText(hour: hour, minute: minute, token: token)
                    .foregroundStyle(Color.mxDawn)
                    .accessibilityIdentifier("mx.ring.time")
            }
        }
    }

    /// The upright actions: two equal columns (`minmax(0,1fr)`, gap 12). When
    /// the alarm cannot snooze, Stop takes the whole row (the design's
    /// `.solo`).
    private var actions: some View {
        let columns = model.canSnooze
            ? [GridItem(.flexible(), spacing: MxSpacing.sp4), GridItem(.flexible(), spacing: MxSpacing.sp4)]
            : [GridItem(.flexible(), spacing: MxSpacing.sp4)]
        return LazyVGrid(columns: columns, spacing: MxSpacing.sp4) {
            actionButtons
        }
        // Centred, and never wider than a comfortable button pair.
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }

    /// Snooze (when offered) and Stop. Stacked by the caller: side by side in
    /// a grid upright, one over the other in landscape.
    @ViewBuilder
    private var actionButtons: some View {
        if model.canSnooze {
            button(
                title: String(format: text.string("ring.snooze"), model.snoozeMinutes),
                fill: Color.mxNight2, fg: Color.mxDawn, id: "mx.ring.snooze", action: onSnooze)
        }
        button(title: text.string("ring.stop"), fill: Color.mxDawn, fg: Color.mxNight,
               id: "mx.ring.stop", action: onStop)
    }

    /// h52, radius 16, 17pt semibold, one line (DESIGN.md §5, V5-2).
    ///
    /// The label may shrink to half size before it is cut. At the 0.8 the
    /// design gives buttons elsewhere, "Snooze 9 minutes" at `.accessibility1`
    /// (a 26pt label) read "Snooze 9 mi…" on the SE — measured — and Snooze
    /// is the one button on this page a half-asleep user must not misread.
    /// The floor is only reached at the enlarged sizes, where a 13pt whole
    /// word beats a cut one; at the default size the label fits and does not
    /// shrink at all.
    private func button(title: String, fill: Color, fg: Color, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .mxScaledFont(size: 17, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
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

#Preview("Ring · zh-Hant · 24h") {
    var mx = MxEnvironmentValues()
    mx.language = .zhHant
    mx.hourCycle = .h24
    return AlarmRingingView(
        model: .init(id: UUID(), hour: 7, minute: 30, label: "起床", note: "平日",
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
