import SwiftUI

/// Root view of the Stopwatch tab (M3): the elapsed time, Lap + the main
/// button, Reset, and the lap table.
///
/// The digits sit still — the page never scrolls (`scrollBounceBehavior(
/// .basedOnSize)` in `MxPageScaffold`), with 56pt above and 40pt below them
/// (DESIGN.md §5). The time redraws with a `TimelineView` every hundredth of
/// a second while running, and is static otherwise.
struct StopwatchView: View {
    @Environment(Stopwatch.self) private var stopwatch
    @Environment(\.mx) private var env
    /// The share preview sheet (M4), with the result to show.
    @State private var shareCard: ShareCardKind?

    private var text: MxText { MxText(env) }

    var body: some View {
        MxPageScaffold(titleKey: "tab.stopwatch", adPage: .stopwatch, trailing: {
            // "Share result" (M4, brief §4) as a trailing accessory of the
            // title row, shown only once there is a result to share.
            //
            // Not a fourth button under the controls: the controls sit
            // centred between two spacers, so a row added below them lifts
            // Lap / main / Reset the moment it appears — the jump
            // "按钮位置不跳动" forbids (AGENT-GUIDE §2).
            //
            // The slot is 44pt whether or not the button is in it. The
            // title text is 40.7pt tall, so a button that came and went
            // would make the title row 40.7 ↔ 44 and shift everything
            // below it by half the difference (measured: Lap moved
            // 3.33pt). A fixed-size placeholder holds the row at 44pt.
            ZStack {
                Color.clear
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                if canShare {
                    shareButton
                }
            }
        }) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                display
                    .padding(.bottom, 40)
                controls
                if !stopwatch.laps.isEmpty {
                    lapTable
                        .padding(.top, MxSpacing.sp5)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, 56)
        }
        .sheet(item: $shareCard) { kind in
            SharePreviewSheet(kind: kind)
        }
        .onAppear(perform: openDebugShareSheet)
    }

    /// Whether there is a result to share (brief §4): not running, and a
    /// time on the clock — paused with a time, or reset-free with laps.
    private var canShare: Bool { !stopwatch.isRunning && stopwatch.elapsed > .zero }

    /// The same Icon Circle as the world clock's share button, in the title
    /// row.
    private var shareButton: some View {
        Button {
            shareCard = Self.shareCardKind(stopwatch: stopwatch)
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.mxAccent)
                .frame(width: 44, height: 44)
                .background(Color.mxSurface2, in: Circle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(text.string("sw.share"))
        .accessibilityIdentifier("mx.stopwatch.share")
    }

    /// Debug only: `-mxEditor shareCard` opens the share preview on launch,
    /// for the screenshot matrix (simctl cannot tap). Compiled out in Release.
    private func openDebugShareSheet() {
        #if DEBUG
        guard DebugLaunchOptions.editor == "shareCard", canShare else { return }
        shareCard = Self.shareCardKind(stopwatch: stopwatch)
        #endif
    }

    private static func shareCardKind(stopwatch: Stopwatch) -> ShareCardKind {
        .stopwatch(total: stopwatch.elapsed, laps: stopwatch.laps)
    }

    /// `elapsed` is a computed property: reading it does not by itself
    /// redraw anything when the clock moves on. While running, a
    /// `TimelineView` redraws every hundredth; paused or idle, the time is
    /// a stored value and one draw is enough (no timer runs).
    @ViewBuilder
    private var display: some View {
        if stopwatch.phase == .running {
            TimelineView(.periodic(from: .now, by: 0.01)) { _ in
                StopwatchDisplay(duration: stopwatch.elapsed, running: true)
            }
        } else {
            StopwatchDisplay(duration: stopwatch.elapsed, running: false)
        }
    }

    private var controls: some View {
        VStack(spacing: MxSpacing.sp4) {
            HStack(spacing: MxSpacing.sp4) {
                StopwatchWideButton(key: "sw.lap", style: .secondary, enabled: stopwatch.canLap) {
                    stopwatch.lap()
                }
                .accessibilityIdentifier("mx.stopwatch.lap")
                StopwatchWideButton(key: stopwatch.mainButtonKey, style: .soft, enabled: true) {
                    stopwatch.toggle()
                }
                .accessibilityIdentifier("mx.stopwatch.main")
            }
            StopwatchWideButton(key: "sw.reset", style: .secondary,
                                enabled: stopwatch.elapsed > .zero) {
                stopwatch.reset()
            }
            .accessibilityIdentifier("mx.stopwatch.reset")
        }
    }

    private var lapTable: some View {
        let locale = text.locale
        return VStack(spacing: 0) {
            lapRow(text.string("sw.lap"), text.string("sw.split"), text.string("sw.total"), header: true)
            // Newest first (the prototype's `[...lapEntries].reverse()`).
            ForEach(Array(stopwatch.laps.enumerated()).reversed(), id: \.offset) { index, lap in
                lapRow("\(text.string("sw.lap")) \(index + 1)",
                       StopwatchFormat.string(lap.split), StopwatchFormat.string(lap.total), header: false,
                       spokenSplit: StopwatchFormat.spoken(lap.split, locale: locale),
                       spokenTotal: StopwatchFormat.spoken(lap.total, locale: locale))
            }
        }
    }

    /// `spokenSplit` / `spokenTotal` are the VoiceOver names of the two time
    /// cells; a header row has none (its cells are words already).
    private func lapRow(_ a: String, _ b: String, _ c: String, header: Bool,
                        spokenSplit: String? = nil, spokenTotal: String? = nil) -> some View {
        HStack(spacing: 0) {
            lapCell(a, header: header, align: .leading)
            lapCell(b, header: header, align: .trailing, spoken: spokenSplit)
            lapCell(c, header: header, align: .trailing, spoken: spokenTotal)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.mxLine)
                .frame(height: 1)
        }
    }

    /// One cell of the lap table. A time cell carries its reading as the
    /// accessibility **value** and a sentence as its **name** — VoiceOver
    /// says "42 seconds" rather than "zero zero four two one zero" (the
    /// audit's "Label not human-readable"), and the exact reading stays
    /// readable for anything that needs the number. A word cell has the
    /// text alone.
    @ViewBuilder
    private func lapCell(_ value: String, header: Bool, align: Alignment, spoken: String? = nil) -> some View {
        let cell = Text(verbatim: value)
            .mxScaledType("label")
            .monospacedDigit()
            .foregroundStyle(Color.mxInk)
            .frame(maxWidth: .infinity, alignment: align)
            .padding(.vertical, 11)
            .padding(.horizontal, MxSpacing.sp1)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .accessibilityIdentifier(header ? "mx.stopwatch.lapHeader" : "mx.stopwatch.lapRow")
        if let spoken {
            cell
                .accessibilityLabel(Text(verbatim: spoken))
                .accessibilityValue(Text(verbatim: value))
        } else {
            cell
        }
    }
}

/// The stopwatch's digits: `display-clock` under an hour, `display-clock-sm`
/// from an hour up (the switch is unconditional, DESIGN.md §3), with the
/// hundredths in `mxAccentInk` while running and only then.
///
/// `mxAccentInk`, not `mxAccent`: the hundredths are text, and `mxAccent`
/// is for fills and icons only (`MxColor`, DESIGN.md §2 V5-3). Measured on
/// the page background, `mxAccent` as text reaches a WCAG contrast of 4.08
/// in light (below the 4.5 minimum) and 7.27 in dark, where `mxAccentInk`
/// reaches 5.41 and 9.14 — the coordinator's decision, overriding the one
/// mention of `MxAccent` in the M3 task list.
struct StopwatchDisplay: View {
    let duration: Duration
    let running: Bool

    @Environment(\.mx) private var env

    var body: some View {
        let parts = StopwatchFormat.parts(duration)
        let token = parts.hasHours ? "display-clock-sm" : "display-clock"
        // Rule 1: the digits follow the text size up to the cap, then stay
        // fixed (the page is not scrollable; taller digits would overflow).
        MxCappedDynamicType(cap: .mxDisplayCap) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: parts.main)
                    .mxScaledType(token)
                    .foregroundStyle(Color.mxInk)
                Text(verbatim: ".\(parts.hundredths)")
                    .mxScaledType(token)
                    .foregroundStyle(running ? Color.mxAccentInk : Color.mxInk)
            }
        }
        .accessibilityElement(children: .ignore)
        // Name and value are split the way a stopwatch reads: VoiceOver says
        // the sentence ("3 minutes, 23 seconds") — the audit flags the
        // drawn digits "03:23.10" as not human-readable — and the value
        // keeps the exact reading as drawn, for tests and assistive tech
        // that want the number.
        .accessibilityLabel(Text(verbatim: StopwatchFormat.spoken(duration, locale: MxText(env).locale)))
        .accessibilityValue(Text(verbatim: parts.rendered))
        .accessibilityIdentifier("mx.stopwatch.time")
    }
}

/// One of the stopwatch's h44 buttons (DESIGN.md §4.1): radius 14, single
/// line, full width. A disabled button keeps its size and drops to
/// `opacity .38` — the layout never jumps (brief §5.3).
struct StopwatchWideButton: View {
    enum Style {
        /// `surface` fill with a `line` stroke, `ink` text.
        case secondary
        /// `green-soft` fill, `green` 17/600 text: Start / Resume.
        case soft
    }

    let key: String
    let style: Style
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            MxLocalizedText(key: key)
                .mxScaledFont(size: 17, weight: style == .soft ? .semibold : .regular)
                .foregroundStyle(style == .soft ? Color.mxGreen : Color.mxInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    if style == .secondary {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.mxLine, lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.38)
    }

    private var background: Color {
        switch style {
        case .secondary: .mxSurface
        case .soft: .mxGreenSoft
        }
    }
}
