import SwiftUI

/// The Alarms tab (brief §4.1): title + add button, next-alarm summary card,
/// and the list, sorted by time of day.
///
/// The page is a `List` (M9-C3), not the shared `MxPageScaffold`: a row's
/// swipe-to-delete action is `.swipeActions`, which SwiftUI renders in a
/// `List` only — inside the scaffold's `ScrollView + VStack` it does not
/// appear at all (measured on the iOS 26 simulator: `exists == false`). The
/// page is laid out by the rules of the scaffold, restated here: the title
/// row is the list's first row, so it still scrolls with the page (DESIGN.md
/// §5: "列表区可滚动，标题随滚动"), and the ad banner is a sibling below the
/// list, not a safe-area inset.
///
/// The editor is a `.sheet`; its confirm dialogs are in-app overlays inside
/// that sheet — never `confirmationDialog`. The delete confirmation of this
/// page is an overlay at the page's own level (the sheet is not open).
struct AlarmListView: View {
    @Environment(AlarmStore.self) private var store
    @Environment(AlarmScheduler.self) private var scheduler
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @State private var editor: EditorRequest?
    /// The alarm the delete confirmation asks about; `nil` when it is down.
    @State private var pendingDelete: AlarmRecord?

    private var text: MxText { MxText(env) }

    /// What the editor sheet shows.
    struct EditorRequest: Equatable, Identifiable {
        let mode: AlarmEditorView.Mode
        var id: String {
            switch mode {
            case .new: return "new"
            case .edit(let alarm): return "edit-\(alarm.id.uuidString)"
            }
        }
    }

    var body: some View {
        // The delete confirmation is an overlay at this level, over the page:
        // the sheet is not open when a row is swiped. Laid out as the editor
        // lays out its own confirm (`AlarmEditorView.body`).
        ZStack {
            page
            if let alarm = pendingDelete {
                MxConfirmDialog(
                    titleKey: "confirm.delete.title",
                    message: text.string("confirm.delete.message"),
                    cancelKey: "confirm.cancel",
                    confirmKey: "confirm.delete",
                    style: .destructive,
                    onConfirm: { delete(alarm) },
                    onCancel: { pendingDelete = nil })
                    .accessibilityIdentifier("mx.alarm.deleteDialog")
            }
        }
        .sheet(item: $editor) { request in
            AlarmEditorView(mode: request.mode)
        }
        .onAppear(perform: openDebugEditor)
    }

    // MARK: - Delete

    /// Deletes through the scheduler, which tells the system first and keeps
    /// the local record if that fails (`AlarmScheduler.delete`). The dialog
    /// goes down either way — a user must not be left stuck in it — and a
    /// failure is explained with a toast, as the row's switch does.
    private func delete(_ alarm: AlarmRecord) {
        Task { @MainActor in
            do {
                try await scheduler.delete(id: alarm.id)
                pendingDelete = nil
            } catch {
                // Read the key before clearing: it is what decides the toast.
                let key = scheduler.lastFailure?.messageKey ?? AlarmScheduler.Failure.failed.messageKey
                scheduler.acknowledgeFailure()
                pendingDelete = nil
                toast.show(key)
            }
        }
    }

    // MARK: - Page

    /// The scaffold's own layout (`MxPageScaffold.page(margin:)`), with a
    /// `List` for the scroll view. The page margin follows the width the
    /// page is given (DESIGN.md §8: 16 on compact widths, 20 otherwise) — the
    /// one place the width is read.
    private var page: some View {
        GeometryReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                list
                    // The margin is set on the list, not per row: applied to
                    // each row it would indent the area a swipe reveals.
                    .padding(.horizontal, MxPageLayout.pageMargin(forWidth: proxy.size.width))
                    .padding(.top, MxSpacing.sp2)
                #if ENABLE_ADS
                // A sibling below the list, not a `safeAreaInset`: an inset
                // becomes scroll range only, so an alarm card showed through
                // the gap between the banner and the tab bar. As a sibling
                // the banner takes its 60 + 8pt out of the column first.
                AdBannerView()
                    .padding(.bottom, AdBannerView.spacingToTabBar)
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.mxBackground.ignoresSafeArea())
    }

    private var list: some View {
        let alarms = store.alarms
        return List {
            MxPageTitleRow(titleKey: "tab.alarms", trailing: { addButton })
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if alarms.isEmpty {
                // No swipe action here: the empty state is not a deletable row.
                AlarmEmptyStateView()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                AlarmSummaryCard()
                    // 24pt to the first card, the gap the old
                    // `VStack(spacing: sp8)` gave.
                    .padding(.bottom, MxSpacing.sp8)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                ForEach(Array(alarms.enumerated()), id: \.element.id) { index, alarm in
                    AlarmRowView(alarm: alarm, onEdit: { editor = EditorRequest(mode: .edit(alarm)) })
                        // 10pt between cards, as the old `VStack(spacing: sp3)`
                        // gave; none above the first, whose gap the summary
                        // card's own padding gives. (No `listRowSpacing`: it
                        // would apply to the title row too.)
                        .padding(.top, index == 0 ? 0 : MxSpacing.sp3)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingDelete = alarm
                            } label: {
                                Label(text.string("confirm.delete"), systemImage: "trash")
                            }
                            .accessibilityIdentifier("mx.alarm.swipeDelete")
                        }
                        // VoiceOver reaches delete through the actions rotor
                        // instead of a swipe.
                        .accessibilityAction(named: Text(text.string("confirm.delete"))) {
                            pendingDelete = alarm
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // A page that fits (the empty list) does not bounce, as on the
        // other pages.
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Debug only: `-mxEditor <state>` opens the editor on launch, for the
    /// screenshot matrix (`simctl` cannot tap). `edit` and `confirmDelete`
    /// open the first alarm; `listConfirmDelete` puts up this page's own
    /// delete confirmation instead; every other state opens a new alarm.
    /// Compiled out in Release.
    private func openDebugEditor() {
        #if DEBUG
        guard editor == nil, let state = DebugLaunchOptions.editor else { return }
        switch state {
        case "edit", "confirmDelete":
            if let first = store.alarms.first { editor = EditorRequest(mode: .edit(first)) }
        case "listConfirmDelete":
            if pendingDelete == nil, let first = store.alarms.first { pendingDelete = first }
        default:
            editor = EditorRequest(mode: .new)
        }
        #endif
    }

    // MARK: - Header

    private var addButton: some View {
        Button {
            editor = EditorRequest(mode: .new)
        } label: {
            // Icon Circle (DESIGN.md §4.1): 44×44, `surface-2` fill, `accent` icon.
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.mxAccent)
                .frame(width: 44, height: 44)
                .background(Color.mxSurface2, in: Circle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(text.string("alarm.add"))
        .accessibilityIdentifier("mx.alarms.add")
    }
}
