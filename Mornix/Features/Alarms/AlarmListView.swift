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
                // A container, not one element: the identifier names the
                // dialog for the tests, and `children: .contain` keeps its
                // title, message and the two buttons reachable under their
                // own identifiers. Without it SwiftUI folds the dialog into
                // a single element and `mx.confirm.ok` is not found.
                .accessibilityElement(children: .contain)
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
                list(margin: MxPageLayout.pageMargin(forWidth: proxy.size.width))
                #if ENABLE_ADS
                // A sibling below the list, not a `safeAreaInset`: an inset
                // becomes scroll range only, so an alarm card showed through
                // the gap between the banner and the tab bar. As a sibling
                // the banner takes its block out of the column first. The
                // block is the banner's own — the ad's height plus its 8pt
                // gap, and nothing while it has no ad; the gap is a padding
                // inside `AdBannerView`, switched off with the ad, so none
                // is added here (a second one made it 16pt).
                AdBannerView(page: .alarms)
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.mxBackground.ignoresSafeArea())
    }

    /// The list, with the page margin given to its rows.
    ///
    /// The margin is a *row* inset, not `.padding` on the `List`, and that is
    /// what keeps the scroll area flush with the screen's edges (pinned by
    /// `AdBannerUITests.testTabBarAndScrollAreaFramesOnEveryTab`, as it is
    /// for the other pages):
    ///
    /// - `.padding(.horizontal, …)` on the `List` shrinks the `List`'s own
    ///   frame. The scroll area then starts 16pt in from the left edge — and
    ///   so does the area a swipe reveals, because the swipe actions are laid
    ///   out inside the list: the delete button ended up at x 299–349
    ///   instead of against the right edge of the screen.
    /// - `.listRowInsets` shrinks only the content *inside* each cell. The
    ///   cell itself spans the list, edge to edge, and the swipe actions are
    ///   drawn on the cell — so the revealed area reaches the screen's edge
    ///   while the cards keep their margin.
    ///
    /// `MxPageScaffold` does not need this distinction: it puts both paddings
    /// on the `VStack` *inside* its `ScrollView`, so the scroll view is flush
    /// with the edges. A `List` has no such layer; the margin has to come
    /// from the row insets. (Measured on the SE, iOS 26, M9-C3: with the
    /// padding on the list the collection view was `(16, 28, 343, 488)`;
    /// with row insets it is `(0, 0, 375, 516)`, the same as the Clock and
    /// Stopwatch pages, and the content sits where it did before the page
    /// became a `List` — 0 pixels different.)
    private func list(margin: CGFloat) -> some View {
        let alarms = store.alarms
        // Rows other than the title: the page margin left and right, no
        // top or bottom inset (the gaps between rows are padding on the
        // rows' content, so that the title row can keep its own).
        let insets = EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: margin)
        return List {
            MxPageTitleRow(titleKey: "tab.alarms", trailing: { addButton })
                // The title row's top inset is the `sp-2` (8pt) gap the page
                // has above its title; its bottom is 0 because `MxPageTitleRow`
                // brings its own `sp-2` padding below itself.
                .listRowInsets(EdgeInsets(top: MxSpacing.sp2, leading: margin, bottom: 0, trailing: margin))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if alarms.isEmpty {
                // No swipe action here: the empty state is not a deletable row.
                AlarmEmptyStateView()
                    .listRowInsets(insets)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                AlarmSummaryCard()
                    // 24pt to the first card, the gap the old
                    // `VStack(spacing: sp8)` gave.
                    .padding(.bottom, MxSpacing.sp8)
                    .listRowInsets(insets)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                ForEach(Array(alarms.enumerated()), id: \.element.id) { index, alarm in
                    AlarmRowView(alarm: alarm, onEdit: { editor = EditorRequest(mode: .edit(alarm)) })
                        // 10pt between cards, as the old `VStack(spacing: sp3)`
                        // gave; none above the first, whose gap the summary
                        // card's own padding gives. (No `listRowSpacing`: it
                        // would apply to the title row too.)
                        .padding(.top, index == 0 ? 0 : MxSpacing.sp3)
                        .listRowInsets(insets)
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
