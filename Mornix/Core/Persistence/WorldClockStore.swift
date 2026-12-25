import Foundation
import Observation
import OSLog

/// The cities the user's world clock shows, in the order they were added
/// (M3, brief §4.5).
///
/// Persisted as a plain `[String]` of IANA identifiers in `UserDefaults` —
/// the same style as `AppSettings`, and readable in the simulator's plist
/// while debugging. Nothing else is stored: names, countries and offsets
/// are derived from the catalogue and the clock, so a catalogue fix or a
/// time zone database update takes effect without a migration.
@MainActor
@Observable
final class WorldClockStore {
    private enum Key {
        static let cities = "worldClock.cities"
        /// Written once, on the first launch that sees no list at all. It
        /// is what keeps an emptied list empty: "first launch" cannot be
        /// read off the list being empty.
        static let seeded = "worldClock.seeded"
    }

    private static let logger = Logger(subsystem: "xyz.mornix.app", category: "WorldClock")

    private let defaults: UserDefaults

    /// The time zone identifiers on the user's list, in added order. Only
    /// identifiers the catalogue has.
    private(set) var cities: [String] {
        didSet { defaults.set(cities, forKey: Key.cities) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Launch-time check of the catalogue (brief appendix): a `tz` this
        // system's time zone database does not know is logged here, once
        // per launch. The city then cannot be added and is dropped from a
        // stored list below (`isKnown`) — never a crash.
        for tz in CityCatalogue.unsupportedTimeZones() {
            Self.logger.error("World clock: catalogue time zone unknown to this system: \(tz, privacy: .public)")
        }
        let stored = defaults.stringArray(forKey: Key.cities) ?? []
        let dropped = stored.filter { !Self.isKnown($0) }
        for tz in dropped {
            Self.logger.warning("World clock: dropping stored time zone not in the catalogue: \(tz, privacy: .public)")
        }
        if stored.isEmpty && !defaults.bool(forKey: Key.seeded) {
            // First launch: the four default cities.
            cities = CityCatalogue.defaults.filter(Self.isKnown)
        } else {
            cities = stored.filter(Self.isKnown)
        }
        if !defaults.bool(forKey: Key.seeded) {
            defaults.set(true, forKey: Key.seeded)
        }
    }

    /// Whether an identifier is in the catalogue and known to this system's
    /// time zone database.
    private static func isKnown(_ tz: String) -> Bool {
        guard let city = CityCatalogue.city(for: tz) else { return false }
        return TimeZone(identifier: city.tz) != nil
    }

    /// Add a city at the end of the list. A city already on the list is
    /// refused — the caller shows the "already in the list" toast.
    @discardableResult
    func add(_ city: City) -> Bool {
        guard !cities.contains(city.tz) else { return false }
        cities.append(city.tz)
        return true
    }

    /// Remove a city. No confirmation: the operation is low-risk and the
    /// city is one tap away in the add sheet.
    func remove(_ tz: String) {
        cities.removeAll { $0 == tz }
    }

    /// Empty the list. The first-launch flag stays set, so the four default
    /// cities do not come back on the next launch.
    func removeAll() {
        cities = []
    }

    func contains(_ tz: String) -> Bool {
        cities.contains(tz)
    }

    /// The `City` values of the list, in order.
    var cityList: [City] {
        cities.compactMap { CityCatalogue.city(for: $0) }
    }
}
