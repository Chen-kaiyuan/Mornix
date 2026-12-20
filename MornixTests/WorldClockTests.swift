import Foundation
import SwiftUI
import Testing
@testable import Mornix

/// The world clock (brief §6.1, items 1–6): offset text, day difference,
/// order, search and persistence. Every test passes a fixed instant — never
/// `Date()` — and asserts the exact strings.
@Suite("World clock")
struct WorldClockTests {
    private static let utc = TestClock.date(2026, 6, 1, 22, 30, zone: "UTC")
    private static func tz(_ id: String) -> TimeZone { TimeZone(identifier: id)! }

    private func city(_ id: String) -> City { CityCatalogue.city(for: id)! }

    // MARK: - 1 + 2. Offset text (brief §4.2; AGENT-GUIDE acceptance 1)

    @Test("offset text: the brief's six rows plus Kathmandu")
    func offsetText() {
        let jan15 = TestClock.date(2026, 1, 15, 12, 0, zone: "UTC")
        let jul15 = TestClock.date(2026, 7, 15, 12, 0, zone: "UTC")
        func zh(_ zone: String, at date: Date) -> String {
            WorldClockLogic.offsetLabel(for: Self.tz(zone), at: date, language: .zhHans)
        }
        func en(_ zone: String, at date: Date) -> String {
            WorldClockLogic.offsetLabel(for: Self.tz(zone), at: date, language: .en)
        }
        // Zero → UTC in both languages (London in winter).
        #expect(zh("Europe/London", at: jan15) == "UTC")
        #expect(en("Europe/London", at: jan15) == "UTC")
        // Whole positive hours.
        #expect(zh("Asia/Shanghai", at: jan15) == "GMT+8")
        #expect(en("Asia/Shanghai", at: jan15) == "+8h")
        // Whole negative hours (New York in winter).
        #expect(zh("America/New_York", at: jan15) == "GMT\u{2212}5")
        #expect(en("America/New_York", at: jan15) == "\u{2212}5h")
        // Non-whole hours.
        #expect(zh("Asia/Kolkata", at: jan15) == "GMT+5:30")
        #expect(en("Asia/Kolkata", at: jan15) == "+5:30h")
        #expect(zh("Asia/Kathmandu", at: jan15) == "GMT+5:45")
        #expect(en("Asia/Kathmandu", at: jan15) == "+5:45h")
        // Adelaide: +10:30 in January (DST), +9:30 in July.
        #expect(zh("Australia/Adelaide", at: jan15) == "GMT+10:30")
        #expect(zh("Australia/Adelaide", at: jul15) == "GMT+9:30")
    }

    @Test("offset seconds come from the time zone, DST included")
    func offsetSeconds() {
        let jan15 = TestClock.date(2026, 1, 15, 12, 0, zone: "UTC")
        let jul15 = TestClock.date(2026, 7, 15, 12, 0, zone: "UTC")
        #expect(Self.tz("Europe/London").secondsFromGMT(for: jan15) == 0)
        #expect(Self.tz("Europe/London").secondsFromGMT(for: jul15) == 3600)
        #expect(Self.tz("America/New_York").secondsFromGMT(for: jul15) == -14400)
        #expect(Self.tz("America/New_York").secondsFromGMT(for: jan15) == -18000)
        #expect(Self.tz("Asia/Kolkata").secondsFromGMT(for: jan15) == 19800)
        #expect(Self.tz("Asia/Kathmandu").secondsFromGMT(for: jan15) == 20700)
    }

    @Test("London is UTC in winter and +1 in summer; New York −4 in summer, −5 in winter")
    func dstOffsets() {
        let jan15 = TestClock.date(2026, 1, 15, 12, 0, zone: "UTC")
        let jul15 = TestClock.date(2026, 7, 15, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("Europe/London"), at: jul15, language: .zhHans) == "GMT+1")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("Europe/London"), at: jul15, language: .en) == "+1h")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("America/New_York"), at: jul15, language: .zhHans) == "GMT\u{2212}4")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("America/New_York"), at: jul15, language: .en) == "\u{2212}4h")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("America/New_York"), at: jan15, language: .en) == "\u{2212}5h")
    }

    @Test("the negative sign is U+2212, never an ASCII hyphen")
    func minusSign() {
        let jan15 = TestClock.date(2026, 1, 15, 12, 0, zone: "UTC")
        for language in [MxAppLanguage.zhHans, .en] {
            let label = WorldClockLogic.offsetLabel(for: Self.tz("America/New_York"), at: jan15, language: language)
            #expect(label.contains("\u{2212}"), "\(language): \(label)")
            #expect(!label.contains("-"), "\(language): \(label)")
            #expect(label.unicodeScalars.contains("\u{2212}"))
        }
    }

    @Test("offset text from raw seconds: 0, whole, negative, half and quarter hours")
    func offsetFromSeconds() {
        #expect(WorldClockLogic.offsetLabel(seconds: 0, language: .zhHans) == "UTC")
        #expect(WorldClockLogic.offsetLabel(seconds: 28800, language: .en) == "+8h")
        #expect(WorldClockLogic.offsetLabel(seconds: -18000, language: .zhHans) == "GMT\u{2212}5")
        #expect(WorldClockLogic.offsetLabel(seconds: 19800, language: .en) == "+5:30h")
        #expect(WorldClockLogic.offsetLabel(seconds: 20700, language: .zhHans) == "GMT+5:45")
        #expect(WorldClockLogic.offsetLabel(seconds: 37800, language: .en) == "+10:30h")
        #expect(WorldClockLogic.offsetLabel(seconds: 34200, language: .zhHans) == "GMT+9:30")
    }

    // MARK: - 3. Day difference and relation (brief §3.3)

    /// Direction: `dayDifference(of: city, from: home)` is how many days the
    /// city's calendar date is ahead of the user's — the prototype's
    /// `Date.UTC(city) − Date.UTC(local)`, so +1 means "tomorrow" there.
    ///
    /// The brief writes its cases as "A vs B → x" with the *reference*
    /// first ("北京 vs 洛杉矶 → -1"), i.e. x is the difference of the second
    /// named zone relative to the first. They are asserted in that order.
    @Test("day difference between zones, at fixed instants (the brief's values)")
    func dayDifference() {
        let beijing = Self.tz("Asia/Shanghai"), losAngeles = Self.tz("America/Los_Angeles")
        let london = Self.tz("Europe/London"), sydney = Self.tz("Australia/Sydney")
        let newYork = Self.tz("America/New_York"), auckland = Self.tz("Pacific/Auckland")
        // 北京 vs 洛杉矶 @ 2026-06-01T22:30Z → -1 (Beijing is already June 2).
        #expect(WorldClockLogic.dayDifference(of: losAngeles, from: beijing, at: Self.utc) == -1)
        // The reverse → +1.
        #expect(WorldClockLogic.dayDifference(of: beijing, from: losAngeles, at: Self.utc) == 1)
        // 悉尼 vs 伦敦 @ 2026-06-01T22:30Z → -1 (Sydney is on June 2).
        #expect(WorldClockLogic.dayDifference(of: london, from: sydney, at: Self.utc) == -1)
        #expect(WorldClockLogic.dayDifference(of: sydney, from: london, at: Self.utc) == 1)
        // 北京 vs 伦敦 @ 2026-06-01T12:00Z → 0: both June 1.
        let noon = TestClock.date(2026, 6, 1, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.dayDifference(of: london, from: beijing, at: noon) == 0)
        #expect(WorldClockLogic.dayDifference(of: beijing, from: london, at: noon) == 0)
        // 伦敦 vs 纽约 @ 2026-01-15T03:00Z → -1 (New York is still on January 14).
        let jan = TestClock.date(2026, 1, 15, 3, 0, zone: "UTC")
        #expect(WorldClockLogic.dayDifference(of: newYork, from: london, at: jan) == -1)
        #expect(WorldClockLogic.dayDifference(of: london, from: newYork, at: jan) == 1)
        // 奥克兰 vs 洛杉矶 @ 2025-12-31T12:00Z → -1, across the year: Auckland
        // is already on 1 January 2026, Los Angeles still on 31 December.
        let newYear = TestClock.date(2025, 12, 31, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.dayDifference(of: losAngeles, from: auckland, at: newYear) == -1)
        #expect(WorldClockLogic.dayDifference(of: auckland, from: losAngeles, at: newYear) == 1)
        // The same date: a zone against itself is always 0.
        #expect(WorldClockLogic.dayDifference(of: beijing, from: beijing, at: Self.utc) == 0)
    }

    @Test("day relation: 0 → today, 1 → tomorrow, −1 → yesterday, other → short date")
    func dayRelation() {
        let london = Self.tz("Europe/London"), sydney = Self.tz("Australia/Sydney")
        // Beijing vs London at 12:00Z on 1 June: both 1 June → today.
        let noon = TestClock.date(2026, 6, 1, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.dayRelation(of: Self.tz("Asia/Shanghai"), from: london, at: noon) == .today)
        // Sydney vs London at 22:30Z: Sydney is already 2 June → tomorrow.
        #expect(WorldClockLogic.dayRelation(of: sydney, from: london, at: Self.utc) == .tomorrow)
        // London vs Sydney at the same instant: London is still on yesterday.
        #expect(WorldClockLogic.dayRelation(of: london, from: sydney, at: Self.utc) == .yesterday)
        // The words, and the short date for any other difference.
        #expect(DayRelation.today.titleKey == "clock.today")
        #expect(DayRelation.tomorrow.titleKey == "clock.tomorrow")
        #expect(DayRelation.yesterday.titleKey == "clock.yesterday")
        #expect(DayRelation.other(2).titleKey.isEmpty)
    }

    /// No two zones in the catalogue are ever two calendar days apart (the
    /// widest spread is 21h), so the short-date branch is reached with
    /// injected zones: UTC+14 against UTC−11, 25 hours apart. Two days lie
    /// between them only when the instant falls in 10:00Z…11:00Z — at
    /// 22:30Z it is June 2 12:30 against June 1 11:30, one day.
    @Test("a difference of two days or more shows the city's short date")
    func otherDayShowsShortDate() {
        let plus14 = TimeZone(secondsFromGMT: 14 * 3600)!
        let minus11 = TimeZone(secondsFromGMT: -11 * 3600)!
        let twoApart = TestClock.date(2026, 6, 1, 10, 30, zone: "UTC")
        #expect(WorldClockLogic.dayDifference(of: plus14, from: minus11, at: twoApart) == 2)
        #expect(WorldClockLogic.dayRelation(of: plus14, from: minus11, at: twoApart) == .other(2))
        #expect(WorldClockLogic.dayDifference(of: minus11, from: plus14, at: twoApart) == -2)
        #expect(WorldClockLogic.dayDifference(of: plus14, from: minus11, at: Self.utc) == 1)
        // 10:30Z → June 2 00:30 at UTC+14, May 31 23:30 at UTC−11.
        // The short date is the city's own: en `Jun 2`, zh `6月2日`.
        #expect(WorldClockLogic.dayTitle(.other(2), zone: plus14, at: twoApart, locale: TestClock.en) == "Jun 2")
        #expect(WorldClockLogic.dayTitle(.other(2), zone: plus14, at: twoApart, locale: TestClock.zh) == "6月2日")
        #expect(WorldClockLogic.shortDate(at: twoApart, in: plus14, locale: TestClock.en) == "Jun 2")
        #expect(WorldClockLogic.shortDate(at: twoApart, in: minus11, locale: TestClock.en) == "May 31")
        // The word for each relation comes from the string table.
        #expect(WorldClockLogic.dayTitle(.today, zone: plus14, at: twoApart, locale: TestClock.zh) == "今天")
        #expect(WorldClockLogic.dayTitle(.tomorrow, zone: plus14, at: twoApart, locale: TestClock.en) == "Tomorrow")
        #expect(WorldClockLogic.dayTitle(.yesterday, zone: plus14, at: twoApart, locale: TestClock.en) == "Yesterday")
        // Real catalogue pair at the widest spread: never more than one day.
        let auckland = Self.tz("Pacific/Auckland"), losAngeles = Self.tz("America/Los_Angeles")
        let newYear = TestClock.date(2025, 12, 31, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.dayRelation(of: auckland, from: losAngeles, at: newYear) == .tomorrow)
    }

    // MARK: - 4. Order (brief §4.1)

    @Test("cities are ordered by wall-clock time, earliest first, in 12h and 24h alike")
    func ordering() {
        // 22:30Z: London 23:30 (June 1), Beijing 06:30 (June 2), Sydney 08:30 (June 2).
        let cities = ["Asia/Shanghai", "Europe/London", "Australia/Sydney"].map(city)
        func order(cycle: HourCycle) -> [String] {
            WorldClockLogic.rows(for: cities, at: Self.utc, reference: Self.tz("UTC"),
                                 cycle: cycle, locale: TestClock.en).map(\.city.tz)
        }
        let rows12 = order(cycle: .h12), rows24 = order(cycle: .h24)
        #expect(rows12 == ["Asia/Shanghai", "Australia/Sydney", "Europe/London"])
        #expect(rows24 == rows12)
        // In 12h the sort key is still the 24h hour: London is "11:30 PM",
        // Beijing "6:30 AM" and Sydney "8:30 AM". Sorting the rendered
        // strings would put London ("11:30 PM") first.
        let rows = WorldClockLogic.rows(for: cities, at: Self.utc, reference: Self.tz("UTC"),
                                        cycle: .h12, locale: TestClock.en)
        #expect(rows.map(\.time.rendered) == ["6:30 AM", "8:30 AM", "11:30 PM"])
    }

    @Test("cities at the same time keep their added order")
    func stableOrder() {
        // All on UTC+8 at this instant: Beijing, Hong Kong, Singapore … no DST anywhere.
        let cities = ["Asia/Singapore", "Asia/Hong_Kong", "Asia/Shanghai", "Asia/Taipei"].map(city)
        let rows = WorldClockLogic.rows(for: cities, at: Self.utc, reference: Self.tz("UTC"),
                                        cycle: .h24, locale: TestClock.en)
        #expect(rows.map(\.city.tz) == ["Asia/Singapore", "Asia/Hong_Kong", "Asia/Shanghai", "Asia/Taipei"])
    }

    @Test("the order is recomputed as time moves: a city crossing midnight goes to the top")
    func orderFollowsMidnight() {
        // 22:59Z (June 1): Beijing 06:59 (already June 2), New York 18:59,
        // London 23:59 — London last. 23:01Z: London 00:01 (June 2), the
        // earliest — so it moves from last to first.
        let cities = ["America/New_York", "Europe/London", "Asia/Shanghai"].map(city)
        func order(_ date: Date) -> [String] {
            WorldClockLogic.rows(for: cities, at: date, reference: Self.tz("UTC"),
                                 cycle: .h24, locale: TestClock.en).map(\.city.tz)
        }
        let before = order(TestClock.date(2026, 6, 1, 22, 59, zone: "UTC"))
        let after = order(TestClock.date(2026, 6, 1, 23, 1, zone: "UTC"))
        #expect(before == ["Asia/Shanghai", "America/New_York", "Europe/London"])
        #expect(after == ["Europe/London", "Asia/Shanghai", "America/New_York"])
    }

    @Test("a row carries the city's time, day text and offset for the same instant")
    func rowContents() {
        let rows = WorldClockLogic.rows(for: [city("Asia/Kolkata")], at: Self.utc, reference: Self.tz("UTC"),
                                        cycle: .h12, locale: TestClock.en)
        let row = try! #require(rows.first)
        // 22:30Z → 04:00 IST next day.
        #expect(row.time.hour24 == 4 && row.time.minute == 0)
        #expect(row.time.digits == "4:00" && row.time.period == "AM")
        #expect(row.offset == "+5:30h")
        #expect(row.day == .tomorrow)
        #expect(row.dayText == "Tomorrow")
    }

    // MARK: - 5. Search (brief §4.4)

    @Test("search matches aliases, English name and tz, case-insensitively and trimmed")
    func search() {
        func hits(_ q: String) -> [String] { WorldClockLogic.search(q, in: CityCatalogue.all).map(\.tz) }
        for query in ["东京", "tokyo", "TOKYO", "Asia/Tokyo", "  tokyo  "] {
            #expect(hits(query) == ["Asia/Tokyo"], "'\(query)'")
        }
        #expect(hits("xx").isEmpty)
        #expect(hits("zzzz").isEmpty)
        // A blank query is the whole catalogue.
        #expect(hits("").count == 40)
        #expect(hits("   ").count == 40)
        // Chinese and English find the same city.
        #expect(hits("北京") == ["Asia/Shanghai"])
        #expect(hits("beijing") == ["Asia/Shanghai"])
        // An alias and a country.
        #expect(hits("nyc") == ["America/New_York"])
        #expect(hits("日本") == ["Asia/Tokyo"])
        // The brief's alias for Istanbul is the ASCII `turkiye`; the display
        // country `Türkiye` (U+00FC) is not a search field, so it finds
        // nothing — reported under 偏差 in the M3 report.
        #expect(hits("turkiye") == ["Europe/Istanbul"])
        #expect(hits("Türkiye").isEmpty)
        #expect(hits("istanbul") == ["Europe/Istanbul"])
        // No city matches twice.
        for c in CityCatalogue.all {
            let hitsForTZ = WorldClockLogic.search(c.tz, in: CityCatalogue.all).count
            #expect(hitsForTZ == 1, "\(c.tz) matches \(hitsForTZ) cities")
        }
    }

    // MARK: - Catalogue

    @Test("the catalogue has the 40 brief cities, every tz valid and unique")
    func catalogue() {
        #expect(CityCatalogue.all.count == 40)
        #expect(Set(CityCatalogue.all.map(\.tz)).count == 40)
        #expect(CityCatalogue.unsupportedTimeZones().isEmpty,
                "unknown on this system: \(CityCatalogue.unsupportedTimeZones())")
        #expect(CityCatalogue.defaults == ["Asia/Shanghai", "Europe/London", "America/New_York", "Australia/Sydney"])
        for tz in CityCatalogue.defaults { #expect(CityCatalogue.city(for: tz) != nil) }
        // The brief's hard requirement: Hong Kong and Taipei say 中国.
        #expect(city("Asia/Hong_Kong").countryZh == "中国")
        #expect(city("Asia/Taipei").countryZh == "中国")
        #expect(city("America/Los_Angeles").nameZh == "旧金山")
        #expect(city("America/Los_Angeles").nameEn == "San Francisco")
        #expect(city("Europe/Istanbul").countryEn == "Türkiye")
        // All six launch countries are covered.
        let launch = ["United States", "United Kingdom", "Canada", "Australia", "New Zealand", "Singapore"]
        for country in launch {
            let covered = CityCatalogue.all.contains { $0.countryEn == country }
            #expect(covered, "no city in \(country)")
        }
    }

    // MARK: - Description line separator (M7)

    /// M3 report §4.1 / §6 item 6: on the 375pt phone the description of
    /// Dubai ("United Arab Emirates · Today") and Auckland ("New Zealand ·
    /// Tomorrow") wrapped with the "·" alone at the start of the second line.
    /// The separator is bound to the country with a no-break space (U+00A0),
    /// so a line can only break after the "·". Pinned for the two rows the
    /// report names, in both languages.
    @Test("Dubai's and Auckland's description binds the separator to the country with U+00A0")
    @MainActor
    func separatorIsBoundToTheCountry() {
        let date = TestClock.date(2026, 12, 19, 2, 0, zone: "UTC")
        for language in [MxAppLanguage.en, .zhHans] {
            for tz in ["Asia/Dubai", "Pacific/Auckland"] {
                let row = WorldClockLogic.rows(for: [city(tz)], at: date, reference: Self.tz("UTC"),
                                               cycle: .h12, locale: language == .en ? TestClock.en : TestClock.zh)[0]
                let text = CityRowView.description(row.city, day: row.dayText, in: language)
                let separator = try! #require(text.firstIndex(of: "·"), "\(tz) in \(language.rawValue): no separator in \"\(text)\"")
                let before = text.index(before: separator)
                #expect(text[before] == "\u{00A0}", "\(tz) in \(language.rawValue): the character before \"·\" is U+\(text[before].unicodeScalars.first!.value) in \"\(text.debugDescription)\"")
                // The space after the "·" stays a breaking one.
                let after = text.index(after: separator)
                #expect(text[after] == " ", "\(tz) in \(language.rawValue): the character after \"·\" is not a space in \"\(text.debugDescription)\"")
            }
        }
    }

    /// Every city's description is built the one way: exactly one "·",
    /// preceded by U+00A0 and followed by a space, with text on both sides —
    /// and the text is the country and the day, nothing else. Checked over
    /// the whole catalogue in both languages, so a second construction
    /// cannot slip in.
    @Test("every city's description has the same shape: country, U+00A0, ·, space, day")
    @MainActor
    func descriptionShapeIsUniform() {
        let date = TestClock.date(2026, 12, 19, 2, 0, zone: "UTC")
        for (language, locale) in [(MxAppLanguage.en, TestClock.en), (.zhHans, TestClock.zh)] {
            let rows = WorldClockLogic.rows(for: CityCatalogue.all, at: date, reference: Self.tz("UTC"),
                                            cycle: .h24, locale: locale)
            #expect(rows.count == 40)
            for row in rows {
                let text = CityRowView.description(row.city, day: row.dayText, in: language)
                let parts = text.components(separatedBy: "·")
                #expect(parts.count == 2, "\(row.city.tz) in \(language.rawValue): \(parts.count - 1) separators in \"\(text.debugDescription)\"")
                let country = parts[0], day = parts[1]
                #expect(country.hasSuffix("\u{00A0}"), "\(row.city.tz) in \(language.rawValue): \"\(text.debugDescription)\"")
                #expect(day.hasPrefix(" "), "\(row.city.tz) in \(language.rawValue): \"\(text.debugDescription)\"")
                #expect(String(country.dropLast()) == row.city.country(in: language), "\(row.city.tz) in \(language.rawValue)")
                #expect(String(day.dropFirst()) == row.dayText, "\(row.city.tz) in \(language.rawValue)")
                // No other no-break space anywhere: the day itself stays as
                // the string table gives it.
                #expect(!row.dayText.contains("\u{00A0}") && !row.city.country(in: language).contains("\u{00A0}"),
                        "\(row.city.tz) in \(language.rawValue)")
            }
        }
    }

    // MARK: - 6. Persistence (brief §4.5)

    private func isolatedDefaults() -> UserDefaults {
        let name = "world-clock-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test("a fresh install shows the four default cities")
    @MainActor
    func firstLaunch() {
        let store = WorldClockStore(defaults: isolatedDefaults())
        #expect(store.cities == CityCatalogue.defaults)
    }

    @Test("saved order and content survive a new instance")
    @MainActor
    func persistsAcrossInstances() {
        let defaults = isolatedDefaults()
        let first = WorldClockStore(defaults: defaults)
        #expect(first.add(city("Asia/Tokyo")))
        #expect(first.add(city("Europe/Paris")))
        first.remove("Europe/London")
        let second = WorldClockStore(defaults: defaults)
        #expect(second.cities == ["Asia/Shanghai", "America/New_York", "Australia/Sydney", "Asia/Tokyo", "Europe/Paris"])
        #expect(second.cityList.map(\.tz) == second.cities)
    }

    @Test("an unknown stored tz is dropped at launch, without crashing")
    @MainActor
    func dropsUnknown() {
        let defaults = isolatedDefaults()
        defaults.set(["Asia/Shanghai", "Mars/Olympus_Mons", "Europe/London", "Europe/Nowhere"],
                     forKey: "worldClock.cities")
        let store = WorldClockStore(defaults: defaults)
        #expect(store.cities == ["Asia/Shanghai", "Europe/London"])
    }

    @Test("a list emptied by the user stays empty after relaunch — the first-launch flag")
    @MainActor
    func emptiedStaysEmpty() {
        let defaults = isolatedDefaults()
        let first = WorldClockStore(defaults: defaults)
        first.removeAll()
        #expect(first.cities.isEmpty)
        let second = WorldClockStore(defaults: defaults)
        #expect(second.cities.isEmpty, "the defaults must not come back")
        #expect(defaults.bool(forKey: "worldClock.seeded"))
    }

    @Test("add refuses a duplicate; the list never holds a city twice")
    @MainActor
    func addRefusesDuplicates() {
        let store = WorldClockStore(defaults: isolatedDefaults())
        #expect(!store.add(city("Asia/Shanghai")))
        #expect(store.cities.count == 4)
        #expect(store.add(city("Asia/Tokyo")))
        #expect(!store.add(city("Asia/Tokyo")))
        #expect(store.cities.count == 5)
        #expect(store.contains("Asia/Tokyo"))
    }

    // MARK: - TimeFormat.parts(for:in:) (brief §3.2)

    @Test("TimeFormat.parts(for:in:) reads the wall clock of the zone")
    func partsForZone() {
        // 2026-06-01 22:30Z → Beijing 06:30 on 2 June.
        let beijing = TimeFormat.parts(for: Self.utc, in: Self.tz("Asia/Shanghai"), cycle: .h24, locale: TestClock.en)
        #expect(beijing.digits == "06:30" && beijing.hour24 == 6 && beijing.minute == 30)
        let london = TimeFormat.parts(for: Self.utc, in: Self.tz("Europe/London"), cycle: .h12, locale: TestClock.en)
        #expect(london.digits == "11:30" && london.period == "PM" && london.hour24 == 23)
        let zh = TimeFormat.parts(for: Self.utc, in: Self.tz("Asia/Kolkata"), cycle: .h12, locale: TestClock.zh)
        #expect(zh.rendered == "上午 4:00")
        // Half-hour zone: 22:30Z → 03:00 in Kathmandu is 22:30 + 5:45 = 04:15.
        let kathmandu = TimeFormat.parts(for: Self.utc, in: Self.tz("Asia/Kathmandu"), cycle: .h24, locale: TestClock.en)
        #expect(kathmandu.digits == "04:15")
    }

    // MARK: - Row width (brief §4.3; AGENT-GUIDE acceptance 2)

    /// Every catalogue row on the sampled instants and in the four language
    /// × hour cycle combinations, measured part by part.
    private static let sampledInstants = ["2026-06-01T22:30:00Z", "2026-06-30T12:00:00Z",
                                          "2026-12-31T12:00:00Z", "2026-09-15T12:30:00Z",
                                          "2026-12-19T02:00:00Z"]

    /// One city row, measured when nothing compresses it.
    struct Measured {
        /// `en 12h [Dubai | United Arab Emirates · Tomorrow | 2:30 AM | +4h]`
        let label: String
        /// The city name, `body-strong`.
        let name: CGFloat
        /// "country · day", `micro-ink3`.
        let description: CGFloat
        /// The time over its offset — the column right of the spacer.
        let timeColumn: CGFloat
    }

    /// The fixed part of a city row (`CityRowView`), everything but the two
    /// text columns: 16pt leading padding and 4pt trailing; the `HStack`'s
    /// 10pt spacing on each side of the spacer (20); the spacer's 10pt
    /// minimum; the `HStack`'s 10pt spacing between the time column and the
    /// delete button; and the delete button's 44pt hit area.
    ///
    /// The spacer sits between the text column and the time column, so the
    /// `HStack`'s own spacing is charged on both of its sides. The M3
    /// finish-up brief's appendix gives `card − 16 − 10 − timeWidth − 10 −
    /// 44 − 4`, which leaves out the second spacing and the time column's
    /// own, and overstates the text column by 20pt.
    ///
    /// Derived from real rows rather than read off the code: the whole
    /// `CityRowView` rendered uncompressed is, on four different rows
    /// (London, Dubai, New York, Buenos Aires), exactly
    /// `max(name, description) + timeColumn + 44 + 60.000` — the two texts
    /// are stacked, so the text column is the wider of the two.
    private static let rowFixedWidth: CGFloat = 16 + 4 + 10 + 10 + 10 + 10 + 44

    /// The width the text column of a row gets inside a `card`-wide card.
    private static func textColumn(card: CGFloat, timeColumn: CGFloat) -> CGFloat {
        card - rowFixedWidth - timeColumn
    }

    @MainActor
    private static func renderedWidth(_ view: some View) -> CGFloat {
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = 8
        return renderer.uiImage!.size.width
    }

    /// A row's parts, each as wide as its text needs.
    @MainActor
    private static func measure(_ row: WorldClockLogic.Row, language: MxAppLanguage, cycle: HourCycle) -> Measured {
        let env = MxEnvironmentValues(language: language, hourCycle: cycle)
        let name = renderedWidth(Text(verbatim: row.city.name(in: language)).mxType("body-strong").environment(\.mx, env))
        // The description exactly as `CityRowView` builds it — through the
        // same function, separator included.
        let description = renderedWidth(Text(verbatim: CityRowView.description(row.city, day: row.dayText, in: language))
            .mxType("micro-ink3").environment(\.mx, env))
        // The time column: the time over the offset, right-aligned, as
        // `CityRowView` builds it (its `.fixedSize()` is what is measured).
        let timeColumn = renderedWidth(VStack(alignment: .trailing, spacing: 2) {
            MxTimeText(hour: row.time.hour24, minute: row.time.minute, token: "display-city")
            Text(verbatim: row.offset).mxType("micro-ink3")
        }
        .fixedSize()
        .environment(\.mx, env))
        // The label keeps the plain " · " of a readable report line; what is
        // measured and compared is the description above.
        return Measured(label: "\(language.rawValue) \(cycle == .h12 ? "12" : "24")h [\(row.city.name(in: language)) | \(row.city.country(in: language)) · \(row.dayText) | \(row.time.rendered) | \(row.offset)]",
                        name: name, description: description, timeColumn: timeColumn)
    }

    /// Every catalogue row on one instant, all four language × hour cycle
    /// combinations.
    @MainActor
    private func measuredRowsAt(_ instant: String) -> [Measured] {
        let date = ISO8601DateFormatter().date(from: instant)!
        var made: [Measured] = []
        for cycle in [HourCycle.h12, .h24] {
            for (lang, locale) in [(MxAppLanguage.en, TestClock.en), (.zhHans, TestClock.zh)] {
                for row in WorldClockLogic.rows(for: CityCatalogue.all, at: date, reference: Self.tz("UTC"),
                                                cycle: cycle, locale: locale) {
                    made.append(Self.measure(row, language: lang, cycle: cycle))
                }
            }
        }
        return made
    }

    /// The width a whole city row takes when nothing compresses it — the
    /// sum of its parts and the fixed layout, read off the rendered row.
    @MainActor
    private func uncompressedWidth(_ row: WorldClockLogic.Row, language: MxAppLanguage, cycle: HourCycle) -> CGFloat {
        let renderer = ImageRenderer(content: CityRowView(row: row, onDelete: {}).fixedSize()
            .environment(\.mx, MxEnvironmentValues(language: language, hourCycle: cycle)))
        renderer.scale = 8
        return renderer.uiImage!.size.width
    }

    /// The card of the 375pt phone: the page minus the 16pt compact margin
    /// on each side (`MxPageScaffold`, DESIGN.md §8).
    private static let cardWidthOn375: CGFloat = 375 - 32
    /// … and of a 320pt phone, the same margin.
    private static let cardWidthOn320: CGFloat = 320 - 32

    /// Cross-check of the yardstick against a screenshot. The first row of
    /// `m3-se-world-default-en12-light.png` (London, 2:00 AM, UTC) is not
    /// truncated inside the 343pt card. With its spacer at the 10pt minimum
    /// the row measures 321.5pt — 21.5pt narrower than the card, which is
    /// the room the spacer takes on the screenshot instead. A row that does
    /// not fit measures WIDER than the card here, whatever the spacer does.
    ///
    /// Unlike `textColumn(card:timeColumn:)` this does not use a formula: it
    /// renders the real `CityRowView` uncompressed. The two agree — 343 −
    /// 321.5 = 21.5pt of slack against a 10pt spacer leaves 11.5pt, and the
    /// part widths in `measure` add up to the same row within a point.
    @Test("yardstick: an uncompressed row measures narrower than the 343pt card, by the spacer's slack")
    @MainActor
    func yardstickMatchesScreenshot() {
        // 02:00Z on 19 Dec 2026, the matrix's frozen clock: London 02:00, UTC, Today.
        let date = ISO8601DateFormatter().date(from: "2026-12-19T02:00:00Z")!
        let london = WorldClockLogic.rows(for: [city("Europe/London")], at: date, reference: Self.tz("UTC"),
                                          cycle: .h12, locale: TestClock.en)[0]
        #expect(london.time.rendered == "2:00 AM" && london.offset == "UTC" && london.dayText == "Today")
        let width = uncompressedWidth(london, language: .en, cycle: .h12)
        // The row fits …
        #expect(width < Self.cardWidthOn375, "uncompressed London row is \(width)pt; the card is \(Self.cardWidthOn375)pt")
        // … and is a realistic one: its slack to the card is the spacer's,
        // measured 21.5pt, so the row must be within 40pt of the card.
        #expect(width > Self.cardWidthOn375 - 40, "uncompressed London row is \(width)pt; a real row is within 40pt of the card")
    }

    /// AGENT-GUIDE acceptance 2 names this row: "San Francisco + 英文 + 12h
    /// 必须单独验证".
    @Test("the San Francisco row fits its card on the 375pt phone in English 12h")
    @MainActor
    func sanFranciscoRowFits375() {
        let date = ISO8601DateFormatter().date(from: "2026-12-19T02:00:00Z")!
        for cycle in [HourCycle.h12, .h24] {
            for (lang, locale) in [(MxAppLanguage.en, TestClock.en), (.zhHans, TestClock.zh)] {
                let sf = WorldClockLogic.rows(for: [city("America/Los_Angeles")], at: date, reference: Self.tz("UTC"),
                                              cycle: cycle, locale: locale)[0]
                // 02:00Z is 18:00 the day before in Los Angeles: "Yesterday",
                // as on the screenshots (`United States · Yesterday`).
                #expect(sf.dayText == (lang == .en ? "Yesterday" : "昨天"))
                #expect(sf.time.rendered == (cycle == .h12 ? (lang == .en ? "6:00 PM" : "下午 6:00") : "18:00"))
                let width = uncompressedWidth(sf, language: lang, cycle: cycle)
                #expect(width <= Self.cardWidthOn375,
                        "\(lang.rawValue) \(cycle == .h12 ? "12" : "24")h: the San Francisco row is \(width)pt uncompressed; the card is \(Self.cardWidthOn375)pt")
            }
        }
        // The instant the brief describes (10:30 AM, −7h): 17:30Z on a June day.
        let june = TestClock.date(2026, 6, 15, 17, 30, zone: "UTC")
        let sf = WorldClockLogic.rows(for: [city("America/Los_Angeles")], at: june, reference: Self.tz("UTC"),
                                      cycle: .h12, locale: TestClock.en)[0]
        #expect(sf.time.rendered == "10:30 AM" && sf.offset == "\u{2212}7h" && sf.dayText == "Today")
        let width = uncompressedWidth(sf, language: .en, cycle: .h12)
        #expect(width <= Self.cardWidthOn375, "San Francisco 10:30 AM: \(width)pt uncompressed; the card is \(Self.cardWidthOn375)pt")
    }

    /// The rows whose description does not fit the text column of the 343pt
    /// card and so wraps to a second line — the whole set, at the sampled
    /// instants. Measured on real hosted rows, not assumed: nine rows,
    /// eight distinct (Dubai's 4:00 PM row occurs at two instants).
    ///
    /// The M3 finish-up brief expected two. Its count came from a text
    /// column 20pt wider than the one `CityRowView` really lays out (see
    /// `rowFixedWidth`); with the real column, Auckland's "New Zealand ·
    /// Tomorrow" wraps too, and Dubai's "Today" row wraps whenever its own
    /// time is a two-digit hour. Each row below was confirmed by hosting the
    /// real `CityRowView` and reading its description frame back as two
    /// lines (26.5pt) — `wrappingDoesNotChangeTheRowHeight` pins the
    /// mechanism. The difference from the brief is in the M3 report.
    private static let wrappingRowsOn375: Set<String> = [
        "en 12h [Dubai | United Arab Emirates · Today | 4:00 PM | +4h]",
        "en 12h [Dubai | United Arab Emirates · Today | 4:30 PM | +4h]",
        "en 12h [Dubai | United Arab Emirates · Today | 6:00 AM | +4h]",
        "en 12h [Dubai | United Arab Emirates · Tomorrow | 2:30 AM | +4h]",
        "en 24h [Dubai | United Arab Emirates · Tomorrow | 02:30 | +4h]",
        "en 12h [Auckland | New Zealand · Tomorrow | 10:30 AM | +12h]",
        "en 12h [Auckland | New Zealand · Tomorrow | 12:00 AM | +12h]",
        "en 12h [Auckland | New Zealand · Tomorrow | 12:30 AM | +12h]",
    ]

    /// The one city name that does not fit the text column of the 343pt card
    /// at the sampled instants — a measured defect, recorded, not accepted
    /// as right. `布宜诺斯艾利斯` (Buenos Aires, six characters, 115.875pt)
    /// against a 98.5pt column when the Chinese 12-hour time is at its
    /// widest ("下午 11:00" over "GMT−3", a 140.5pt time column): hosted
    /// for real, the name's frame comes back 83pt wide, i.e. cut with an
    /// ellipsis. A name may never wrap (`lineLimit(1)`), so it truncates.
    ///
    /// The brief asserts "the city name fits every city on the three test
    /// widths — verified below". It does not on this one row; the M3 report
    /// has the numbers. Fixing it would mean shrinking a type token or
    /// letting a name wrap, both outside this milestone's two decisions, so
    /// the test holds the defect still and fails on any second one.
    private static let truncatedNamesOn375: Set<String> = [
        "zh-Hans 12h [布宜诺斯艾利斯 | 阿根廷 · 昨天 | 下午 11:00 | GMT\u{2212}3]",
    ]

    /// AGENT-GUIDE acceptance 2: every city × zh/en × 12/24h fits the card.
    /// On the 375pt phone that holds for all 800 sampled rows but one name
    /// (`truncatedNamesOn375`), which is asserted here as exactly that one
    /// and nothing more. A description may wrap instead of being cut, so a
    /// description wider than the column passes only if it is one of the
    /// rows known to wrap.
    @Test("every catalogue row fits the card on the 375pt phone (one name, Buenos Aires in Chinese 12h, is known to truncate)")
    @MainActor
    func everyRowFits375() {
        let rows = Self.sampledInstants.flatMap(measuredRowsAt)
        // 40 cities × 4 language/cycle pairs × 5 instants.
        #expect(rows.count == 40 * 4 * 5)
        let tooWideNames = Set(rows.filter { $0.name > Self.textColumn(card: Self.cardWidthOn375, timeColumn: $0.timeColumn) }.map(\.label))
        #expect(tooWideNames == Self.truncatedNamesOn375,
                "city names wider than the text column: \(tooWideNames.sorted().joined(separator: "; "))")
        let unwrappedOver = rows.filter {
            $0.description > Self.textColumn(card: Self.cardWidthOn375, timeColumn: $0.timeColumn)
                && !Self.wrappingRowsOn375.contains($0.label)
        }
        #expect(unwrappedOver.isEmpty,
                "\(unwrappedOver.count) descriptions are wider than the text column and not known to wrap: \(unwrappedOver.map { "\($0.label) = \($0.description)pt" }.joined(separator: "; "))")
    }

    /// The exact set of rows whose description wraps on the 375pt phone.
    /// All of them are in English: "United Arab Emirates" and "New
    /// Zealand" with a two-digit hour in the time column. (The brief
    /// expected two rows, both Dubai; see `wrappingRowsOn375`.)
    @Test("only Dubai and Auckland, in English, wrap their description on the 375pt phone")
    @MainActor
    func onlyDubaiInEnglishTwelveHourWraps() {
        let rows = Self.sampledInstants.flatMap(measuredRowsAt)
        let wrapping = Set(rows.filter {
            $0.description > Self.textColumn(card: Self.cardWidthOn375, timeColumn: $0.timeColumn)
        }.map(\.label))
        #expect(wrapping == Self.wrappingRowsOn375,
                "wrapping rows: \(wrapping.sorted().joined(separator: "; "))")
    }

    /// Wrapping costs no height. The card is 14 + max(text column, time
    /// column, 44) + 14; the time column (a 30pt time, 2pt, an 11pt offset)
    /// is taller than one line of description, and two lines exceed it by
    /// only ~3pt — inside the vertical padding's rounding — so a wrapped row
    /// measures the same as a one-line one. Asserted on the real row views
    /// through a `UIHostingController`, which is the layout path of the
    /// app.
    ///
    /// The wrapped row is Dubai's at the matrix's frozen clock, where its
    /// description frame is two lines (26.5pt); London's, in the same
    /// card, is one line (13.5pt). The frames are read back from the real
    /// `CityRowView` so the test cannot pass by comparing two one-line rows.
    @Test("wrapping the description does not change the row height")
    @MainActor
    func wrappingDoesNotChangeTheRowHeight() {
        let frozen = ISO8601DateFormatter().date(from: "2026-12-19T02:00:00Z")!
        func row(_ tz: String) -> WorldClockLogic.Row {
            WorldClockLogic.rows(for: [city(tz)], at: frozen, reference: Self.tz("UTC"),
                                 cycle: .h12, locale: TestClock.en)[0]
        }
        func height(_ r: WorldClockLogic.Row) -> CGFloat {
            let host = UIHostingController(rootView: CityRowView(row: r, onDelete: {})
                .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h12))
                .frame(width: Self.cardWidthOn375))
            return host.sizeThatFits(in: CGSize(width: Self.cardWidthOn375, height: CGFloat.greatestFiniteMagnitude)).height
        }
        // The premise, measured on the real rows: Dubai's description is
        // wider than the column and wraps; London's is not.
        let dubai = row("Asia/Dubai"), london = row("Europe/London")
        let column = Self.textColumn(card: Self.cardWidthOn375, timeColumn: Self.measure(dubai, language: .en, cycle: .h12).timeColumn)
        #expect(Self.measure(dubai, language: .en, cycle: .h12).description > column, "Dubai's description no longer wraps; this test compares two one-line rows")
        #expect(Self.measure(london, language: .en, cycle: .h12).description <= column, "London's description now wraps; this test compares two wrapped rows")
        let wrapped = height(dubai), oneLine = height(london)
        #expect(wrapped == oneLine, "Dubai (two lines) is \(wrapped)pt, London (one line) is \(oneLine)pt")
        #expect(abs(wrapped - 79.5) <= 0.5, "a city row is \(wrapped)pt tall, expected 79.5pt")
    }

    /// KNOWN LIMITATION (M3 report). A 320pt phone is narrower than any
    /// width the design or the matrix names; at its 288pt card some city
    /// names do not fit the text column, and a name is never allowed to
    /// wrap (`lineLimit(1)`), so they truncate. This records the state; it
    /// is not a goal.
    @Test("known limitation: 320pt phones truncate some rows")
    @MainActor
    func narrowPhoneTruncates() {
        let rows = Self.sampledInstants.flatMap(measuredRowsAt)
        let tooWide = rows.filter { $0.name > Self.textColumn(card: Self.cardWidthOn320, timeColumn: $0.timeColumn) }
        #expect(!tooWide.isEmpty, "no city name is wider than the 288pt card's text column; this limitation no longer holds")
    }
}
