import SwiftUI

/// Root view of the World Clock tab (M3): the list of cities sorted by their
/// current time, the "+" that opens the add-city sheet, and the empty state.
///
/// The list is refreshed once a second (brief §4.6) by a task that sleeps
/// between ticks rather than a `TimelineView`: the task ends when the app
/// leaves the foreground (`.task(id: scenePhase)` restarts it on every
/// change), and on returning to the foreground the list is redrawn at once
/// instead of waiting for the next tick.
struct WorldClockView: View {
    @Environment(WorldClockStore.self) private var store
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @Environment(\.scenePhase) private var scenePhase

    /// The instant the list is drawn for. Bumped every tick.
    @State private var now = WorldClockView.currentNow()
    @State private var showingSheet = false
    /// The share preview sheet (M4), with the card to show.
    @State private var shareCard: ShareCardKind?

    private var text: MxText { MxText(env) }

    var body: some View {
        MxPageScaffold(titleKey: "tab.clock", adPage: .worldClock, trailing: {
            // With no city there is nothing to compare, so no share button
            // (brief §4). It sits beside the "+", in the title row, so the
            // row's height — and every page's title position — is the same
            // whether it is there or not.
            if !store.cityList.isEmpty {
                HStack(spacing: MxSpacing.sp2) {
                    shareButton
                    addButton
                }
            } else {
                addButton
            }
        }) {
            list
        }
        .task(id: scenePhase) { await tickWhileActive() }
        .sheet(isPresented: $showingSheet) {
            CityPickerSheet()
        }
        .sheet(item: $shareCard) { kind in
            SharePreviewSheet(kind: kind)
        }
        .onAppear(perform: openDebugSheet)
    }

    /// Debug only: `-mxEditor citySearch:<text>` opens the add-city sheet
    /// on launch with `<text>` typed, for the screenshot matrix (simctl
    /// cannot tap). Compiled out in Release.
    private func openDebugSheet() {
        #if DEBUG
        // One editor state per launch: the share preview when asked for and
        // there is a card to show; otherwise what the state says.
        if DebugLaunchOptions.editor == "shareCard",
           let kind = Self.shareCardKind(store: store, at: now, env: env) {
            shareCard = kind
            return
        }
        guard !showingSheet, let state = DebugLaunchOptions.editor,
              state.hasPrefix("citySearch:") else { return }
        showingSheet = true
        #endif
    }

    /// The rows of the page, as the share card shows them: the same call the
    /// list makes, so the card's order is the on-screen order.
    private static func shareCardKind(store: WorldClockStore, at now: Date,
                                      env: MxEnvironmentValues) -> ShareCardKind? {
        let cities = store.cityList
        guard !cities.isEmpty else { return nil }
        return .worldClock(rows: WorldClockLogic.rows(for: cities, at: now, reference: .current,
                                                      cycle: env.hourCycle, locale: env.language.locale))
    }

    /// "Share time comparison" (M4, brief §4): icon-only, 44pt, the same
    /// Icon Circle as the "+" beside it.
    private var shareButton: some View {
        Button {
            shareCard = Self.shareCardKind(store: store, at: now, env: env)
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.mxAccent)
                .frame(width: 44, height: 44)
                .background(Color.mxSurface2, in: Circle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(text.string("clock.share"))
        .accessibilityIdentifier("mx.clock.share")
    }

    private var addButton: some View {
        Button {
            showingSheet = true
        } label: {
            // Icon Circle (DESIGN.md §4.1): 44×44, `surface-2` fill, `accent` icon.
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.mxAccent)
                .frame(width: 44, height: 44)
                .background(Color.mxSurface2, in: Circle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(text.string("clock.add"))
        .accessibilityIdentifier("mx.clock.add")
    }

    /// Draw once at once, then once a second for as long as the app is
    /// active. Leaving the foreground cancels the task (and so the timer);
    /// coming back starts a fresh one, whose first draw is immediate.
    private func tickWhileActive() async {
        now = Self.currentNow()
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
            now = Self.currentNow()
        }
    }

    /// The instant the list is drawn for. With `-mxNow` (Debug only) that is
    /// the frozen instant, so every screenshot of the matrix shows the same
    /// minute; otherwise the real clock.
    private static func currentNow() -> Date {
        #if DEBUG
        if let frozen = DebugLaunchOptions.frozenNow { return frozen }
        #endif
        return Date()
    }

    @ViewBuilder
    private var list: some View {
        let cities = store.cityList
        if cities.isEmpty {
            WorldClockEmptyStateView()
        } else {
            let rows = WorldClockLogic.rows(for: cities, at: now, reference: .current,
                                            cycle: env.hourCycle, locale: text.locale)
            VStack(spacing: MxSpacing.sp3) {
                ForEach(rows) { row in
                    CityRowView(row: row) {
                        store.remove(row.city.tz)
                        toast.show("clock.removed")
                    }
                }
            }
        }
    }
}

/// The dashed empty-state card of the world clock (DESIGN.md §4.2 "空状态").
struct WorldClockEmptyStateView: View {
    var body: some View {
        VStack(spacing: MxSpacing.sp1) {
            MxLocalizedText(key: "clock.emptyTitle")
                .mxScaledType("body")
                .foregroundStyle(Color.mxInk2)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("mx.clock.emptyTitle")
            MxLocalizedText(key: "clock.emptyHint")
                .mxScaledType("caption")
                .foregroundStyle(Color.mxInk2)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("mx.clock.emptyHint")
        }
        .padding(.vertical, MxSpacing.sp10 + 2)
        .padding(.horizontal, MxSpacing.sp7)
        .frame(maxWidth: .infinity)
        .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(Color.mxLine)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.clock.emptyCard")
    }
}
