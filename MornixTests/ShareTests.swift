import Foundation
import SwiftUI
import Testing
@testable import Mornix

/// `X.XX` seconds, exactly (the same construction as `StopwatchTests`).
private func sec(_ seconds: Int64, _ hundredths: Int64 = 0) -> Duration {
    .seconds(seconds) + .milliseconds(hundredths * 10)
}

/// M4 share (brief §5): the text twins, the card's lap cap, one render
/// smoke test, the feature's localisation keys and the cards' contrast.
///
/// Everything here is data: the text builders and `ShareCardLaps` are pure
/// functions, asserted against fixed instants. The one `ImageRenderer` test
/// asserts a single number (brief §5 item 3) and nothing about layout.
@Suite("Share · text")
struct ShareCardTextTests {
    private static let utc = TestClock.date(2026, 6, 1, 22, 30, zone: "UTC")
    private static func tz(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
    private static func city(_ id: String) -> City { CityCatalogue.city(for: id)! }

    /// Rows of the four default cities, as the page shows them.
    private static func defaultRows(cycle: HourCycle, language: MxAppLanguage) -> [WorldClockLogic.Row] {
        let cities = CityCatalogue.defaults.compactMap(CityCatalogue.city(for:))
        return WorldClockLogic.rows(for: cities, at: utc, reference: tz("UTC"),
                                    cycle: cycle, locale: language.locale)
    }

    // MARK: 1. World clock (brief §5 item 1)

    /// The brief says "4 cities → exact 6-line string"; four cities make
    /// the brand line and four rows — five. Measured, and asserted here
    /// (the brief's own rule: trust the measurement; M4 report, Deviations).
    @Test("world clock: four cities make a 5-line text in en, 12h and 24h")
    func worldClockEnglish() {
        // 22:30Z on 1 June: Beijing 06:30 (June 2), Sydney 08:30 (June 2),
        // New York 18:30 (June 1), London 23:30 (June 1) — sorted by time of day.
        for cycle in [HourCycle.h12, .h24] {
            let text = ShareCardText.worldClock(rows: Self.defaultRows(cycle: cycle, language: .en), language: .en)
            let lines = text.components(separatedBy: "\n")
            #expect(lines.count == 5, "\(cycle): \(lines.count) lines")
            #expect(lines[0] == "Mornix · World Clock")
            #expect(lines[1].hasPrefix("Beijing  "))
            #expect(lines[2].hasPrefix("Sydney  "))
            #expect(lines[3].hasPrefix("New York  "))
            #expect(lines[4].hasPrefix("London  "))
        }
    }

    @Test("world clock: the exact text, en 12h and 24h")
    func worldClockEnglishExact() {
        #expect(ShareCardText.worldClock(rows: Self.defaultRows(cycle: .h12, language: .en), language: .en) == """
            Mornix · World Clock
            Beijing  6:30 AM (+8h) Tomorrow
            Sydney  8:30 AM (+10h) Tomorrow
            New York  6:30 PM (\u{2212}4h) Today
            London  11:30 PM (+1h) Today
            """)
        #expect(ShareCardText.worldClock(rows: Self.defaultRows(cycle: .h24, language: .en), language: .en) == """
            Mornix · World Clock
            Beijing  06:30 (+8h) Tomorrow
            Sydney  08:30 (+10h) Tomorrow
            New York  18:30 (\u{2212}4h) Today
            London  23:30 (+1h) Today
            """)
    }

    @Test("world clock: zh uses the zh names, offsets and day words")
    func worldClockChinese() {
        for cycle in [HourCycle.h12, .h24] {
            let text = ShareCardText.worldClock(rows: Self.defaultRows(cycle: cycle, language: .zhHans), language: .zhHans)
            let lines = text.components(separatedBy: "\n")
            #expect(lines.count == 5, "\(cycle): \(lines.count) lines")
            #expect(lines[0] == "Mornix · 世界时钟")
            #expect(lines[1].hasPrefix("北京  "))
            #expect(lines[2].hasPrefix("悉尼  "))
            #expect(lines[4].hasPrefix("伦敦  "))
        }
        // The zh offset is `GMT+8`, not `+8h`; the day word is 明天.
        let text = ShareCardText.worldClock(rows: Self.defaultRows(cycle: .h24, language: .zhHans), language: .zhHans)
        #expect(text.components(separatedBy: "\n")[1] == "北京  06:30 (GMT+8) 明天")
    }

    @Test("world clock: an empty list is the brand line only")
    func worldClockEmpty() {
        for language in [MxAppLanguage.en, .zhHans] {
            #expect(ShareCardText.worldClock(rows: [], language: language) == "Mornix · \(language.string("share.kind.clock", in: .main))")
        }
    }

    @Test("world clock: the text lists the rows in the order it is given")
    func worldClockKeepsOrder() {
        // 22:30Z: London 23:30, Sydney 08:30 — the page sorts Sydney first.
        let given = ["Australia/Sydney", "Europe/London"].map(Self.city)
        let rows = WorldClockLogic.rows(for: given, at: Self.utc, reference: Self.tz("UTC"),
                                        cycle: .h24, locale: TestClock.en)
        #expect(rows.map(\.city.tz) == ["Australia/Sydney", "Europe/London"])
        // The text does not sort: handed the reverse, it lists the reverse.
        let text = ShareCardText.worldClock(rows: Array(rows.reversed()), language: .en)
        #expect(text.components(separatedBy: "\n").dropFirst().map { $0.prefix(6) }.map(String.init) == ["London", "Sydney"])
    }

    // MARK: 2. Stopwatch (brief §5 item 2)

    @Test("stopwatch: 0 laps is the brand line and the total")
    func stopwatchNoLaps() {
        #expect(ShareCardText.stopwatch(total: sec(30), laps: [], language: .en)
            == "Mornix · Stopwatch\nTotal 00:30.00")
        #expect(ShareCardText.stopwatch(total: sec(30), laps: [], language: .zhHans)
            == "Mornix · 秒表\n累计 00:30.00")
    }

    @Test("stopwatch: three laps, each numbered from 1 and with its split and total")
    func stopwatchThreeLaps() {
        let laps: [Stopwatch.Lap] = [
            .init(split: sec(30), total: sec(30)),
            .init(split: sec(15), total: sec(45)),
            .init(split: sec(55), total: sec(100)),
        ]
        #expect(ShareCardText.stopwatch(total: sec(100), laps: laps, language: .en) == """
            Mornix · Stopwatch
            Total 01:40.00
            1  Lap 00:30.00  Total 00:30.00
            2  Lap 00:15.00  Total 00:45.00
            3  Lap 00:55.00  Total 01:40.00
            """)
        #expect(ShareCardText.stopwatch(total: sec(100), laps: laps, language: .zhHans) == """
            Mornix · 秒表
            累计 01:40.00
            1  计次 00:30.00  累计 00:30.00
            2  计次 00:15.00  累计 00:45.00
            3  计次 00:55.00  累计 01:40.00
            """)
    }

    @Test("stopwatch: 31 laps — the card shows 29 and `… +2 more`, the text lists all 31")
    func stopwatchThirtyOneLaps() {
        let laps = (1...31).map { n in
            Stopwatch.Lap(split: .milliseconds(700), total: .milliseconds(700 * Int64(n)))
        }
        // The card: 29 lap rows and a `more` row — 30 rows in all (brief §2).
        let rows = ShareCardLaps.rows(for: laps)
        #expect(rows.count == ShareCardLaps.cap)
        #expect(rows.last == .more(count: 2))
        #expect(rows.prefix(29).allSatisfy { if case .lap = $0 { true } else { false } })
        // The text: every lap, including the 31st.
        let text = ShareCardText.stopwatch(total: laps.last!.total, laps: laps, language: .en)
        let lines = text.components(separatedBy: "\n")
        #expect(lines.count == 33, "\(lines.count) lines")
        #expect(lines.last == "31  Lap 00:00.70  Total 00:21.70")
        #expect(!text.contains("more"), "the text must not be truncated")
    }

    @Test("stopwatch: the card's 30-row cap — 30 laps all fit, 31 leave one off, the count is right")
    func lapCap() {
        func laps(_ n: Int) -> [Stopwatch.Lap] {
            (1...n).map { .init(split: .milliseconds(700), total: .milliseconds(700 * Int64($0))) }
        }
        // 30 laps: 30 rows, no `more` row.
        #expect(ShareCardLaps.rows(for: laps(30)).count == 30)
        #expect(!ShareCardLaps.rows(for: laps(30)).contains { if case .more = $0 { true } else { false } })
        // 31 laps: 29 + `… +2 more`.
        #expect(ShareCardLaps.rows(for: laps(31)).last == .more(count: 2))
        // 45 laps: 29 + `… +16 more`.
        #expect(ShareCardLaps.rows(for: laps(45)).last == .more(count: 16))
        #expect(ShareCardLaps.rows(for: laps(45)).count == ShareCardLaps.cap)
        // None: nothing.
        #expect(ShareCardLaps.rows(for: []).isEmpty)
    }

    @Test("the `… +N more` row reads right in both languages")
    func moreText() {
        #expect(ShareCardLaps.moreText(count: 2, language: .en) == "… +2 more")
        #expect(ShareCardLaps.moreText(count: 2, language: .zhHans) == "… 还有 2 次")
    }
}

/// Brief §5 items 3–5.
@Suite("Share · card")
struct ShareCardTests {
    /// The four default cities at the frozen instant, for the render smoke
    /// test and the contrast pairs.
    private static func rows() -> [WorldClockLogic.Row] {
        let at = TestClock.date(2026, 6, 1, 22, 30, zone: "UTC")
        let cities = CityCatalogue.defaults.compactMap(CityCatalogue.city(for:))
        return WorldClockLogic.rows(for: cities, at: at, reference: TimeZone(identifier: "UTC")!,
                                    cycle: .h24, locale: MxAppLanguage.en.locale)
    }

    // MARK: 3. ImageRenderer smoke

    /// One assertion on one number, as the brief asks: the render is not nil
    /// and the bitmap is 390pt wide. The PNG byte count is reported, not
    /// asserted (brief §3.3: "measure once and report"). The pixel size has
    /// its own test below, separate so that this one stays the brief's single
    /// assertion.
    @MainActor
    @Test("ImageRenderer: the world-clock card renders, 390pt wide")
    func rendersWide() throws {
        let kind = ShareCardKind.worldClock(rows: Self.rows())
        let card = try #require(kind.rendered(language: .en, hourCycle: .h24, appearance: .light))
        // The measured size, for the report (brief §3.3: "measure once and report").
        print("M4-RENDER size=\(card.image.size) scale=\(card.image.scale) pixels=\(card.image.cgImage?.width ?? 0)x\(card.image.cgImage?.height ?? 0) png=\(card.png.count) bytes")
        #expect(card.image.size.width == 390)
    }

    @MainActor
    @Test("ImageRenderer: scale 2 makes a 780px-wide PNG")
    func rendersAtScaleTwo() throws {
        let kind = ShareCardKind.worldClock(rows: Self.rows())
        let card = try #require(kind.rendered(language: .en, hourCycle: .h24, appearance: .light))
        #expect(card.image.scale == 2)
        #expect(card.image.cgImage?.width == 780)
        #expect(card.png.prefix(8) == Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
    }

    // MARK: 4. Localisation

    private static let keys = [
        "share.title", "share.action", "share.copyText", "share.clock.title", "share.stopwatch.title",
        "share.kind.clock", "share.kind.stopwatch", "share.moreLaps", "share.app.subject", "share.app.message",
        "settings.share", "clock.share", "toast.copied", "sw.share",
    ]

    @Test("every key the share feature uses exists, non-empty, in en and zh-Hans")
    func keysAreLocalised() throws {
        func table(_ language: String) throws -> [String: String] {
            let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                     inDirectory: nil, forLocalization: language))
            return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        let en = try table("en"), zh = try table("zh-Hans")
        for key in Self.keys {
            let e = try #require(en[key], "en: missing \"\(key)\"")
            let z = try #require(zh[key], "zh-Hans: missing \"\(key)\"")
            #expect(!e.trimmingCharacters(in: .whitespaces).isEmpty, "en: \"\(key)\" is empty")
            #expect(!z.trimmingCharacters(in: .whitespaces).isEmpty, "zh-Hans: missing \"\(key)\" is empty")
        }
    }

    @Test("the App Store link is the placeholder, an https URL")
    func appStoreLink() {
        #expect(MxLinks.appStore.absoluteString == "https://apps.apple.com/app/id000000000")
        #expect(MxLinks.appStore.scheme == "https")
    }

    // MARK: 5. Contrast

    private static let floor = 4.5

    /// Every (foreground, background) pair the cards paint.
    private static let pairs: [(name: String, fg: String, bg: String)] = [
        ("MxInk on MxBackground (city, time, total, lap cells)", "MxInk", "MxBackground"),
        ("MxInk3 on MxBackground (country · day, offset, table header, … +N more)", "MxInk3", "MxBackground"),
        ("MxAccentInk on MxBackground (brand line, hundredths)", "MxAccentInk", "MxBackground"),
        ("MxOnAccent on MxAccent (the Share button's title)", "MxOnAccent", "MxAccent"),
    ]

    @Test("every text/background pair of the cards reaches 4.5:1 in light and dark")
    func contrast() {
        for (name, fg, bg) in Self.pairs {
            for dark in [false, true] {
                let ratio = TestColor.contrast(TestColor.rgba(fg, dark: dark), TestColor.rgba(bg, dark: dark))
                // The numbers the report quotes (brief §2: "put the numbers in the report").
                print("M4-CONTRAST \(dark ? "dark" : "light") \(fg) on \(bg) = \(String(format: "%.2f", ratio))")
                #expect(ratio >= Self.floor, "\(dark ? "dark" : "light"): \(name) is \(ratio)")
            }
        }
    }
}
