import SwiftUI

/// The Alarms tab (brief §4.1): title + add button, next-alarm summary card,
/// and the list, sorted by time of day.
///
/// The editor is a `.sheet`; its confirm dialogs are in-app overlays inside
/// that sheet — never `confirmationDialog`.
struct AlarmListView: View {
    @Environment(AlarmStore.self) private var store
    @Environment(\.mx) private var env
    @State private var editor: EditorRequest?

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
        MxPageScaffold(titleKey: "tab.alarms", showsAd: true, trailing: {
            addButton
        }) {
            content
        }
        .sheet(item: $editor) { request in
            AlarmEditorView(mode: request.mode)
        }
        .onAppear(perform: openDebugEditor)
    }

    /// Debug only: `-mxEditor <state>` opens the editor on launch, for the
    /// screenshot matrix (`simctl` cannot tap). `edit` and `confirmDelete`
    /// open the first alarm; every other state opens a new alarm. Compiled
    /// out in Release.
    private func openDebugEditor() {
        #if DEBUG
        guard editor == nil, let state = DebugLaunchOptions.editor else { return }
        switch state {
        case "edit", "confirmDelete":
            if let first = store.alarms.first { editor = EditorRequest(mode: .edit(first)) }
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

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        let alarms = store.alarms
        if alarms.isEmpty {
            AlarmEmptyStateView()
        } else {
            VStack(alignment: .leading, spacing: MxSpacing.sp8) {
                AlarmSummaryCard()
                AlarmListView.alarmRows(store.alarms) { alarm in
                    editor = EditorRequest(mode: .edit(alarm))
                }
            }
        }
    }

    /// The rows of the list, one card each (brief §4.2).
    static func alarmRows(_ alarms: [AlarmRecord], onEdit: @escaping (AlarmRecord) -> Void) -> some View {
        VStack(spacing: MxSpacing.sp3) {
            ForEach(alarms) { alarm in
                AlarmRowView(alarm: alarm, onEdit: { onEdit(alarm) })
            }
        }
        // No identifier here: a container's identifier replaces every
        // descendant's in the XCUITest tree, which would hide mx.alarm.row.
    }
}
