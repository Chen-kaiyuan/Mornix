import Foundation

/// One "report this ad" confirmation, as it is stored (M12).
///
/// Exactly four fields, and that is the rule (R10): a timestamp, which page
/// the ad was on, the reason the user picked, and the ad network the SDK
/// named. Nothing that identifies a person or a device — no IDFA, no
/// substitute identifier, no IP, no ad text, no response-info blob. The
/// record stays on the device; the store never sends anything.
struct AdReportRecord: Codable, Equatable, Sendable {
    /// ISO-8601, UTC (e.g. `2026-12-26T06:27:41Z`).
    let timestamp: String
    /// The page's raw value. `nil` when the report came from Settings, where
    /// there is no banner.
    let page: String?
    /// The reason's raw value.
    let reason: String
    /// `responseInfo.loadedAdNetworkResponseInfo.adNetworkClassName` of the
    /// loaded banner, when the SDK named one.
    let adNetwork: String?

    private enum CodingKeys: String, CodingKey {
        case timestamp, page, reason, adNetwork
    }

    /// Every record on the disk has all four keys — an absent page or
    /// network is an explicit `null`, not a missing key. The synthesised
    /// `Codable` would drop a `nil` optional, and then the key set of a
    /// record would depend on its values; "exactly four fields" is the
    /// rule, and it is asserted on the JSON itself (`AdReportTests`).
    init(timestamp: String, page: String?, reason: String, adNetwork: String?) {
        self.timestamp = timestamp
        self.page = page
        self.reason = reason
        self.adNetwork = adNetwork
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timestamp = try c.decode(String.self, forKey: .timestamp)
        // `decodeIfPresent`: a record written before the key was always
        // present still reads back.
        page = try c.decodeIfPresent(String.self, forKey: .page)
        reason = try c.decode(String.self, forKey: .reason)
        adNetwork = try c.decodeIfPresent(String.self, forKey: .adNetwork)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(timestamp, forKey: .timestamp)
        try c.encode(NullEncodable(page), forKey: .page)
        try c.encode(reason, forKey: .reason)
        try c.encode(NullEncodable(adNetwork), forKey: .adNetwork)
    }
}

/// A `String?` that encodes `nil` as JSON `null` instead of omitting the key.
private struct NullEncodable: Encodable {
    let value: String?

    init(_ value: String?) { self.value = value }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        if let value { try c.encode(value) } else { try c.encodeNil() }
    }
}

/// Why an ad is being reported (M12). The raw value is what the record
/// stores and what `ad.panel.reason.<n>` is looked up by.
enum AdReportReason: String, Codable, CaseIterable, Identifiable, Sendable {
    case inappropriate, notRelevant, misleading, shownTooOften

    var id: String { rawValue }

    /// Localisation key of the reason's name, in the order the panel lists them.
    var titleKey: String {
        switch self {
        case .inappropriate: "ad.panel.reason.1"
        case .notRelevant: "ad.panel.reason.2"
        case .misleading: "ad.panel.reason.3"
        case .shownTooOften: "ad.panel.reason.4"
        }
    }
}

/// The "report this ad" log, and the hide that goes with it (M12).
///
/// Two things live here, with deliberately different lifetimes:
///
/// - **The log** is a JSON array in `UserDefaults` (one key, at most
///   `capacity` entries, the oldest dropped first). It survives a relaunch.
///   It is a record for the project owner to read on a device, not a queue:
///   nothing reads it back, nothing sends it anywhere.
/// - **`hiddenPages`** is in memory only. A page whose ad was reported shows
///   no banner for the rest of the process, and shows it again on the next
///   launch. Not a permanent block — the banner SDK has no "block this
///   creative" API, so hiding the whole banner is the only thing the app can
///   do, and a permanent hide would take ads away from a user who tapped
///   once by mistake (project owner, 2026-12-26).
///
/// Compiled in every configuration: it is `Codable` structs and
/// `UserDefaults`, no SDK type. The only writer is the ad-information panel,
/// which is inside `#if ENABLE_ADS` — with `MX_ADS=0` the log exists and
/// stays empty.
@MainActor
@Observable
final class AdReportStore {
    /// The newest entries kept. A 21st report drops the oldest one.
    static let capacity = 20

    private static let logKey = "adReport.log"

    private let defaults: UserDefaults

    /// The reports, oldest first. Read-only to callers; `record` appends.
    private(set) var records: [AdReportRecord] = []

    /// The pages whose banner is hidden for the rest of this process.
    ///
    /// Read-only to callers; `hide(_:)` is the one way in. It mutates the
    /// property in place (`insert`), which is what `@Observable` tracks — a
    /// mutating call on a stored property goes through its accessor, so a
    /// view reading `hiddenPages` is told (checked: an `insert` fired the
    /// observer once, on the hosted test path).
    private(set) var hiddenPages: Set<MxAdUnit.Page> = []

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.logKey),
           let stored = try? decoder.decode([AdReportRecord].self, from: data) {
            records = stored
        }
        // `hiddenPages` starts empty on purpose: a relaunch lifts the hide.
    }

    /// Appends a report to the log and persists it, capped at `capacity`.
    ///
    /// - Parameters:
    ///   - page: the page the ad was on, or `nil` from Settings.
    ///   - reason: the reason the user picked.
    ///   - adNetwork: the SDK's `adNetworkClassName` for the loaded banner,
    ///     when it named one.
    ///   - now: the time of the report; injectable so a test can order entries.
    func record(page: MxAdUnit.Page?, reason: AdReportReason, adNetwork: String?, now: Date = Date()) {
        let entry = AdReportRecord(
            timestamp: Self.iso8601.string(from: now),
            page: page?.rawValue,
            reason: reason.rawValue,
            adNetwork: adNetwork
        )
        records.append(entry)
        if records.count > Self.capacity {
            records.removeFirst(records.count - Self.capacity)
        }
        persist()
    }

    /// Hides the banner on `page` for the rest of the process.
    func hide(_ page: MxAdUnit.Page) {
        hiddenPages.insert(page)
    }

    #if DEBUG
    /// Test seam: lifts the hide, as a relaunch would. Debug only — in the
    /// app the hide ends with the process and there is no way back.
    func debugUnhide(_ page: MxAdUnit.Page) {
        hiddenPages.remove(page)
    }
    #endif

    private func persist() {
        guard let data = try? encoder.encode(records) else { return }
        defaults.set(data, forKey: Self.logKey)
    }

    private static let iso8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}
