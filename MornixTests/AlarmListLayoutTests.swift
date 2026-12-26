import SwiftUI
import Testing
@testable import Mornix

/// The Alarms page on a `List` (M9-C3), laid out: what the page takes for
/// its ad banner, and where its title row sits.
///
/// Since M9-C3 the page is no longer built on `MxPageScaffold` — a row's
/// `.swipeActions` is rendered in a `List` only — so the two things the
/// scaffold used to give it are held here instead, read from the real view
/// hierarchy of the hosted page (the `UIHostingController` method of
/// `AdBannerTests`; no `ImageRenderer`, which lays a view out on its own):
///
///   T1  the banner reserves nothing while it has no ad and exactly
///       `ad + 8` with one (M11), and the list spans the page's full width —
///       its margin is a row inset, not padding on the list
///       (`AlarmListView.list(margin:)`);
///   T2  the title is the list's first row: the first cell is one title row
///       tall and the alarm rows come after it.
///
/// What a hosted `List` cell exposes to UIKit is its frame and nothing else
/// — `ListCollectionViewCell` holds a single `CellHostingView`, and the
/// accessibility identifiers of the row's content live in SwiftUI's own
/// tree, which only the system accessibility channel sees (measured, M9-C3).
/// So the rows are told apart here by geometry, and which row *is* the title
/// is held by `AlarmFlowUITests.testTitleRowStaysOnScreenWhenListOverflows`,
/// which reads `mx.pageTitle`'s real frame.
@Suite("Alarms page on a List")
struct AlarmListLayoutTests {
    /// Hosts `root` in a plain container view of exactly `containerSize` —
    /// not as the window's root, which a window clamps to its screen.
    @MainActor
    private func hosted(_ root: some View, containerSize: CGSize) -> UIViewController {
        let host = UIHostingController(rootView: root)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            Issue.record("no foreground scene to host the page in")
            return host
        }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        let box = UIView()
        box.frame = CGRect(origin: .zero, size: containerSize)
        container.view.addSubview(box)
        box.addSubview(host.view)
        host.view.frame = box.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.rootViewController = container
        window.isHidden = false
        container.view.layoutIfNeeded()
        // Give SwiftUI one turn to commit the layout, then read the views.
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        container.view.layoutIfNeeded()
        return container
    }

    /// The page with `count` alarms, as `-mxSeed three` shows it.
    /// `debugAdHeight`: the banner height to show as if an ad had arrived
    /// (see `debugAdBannerHeight`); `nil` leaves the page with no ad.
    @MainActor
    private func page(alarms count: Int, debugAdHeight: CGFloat? = nil) -> some View {
        let store = AlarmStore(fileURL: nil)
        for i in 0..<count {
            store.upsert(AlarmRecord(hour: 7 + i, minute: 0, label: "Alarm \(i)", repeat: .weekdays, enabled: true))
        }
        return AlarmListView()
            .m2TestEnvironment(store: store)
            .environment(store)
            .environment(AppSettings(defaults: UserDefaults(suiteName: "mx-tests-list-layout")!))
            .environment(ToastCenter())
            // M12: the page's banner reads the report store (the hide).
            .environment(AdReportStore(defaults: UserDefaults(suiteName: "mx-tests-list-layout-reports")!))
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h24))
            #if ENABLE_ADS
            // The shared client, as the app has it. Whether its gate is
            // open follows the SDK's consent update, which may leave it
            // open on a simulator — so the page's banner may request; the
            // height read below is the one `debugAdHeight` fixes, not the
            // SDK's (see `AdBannerTests.consentGate` for the gate itself).
            .environment(MxAdClient.shared)
            #endif
            .debugAdBannerHeight(debugAdHeight)
    }

    /// The list: the page's one `UICollectionView` — what a SwiftUI `List`
    /// is backed by.
    @MainActor
    private func collectionView(in view: UIView) -> UICollectionView? {
        if let c = view as? UICollectionView { return c }
        for sub in view.subviews {
            if let c = collectionView(in: sub) { return c }
        }
        return nil
    }

    /// The list's cells, top to bottom.
    @MainActor
    private func rows(of list: UICollectionView) -> [UICollectionViewCell] {
        list.visibleCells.sorted { $0.frame.minY < $1.frame.minY }
    }

    // MARK: - T1

    /// What the banner takes of the page's height — nothing without an ad,
    /// exactly `ad + 8` with one (M11) — and the list has the rest; the list
    /// is as wide as the page.
    ///
    /// The height is re-pinned here because the page's structure differs
    /// from the scaffold's: `AdBannerTests.reservedHeight` reads it off
    /// `MxPageScaffold`, which the Alarms page no longer uses. The width is
    /// the M9-C3 rule: the page margin is given to the rows, so the list
    /// itself — the scroll area, and with it the area a swipe reveals —
    /// reaches both edges of the page. With the margin as `.padding` on the
    /// list the collection view measured `(16, 28, 343, 488)` where it must
    /// be `(0, 0, 375, 516)`.
    @Test("the banner reserves nothing without an ad, ad + 8 with one; the list spans its full width")
    @MainActor
    func bannerReservesHeightAndListSpansTheWidth() {
        for size in [CGSize(width: 320, height: 568), CGSize(width: 375, height: 667), CGSize(width: 440, height: 956)] {
            // No ad: the list has the whole page.
            let container = hosted(page(alarms: 3), containerSize: size)
            guard let list = collectionView(in: container.view) else {
                Issue.record("\(size): the page has no collection view — it is not on a List")
                continue
            }
            let frame = container.view.convert(list.frame, from: list.superview)
            #expect(abs(frame.height - size.height) <= 0.5,
                    "\(size): the list is \(frame.height)pt tall without an ad, expected the full \(Int(size.height)) — space is reserved for an ad that is not there")
            #expect(abs(frame.minX) <= 0.5, "\(size): the list starts at x = \(frame.minX), expected the page's left edge — its margin is padding on the list, not a row inset")
            #expect(abs(frame.maxX - size.width) <= 0.5, "\(size): the list ends at x = \(frame.maxX), expected the page's right edge (\(size.width))")
            #expect(abs(frame.minY) <= 0.5, "\(size): the list starts at y = \(frame.minY), expected the top of the page")

            #if ENABLE_ADS
            // With an ad of N pt: exactly N + 8 less. Told through the
            // Debug hook, as `AdBannerTests` does — the SDK's own delivery
            // is not deterministic.
            for ad in [50.0, 60.0, 90.0] {
                let withAd = hosted(page(alarms: 3, debugAdHeight: ad), containerSize: size)
                guard let list = collectionView(in: withAd.view) else {
                    Issue.record("\(size), ad \(ad): the page has no collection view")
                    continue
                }
                let frame = withAd.view.convert(list.frame, from: list.superview)
                #expect(abs(frame.height - (size.height - ad - 8)) <= 0.5,
                        "\(size), ad \(ad): the list is \(frame.height)pt tall, expected \(Int(size.height) - Int(ad) - 8) — the banner block is not ad + 8")
            }
            #endif
        }
    }

    // MARK: - T2

    /// The title is the list's first row: the first cell is exactly one title
    /// row tall — the `sp-2` inset above it, the 44pt "+" and the `sp-2` the
    /// title row leaves below itself — spans the list's full width (the
    /// margin is inside the cell, not around it), and the other rows follow
    /// it with no gap between cells.
    ///
    /// The row's height is not a number copied from a screenshot: it is what
    /// the title row is made of, added up from the spacing tokens and the
    /// "+" button's 44pt (`AlarmListView.addButton`), so that a change to the
    /// title row — a taller accessory, a different gap — is caught as a
    /// difference from the row's own definition. Measured on the SE at
    /// `.large`, en: the first cell `(0, 0, 375, 60)`, the second starting
    /// at y = 60.
    @Test("the title is the list's first row, one title row tall")
    @MainActor
    func titleIsTheFirstRow() {
        let size = CGSize(width: 375, height: 667)
        let container = hosted(page(alarms: 3), containerSize: size)
        guard let list = collectionView(in: container.view) else {
            Issue.record("the page has no collection view — it is not on a List")
            return
        }
        let cells = rows(of: list)
        // title + summary card + three alarm cards
        #expect(cells.count == 5, "the list lays out \(cells.count) rows, expected 5 (title, summary card, three alarms)")
        guard cells.count == 5 else { return }

        let addButtonSide: CGFloat = 44
        let title = cells[0].frame
        let titleRowHeight = MxSpacing.sp2 + addButtonSide + MxSpacing.sp2
        #expect(abs(title.minY) <= 0.5, "the first row starts at y = \(title.minY), expected the top of the list")
        #expect(abs(title.height - titleRowHeight) <= 0.5,
                "the first row is \(title.height)pt tall; one title row is \(titleRowHeight)pt (sp-2 + 44 + sp-2) — the title is not the list's first row")
        #expect(abs(title.minX) <= 0.5 && abs(title.maxX - size.width) <= 0.5,
                "the first row spans x \(title.minX)–\(title.maxX); a list row spans the list, \(size.width)pt — the margin belongs inside the row")

        // The four rows after it — the summary card and the alarm cards — are
        // none of them title-row sized (the card of the shortest alarm is
        // 138pt), each spans the list, and each starts where the one before
        // ends: the gaps between cards are padding inside the rows, not gaps
        // between cells.
        for (index, cell) in cells.enumerated() {
            if index > 0 {
                #expect(abs(cell.frame.height - titleRowHeight) > 20,
                        "row \(index) is \(cell.frame.height)pt tall — title-row sized, so the first row is not the only title-sized one")
            }
            #expect(abs(cell.frame.minX) <= 0.5 && abs(cell.frame.maxX - size.width) <= 0.5,
                    "row \(index) spans x \(cell.frame.minX)–\(cell.frame.maxX), not the full \(size.width)pt of the list")
            if index > 0 {
                #expect(abs(cell.frame.minY - cells[index - 1].frame.maxY) <= 0.5,
                        "row \(index) starts at y \(cell.frame.minY); the row before it ends at \(cells[index - 1].frame.maxY) — the cells are not stacked")
            }
        }
        print("MX-C3-T2 list \(list.frame) rows \(cells.map { "\($0.frame)" })")
    }
}
