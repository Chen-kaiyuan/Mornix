import SwiftUI

/// The alarm editor (brief §4.3, §3.7, §4.4): a bottom sheet with the time
/// wheel, label, repeat, weekdays (custom only), snooze and sound.
///
/// Save runs the one-time date resolution first (brief §3.7): a time that has
/// already passed today asks "Set for tomorrow?" in the in-app confirm dialog.
/// "Choose again" keeps the user in the editor — with no toast.
struct AlarmEditorView: View {
    enum Mode: Equatable {
        case new
        case edit(AlarmRecord)
    }

    let mode: Mode

    @Environment(AlarmStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(AlarmScheduler.self) private var scheduler
    @Environment(AlarmAuthorization.self) private var authorization
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @Environment(\.dismiss) private var dismiss

    @State private var hour: Int
    @State private var minute: Int
    @State private var label: String
    @State private var `repeat`: AlarmRepeat
    @State private var weekdays: Set<Weekday>
    @State private var snooze: Bool
    @State private var snoozeMinutes: Int
    @State private var sound: AlarmSound
    @State private var confirm: Confirm?

    private var text: MxText { MxText(env) }

    /// Which in-app dialog is on top of the sheet (brief §4.4).
    private enum Confirm: Equatable {
        /// "Set for tomorrow?" with the day it proposed.
        case tomorrow(CalendarDate)
        case delete
        /// "Alarm permission is off": Save was refused because the alarm
        /// permission is off, and the only way on is the Settings app.
        case permissionDenied
    }

    init(mode: Mode) {
        self.mode = mode
        // Values are seeded in `onAppear` from the store, which is not
        // available in `init`.
        _hour = State(initialValue: 0)
        _minute = State(initialValue: 0)
        _label = State(initialValue: "")
        _repeat = State(initialValue: .once)
        _weekdays = State(initialValue: [])
        _snooze = State(initialValue: true)
        _snoozeMinutes = State(initialValue: AppSettings.defaultSnoozeMinutes)
        _sound = State(initialValue: .system)
    }

    var body: some View {
        ZStack {
            sheetBody
            if let confirm {
                MxConfirmDialog(
                    titleKey: confirmTitle(confirm),
                    message: confirmMessage(confirm),
                    cancelKey: confirmCancelKey(confirm),
                    confirmKey: confirmConfirmKey(confirm),
                    style: confirm == .delete ? .destructive : .affirmative,
                    onConfirm: { resolveConfirm(confirmed: true) },
                    onCancel: { resolveConfirm(confirmed: false) })
            }
        }
        .onAppear(perform: seed)
        .onAppear(perform: applyDebugState)
    }

    /// Debug only: `-mxEditor custom` selects the custom repeat (weekday
    /// capsules shown); `-mxEditor confirmTomorrow` / `confirmDelete` put the
    /// matching confirm dialog up. For the screenshot matrix; compiled out in
    /// Release.
    private func applyDebugState() {
        #if DEBUG
        switch DebugLaunchOptions.editor {
        case "custom":
            `repeat` = .custom
            weekdays = [.monday, .wednesday, .friday]
        case "confirmTomorrow":
            let tomorrow = CalendarDate(store.now(), calendar: store.calendar)
                .addingDays(1, calendar: store.calendar)
            confirm = .tomorrow(tomorrow)
        case "confirmDelete":
            if case .edit = mode { confirm = .delete }
        default:
            break
        }
        #endif
    }

    // MARK: - Seeding

    /// New alarms start at the next whole hour with an empty label (shown as
    /// the default, in the current language), repeat `.once`, and snooze /
    /// snooze length / sound from Settings (brief §3.10, M9-C1); an edited
    /// alarm starts from its own values.
    private func seed() {
        switch mode {
        case .new:
            let next = NewAlarmTime.nextWholeHour(after: store.now(), calendar: store.calendar)
            hour = next.hour
            minute = next.minute
            // Empty: an unnamed alarm is stored as "" and shown as the default
            // word in whichever language is current (M10-A). The field shows
            // its placeholder ("Label" / "标签" — the field's name, not the
            // default word), so the user sees that nothing is typed. It used
            // to be seeded with the default text, which was then saved as
            // that text — a word, frozen in one language.
            label = ""
            `repeat` = .once
            weekdays = []
            let defaults = settings.alarmDefaults
            snooze = defaults.snooze
            snoozeMinutes = defaults.snoozeMinutes
            sound = defaults.sound
        case .edit(let alarm):
            hour = alarm.hour
            minute = alarm.minute
            label = alarm.label
            `repeat` = alarm.`repeat`
            weekdays = alarm.weekdays
            snooze = alarm.snooze
            snoozeMinutes = alarm.snoozeMinutes
            sound = alarm.sound
        }
    }

    // MARK: - Sheet

    private var sheetBody: some View {
        // The sheet's content column, inset as `SharePreviewSheet` insets
        // its own (`MxPageLayout.sheetBottomPadding`): where the system
        // insets the column by the bottom safe area (the 18 Pro: 34pt)
        // nothing is added; where it does not (the SE: 0pt) the column
        // keeps the 34pt home-indicator reserve above the sheet's bottom
        // edge, so the footer's red Delete button never runs into it.
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.mxLine)
                    .frame(width: 36, height: 5)
                    .padding(.top, MxSpacing.sp2)
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: MxSpacing.sp4) {
                        timeField
                        repeatField
                        if `repeat` == .custom {
                            weekdayField
                        }
                        labelField
                        soundField
                        snoozeField
                    }
                    .padding(MxSpacing.sp6)
                }
                if case .edit = mode {
                    footer
                }
            }
            // The footer is outside the scroll view, so the reserve comes
            // off the scroll view's height, never off the footer's.
            .padding(.bottom, MxPageLayout.sheetBottomPadding(systemInset: proxy.safeAreaInsets.bottom))
        }
        .background(Color.mxSurface.ignoresSafeArea())
        // No identifier on the sheet: a container's identifier replaces every
        // descendant's (Cancel / Save / the fields) in the XCUITest tree.
    }

    /// h56: "Cancel" left, "Save" right, the title centred (DESIGN.md §4.6).
    private var header: some View {
        ZStack {
            MxLocalizedText(key: mode == .new ? "editor.newTitle" : "editor.editTitle")
                .mxScaledType("title-sheet")
                .foregroundStyle(Color.mxInk)
                .accessibilityIdentifier("mx.editor.title")
            HStack {
                ghostButton("editor.cancel", id: "cancel") { dismiss() }
                Spacer()
                ghostButton("editor.save", id: "save") { save() }
            }
        }
        .frame(height: 56)
        .padding(.horizontal, MxSpacing.sp2 + 2)
    }

    /// Ghost (text) button: `accent-ink` 17/400 on a 44pt-tall hit area
    /// (DESIGN.md §4.1: min 44×44). The frame and the hit shape sit on the
    /// label so XCUITest — and a finger — get the full target.
    private func ghostButton(_ key: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MxLocalizedText(key: key)
                .mxScaledFont(size: 17, weight: .regular)
                .foregroundStyle(Color.mxAccentInk)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier("mx.editor.\(id)")
    }

    // MARK: - Fields

    /// The wheel inside its `surface-2` field (DESIGN.md §4.3).
    private var timeField: some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            fieldLabel("editor.time")
            // The 44pt selection band sits BEHIND the wheel's centre row
            // (DESIGN.md §4.3), so it is a background, not an overlay: an
            // overlay would paint over the selected digits.
            MxTimeWheel(hour: $hour, minute: $minute, cycle: env.hourCycle)
                .padding(.horizontal, MxSpacing.sp4 - 4)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.mxSurface)
                        .frame(height: 44)
                        .padding(.horizontal, 6)
                }
            }
        .padding(.vertical, MxSpacing.sp5)
        .padding(.horizontal, MxSpacing.sp6)
        .background(Color.mxSurface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func fieldLabel(_ key: String) -> some View {
        MxLocalizedText(key: key)
            .mxScaledFont(size: 11, weight: .medium)
            .foregroundStyle(Color.mxInk2)
    }

    /// Repeat: one of the five presets, as a `Menu` (touch target ≥ 44).
    private var repeatField: some View {
        field {
            VStack(alignment: .leading, spacing: 2) {
                fieldLabel("editor.repeat")
                Menu {
                    ForEach(AlarmRepeat.allCases, id: \.self) { option in
                        Button(repeatTitle(option)) { `repeat` = option }
                    }
                } label: {
                    HStack(spacing: MxSpacing.sp2) {
                        Text(verbatim: repeatTitle(`repeat`))
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxInk)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color.mxInk3)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("mx.editor.repeat")
            }
        }
    }

    private func repeatTitle(_ option: AlarmRepeat) -> String {
        text.string(option.titleKey)
    }

    /// The seven weekday capsules (DESIGN.md §4.3 "星期选择"), shown only
    /// for a custom repeat.
    private var weekdayField: some View {
        let order = Weekday.displayOrder(locale: text.locale)
        let names = TimeFormat.shortWeekdayNames(locale: text.locale)
        return field {
            HStack(spacing: 6) {
                ForEach(order, id: \.self) { day in
                    let picked = weekdays.contains(day)
                    Button {
                        if picked { weekdays.remove(day) } else { weekdays.insert(day) }
                    } label: {
                        Text(verbatim: names[day] ?? "")
                            .mxScaledFont(size: 12, weight: picked ? .semibold : .medium)
                            .foregroundStyle(picked ? Color.mxOnAccent : Color.mxInk2)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(picked ? Color.mxAccent : Color.mxSurface,
                                        in: Capsule())
                    }
                    .buttonStyle(MxPressButtonStyle())
                    .accessibilityLabel(names[day] ?? "")
                    .accessibilityAddTraits(picked ? .isSelected : [])
                    .accessibilityIdentifier("mx.editor.weekday.\(day.rawValue)")
                }
            }
        }
    }

    /// Label input: no border, `body` type, placeholder in `ink-3`.
    private var labelField: some View {
        field {
            VStack(alignment: .leading, spacing: 2) {
                fieldLabel("editor.label")
                TextField(text: $label) {
                    MxLocalizedText(key: "editor.labelPlaceholder")
                }
                .mxScaledType("body")
                .foregroundStyle(Color.mxInk)
                // 44pt tall, and the accessibility element reports the full
                // frame (not just the text's intrinsic 22pt).
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityIdentifier("mx.editor.label")
            }
        }
    }

    /// Sound: the system default + the app's six (M9-C2).
    private var soundField: some View {
        field {
            VStack(alignment: .leading, spacing: 2) {
                fieldLabel("editor.sound")
                Menu {
                    ForEach(AlarmSound.allCases, id: \.self) { option in
                        Button(text.string(option.nameKey)) { sound = option }
                    }
                } label: {
                    HStack(spacing: MxSpacing.sp2) {
                        Text(verbatim: text.string(sound.nameKey))
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxInk)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color.mxInk3)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("mx.editor.sound")
            }
        }
    }

    /// Snooze switch with its delay caption and the snooze-length `Menu`
    /// (M9-C1). The switch stays at the trailing edge, where it was; the Menu
    /// sits just inside it.
    ///
    /// Layout on the 375pt SE: the content column is 311pt, the switch 51 and
    /// the Menu about 60, which leaves the text some 175pt — too little for
    /// the English caption "Delay for 15 minutes after ringing" beside the
    /// title. `ViewThatFits` takes the caption beside the title when both fit
    /// on their two lines (Chinese, both scripts), and moves the caption to
    /// its own full-width row under the switch row otherwise (English), so
    /// the row is never three lines tall and nothing is truncated.
    private var snoozeField: some View {
        field {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: MxSpacing.sp4) {
                    snoozeText
                    Spacer()
                    snoozeLengthMenu
                    MxToggle(isOn: $snooze, accessibilityLabel: text.string("editor.snooze"))
                        .accessibilityIdentifier("mx.editor.snooze")
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .center, spacing: MxSpacing.sp4) {
                        snoozeTitle
                        Spacer()
                        snoozeLengthMenu
                        MxToggle(isOn: $snooze, accessibilityLabel: text.string("editor.snooze"))
                            .accessibilityIdentifier("mx.editor.snooze")
                    }
                    Text(verbatim: snoozeMeta)
                        .mxScaledType("caption")
                        .foregroundStyle(Color.mxInk2)
                }
            }
        }
    }

    private var snoozeTitle: some View {
        MxLocalizedText(key: "editor.snooze")
            .mxScaledType("body")
            .foregroundStyle(Color.mxInk)
    }

    /// The title and its caption. Neither carries an accessibility identifier:
    /// `AccessibilityUITests` tells the scrimmed caption by its label, among
    /// the elements that have no identifier (`identifiers: [""]`), and an
    /// identifier here would let it out of that suppression on the 18 Pro,
    /// where the row is on screen behind the confirm dialog.
    private var snoozeText: some View {
        VStack(alignment: .leading, spacing: 2) {
            snoozeTitle
            Text(verbatim: snoozeMeta)
                .mxScaledType("caption")
                .foregroundStyle(Color.mxInk2)
        }
    }

    /// The alarm's own snooze length, as a `Menu` styled like `soundField`:
    /// "N min" and a chevron on a 44pt-tall hit area. The eight choices of
    /// `AppSettings.snoozeChoices`, and — when the alarm's length is not one
    /// of them (an older or hand-edited record) — that length as a ninth
    /// row, so the Menu never shows a number the alarm does not have.
    /// Disabled while the switch is off, at the design's 0.38.
    private var snoozeLengthMenu: some View {
        let minutes = snoozeMinutes
        var choices = AppSettings.snoozeChoices
        if !choices.contains(minutes) { choices.append(minutes) }
        return Menu {
            ForEach(choices, id: \.self) { choice in
                Button(minutesTitle(choice)) { snoozeMinutes = choice }
                    .accessibilityIdentifier("mx.editor.snoozeMinutes.\(choice)")
            }
        } label: {
            HStack(spacing: MxSpacing.sp2) {
                Text(verbatim: minutesTitle(minutes))
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk)
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.mxInk3)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(text.string("editor.snoozeMinutes"))
        .accessibilityValue(minutesTitle(minutes))
        .disabled(!snooze)
        .opacity(snooze ? 1 : 0.38)
        .accessibilityIdentifier("mx.editor.snoozeMinutes")
    }

    private func minutesTitle(_ minutes: Int) -> String {
        String(format: text.string("settings.minutes"), minutes)
    }

    /// The caption's number is the alarm's own snooze length (M9-C1), no
    /// longer the Settings value.
    private var snoozeMeta: String {
        String(format: text.string("editor.snoozeMeta"), snoozeMinutes)
    }

    private func field<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.vertical, MxSpacing.sp4)
            .padding(.horizontal, MxSpacing.sp6)
            .background(Color.mxSurface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Footer (edit mode only)

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.mxLine)
                .frame(height: 0.5)
            Button {
                confirm = .delete
            } label: {
                MxLocalizedText(key: "editor.delete")
                    .mxScaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Color.mxRed)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, MxSpacing.sp6)
                    .background(Color.mxRedSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(MxPressButtonStyle())
            .padding(.horizontal, MxSpacing.sp6)
            .padding(.vertical, MxSpacing.sp4)
            .accessibilityIdentifier("mx.editor.delete")
        }
        .background(Color.mxSurface)
    }

    // MARK: - Save (brief §3.7, §3.8)

    private func save() {
        if `repeat` == .custom && weekdays.isEmpty {
            toast.show("toast.needWeekday")
            return
        }
        let existing: AlarmRecord?
        if case .edit(let alarm) = mode { existing = store.alarm(id: alarm.id) ?? alarm } else { existing = nil }

        var targetDate: CalendarDate?
        if `repeat` == .once {
            switch OneTimeDateResolution.resolve(hour: hour, minute: minute, editing: existing,
                                                  now: store.now(), calendar: store.calendar) {
            case .today(let day), .keepExisting(let day):
                targetDate = day
            case .needsConfirmation(let rolledTo):
                confirm = .tomorrow(rolledTo)
                return
            }
        }

        let draft = AlarmDraft(hour: hour, minute: minute, label: label,
                               repeat: `repeat`, weekdays: weekdays, snooze: snooze, snoozeMinutes: snoozeMinutes, sound: sound,
                               targetDate: targetDate)
        persist(draft, id: existing?.id ?? UUID())
    }

    // MARK: - Confirm dialogs (brief §4.4)

    private func confirmTitle(_ dialog: Confirm) -> String {
        switch dialog {
        case .tomorrow: "confirm.tomorrow.title"
        case .delete: "confirm.delete.title"
        case .permissionDenied: "permission.dialog.title"
        }
    }

    private func confirmCancelKey(_ dialog: Confirm) -> String {
        switch dialog {
        case .tomorrow: "confirm.again"
        case .delete: "confirm.cancel"
        case .permissionDenied: "confirm.cancel"
        }
    }

    private func confirmConfirmKey(_ dialog: Confirm) -> String {
        switch dialog {
        case .tomorrow: "confirm.tomorrow"
        case .delete: "confirm.delete"
        case .permissionDenied: "permission.dialog.go"
        }
    }

    private func confirmMessage(_ dialog: Confirm) -> String {
        switch dialog {
        case .tomorrow:
            String(format: text.string("confirm.tomorrow.message"), text.time(hour, minute))
        case .delete:
            text.string("confirm.delete.message")
        case .permissionDenied:
            text.string("permission.dialog.message")
        }
    }

    private func resolveConfirm(confirmed: Bool) {
        guard let dialog = confirm else { return }
        confirm = nil
        switch dialog {
        case .tomorrow(let day):
            // "Choose again": stay in the editor, no toast (brief §3.7).
            guard confirmed else { return }
            commit(targetDate: day)
        case .delete:
            guard confirmed else { return }
            if case .edit(let alarm) = mode {
                remove(alarm.id)
            }
        case .permissionDenied:
            // Either way the editor stays: the user comes back from Settings
            // with the draft still here, and taps Save again.
            guard confirmed else { return }
            authorization.openSystemSettings()
        }
    }

    private func commit(targetDate: CalendarDate?) {
        let existing: AlarmRecord?
        if case .edit(let alarm) = mode { existing = store.alarm(id: alarm.id) ?? alarm } else { existing = nil }
        let draft = AlarmDraft(hour: hour, minute: minute, label: label,
                               repeat: `repeat`, weekdays: weekdays, snooze: snooze, snoozeMinutes: snoozeMinutes, sound: sound,
                               targetDate: targetDate)
        persist(draft, id: existing?.id ?? UUID())
    }

    // MARK: - System (brief §3.5)

    /// Save through the scheduler: the local store first, then the system.
    /// On a system failure the sheet stays open — the user still has the
    /// draft — and the toast says which failure it was (the scheduler has
    /// already rolled the local write back). The first enabled alarm saved
    /// is when the permission is asked for (brief §5).
    ///
    /// The permission being off is the one failure that gets a dialog, not a
    /// toast: a 2-second toast did not tell the user that Settings is where
    /// the fix is. The dialog's confirm button opens Settings; the editor
    /// stays open so the draft survives the round trip.
    private func persist(_ draft: AlarmDraft, id: UUID) {
        Task { @MainActor in
            do {
                // `nil`: the store refused the draft (a custom repeat with
                // no weekday), which `save()` already toasted.
                guard try await scheduler.save(draft, id: id) != nil else { return }
                dismiss()
                toast.show("toast.saved")
            } catch {
                let key = scheduler.lastFailure?.messageKey ?? AlarmScheduler.Failure.failed.messageKey
                scheduler.acknowledgeFailure()
                if key == AlarmScheduler.Failure.permissionDenied.messageKey {
                    confirm = .permissionDenied
                    return
                }
                // `limitReached` keeps the record, switched off: the edit is
                // saved, so the sheet closes on it.
                if key == AlarmScheduler.Failure.limitReached.messageKey { dismiss() }
                toast.show(key)
            }
        }
    }

    /// Delete through the scheduler: stop (when ringing) → cancel → local
    /// delete (AGENT-GUIDE §2.2 V5-7). If the system refuses, the record
    /// stays and so does the sheet.
    private func remove(_ id: UUID) {
        Task { @MainActor in
            do {
                try await scheduler.delete(id: id)
                dismiss()
                toast.show("toast.deleted")
            } catch {
                let key = scheduler.lastFailure?.messageKey ?? AlarmScheduler.Failure.failed.messageKey
                scheduler.acknowledgeFailure()
                toast.show(key)
            }
        }
    }
}
