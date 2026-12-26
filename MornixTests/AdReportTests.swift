import Foundation
import Testing
@testable import Mornix

/// The "report this ad" record and the hide that goes with it (M12).
///
/// What the rules are, and why each is a test:
///
/// - **R9 — recorded and read back.** The log is a JSON array in
///   `UserDefaults`; a report that is not on the disk after the store is gone
///   is not a record.
/// - **R10 — exactly four fields.** The record is the whole privacy story of
///   the feature: a timestamp, a page, a reason, a network. One more field —
///   an identifier, a pseudo-identifier, a blob — and the story is false. So
///   the JSON itself is decoded as a plain dictionary and its key set is
///   asserted, which a `Codable` round-trip would not catch (a field added to
///   the struct decodes back just fine).
/// - **R12 — a relaunch lifts the hide and keeps the log.** `hiddenPages` is
///   memory only; the log is not.
/// - **R13 — the log keeps the newest twenty.** A 21st report drops the
///   oldest.
///
/// Every test uses its own `UserDefaults` suite and removes the domain on the
/// way out, so nothing leaks into the app's or another test's defaults.
@Suite("Ad report")
struct AdReportTests {
    /// A throwaway `UserDefaults` suite, emptied before use. The caller
    /// removes the domain on the way out (`removeDomain`).
    private func defaults(_ name: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: "mx-tests-ad-report.\(name)")!
        removeDomain(name)
        return defaults
    }

    private func removeDomain(_ name: String) {
        UserDefaults(suiteName: "mx-tests-ad-report.\(name)")?.removePersistentDomain(forName: "mx-tests-ad-report.\(name)")
    }

    /// A fixed instant, so a timestamp can be compared and not just parsed:
    /// 2026-12-26T06:27:41Z, built from its components (not from a
    /// hand-computed interval — the first draft was ten days off).
    private static let epoch: Date = {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 26; c.hour = 6; c.minute = 27; c.second = 41
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc.date(from: c)!
    }()

    // MARK: - R9

    /// A report is on the disk after `record`, with every field as it was
    /// given, and a new store on the same defaults reads it back.
    @Test("a report is recorded and read back")
    @MainActor
    func recordAndReadBack() {
        let defaults = defaults("recordAndReadBack")
        defer { removeDomain("recordAndReadBack") }

        let store = AdReportStore(defaults: defaults)
        store.record(page: .worldClock, reason: .misleading, adNetwork: "SomeNetwork", now: Self.epoch)
        #expect(store.records.count == 1)
        let entry = store.records[0]
        #expect(entry.page == "worldClock")
        #expect(entry.reason == "misleading")
        #expect(entry.adNetwork == "SomeNetwork")
        #expect(entry.timestamp == "2026-12-26T06:27:41Z")

        // A new store — as a relaunch makes one — reads the same entry.
        let relaunched = AdReportStore(defaults: defaults)
        #expect(relaunched.records == [entry])
    }

    // MARK: - R10

    /// The record has exactly four fields, and nothing in them identifies a
    /// person or a device. Decoded as a plain dictionary from the JSON on the
    /// disk: a `Codable` round-trip would accept a fifth field without
    /// saying so.
    @Test("the record has exactly four fields")
    @MainActor
    func exactlyFourFields() {
        let defaults = defaults("exactlyFourFields")
        defer { removeDomain("exactlyFourFields") }

        let store = AdReportStore(defaults: defaults)
        store.record(page: .alarms, reason: .shownTooOften, adNetwork: nil, now: Self.epoch)

        let data = defaults.data(forKey: "adReport.log")
        #expect(data != nil, "nothing was written to the adReport.log key")
        guard let data else { return }
        let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        #expect(json?.count == 1)
        guard let record = json?.first else { return }
        #expect(Set(record.keys) == ["timestamp", "page", "reason", "adNetwork"],
                "the record's keys are \(record.keys.sorted()), expected exactly timestamp, page, reason, adNetwork")
        // Optional fields are present and null, not dropped (a dropped key
        // would also be a different key set, but the shape is the contract).
        #expect(record["adNetwork"] is NSNull, "a nil network is stored as null, not omitted")
    }

    // MARK: - R12

    /// A fresh store has an empty `hiddenPages` even when the log is not
    /// empty: the hide is for the process, the record stays.
    @Test("a relaunch forgets the hide but keeps the log")
    @MainActor
    func relaunchForgetsTheHide() {
        let defaults = defaults("relaunchForgetsTheHide")
        defer { removeDomain("relaunchForgetsTheHide") }

        let store = AdReportStore(defaults: defaults)
        store.record(page: .stopwatch, reason: .inappropriate, adNetwork: nil, now: Self.epoch)
        store.hide(.stopwatch)
        #expect(store.hiddenPages == [.stopwatch])
        #expect(store.records.count == 1)

        let relaunched = AdReportStore(defaults: defaults)
        #expect(relaunched.hiddenPages.isEmpty, "a fresh store came back with hidden pages: the hide was persisted")
        #expect(relaunched.records.count == 1, "the log did not survive the relaunch")
    }

    // MARK: - R13

    /// Twenty-five reports leave twenty: the newest twenty, the oldest five
    /// gone.
    @Test("the log keeps the newest twenty")
    @MainActor
    func keepsNewestTwenty() {
        let defaults = defaults("keepsNewestTwenty")
        defer { removeDomain("keepsNewestTwenty") }

        let store = AdReportStore(defaults: defaults)
        let base = Self.epoch.timeIntervalSince1970
        for i in 0..<25 {
            store.record(page: .alarms, reason: .notRelevant, adNetwork: "Network \(i)",
                         now: Date(timeIntervalSince1970: base + Double(i)))
        }
        #expect(store.records.count == 20, "the log holds \(store.records.count) entries, expected 20")
        #expect(store.records.first?.adNetwork == "Network 5", "the oldest entry is \(store.records.first?.adNetwork ?? "nil"), expected Network 5 (Networks 0–4 dropped)")
        #expect(store.records.last?.adNetwork == "Network 24")
        // And it is what a relaunch reads back.
        #expect(AdReportStore(defaults: defaults).records.count == 20)
    }

    // MARK: - The reason keys

    /// The four reasons map onto the four localisation keys, in the order the
    /// panel lists them — the identifiers `mx.adPanel.reason.<n>` are built
    /// from this order.
    @Test("the four reasons map onto their keys in order")
    func reasonKeysInOrder() {
        #expect(AdReportReason.allCases.map(\.titleKey) == [
            "ad.panel.reason.1", "ad.panel.reason.2", "ad.panel.reason.3", "ad.panel.reason.4",
        ])
    }
}
