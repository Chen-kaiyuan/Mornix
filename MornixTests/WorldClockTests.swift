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

    // MARK: - Traditional Chinese (M8-C1)

    /// The Hong Kong names, from the approved table (not a script conversion
    /// of the Simplified column): 雪梨 for Sydney, 三藩市 for San Francisco,
    /// the South Korea of the region 南韓, and the short forms 印尼 / 澳洲.
    @Test("zh-Hant city and country names are the Hong Kong wording")
    func hantCityNames() {
        func name(_ tz: String, _ language: MxAppLanguage) -> String { city(tz).name(in: language) }
        func country(_ tz: String, _ language: MxAppLanguage) -> String { city(tz).country(in: language) }
        #expect(name("Australia/Sydney", .zhHant) == "雪梨")
        #expect(name("Australia/Sydney", .zhHans) == "悉尼", "the Simplified name is unchanged")
        #expect(name("America/Los_Angeles", .zhHant) == "三藩市")
        #expect(name("America/Los_Angeles", .zhHans) == "旧金山")
        #expect(name("Asia/Seoul", .zhHant) == "首爾")
        #expect(name("Asia/Jakarta", .zhHant) == "雅加達")
        #expect(name("Asia/Dubai", .zhHant) == "杜拜")
        #expect(name("Europe/Istanbul", .zhHant) == "伊斯坦堡")
        #expect(name("Pacific/Auckland", .zhHant) == "奧克蘭")
        #expect(name("America/Argentina/Buenos_Aires", .zhHant) == "布宜諾斯艾利斯")
        #expect(country("Asia/Seoul", .zhHant) == "南韓")
        #expect(country("Asia/Seoul", .zhHans) == "韩国")
        #expect(country("Asia/Jakarta", .zhHant) == "印尼")
        #expect(country("Australia/Sydney", .zhHant) == "澳洲")
        #expect(country("Pacific/Auckland", .zhHant) == "紐西蘭")
        #expect(country("Asia/Kuala_Lumpur", .zhHant) == "馬來西亞")
        // Ruling 3: Hong Kong and Taipei keep 中國 as their country in both scripts.
        #expect(country("Asia/Hong_Kong", .zhHant) == "中國")
        #expect(country("Asia/Taipei", .zhHant) == "中國")
        #expect(name("Asia/Hong_Kong", .zhHant) == "香港")
        #expect(name("Asia/Taipei", .zhHant) == "台北")
    }

    /// `name(in:)` / `country(in:)` route all three languages — and `.system`
    /// reads as English here, as it always did (the caller resolves `.system`
    /// before it reaches a row).
    @Test("name(in:) and country(in:) give each language its own column")
    func cityNamePerLanguage() {
        let seoul = city("Asia/Seoul")
        #expect(seoul.name(in: .zhHant) == "首爾")
        #expect(seoul.name(in: .zhHans) == "首尔")
        #expect(seoul.name(in: .en) == "Seoul")
        #expect(seoul.country(in: .zhHant) == "南韓")
        #expect(seoul.country(in: .zhHans) == "韩国")
        #expect(seoul.country(in: .en) == "South Korea")
    }

    /// Every catalogue entry has a Traditional name and country, neither
    /// empty, and neither carrying a Simplified-only glyph — so a city added
    /// later without the two Hant fields is caught here rather than shown
    /// blank on screen.
    @Test("all 40 cities have a non-empty zh-Hant name and country")
    func hantCatalogueComplete() {
        #expect(CityCatalogue.all.count == 40)
        for c in CityCatalogue.all {
            #expect(!c.nameZhHant.isEmpty, "\(c.tz): empty nameZhHant")
            #expect(!c.countryZhHant.isEmpty, "\(c.tz): empty countryZhHant")
            #expect(!c.nameZhHant.contains("尔") && !c.nameZhHant.contains("旧") && !c.nameZhHant.contains("纽"),
                    "\(c.tz): Simplified glyph in nameZhHant \"\(c.nameZhHant)\"")
            #expect(!c.countryZhHant.contains("韩") && !c.countryZhHant.contains("利亚") && !c.countryZhHant.contains("西兰"),
                    "\(c.tz): Simplified glyph in countryZhHant \"\(c.countryZhHant)\"")
            // The Traditional name never equals the English one (a copy-paste of the wrong column).
            #expect(c.nameZhHant != c.nameEn, "\(c.tz)")
        }
    }

    /// The GMT offset format is the same in both Chinese scripts (M8-C1:
    /// `WorldClockLogic.offsetLabel` gained `.zhHant` to the Chinese branch).
    @Test("the offset text is the Chinese format in zh-Hant too")
    func offsetTextHant() {
        let jan15 = TestClock.date(2026, 1, 15, 12, 0, zone: "UTC")
        #expect(WorldClockLogic.offsetLabel(seconds: 0, language: .zhHant) == "UTC")
        #expect(WorldClockLogic.offsetLabel(seconds: 28800, language: .zhHant) == "GMT+8")
        #expect(WorldClockLogic.offsetLabel(seconds: -18000, language: .zhHant) == "GMT\u{2212}5")
        #expect(WorldClockLogic.offsetLabel(seconds: 19800, language: .zhHant) == "GMT+5:30")
        #expect(WorldClockLogic.offsetLabel(for: Self.tz("Europe/London"), at: jan15, language: .zhHant) == "UTC")
        // … identical to zh-Hans, and unlike English.
        #expect(WorldClockLogic.offsetLabel(seconds: 28800, language: .zhHant) == WorldClockLogic.offsetLabel(seconds: 28800, language: .zhHans))
        #expect(WorldClockLogic.offsetLabel(seconds: 28800, language: .zhHant) != WorldClockLogic.offsetLabel(seconds: 28800, language: .en))
    }

    /// A world-clock row in zh-Hant: the day word comes from the zh-Hant
    /// table, the offset is the Chinese format, and the city is named the Hong
    /// Kong way. The locale is `.zhHant.locale` (`zh_HK`, underscore
    /// spelling) — the form every Foundation-layer string arrives in.
    @Test("a row in zh-Hant reads with the zh-Hant day word, offset and city name")
    func rowInHant() {
        // 22:30Z on 1 June: Sydney is already on June 2 → 明天.
        let rows = WorldClockLogic.rows(for: [city("Australia/Sydney"), city("Europe/London")],
                                        at: Self.utc, reference: Self.tz("UTC"),
                                        cycle: .h24, locale: MxAppLanguage.zhHant.locale)
        #expect(rows.map(\.city.tz) == ["Australia/Sydney", "Europe/London"])
        let sydney = rows[0], london = rows[1]
        #expect(sydney.dayText == "明天")
        #expect(sydney.city.name(in: .zhHant) == "雪梨")
        #expect(sydney.offset == "GMT+10")
        #expect(london.dayText == "今天")
        #expect(london.offset == "GMT+1")
        #expect(london.time.rendered == "23:30")
    }

    /// The description line (`country · day`) in zh-Hant, with the same
    /// U+00A0-bound separator as the other languages.
    @Test("the description line in zh-Hant is the Hong Kong country and day, separator bound")
    @MainActor
    func descriptionInHant() {
        let date = TestClock.date(2026, 12, 19, 2, 0, zone: "UTC")
        let rows = WorldClockLogic.rows(for: [city("Australia/Sydney"), city("Asia/Seoul"), city("Pacific/Auckland")],
                                        at: date, reference: Self.tz("UTC"),
                                        cycle: .h24, locale: MxAppLanguage.zhHant.locale)
        func description(_ tz: String) -> String {
            let row = rows.first { $0.city.tz == tz }!
            return CityRowView.description(row.city, day: row.dayText, in: .zhHant)
        }
        // 02:00Z: Seoul 11:00, Sydney 13:00, Auckland 15:00 — all on 19 Dec,
        // so all three read 今天. (The rows come back sorted by wall-clock
        // time, so each is found by tz, not by index.)
        #expect(rows.map(\.city.tz) == ["Asia/Seoul", "Australia/Sydney", "Pacific/Auckland"])
        for row in rows {
            #expect(row.dayText == "今天", "\(row.city.tz): \(row.time.rendered)")
            let text = CityRowView.description(row.city, day: row.dayText, in: .zhHant)
            #expect(text.contains("\u{00A0}· "), "\(row.city.tz): \(text.debugDescription)")
            #expect(text.hasPrefix(row.city.country(in: .zhHant) + "\u{00A0}"), "\(row.city.tz): \(text.debugDescription)")
        }
        #expect(description("Australia/Sydney") == "澳洲\u{00A0}· 今天")
        #expect(description("Asia/Seoul") == "南韓\u{00A0}· 今天")
        #expect(description("Pacific/Auckland") == "紐西蘭\u{00A0}· 今天")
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

    /// The one city name that is wider than the text column of the 343pt card
    /// at the sampled instants: `布宜诺斯艾利斯` (Buenos Aires, six
    /// characters, 115.875pt) against a 98.5pt column when the Chinese
    /// 12-hour time is at its widest ("下午 11:00" over "GMT−3", a 140.5pt
    /// time column).
    ///
    /// Until 2026-12-20 a name was one line (`lineLimit(1)`), so this row was
    /// cut with an ellipsis — a defect the M3 report recorded and this test
    /// held still. The user has since allowed a name to wrap (M7b), so the
    /// name is now two lines on this row and nothing is cut:
    /// `everyRowFits375` asserts the set of names wider than the column is
    /// exactly this one (the premise of `longNameWrapsOntoASecondLine`,
    /// which reads the real row back and measures it).
    private static let wrappingNamesOn375: Set<String> = [
        "zh-Hans 12h [布宜诺斯艾利斯 | 阿根廷 · 昨天 | 下午 11:00 | GMT\u{2212}3]",
    ]

    /// AGENT-GUIDE acceptance 2: every city × zh/en × 12/24h fits the card.
    /// On the 375pt phone no city name is cut: the names are at most two
    /// lines, and the only one that needs the second line is
    /// `wrappingNamesOn375`. A description may wrap instead of being cut, so
    /// a description wider than the column passes only if it is one of the
    /// rows known to wrap.
    @Test("every catalogue row fits the card on the 375pt phone (no name is cut; Buenos Aires in Chinese 12h wraps)")
    @MainActor
    func everyRowFits375() {
        let rows = Self.sampledInstants.flatMap(measuredRowsAt)
        // 40 cities × 4 language/cycle pairs × 5 instants.
        #expect(rows.count == 40 * 4 * 5)
        let tooWideNames = Set(rows.filter { $0.name > Self.textColumn(card: Self.cardWidthOn375, timeColumn: $0.timeColumn) }.map(\.label))
        #expect(tooWideNames == Self.wrappingNamesOn375,
                "city names wider than the text column: \(tooWideNames.sorted().joined(separator: "; "))")
        // … and every one of them fits on two lines: the name is no wider
        // than two text columns. (A name that needed a third line would be
        // cut again — `lineLimit(2)`.)
        let overTwoLines = rows.filter {
            $0.name > 2 * Self.textColumn(card: Self.cardWidthOn375, timeColumn: $0.timeColumn)
        }
        #expect(overTwoLines.isEmpty,
                "\(overTwoLines.count) names do not fit two lines: \(overTwoLines.map { "\($0.label) = \($0.name)pt" }.joined(separator: "; "))")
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

    /// A city name wraps instead of being cut (M7b; until 2026-12-20 it was
    /// one line and the one name wider than the text column was truncated
    /// with an ellipsis — M3 report). The row height is asserted on the real
    /// row views through a `UIHostingController`, the app's layout path.
    ///
    /// Unlike a wrapped description, a wrapped name does cost height, and
    /// this test records how much rather than wish it away: two lines of
    /// `body-strong` (41pt) and the 2pt gap over a one-line description
    /// (13.5) make the text column 56.5pt — taller than the 51.5pt time
    /// column that until now set every row's height. The row is
    /// 79.5 + 5 = 84.5pt: 5pt taller, on the one row of the catalogue where
    /// it happens.
    ///
    /// The wrapped row is Buenos Aires's in Chinese 12h at the matrix's
    /// frozen clock — the row `wrappingNamesOn375` names, where the time
    /// column is at its widest ("下午 11:00" over "GMT−3"). Beijing's, in
    /// the same language and cycle, is one line ("上午 10:00").
    @Test("a long city name wraps to two lines: the row is 5pt taller, and nothing else changes")
    @MainActor
    func longNameWrapsOntoASecondLine() {
        let frozen = ISO8601DateFormatter().date(from: "2026-12-19T02:00:00Z")!
        func row(_ tz: String) -> WorldClockLogic.Row {
            WorldClockLogic.rows(for: [city(tz)], at: frozen, reference: Self.tz("UTC"),
                                 cycle: .h12, locale: TestClock.zh)[0]
        }
        func height(_ r: WorldClockLogic.Row) -> CGFloat {
            let host = UIHostingController(rootView: CityRowView(row: r, onDelete: {})
                .environment(\.mx, MxEnvironmentValues(language: .zhHans, hourCycle: .h12))
                .frame(width: Self.cardWidthOn375))
            return host.sizeThatFits(in: CGSize(width: Self.cardWidthOn375, height: CGFloat.greatestFiniteMagnitude)).height
        }
        // The premise, measured on the real rows: Buenos Aires's name is
        // wider than its text column and so wraps; Beijing's is not.
        let buenosAires = row("America/Argentina/Buenos_Aires"), beijing = row("Asia/Shanghai")
        #expect(buenosAires.time.rendered == "下午 11:00" && buenosAires.dayText == "昨天")
        #expect(beijing.time.rendered == "上午 10:00" && beijing.dayText == "今天")
        let long = Self.measure(buenosAires, language: .zhHans, cycle: .h12)
        let column = Self.textColumn(card: Self.cardWidthOn375, timeColumn: long.timeColumn)
        #expect(long.name > column, "布宜诺斯艾利斯 now fits one line; the row under test no longer wraps")
        #expect(long.name <= 2 * column, "布宜诺斯艾利斯 needs more than two lines (\(long.name)pt over a \(column)pt column)")
        #expect(Self.measure(beijing, language: .zhHans, cycle: .h12).name <= column, "北京 now wraps; this test compares two wrapped rows")
        let wrapped = height(buenosAires), oneLine = height(beijing)
        #expect(abs(oneLine - 79.5) <= 0.5, "北京 (one line) is \(oneLine)pt tall, expected 79.5pt")
        // The one exception to "a city row is 79.5pt" — and exactly this
        // one: the text column, two lines of `body-strong` over a one-line
        // description, is now taller than the time column (measured 84.5
        // against 79.5; the UI test `testLongCityNameWrapsInsteadOfTruncating`
        // reads the two-line name back on the SE).
        #expect(abs(wrapped - 84.5) <= 0.5,
                "布宜诺斯艾利斯 (two lines) is \(wrapped)pt tall, expected 84.5pt (79.5 + 5)")
    }

    /// Which names may wrap (`CityRowView.nameWraps`): those with a word
    /// break, and runs of three or more ideographs. Everything else stays
    /// one line and shrinks — see `shortIdeographicNameStaysOnOneLine`.
    @Test("a name wraps only where the break falls between words or leaves two characters on the first line")
    func nameWrapsOnlyWhereItCanBreak() {
        for name in ["San Francisco", "Buenos Aires", "Kuala Lumpur", "São Paulo", "布宜诺斯艾利斯", "洛杉矶", "约翰内斯堡"] {
            #expect(CityRowView.nameWraps(name), "\(name) should be allowed to wrap")
        }
        for name in ["北京", "香港", "台北", "东京", "Beijing", "Kathmandu", "Istanbul", "Türkiye"] {
            #expect(!CityRowView.nameWraps(name), "\(name) should stay on one line")
        }
    }

    /// The rule above exists for this row. A text breaks between any two
    /// CJK characters *before* it shrinks, so given two lines a two-character
    /// name becomes one character per line, full size: with an unconditional
    /// `lineLimit(2)`, 北京 read 北 / 京 on the 18 Pro (zh 12h,
    /// `.accessibility1`: a 25pt-wide, 63pt-tall name), and the row was
    /// 28pt taller. It must stay one line, as before M7b — shrunk, not
    /// stacked.
    ///
    /// Measured on the real row through a `UIHostingController`, the app's
    /// layout path, as `longNameWrapsOntoASecondLine` measures the long
    /// name. (Not off-screen: `ImageRenderer` gives this row a wider name
    /// column and lays 北京 out on one line either way, so it cannot tell
    /// the fix from the regression.)
    ///
    /// At `.accessibility1` the description under the name wraps ("中国 ·
    /// 今天" on two lines), and with the time column that makes a 105.7pt
    /// row — the height of any row of this shape whose name is one line.
    /// A name stacked into two 26.35pt lines made it 133.7pt.
    @Test("a two-character ideographic name stays on one line where the column is narrow (北京, .accessibility1)")
    @MainActor
    func shortIdeographicNameStaysOnOneLine() {
        let frozen = ISO8601DateFormatter().date(from: "2026-12-19T02:00:00Z")!
        func row(_ tz: String) -> WorldClockLogic.Row {
            WorldClockLogic.rows(for: [city(tz)], at: frozen, reference: Self.tz("UTC"),
                                 cycle: .h12, locale: TestClock.zh)[0]
        }
        let env = MxEnvironmentValues(language: .zhHans, hourCycle: .h12)
        /// A row's height on a `width`-wide card at a text size.
        func height(_ r: WorldClockLogic.Row, card width: CGFloat, _ typeSize: DynamicTypeSize) -> CGFloat {
            let host = UIHostingController(rootView: CityRowView(row: r, onDelete: {})
                .environment(\.mx, env)
                .environment(\.dynamicTypeSize, typeSize)
                .frame(width: width))
            return host.sizeThatFits(in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)).height
        }
        // The 18 Pro's card: 402 − 2 × 16.
        let card: CGFloat = 402 - 32
        let beijing = row("Asia/Shanghai")
        // The premise: at `.accessibility1` the two characters do not fit
        // the column unscaled. Two are 52.7pt (2 × 26.35); the time column
        // of this row at that size measured 216.7pt on the device, leaving
        // the name 71.7pt — enough for two characters shrunk to 0.7, not
        // enough for two lines that are not one character each.
        #expect(beijing.time.rendered == "上午 10:00", "the row under test is no longer the frozen-clock Beijing row")
        // One line: the row is as tall as one whose name is a single
        // unscaled character — the description's two lines and the time
        // column set the height, not the name.
        let oneLine = height(beijing, card: card, .accessibility1)
        #expect(abs(oneLine - 105.67) <= 0.5,
                "北京 at `.accessibility1` makes a \(oneLine)pt row; one line of name is 105.7pt (two stacked characters: 133.7)")
        // … and at the default size, where the name fits, the row is the
        // usual 79.5pt — the fix changes nothing there.
        #expect(abs(height(beijing, card: card, .large) - 79.5) <= 0.5)
    }

    /// KNOWN LIMITATION (M3 report). A 320pt phone is narrower than any
    /// width the design or the matrix names; at its 288pt card some city
    /// names do not fit the text column. Until 2026-12-20 a name was never
    /// allowed to wrap (`lineLimit(1)`) and they truncated; now the ones
    /// with a break (`CityRowView.nameWraps`) wrap and the rest still
    /// shrink or truncate. This records the state; it is not a goal.
    @Test("known limitation: 320pt phones truncate some rows")
    @MainActor
    func narrowPhoneTruncates() {
        let rows = Self.sampledInstants.flatMap(measuredRowsAt)
        let tooWide = rows.filter { $0.name > Self.textColumn(card: Self.cardWidthOn320, timeColumn: $0.timeColumn) }
        #expect(!tooWide.isEmpty, "no city name is wider than the 288pt card's text column; this limitation no longer holds")
    }
}
