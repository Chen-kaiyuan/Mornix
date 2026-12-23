import SwiftUI

/// "Next alarm" card (brief §4.1, DESIGN.md §9.2 item 2): three lines in one
/// colour, hierarchy by size only.
///
/// Active (an alarm will ring): `accent-soft` fill, `accent-ink` text.
/// Neutral (nothing enabled): `surface-2` fill, `ink-2` text.
struct AlarmSummaryCard: View {
    @Environment(AlarmStore.self) private var store
    @Environment(\.mx) private var env
    /// The AM/PM run's size (`body-strong`, 17/600), following Dynamic Type
    /// like the rest of the line (rule 2, no cap). A `Font` inside a `Text`
    /// interpolation is a value, so the metric is resolved here.
    @ScaledMetric(relativeTo: .body) private var periodSize: CGFloat = 17

    var body: some View {
        let text = MxText(env)
        let next = store.nextAlarm()
        let active = next != nil
        let tint: Color = active ? .mxAccentInk : .mxInk2
        VStack(alignment: .leading, spacing: MxSpacing.sp1) {
            MxLocalizedText(key: "summary.title")
                .mxScaledType("caption-strong")
                .foregroundStyle(tint)
            if let next {
                timeLine(next.date, text)
                    .accessibilityIdentifier("mx.alarms.summaryTime")
                // Built by interpolation, not `Text + Text`: `+` is deprecated
                // from iOS 26. `Text(verbatim:)` keeps the countdown and the
                // user's label out of the localisation table.
                Text("\(Text(verbatim: TimeFormat.countdown(to: next.date, from: store.now(), locale: text.locale)))\(Text(verbatim: " · "))\(Text(verbatim: AlarmLabel.display(next.alarm.label, locale: text.locale)))")
                    .mxScaledType("caption")
                    .foregroundStyle(tint)
                    .lineLimit(2)
                    .accessibilityIdentifier("mx.alarms.summaryDetail")
            } else {
                MxLocalizedText(key: "summary.none")
                    .mxScaledType("title-summary")
                    .foregroundStyle(tint)
                    .accessibilityIdentifier("mx.alarms.summaryNone")
                MxLocalizedText(key: "summary.noneHint")
                    .mxScaledType("caption")
                    .foregroundStyle(tint)
                    .accessibilityIdentifier("mx.alarms.summaryHint")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MxSpacing.sp6)
        .background(active ? Color.mxAccentSoft : Color.mxSurface2,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.alarms.summaryCard")
    }

    /// "明天 06:00" / "Tomorrow 06:00 AM" — relative day + time. The en AM/PM
    /// run is set smaller (`.summary-time small`: 17/600); zh 12h reads
    /// "明天 上午 6:00" as one run.
    @ViewBuilder
    private func timeLine(_ date: Date, _ text: MxText) -> some View {
        let relative = AlarmPresentation.relativeDate(date, now: store.now(), calendar: store.calendar, locale: text.locale)
        let parts = TimeFormat.parts(hour: store.calendar.component(.hour, from: date),
                                     minute: store.calendar.component(.minute, from: date),
                                     cycle: text.hourCycle, locale: text.locale)
        if let period = parts.period, !parts.periodFirst {
            // The AM/PM run is `body-strong` (17/600): the only 17/600 row of
            // DESIGN.md §3, reached through the scale rather than a literal size.
            Text("\(Text(verbatim: relative))\(Text(verbatim: " "))\(Text(verbatim: parts.digits))\(Text(verbatim: " "))\(Text(verbatim: period).font(.system(size: periodSize, weight: .semibold).monospacedDigit()))")
                .mxScaledType("title-summary")
                .foregroundStyle(Color.mxAccentInk)
        } else {
            Text("\(Text(verbatim: relative))\(Text(verbatim: " "))\(Text(verbatim: parts.rendered))")
                .mxScaledType("title-summary")
                .foregroundStyle(Color.mxAccentInk)
        }
    }
}
