import SwiftUI

/// One alarm row (brief §4.2, DESIGN.md §9.2 item 1): a `surface` card, radius
/// 20, no border, no shadow; time, label and meta on the left, a switch on the
/// right.
///
/// The whole left part is one button that opens the editor. The switch is its
/// own control and never triggers the edit action.
struct AlarmRowView: View {
    let alarm: AlarmRecord
    let onEdit: () -> Void

    @Environment(AlarmStore.self) private var store
    @Environment(AlarmScheduler.self) private var scheduler
    @Environment(AlarmRuntimeState.self) private var runtime
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env

    private var text: MxText { MxText(env) }

    /// Every text of a switched-off row drops to `ink-3` (DESIGN.md §2.1).
    private var ink: Color { alarm.enabled ? .mxInk : .mxInk3 }
    private var secondaryInk: Color { alarm.enabled ? .mxInk2 : .mxInk3 }

    var body: some View {
        let now = store.now()
        // A snoozing or paused alarm shows that instead of its repeat line
        // (AGENT-GUIDE §2.2 V5-8): it is what the user needs to know now.
        let meta = liveMeta(now: now)
            ?? AlarmPresentation.metaText(for: alarm, now: now, calendar: store.calendar, locale: text.locale)
        // Waiting to be scheduled again outranks the derived pills: it is what
        // the system says now (brief §3.4, last row).
        let pill = runtime.isUnscheduled(alarm.id) ? .unscheduled
            : AlarmPresentation.statusPill(for: alarm, now: now, calendar: store.calendar)
        HStack(alignment: .center, spacing: MxSpacing.sp4) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 0) {
                    MxTimeText(hour: alarm.hour, minute: alarm.minute, token: "display-clock")
                        .foregroundStyle(ink)
                        .accessibilityIdentifier("mx.alarm.time")
                    Text(verbatim: alarm.label)
                        .mxType("label")
                        .foregroundStyle(ink)
                        .padding(.top, 6)
                        .lineLimit(2)
                        .accessibilityIdentifier("mx.alarm.label")
                    HStack(alignment: .center, spacing: 6) {
                        // On the text, not on the row: a container's identifier
                        // would replace the pill's (mx.alarm.pill).
                        Text(verbatim: meta)
                            .mxType("caption")
                            .foregroundStyle(secondaryInk)
                            .accessibilityIdentifier("mx.alarm.meta")
                        if let pill {
                            AlarmStatusPill(pill: pill)
                        }
                    }
                    .padding(.top, 3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mx.alarm.row")

            MxToggle(isOn: binding, accessibilityLabel: text.string("alarm.toggle") + " " + alarm.label)
                .accessibilityIdentifier("mx.alarm.toggle")
        }
        .padding(.vertical, MxSpacing.sp5)
        .padding(.leading, 18)
        .padding(.trailing, MxSpacing.sp5)
        .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        // No identifier on the card: it would replace the switch's. The row's
        // edit button is what tests address (mx.alarm.row).
    }

    /// The row's meta line while the alarm is live in the system: "Snoozing ·
    /// 8:12" or "Paused" (brief §3.4). `nil` for a merely scheduled alarm.
    private func liveMeta(now: Date) -> String? {
        switch runtime.state(of: alarm.id) {
        case .snoozing(let fireDate):
            let remaining = max(0, fireDate.timeIntervalSince(now))
            return String(format: text.string("ring.snoozing"), Self.remaining(remaining))
        case .paused:
            return text.string("ring.paused")
        case .alerting, nil:
            return nil
        }
    }

    /// `m:ss` under an hour, `h:mm:ss` from an hour up.
    static func remaining(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.up))
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    /// The switch. Switching goes to the system through the scheduler, which
    /// asks for the permission the first time an alarm is switched on (brief
    /// §5) and rolls the switch back if the system refuses. An alarm with no
    /// next occurrence is refused before any system call — and explained with
    /// a toast (brief §3.9).
    private var binding: Binding<Bool> {
        Binding(
            get: { alarm.enabled },
            set: { wantsOn in
                // Asked before the scheduler, which would otherwise refuse
                // silently: the scheduler's `guard store.setEnabled` returns
                // without a word when the store says no.
                if wantsOn, let reason = store.blockedReason(for: alarm.id) {
                    toast.show(reason.messageKey)
                    return
                }
                Task { @MainActor in
                    do {
                        try await scheduler.setEnabled(wantsOn, id: alarm.id)
                        toast.show(wantsOn ? "toast.enabled" : "toast.disabled")
                    } catch {
                        // Read the key before clearing: which failure decides
                        // the toast — the limit and a refused permission each
                        // have their own.
                        let key = scheduler.lastFailure?.messageKey ?? AlarmScheduler.Failure.failed.messageKey
                        scheduler.acknowledgeFailure()
                        toast.show(key)
                    }
                }
            }
        )
    }
}

/// A status pill (DESIGN.md §4.5): `surface-2` fill, `ink-2` text 11/600,
/// fully rounded.
struct AlarmStatusPill: View {
    let pill: StatusPill

    @Environment(\.mx.language) private var language

    var body: some View {
        Text(verbatim: language.string(pill.titleKey, in: .main))
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.mxInk2)
            .padding(.vertical, 1)
            .padding(.horizontal, 7)
            .background(Color.mxSurface2, in: Capsule())
            .accessibilityIdentifier("mx.alarm.pill")
    }
}
