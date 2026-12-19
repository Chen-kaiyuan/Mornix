import SwiftUI

/// Decides what the ringing page shows, from the runtime state and the local
/// list (brief §3.4, §4). Split out from the view so the decision is testable
/// without SwiftUI.
@MainActor
enum AlarmRinging {
    /// The alarm the ringing page should show, if any: the first ringing id
    /// in the stable order of `AlarmRuntimeState.alertingIDs`.
    ///
    /// A ringing alarm whose local record is gone still rings. The system's
    /// `Alarm` carries neither its label nor its time, so the page offers
    /// only what is certain — "Alarm" and Stop; no invented time, and no
    /// snooze (whether this alarm may snooze is no longer known).
    static func model(runtime: AlarmRuntimeState, store: AlarmStore, locale: Locale,
                      snoozeMinutes: Int, fallbackTitle: String) -> AlarmRingingView.Model? {
        guard let id = runtime.alertingIDs.first else { return nil }
        if let record = store.alarm(id: id) {
            return AlarmRingingView.Model(
                id: id, hour: record.hour, minute: record.minute, label: record.label,
                note: AlarmPresentation.repeatText(for: record, now: store.now(), calendar: store.calendar, locale: locale),
                canSnooze: record.snooze, snoozeMinutes: snoozeMinutes)
        }
        return AlarmRingingView.Model(
            id: id, hour: nil, minute: nil, label: fallbackTitle,
            note: "", canSnooze: false, snoozeMinutes: snoozeMinutes)
    }
}

/// Shows `AlarmRingingView` as a `fullScreenCover` while an alarm is ringing
/// and the app is in the foreground.
///
/// The cover is driven by a value (`item:`), never by a `Binding` whose getter
/// is recomputed: a getter-backed `isPresented` whose `set` does nothing
/// presented an empty cover over the whole app when no alarm was ringing
/// (observed on the iOS 27.3 simulator — a blank page where the Settings tab
/// should have been).
struct AlarmRingingHost: View {
    @Environment(AlarmRuntimeState.self) private var runtime
    @Environment(AlarmStore.self) private var store
    @Environment(AlarmScheduler.self) private var scheduler
    @Environment(AppSettings.self) private var settings
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @Environment(\.scenePhase) private var scenePhase

    private var text: MxText { MxText(env) }

    /// What to present: `nil` hides the cover.
    private var presented: AlarmRingingView.Model? {
        // Only in the foreground: in the background the system's own card is
        // what the user sees.
        guard scenePhase == .active else { return nil }
        return AlarmRinging.model(runtime: runtime, store: store, locale: text.locale,
                                  snoozeMinutes: settings.snoozeMinutes,
                                  fallbackTitle: text.string("alarm.activity.title"))
    }

    var body: some View {
        // A zero-size anchor: the cover covers the whole screen from it.
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .fullScreenCover(item: Binding(
                get: { presented },
                set: { _ in })) { model in
                AlarmRingingView(model: model, onStop: { stop(model.id) }, onSnooze: { snooze(model.id) })
                    // The night colours have a light and a dark value in the
                    // asset catalog, but the ringing page is "night #1C2842
                    // in both appearances" (DESIGN.md §5). The light values
                    // are that fixed set, so the page is laid out in the
                    // light appearance whatever the system's. The status bar
                    // keeps the system appearance: it is the cover's, outside
                    // this environment.
                    .environment(\.colorScheme, .light)
            }
    }

    private func stop(_ id: UUID) {
        if !scheduler.stopRinging(id: id) { toast.show(scheduler.lastFailure?.messageKey ?? "toast.scheduleFailed") }
    }

    /// The alarm is `alerting`, so `countdown(id:)` is the one call to make;
    /// the system card's snooze button does the same itself (observed on the
    /// simulator only).
    private func snooze(_ id: UUID) {
        if !scheduler.snoozeRinging(id: id) { toast.show(scheduler.lastFailure?.messageKey ?? "toast.scheduleFailed") }
    }
}
