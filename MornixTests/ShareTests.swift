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
            #expect(lines[0] == "简醒 · 世界时钟")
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
            #expect(ShareCardText.worldClock(rows: [], language: language)
                == "\(language.string("app.name", in: .main)) · \(language.string("share.kind.clock", in: .main))")
        }
    }

    /// M9-B: the brand line names the app in the app's language. The three
    /// expected names are written out here, not read from the table — a test
    /// that read them from the table could not tell a wrong value.
    @Test("the brand line carries the app's name in the app's language")
    func brandLineNamesTheAppInEachLanguage() {
        for (language, name) in [(MxAppLanguage.en, "Mornix"), (.zhHans, "简醒"), (.zhHant, "簡醒")] {
            #expect(ShareCardText.worldClock(rows: [], language: language).hasPrefix(name + " · "),
                    "\(language.rawValue): \(ShareCardText.worldClock(rows: [], language: language))")
        }
    }

    /// M8-C1: the Hong Kong wording, end to end — the zh-Hant city names
    /// (雪梨 / 倫敦), the zh-Hant header (世界時鐘), the day word (明天) and
    /// the Chinese offset format, through the same builder the page uses.
    @Test("world clock: zh-Hant uses the Hong Kong names, the zh-Hant header and the Chinese offsets")
    func worldClockTraditionalChinese() {
        for cycle in [HourCycle.h12, .h24] {
            let text = ShareCardText.worldClock(rows: Self.defaultRows(cycle: cycle, language: .zhHant), language: .zhHant)
            let lines = text.components(separatedBy: "\n")
            #expect(lines.count == 5, "\(cycle): \(lines.count) lines")
            #expect(lines[0] == "簡醒 · 世界時鐘")
            #expect(lines[1].hasPrefix("北京  "))
            #expect(lines[2].hasPrefix("雪梨  "), "Sydney is 雪梨 in the Hong Kong wording, not 悉尼")
            #expect(lines[4].hasPrefix("倫敦  "))
            #expect(!text.contains("悉尼"), "\(cycle): \(text)")
        }
        let text = ShareCardText.worldClock(rows: Self.defaultRows(cycle: .h24, language: .zhHant), language: .zhHant)
        #expect(text.components(separatedBy: "\n")[1] == "北京  06:30 (GMT+8) 明天")
        #expect(text.components(separatedBy: "\n")[4] == "倫敦  23:30 (GMT+1) 今天")
        // The Simplified text is untouched by the new language.
        let hans = ShareCardText.worldClock(rows: Self.defaultRows(cycle: .h24, language: .zhHans), language: .zhHans)
        #expect(hans.components(separatedBy: "\n")[0] == "简醒 · 世界时钟")
        #expect(hans.components(separatedBy: "\n")[2].hasPrefix("悉尼  "))
    }

    /// M8-C1: the stopwatch text in zh-Hant — 總計 / 分圈, and the `… 還有 N 圈`
    /// overflow line.
    @Test("stopwatch: zh-Hant reads 總計 and 分圈, and the overflow line counts 圈")
    func stopwatchTraditionalChinese() {
        #expect(ShareCardText.stopwatch(total: sec(30), laps: [], language: .zhHant)
            == "簡醒 · 秒錶\n總計 00:30.00")
        let laps: [Stopwatch.Lap] = [
            .init(split: sec(30), total: sec(30)),
            .init(split: sec(15), total: sec(45)),
        ]
        #expect(ShareCardText.stopwatch(total: sec(45), laps: laps, language: .zhHant) == """
            簡醒 · 秒錶
            總計 00:45.00
            1  分圈 00:30.00  總計 00:30.00
            2  分圈 00:15.00  總計 00:45.00
            """)
        #expect(ShareCardLaps.moreText(count: 2, language: .zhHant) == "… 還有 2 圈")
        #expect(ShareCardLaps.moreText(count: 2, language: .zhHans) == "… 还有 2 次")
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
            == "简醒 · 秒表\n累计 00:30.00")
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
            简醒 · 秒表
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

    // MARK: 3b. The card is an image (M6, brief §2.2)

    /// The card kind of each case, with a fixed content.
    private static func kinds() -> [String: ShareCardKind] {
        let laps: [Stopwatch.Lap] = [
            .init(split: sec(30), total: sec(30)),
            .init(split: sec(15), total: sec(45)),
            .init(split: sec(55), total: sec(100)),
        ]
        return [
            "worldClock": .worldClock(rows: rows()),
            "stopwatch": .stopwatch(total: sec(100), laps: laps),
        ]
    }

    /// Off-screen render of `content` at the size the card is drawn at.
    @MainActor
    private static func pixels<V: View>(_ content: V, typeSize: DynamicTypeSize) -> (w: Int, h: Int, png: Data)? {
        let renderer = ImageRenderer(content: content
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h12))
            .environment(\.locale, MxAppLanguage.en.locale)
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, typeSize))
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(width: ShareCardLayout.width, height: nil)
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return (image.cgImage?.width ?? 0, image.cgImage?.height ?? 0, png)
    }

    /// The proof that the card is an image and not text (brief §2.2 item 2):
    /// drawn from a screen at `.large` and from one at `.accessibility5`, the
    /// pixel size and the PNG bytes are the same, for every card kind.
    @MainActor
    @Test("the share card does not scale with the user's text size (.large vs .accessibility5)")
    func cardIsAnImage() throws {
        for (name, kind) in Self.kinds() {
            let base = try #require(kind.rendered(language: .en, hourCycle: .h12, appearance: .light),
                                    "\(name): render from .large")
            let ax5 = try #require(kind.rendered(language: .en, hourCycle: .h12, appearance: .light,
                                                 screenTypeSize: .accessibility5),
                                   "\(name): render from .accessibility5")
            print("M6-CARD \(name): from .large \(base.image.cgImage?.width ?? 0)x\(base.image.cgImage?.height ?? 0) "
                + "\(base.png.count)B; from .accessibility5 \(ax5.image.cgImage?.width ?? 0)x\(ax5.image.cgImage?.height ?? 0) "
                + "\(ax5.png.count)B")
            #expect(ax5.image.cgImage?.width == base.image.cgImage?.width, "\(name): pixel width")
            #expect(ax5.image.cgImage?.height == base.image.cgImage?.height, "\(name): pixel height")
            #expect(ax5.png.count == base.png.count, "\(name): PNG byte count")
            #expect(ax5.png == base.png, "\(name): PNG bytes")
        }
    }

    /// The control for the test above. `cardIsAnImage` can only mean
    /// something if the measurement would *see* a scaled font — so the same
    /// off-screen render is pointed at a view on the scaled path
    /// (`mxScaledType`), and the pixel height does differ between `.large`
    /// and `.accessibility5`. Then the card view, unpinned, is rendered the
    /// same two ways: its height does not differ, because `.mxType` is the
    /// fixed path. Together: the pin in `rendered` is doing its job, and the
    /// card's own typography is fixed besides.
    @MainActor
    @Test("control: the measurement sees a scaled font, and does not see the card change")
    func cardMeasurementHasTeeth() throws {
        // A view on the scaled path: the height grows with the text size.
        let scaled = Text("0123456789").mxScaledType("body")
        let sL = try #require(Self.pixels(scaled, typeSize: .large), "scaled .large")
        let sAX5 = try #require(Self.pixels(scaled, typeSize: .accessibility5), "scaled .accessibility5")
        print("M6-CARD-CONTROL scaled body: .large \(sL.w)x\(sL.h); .accessibility5 \(sAX5.w)x\(sAX5.h)")
        #expect(sAX5.h > sL.h, "a scaled font must render taller at .accessibility5: \(sL.h) vs \(sAX5.h)")

        // The card's view, unpinned: no difference.
        for (name, kind) in Self.kinds() {
            let l = try #require(Self.pixels(kind.view, typeSize: .large), "\(name): .large")
            let ax5 = try #require(Self.pixels(kind.view, typeSize: .accessibility5), "\(name): .accessibility5")
            print("M6-CARD-CONTROL \(name) unpinned: .large \(l.w)x\(l.h) \(l.png.count)B; "
                + ".accessibility5 \(ax5.w)x\(ax5.h) \(ax5.png.count)B")
            #expect(l.w == ax5.w && l.h == ax5.h, "\(name): \(l.w)x\(l.h) vs \(ax5.w)x\(ax5.h)")
            #expect(l.png == ax5.png, "\(name): PNG bytes")
        }
    }

    // MARK: 4. Localisation

    private static let keys = [
        "share.title", "share.action", "share.copyText", "share.clock.title", "share.stopwatch.title",
        "share.kind.clock", "share.kind.stopwatch", "share.moreLaps", "share.app.subject", "share.app.message",
        "settings.share", "clock.share", "toast.copied", "sw.share", "app.name",
    ]

    @Test("every key the share feature uses exists, non-empty, in en, zh-Hans and zh-Hant")
    func keysAreLocalised() throws {
        func table(_ language: String) throws -> [String: String] {
            let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                     inDirectory: nil, forLocalization: language))
            return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        let tables = try ["en", "zh-Hans", "zh-Hant"].map { ($0, try table($0)) }
        for key in Self.keys {
            for (lang, strings) in tables {
                let value = try #require(strings[key], "\(lang): missing \"\(key)\"")
                #expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang): missing \"\(key)\" is empty")
            }
        }
        // M8-C1: the ruled words, in zh-Hant.
        let hant = try table("zh-Hant")
        #expect(hant["share.copyText"] == "複製文字")
        #expect(hant["share.stopwatch.title"] == "秒錶成績")
        #expect(hant["sw.share"] == "分享成績")
    }

    /// M9-B: the one key the four brand places read from. The user's ruling,
    /// written out: the Chinese name in the two Chinese languages, `Mornix`
    /// in English — not a two-name "简醒 Mornix".
    @Test("app.name is Mornix / 简醒 / 簡醒")
    func appNameIsTheRuledName() throws {
        func table(_ language: String) throws -> [String: String] {
            let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                     inDirectory: nil, forLocalization: language))
            return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        #expect(try table("en")["app.name"] == "Mornix")
        #expect(try table("zh-Hans")["app.name"] == "简醒")
        #expect(try table("zh-Hant")["app.name"] == "簡醒")
    }

    /// M9-B: the Settings share row's three strings are formats, each with
    /// exactly one `%@` for the app's name, so the name is filled in by code
    /// from `app.name` in the app's language — never hard-coded in a
    /// translation again. `settings.share` in English must still read
    /// "Share Mornix" once formatted.
    @Test("the Settings share row's three strings carry exactly one %@ and name the app")
    func settingsShareStringsCarryOnePlaceholderAndNameTheApp() throws {
        func table(_ language: String) throws -> [String: String] {
            let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                     inDirectory: nil, forLocalization: language))
            return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        let keys = ["share.app.subject", "share.app.message", "settings.share"]
        for language in ["en", "zh-Hans", "zh-Hant"] {
            let strings = try table(language)
            let name = try #require(strings["app.name"], "\(language): missing \"app.name\"")
            for key in keys {
                let format = try #require(strings[key], "\(language): missing \"\(key)\"")
                #expect(format.components(separatedBy: "%@").count - 1 == 1, "\(language) \(key): \(format)")
                let formatted = String(format: format, "X")
                #expect(formatted.components(separatedBy: "X").count - 1 == 1, "\(language) \(key): \(formatted)")
            }
            // The row, formatted with the table's own name, in each language.
            #expect(String(format: try #require(strings["settings.share"]), name)
                == ["en": "Share Mornix", "zh-Hans": "分享简醒", "zh-Hant": "分享簡醒"][language], "\(language)")
        }
    }

    @Test("the App Store link carries the record's Apple ID, as an https URL")
    func appStoreLink() {
        #expect(MxLinks.appStore.absoluteString == "https://apps.apple.com/app/id6852063388")
        #expect(MxLinks.appStore.scheme == "https")
    }

    /// M8 stage A: App Store review requires an in-app privacy policy. The URL
    /// lives in `MxLinks` only, next to the store link.
    @Test("the privacy policy link is the GitHub Pages URL, an https URL")
    func privacyPolicyLink() {
        #expect(MxLinks.privacyPolicy.absoluteString == "https://chen-kaiyuan.github.io/mornix-privacy/")
        #expect(MxLinks.privacyPolicy.scheme == "https")
        #expect(MxLinks.privacyPolicy.host == "chen-kaiyuan.github.io")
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
