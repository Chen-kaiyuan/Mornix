import AlarmKit
import SwiftUI
import WidgetKit

// The Live Activity of a Mornix alarm (AGENT-GUIDE §2 decision 2; brief §4).
//
// `AlarmAttributes<Metadata>` is an `ActivityAttributes` whose `ContentState`
// is AlarmKit's `AlarmPresentationState`. The system starts one activity per
// alarm and hands each of its three modes to the views below. The alarm's
// label and the button titles come from `MornixAlarmMetadata`, resolved into
// the app's language when the alarm was scheduled — this extension cannot
// read the app's string table.
//
// Colours follow DESIGN.md ("响铃页固定夜幕 #1C2842 + 日出橙 #FF9B5E"): night
// background, dawn accent, in every mode and appearance.
//
// The design also asks for a Standby form. The iOS 27.3 SDK has no Standby
// API for Live Activities — neither WidgetKit nor ActivityKit mentions it —
// so the system renders Standby from `lockView`, the way it does for every
// Live Activity. Nothing is invented here.
//
// This file cannot use `mxType()` or anything else that depends on the app
// (see `gen-project.py`): `MxColor` and `MxSpacing` only, plus system fonts.

@main
struct MornixWidgetBundle: WidgetBundle {
    var body: some Widget {
        MornixAlarmActivity()
    }
}

struct MornixAlarmActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<MornixAlarmMetadata>.self) { context in
            AlarmLockView(model: AlarmActivityModel(context: context))
        } dynamicIsland: { context in
            let model = AlarmActivityModel(context: context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "alarm.fill")
                        .foregroundStyle(Color.mxDawn)
                        .font(.system(size: 20, weight: .semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    AlarmCountdownText(mode: model.mode)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.mxDawn)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(verbatim: model.label)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.mxNightInk)
                            .lineLimit(1)
                        AlarmModeTitle(mode: model.mode, metadata: model.metadata)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.mxDawn)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    AlarmIslandButtons(model: model)
                }
            } compactLeading: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(Color.mxDawn)
                    .font(.system(size: 14, weight: .semibold))
            } compactTrailing: {
                AlarmCompactTrailing(model: AlarmActivityModel(context: context))
            } minimal: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(Color.mxDawn)
                    .font(.system(size: 14, weight: .semibold))
            }
            .keylineTint(Color.mxDawn)
        }
    }
}

// MARK: - Model

/// What the views need, unpacked from the context in one place.
struct AlarmActivityModel {
    let alarmID: UUID
    let label: String
    let metadata: MornixAlarmMetadata
    let mode: AlarmPresentationState.Mode

    /// `metadata` is optional on `AlarmAttributes` in the SDK. The app always
    /// supplies it when it schedules; if an activity ever arrived without it,
    /// the views fall back to the generic titles rather than crash.
    init(context: ActivityViewContext<AlarmAttributes<MornixAlarmMetadata>>) {
        alarmID = context.state.alarmID
        let metadata = context.attributes.metadata ?? .fallback
        label = metadata.label
        self.metadata = metadata
        mode = context.state.mode
    }

    init(alarmID: UUID = UUID(), label: String, metadata: MornixAlarmMetadata, mode: AlarmPresentationState.Mode) {
        self.alarmID = alarmID
        self.label = label
        self.metadata = metadata
        self.mode = mode
    }
}

extension MornixAlarmMetadata {
    /// What the Live Activity shows for an activity that carries no metadata.
    static let fallback = MornixAlarmMetadata(
        label: "Alarm", hour: 0, minute: 0, activityTitle: "Alarm",
        snoozeTitle: "Snoozing", pausedTitle: "Paused", pauseTitle: "Pause", resumeTitle: "Resume")
}

// MARK: - Lock screen

struct AlarmLockView: View {
    let model: AlarmActivityModel

    var body: some View {
        HStack(spacing: MxSpacing.sp3) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: model.label)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.mxNightInk)
                    .lineLimit(1)
                AlarmModeTitle(mode: model.mode, metadata: model.metadata)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Color.mxNightInk)
            }
            Spacer(minLength: 0)
            AlarmCountdownText(mode: model.mode)
                .font(.system(size: 28, weight: .light, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.mxDawn)
        }
        .padding(.horizontal, MxSpacing.sp5)
        .padding(.vertical, MxSpacing.sp4)
        .containerBackground(for: .widget) { Color.mxNight }
    }
}

// MARK: - Dynamic Island pieces

/// The state's name under the label: "Alarm" while ringing, "Snoozing" in
/// the countdown, "Paused" when paused.
struct AlarmModeTitle: View {
    let mode: AlarmPresentationState.Mode
    let metadata: MornixAlarmMetadata

    var body: some View {
        switch mode {
        case .alert: Text(verbatim: metadata.activityTitle)
        case .countdown: Text(verbatim: metadata.snoozeTitle)
        case .paused: Text(verbatim: metadata.pausedTitle)
        @unknown default: EmptyView()
        }
    }
}

/// Pause / Resume, the two buttons of the expanded island. They are intents:
/// the extension cannot reach the app, and a Live Activity button can only
/// run an `AppIntent` (brief §4).
struct AlarmIslandButtons: View {
    let model: AlarmActivityModel

    var body: some View {
        switch model.mode {
        case .countdown:
            Button(intent: PauseAlarmIntent(alarmID: model.alarmID)) {
                AlarmIslandButtonLabel(title: model.metadata.pauseTitle, symbol: "pause.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.mxDawn)
        case .paused:
            Button(intent: ResumeAlarmIntent(alarmID: model.alarmID)) {
                AlarmIslandButtonLabel(title: model.metadata.resumeTitle, symbol: "play.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.mxDawn)
        case .alert:
            EmptyView()
        @unknown default:
            EmptyView()
        }
    }
}

private struct AlarmIslandButtonLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label {
            Text(verbatim: title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } icon: {
            Image(systemName: symbol)
        }
    }
}

/// The compact island's trailing slot: what fits in roughly 40pt.
struct AlarmCompactTrailing: View {
    let model: AlarmActivityModel

    var body: some View {
        switch model.mode {
        case .alert:
            Image(systemName: "bell.badge.fill")
                .foregroundStyle(Color.mxDawn)
                .font(.system(size: 12, weight: .semibold))
        case .countdown:
            AlarmCountdownText(mode: model.mode)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.mxDawn)
                .frame(maxWidth: 44)
        case .paused:
            Image(systemName: "pause.fill")
                .foregroundStyle(Color.mxDawn)
                .font(.system(size: 12, weight: .semibold))
        @unknown default:
            EmptyView()
        }
    }
}

/// The countdown, run by the system: `Text(timerInterval:)` ticks on its own
/// and this extension never keeps a timer (brief §4).
///
/// Countdown: from now to `fireDate`. Paused: `pauseTime` freezes the text at
/// the time that was left when the countdown stopped, and it does not move.
struct AlarmCountdownText: View {
    let mode: AlarmPresentationState.Mode

    var body: some View {
        switch mode {
        case .countdown(let countdown):
            Text(timerInterval: Date.now...countdown.fireDate, countsDown: true)
        case .paused(let paused):
            let end = Date.now
            let start = end.addingTimeInterval(-paused.totalCountdownDuration)
            Text(timerInterval: start...end, pauseTime: end.addingTimeInterval(-paused.previouslyElapsedDuration),
                 countsDown: true)
        case .alert:
            EmptyView()
        @unknown default:
            EmptyView()
        }
    }
}

// MARK: - Previews

private let previewMetadata = MornixAlarmMetadata(
    label: "Wake up", hour: 7, minute: 30, activityTitle: "Alarm",
    snoozeTitle: "Snoozing", pausedTitle: "Paused", pauseTitle: "Pause", resumeTitle: "Resume")

private func previewCountdown() -> AlarmPresentationState.Mode {
    let now = Date.now
    return .countdown(.init(totalCountdownDuration: 540, previouslyElapsedDuration: 0,
                            startDate: now, fireDate: now.addingTimeInterval(540)))
}

private func previewPaused() -> AlarmPresentationState.Mode {
    .paused(.init(totalCountdownDuration: 540, previouslyElapsedDuration: 120))
}

private func previewAlert() -> AlarmPresentationState.Mode {
    .alert(.init(time: .init(hour: 7, minute: 30)))
}

#Preview("Lock screen — alerting") {
    AlarmLockView(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewAlert()))
        .frame(width: 361)
}

#Preview("Lock screen — snoozing") {
    AlarmLockView(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewCountdown()))
        .frame(width: 361)
}

#Preview("Lock screen — paused") {
    AlarmLockView(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewPaused()))
        .frame(width: 361)
}

#Preview("Dynamic Island — bottom region, snoozing") {
    AlarmIslandButtons(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewCountdown()))
}

#Preview("Dynamic Island — bottom region, paused") {
    AlarmIslandButtons(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewPaused()))
}

#Preview("Dynamic Island — compact trailing, snoozing") {
    AlarmCompactTrailing(model: AlarmActivityModel(label: "Wake up", metadata: previewMetadata, mode: previewCountdown()))
}
