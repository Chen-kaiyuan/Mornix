import Foundation
import Testing
@testable import Mornix

/// Localisation (brief §3.7, §3.10).
///
/// Checks the `.xcstrings` sources on disk are not reachable from the test
/// bundle at runtime, so this loads the compiled `.lproj` folders of the
/// host app (`Bundle.main`) the way the system does.

@Suite("Localisation")
struct LocalizationTests {
    private static let languages = ["en", "zh-Hans", "zh-Hant"]

    private static let localizableKeys = [
        "tab.alarms", "tab.clock", "tab.stopwatch", "tab.settings", "ad.label", "page.placeholder",
    ]
    private static let infoPlistKeys = ["NSAlarmKitUsageDescription", "CFBundleDisplayName"]

    /// The table the app actually ships, per language.
    private func table(_ language: String, _ table: String) throws -> [String: String] {
        guard let path = Bundle.main.path(forResource: table, ofType: "strings",
                                          inDirectory: nil, forLocalization: language),
              let dict = NSDictionary(contentsOfFile: path) as? [String: String] else {
            throw MissingTable(language: language, table: table)
        }
        return dict
    }

    private struct MissingTable: Error, CustomStringConvertible {
        let language: String, table: String
        var description: String { "no \(table).strings for \(language)" }
    }

    @Test("en, zh-Hans and zh-Hant all ship every Localizable key")
    func localizableComplete() throws {
        for lang in Self.languages {
            let strings = try table(lang, "Localizable")
            for key in Self.localizableKeys {
                let value = try #require(strings[key], "\(lang): missing \"\(key)\"")
                #expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang): \"\(key)\" is empty")
            }
        }
    }

    @Test("tab titles are the designed words")
    func tabTitles() throws {
        let en = try table("en", "Localizable")
        let zh = try table("zh-Hans", "Localizable")
        #expect(en["tab.alarms"] == "Alarm")
        #expect(en["tab.clock"] == "World Clock")
        #expect(en["tab.stopwatch"] == "Stopwatch")
        #expect(en["tab.settings"] == "Settings")
        #expect(zh["tab.alarms"] == "闹钟")
        #expect(zh["tab.clock"] == "世界时钟")
        #expect(zh["tab.stopwatch"] == "秒表")
        #expect(zh["tab.settings"] == "设置")
    }

    @Test("the ad label is 广告 / Ad")
    func adLabel() throws {
        #expect(try table("en", "Localizable")["ad.label"] == "Ad")
        #expect(try table("zh-Hans", "Localizable")["ad.label"] == "广告")
    }

    /// M8 stage A: the Settings row's title in both languages.
    @Test("the privacy policy row is titled Privacy Policy / 隐私政策")
    func privacyPolicyTitle() throws {
        #expect(try table("en", "Localizable")["settings.privacy"] == "Privacy Policy")
        #expect(try table("zh-Hans", "Localizable")["settings.privacy"] == "隐私政策")
    }

    /// M8 stage A: the ICP filing number is an empty string on purpose until
    /// mainland China ships. The Settings page hides the row while it is
    /// empty, so this pins the *value*, not just the key's presence — and it
    /// checks the runtime lookup returns an empty string rather than falling
    /// back to the key, which is what `if !icp.isEmpty` relies on.
    @Test("the ICP key resolves to an empty string, not to its key")
    func icpIsEmpty() throws {
        #expect(try table("en", "Localizable")["settings.icp"] == "")
        #expect(try table("zh-Hans", "Localizable")["settings.icp"] == "")
        for language in [MxAppLanguage.en, .zhHans] {
            let resolved = language.string("settings.icp", in: .main)
            #expect(resolved == "", "\(language.rawValue): settings.icp resolved to \(resolved.debugDescription), not \"\"")
        }
    }

    @Test("InfoPlist carries NSAlarmKitUsageDescription and CFBundleDisplayName in every language")
    func infoPlist() throws {
        for lang in Self.languages {
            let strings = try table(lang, "InfoPlist")
            for key in Self.infoPlistKeys {
                let value = try #require(strings[key], "\(lang): missing \"\(key)\"")
                #expect(!value.isEmpty, "\(lang): \"\(key)\" is empty")
            }
        }
        let en = try table("en", "InfoPlist")
        let zh = try table("zh-Hans", "InfoPlist")
        #expect(en["CFBundleDisplayName"] == "Mornix")
        #expect(zh["CFBundleDisplayName"] == "简醒")
        // The usage text must say the app needs to schedule alarms to ring.
        #expect(en["NSAlarmKitUsageDescription"]?.range(of: "schedule alarms", options: .caseInsensitive) != nil)
        #expect(zh["NSAlarmKitUsageDescription"]?.contains("调度闹钟") == true)
        #expect(zh["NSAlarmKitUsageDescription"]?.contains("响铃") == true)
        // M8-C1: the Traditional Chinese values, verbatim.
        let hant = try table("zh-Hant", "InfoPlist")
        #expect(hant["CFBundleDisplayName"] == "簡醒")
        #expect(hant["NSAlarmKitUsageDescription"] == "Mornix 需要編排鬧鐘，才能在設定的時間響鬧。")
    }

    @Test("the main Info.plist has an NSAlarmKitUsageDescription default")
    func mainBundleDefault() throws {
        let value = try #require(Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String)
        #expect(!value.isEmpty)
    }

    @Test("the app declares en, zh-Hans and zh-Hant as localisations")
    func declaredLocalisations() {
        let lprojs = Set(Bundle.main.localizations)
        #expect(lprojs.contains("en"), "localizations: \(lprojs.sorted())")
        #expect(lprojs.contains("zh-Hans"), "localizations: \(lprojs.sorted())")
        #expect(lprojs.contains("zh-Hant"), "localizations: \(lprojs.sorted())")
    }

    /// The widget extension ships inside the app, at PlugIns/MornixWidgets.appex.
    /// Read from the built product, not from the source tree: what matters is
    /// what the store receives.
    private static var widgetBundle: Bundle? {
        Bundle(url: Bundle.main.bundleURL.appendingPathComponent("PlugIns/MornixWidgets.appex"))
    }

    /// The extension's Info.plist has a display name, in the app's languages.
    ///
    /// App Store Connect refuses an upload whose extension has none
    /// ("The app extension has no CFBundleDisplayName"; 2026-12-27, the first
    /// Archive of 1.0 (1)). The app's own name was always tested (`infoPlist`,
    /// above); the extension's never was, and the extension did not have the
    /// string catalog that carries it — so every test was green while the
    /// upload failed. The name is the app's name: 简醒 / 簡醒 / Mornix.
    @Test("the widget extension carries CFBundleDisplayName in every language")
    func widgetExtensionDisplayName() throws {
        let widget = try #require(Self.widgetBundle,
                                  "PlugIns/MornixWidgets.appex is not inside the built app")
        // Read the raw Info.plist, not `object(forInfoDictionaryKey:)`: that
        // one returns the value localised to the test host's current language
        // ("简醒" on a zh-Hans simulator — measured 2026-12-27), and the
        // check is whether the *plist* has the key at all.
        let plist = try #require(widget.infoDictionary as? [String: Any])
        #expect(plist["CFBundleDisplayName"] as? String == "Mornix",
                "the extension's Info.plist has no CFBundleDisplayName; App Store Connect refuses the upload")
        for lang in Self.languages {
            guard let path = widget.path(forResource: "InfoPlist", ofType: "strings",
                                         inDirectory: nil, forLocalization: lang),
                  let dict = NSDictionary(contentsOfFile: path) as? [String: String] else {
                Issue.record("\(lang): the extension ships no InfoPlist.strings; Mornix/Resources/InfoPlist.xcstrings is not in its Resources phase")
                continue
            }
            let value = dict["CFBundleDisplayName"] ?? ""
            #expect(!value.isEmpty, "\(lang): the extension's CFBundleDisplayName is empty")
        }
        let zh = try #require(widget.path(forResource: "InfoPlist", ofType: "strings",
                                          inDirectory: nil, forLocalization: "zh-Hans"))
        #expect((NSDictionary(contentsOfFile: zh) as? [String: String])?["CFBundleDisplayName"] == "简醒")
        let hant = try #require(widget.path(forResource: "InfoPlist", ofType: "strings",
                                            inDirectory: nil, forLocalization: "zh-Hant"))
        #expect((NSDictionary(contentsOfFile: hant) as? [String: String])?["CFBundleDisplayName"] == "簡醒")
    }

    /// The ICP key is empty on purpose in every language (see `icpIsEmpty`).
    @Test("the ICP key resolves to an empty string in zh-Hant too")
    func icpIsEmptyInHant() throws {
        #expect(try table("zh-Hant", "Localizable")["settings.icp"] == "")
        let resolved = MxAppLanguage.zhHant.string("settings.icp", in: .main)
        #expect(resolved == "", "zh-Hant: settings.icp resolved to \(resolved.debugDescription), not \"\"")
    }

    /// AGENT-GUIDE task 6: Chinese text puts a half-width space between a
    /// CJK character and an ASCII letter or digit — 「贪睡 9 分钟」, not
    /// 「贪睡9分钟」. Checked mechanically over the whole zh-Hans table, so a
    /// new key cannot regress it. Format placeholders (`%d`, `%@`, `%02d`)
    /// are taken out first: their letters are syntax, not visible text.
    @Test("zh-Hans puts a space between CJK and Latin letters or digits")
    func zhSpacing() throws {
        let zh = try table("zh-Hans", "Localizable")
        // The CJK ranges as *characters*, not as ICU escapes: written as
        // `"\\u{3400}"` the pattern reaches ICU as the literal text
        // `\u{3400}`, which is not an escape it knows (NSCocoaErrorDomain
        // 2048, "the value is invalid") — the test threw instead of
        // checking. Swift's own `\u{…}` puts the character itself in the
        // pattern, and a literal character is valid inside a `[…]` class.
        let cjk = "\u{3400}-\u{4DBF}\u{4E00}-\u{9FFF}"
        // Format placeholders (`%d`, `%@`, `%02d`) are taken out first: their
        // letters are syntax, not visible text.
        let placeholder = try NSRegularExpression(pattern: "%[0-9]*l?[d@fsuU]")
        // A CJK character straight against an ASCII letter or digit, either
        // way round.
        let adjacent = try NSRegularExpression(pattern: "(?:[\(cjk)][A-Za-z0-9]|[A-Za-z0-9][\(cjk)])")
        var offenders: [String] = []
        for (key, value) in zh.sorted(by: { $0.key < $1.key }) {
            let visible = placeholder.stringByReplacingMatches(in: value, range: NSRange(value.startIndex..., in: value), withTemplate: "")
            let range = NSRange(visible.startIndex..., in: visible)
            if let first = adjacent.firstMatch(in: visible, range: range) {
                // `NSTextCheckingResult.range` is in UTF-16 units; convert
                // through `Range(_:in:)` rather than offsetting a
                // `String.Index` by it (the two agree only while every
                // character is one UTF-16 unit).
                if let hit = Range(first.range, in: visible) {
                    offenders.append("\"\(key)\": …\(visible[hit])… in \"\(value)\"")
                }
            }
        }
        let report = offenders.joined(separator: "\n")
        #expect(offenders.isEmpty, "CJK and Latin/digit with no space between:\n\(report)")
    }

    // MARK: - Traditional Chinese (M8-C1)

    /// The biggest behavioural risk of the milestone: both Chinese variants
    /// share the `zh` language code, so `from(identifier:)` tells them apart
    /// by script. Pinned tag by tag, both spellings included — `AppleLanguages`
    /// hands out hyphens (`zh-Hant-HK`), while a `Locale` hands its identifier
    /// back with underscores (`zh_HK`, i.e. `.zhHant.locale`), and that
    /// identifier returns through `MxLocalizedString` on every Foundation-layer
    /// string.
    @Test("from(identifier:) tells the two Chinese scripts apart, in hyphen and underscore spellings")
    func fromIdentifierDistinguishesScript() {
        // Traditional: an explicit Hant subtag.
        for tag in ["zh-Hant", "zh_Hant", "zh-Hant-HK", "zh-Hant_TW", "zh-HANT"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHant, "\(tag)")
        }
        // Traditional: a region whose own script is Traditional.
        for tag in ["zh-TW", "zh-HK", "zh-MO", "zh_TW", "zh_HK", "zh_MO"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHant, "\(tag)")
        }
        // Simplified: an explicit Hans subtag, a Simplified region, or a bare
        // zh (the project's ruling — the same as before this milestone).
        for tag in ["zh-Hans", "zh_Hans", "zh-Hans-CN", "zh-Hans_CN", "zh-CN", "zh-SG", "zh_CN", "zh_SG", "zh"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHans, "\(tag)")
        }
        // The four the brief names.
        #expect(MxAppLanguage.from(identifier: "zh") == .zhHans)
        #expect(MxAppLanguage.from(identifier: "zh-TW") == .zhHant)
        #expect(MxAppLanguage.from(identifier: "zh-Hant-HK") == .zhHant)
        #expect(MxAppLanguage.from(identifier: "zh-Hans-CN") == .zhHans)
    }

    /// English by language code whatever the region; nothing else matches.
    @Test("from(identifier:) maps en to English and anything else to nil")
    func fromIdentifierEnglishAndOther() {
        for tag in ["en", "en-US", "en_GB", "EN", "en-GB"] {
            #expect(MxAppLanguage.from(identifier: tag) == .en, "\(tag)")
        }
        for tag in ["ja", "ja-JP", "fr-FR", "yue", "ko", "de"] {
            #expect(MxAppLanguage.from(identifier: tag) == nil, "\(tag)")
        }
        #expect(MxAppLanguage.from(identifier: nil) == nil)
        #expect(MxAppLanguage.from(identifier: "") == nil)
    }

    /// A subtag cannot be smuggled in through the language position: `hant`
    /// on its own is not Chinese.
    @Test("from(identifier:) does not match a script subtag without the zh language code")
    func fromIdentifierNeedsTheLanguageCode() {
        #expect(MxAppLanguage.from(identifier: "hant") == nil)
        #expect(MxAppLanguage.from(identifier: "Hant-TW") == nil)
    }

    /// The ruled spec, rule by rule: normalise `_` to `-`, lower-case, then
    /// match on prefixes — `zh-hant` → Hant; `zh-tw` / `zh-hk` / `zh-mo` →
    /// Hant; every other `zh…` → Hans; `en…` → en; anything else nil.
    @Test("from(identifier:) follows the ruled prefix spec, including the underscore normalisation")
    func fromIdentifierMatchesTheRuledSpec() {
        // `zh-hant`, with or without what follows it.
        for tag in ["zh-hant", "zh-Hant", "zh_hant", "zh-HANT", "zh-Hant-HK", "zh-hant-tw", "zh_Hant_TW"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHant, "\(tag)")
        }
        // The three Traditional regions, alone or with a further subtag.
        for tag in ["zh-tw", "zh-TW", "zh_tw", "zh-hk", "zh-HK", "zh_HK", "zh-mo", "zh-MO", "zh-TW-u-ca-chinese"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHant, "\(tag)")
        }
        // The other zh tags are Simplified: the bare `zh`, `zh-hans`, `zh-cn`, `zh-sg`.
        for tag in ["zh", "ZH", "zh-hans", "zh-Hans", "zh_Hans", "zh-hans-cn", "zh-cn", "zh-CN", "zh_CN", "zh-sg", "zh-SG", "zh-my"] {
            #expect(MxAppLanguage.from(identifier: tag) == .zhHans, "\(tag)")
        }
        // A region's Traditional script only counts under the zh language code:
        // `en-HK` is English, and yue / ja are not languages of the app.
        #expect(MxAppLanguage.from(identifier: "en-HK") == .en)
        for tag in ["ja-TW", "yue-HK", "yue-Hant-HK", "hant-hk", "z", "e", ""] {
            #expect(MxAppLanguage.from(identifier: tag) == nil, "\(tag)")
        }
        #expect(MxAppLanguage.from(identifier: "zh-Hant") != MxAppLanguage.from(identifier: "zh-Hans"))
        #expect(MxAppLanguage.from(identifier: "zh-TW") != MxAppLanguage.from(identifier: "zh-CN"))
    }

    /// The single entry point for "is this Chinese?": true for both scripts
    /// and nothing else — the six places that used to compare the language
    /// code now ask this, so a script-less test can never sneak back in.
    @Test("isChineseScript / usesChineseText are true for both Chinese scripts and false for everything else")
    func chineseScriptEntryPoints() {
        #expect(MxAppLanguage.zhHans.isChineseScript)
        #expect(MxAppLanguage.zhHant.isChineseScript)
        #expect(!MxAppLanguage.en.isChineseScript)
        #expect(!MxAppLanguage.system.isChineseScript, "`.system` is a setting, not a language — resolved before it is asked")
        for id in ["zh_CN", "zh_HK", "zh_TW", "zh-Hant", "zh-Hans-CN"] {
            #expect(MxAppLanguage.usesChineseText(locale: Locale(identifier: id)), "\(id)")
        }
        for id in ["en_US", "en_HK", "ja_JP", "fr_FR"] {
            #expect(!MxAppLanguage.usesChineseText(locale: Locale(identifier: id)), "\(id)")
        }
    }

    /// `resolve` with "Follow system" follows the first preferred language
    /// into either Chinese script; an explicit setting wins; nothing matches
    /// → English.
    @Test("resolve(.system, …) follows the device into Traditional or Simplified; an explicit setting wins")
    func resolveFollowsScript() {
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: ["zh-Hant-HK", "en"]) == .zhHant)
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: ["zh-TW"]) == .zhHant)
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: ["zh-Hans-CN", "zh-Hant-TW"]) == .zhHans,
                "the first preferred language decides, not a later one")
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: ["zh_CN"]) == .zhHans)
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: ["ja"]) == .en)
        #expect(MxAppLanguage.resolve(.system, preferredLanguages: []) == .en)
        // An explicit choice is never second-guessed by the device language.
        for setting in [MxAppLanguage.zhHant, .zhHans, .en] {
            #expect(MxAppLanguage.resolve(setting, preferredLanguages: ["ja", "zh-Hant-TW"]) == setting)
        }
    }

    /// `.zhHant.locale` is `zh_HK` — underscore spelling. It must map back
    /// to `.zhHant` through `from(identifier:)`, or every string resolved
    /// via `MxLocalizedString(key, locale:)` (the alarm row's repeat text,
    /// the ringing page's note) would silently fall back to English.
    @Test("each language's locale maps back to that language (the underscore round trip)")
    func localeRoundTrips() {
        for language in [MxAppLanguage.zhHans, .zhHant, .en] {
            #expect(MxAppLanguage.from(identifier: language.locale.identifier) == language,
                    "\(language.rawValue): locale identifier is \(language.locale.identifier)")
        }
        #expect(MxAppLanguage.zhHant.locale.identifier == "zh_HK")
        #expect(MxAppLanguage.zhHans.locale.identifier == "zh_CN")
    }

    /// The Settings page's language menu is `allCases` in declaration order:
    /// Follow system, 简体中文, 繁體中文, English.
    @Test("the language menu lists four options in the designed order")
    func languageMenuOrder() {
        #expect(MxAppLanguage.allCases == [.system, .zhHans, .zhHant, .en])
        #expect(MxAppLanguage.zhHant.titleKey == "settings.language.zhHant")
        #expect(MxAppLanguage.zhHant.rawValue == "zh-Hant")
        #expect(Set(MxAppLanguage.allCases.map(\.titleKey)).count == 4, "every option has a title key of its own")
    }

    /// The menu's fourth option reads 繁體中文 in Traditional and 简体中文 in
    /// Simplified — the names come from the table, in each language.
    @Test("the language options are named from the table in every language")
    func languageOptionTitles() {
        #expect(MxAppLanguage.zhHant.string("settings.language.zhHant", in: .main) == "繁體中文")
        #expect(MxAppLanguage.zhHans.string("settings.language.zhHant", in: .main) == "繁体中文")
        #expect(MxAppLanguage.en.string("settings.language.zhHant", in: .main) == "Traditional Chinese")
        #expect(MxAppLanguage.zhHant.string("settings.language.zh", in: .main) == "簡體中文")
        #expect(MxAppLanguage.zhHant.string("settings.language.en", in: .main) == "English")
        #expect(MxAppLanguage.zhHant.string("settings.language.system", in: .main) == "跟隨系統")
    }

    /// A stored `zh-Hant` survives a new `AppSettings` (the raw value is the
    /// persisted form).
    @Test("the zh-Hant setting persists across instances")
    @MainActor
    func zhHantSettingPersists() {
        let name = "LocalizationTests.zhHant.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        AppSettings(defaults: defaults).language = .zhHant
        #expect(defaults.string(forKey: "settings.language") == "zh-Hant")
        #expect(AppSettings(defaults: defaults).language == .zhHant)
    }

    /// Simplified-only glyphs that must never surface in the zh-Hant table.
    /// Listed independently of the two columns, so the test is not a
    /// tautology of "Hans ≠ Hant": each of these is a character whose
    /// Traditional form is written differently (钟→鐘, 设→設, 时→時, …). A
    /// zh-Hant value that contains one is a Simplified string in the
    /// Traditional column — what a machine conversion or a copy-paste from
    /// the wrong column produces.
    ///
    /// M12 removed 保, 配 and 置 from this list: each is the same character
    /// in both scripts (the system's Hans-Hant transform leaves it
    /// unchanged, while it rewrites 钟/设/时/闹), so none can mark a
    /// Simplified string. The owner-approved `ad.panel.about` in zh-Hant
    /// uses the first and the last ("保持", "位置"). See the M12 report,
    /// "Existing tests changed".
    ///
    /// The same scan was then run over both whole lists (2026-12-26, the
    /// system `Hans-Hant` transform on every glyph): 13 more were same-form
    /// and were removed here — 去周度建撤流添睡索累通里默. None of them was
    /// hit by any string yet, so the test was green with them in; but a
    /// correct zh-Hant string using one ("每周", "睡眠", "默認") would have
    /// failed on it. Before adding a glyph to either list, check that the
    /// system transform actually rewrites it.
    private static let simplifiedOnlyGlyphs = "与东个为么仅会体击创删动区单后吗启响声复对广开择数无时暂权标没浅点确签简经绝统继绩续编观计认许设试语请调贪辑达过还这迟选钟铃销间闹随隐页"

    /// Traditional-only glyphs, the mirror image: never in the zh-Hans table.
    ///
    /// M12 removed 符 from this list for the same reason: it is the same
    /// character in both scripts, so "标识符" / "標識符" are each correct.
    ///
    /// The whole-list scan (see `simplifiedOnlyGlyphs`) found 15 more
    /// same-form characters here and they were removed — 前原只合始字平往末
    /// 格段版甚般部: the system `Hant-Hans` transform leaves each of them
    /// unchanged, so a zh-Hans string containing one is not a leak.
    private static let traditionalOnlyGlyphs = "個儲刪區啟嗎尋對廣後復擇數時暫會東標權沒淺為無確籤絕統經編總績繼續聲與裏補製複觀訂計設許試語請輯這週過達遲選還鈴錶鐘開間關隨隱響頁預顯體鬧麼點"

    /// The control for the test above: the glyph lists are not lists of
    /// letters that never occur. Each witness glyph is in its list and in the
    /// named *own* table value — the Traditional glyphs in zh-Hant strings,
    /// the Simplified ones in zh-Hans strings — so the lists are made of the
    /// characters these tables really are written with, and a character of
    /// one list turning up in the other column is what they are there to
    /// catch.
    private static let glyphWitnesses: [(glyph: Character, key: String, language: MxAppLanguage)] = [
        ("鐘", "tab.alarms", .zhHant), ("設", "tab.settings", .zhHant), ("時", "tab.clock", .zhHant),
        ("錶", "tab.stopwatch", .zhHant), ("鬧", "empty.title", .zhHant),
        ("钟", "tab.alarms", .zhHans), ("设", "tab.settings", .zhHans), ("时", "tab.clock", .zhHans),
        ("闹", "empty.title", .zhHans),
    ]

    /// Every key of `Localizable`, in all three languages: present, non-empty
    /// (but for `settings.icp`, empty on purpose), with the same format
    /// placeholders — and no glyph of the other Chinese script in either
    /// column. Checked over the whole compiled table, so a key added later
    /// cannot regress it.
    @Test("neither Chinese column leaks a glyph of the other script")
    func neitherChineseColumnLeaksIntoTheOther() throws {
        let hans = try Self.leaks(in: table("zh-Hans", "Localizable"), language: .zhHans)
        let hant = try Self.leaks(in: table("zh-Hant", "Localizable"), language: .zhHant)
        #expect(hans.isEmpty, "Traditional-only glyphs in zh-Hans:\n\(hans.joined(separator: "\n"))")
        #expect(hant.isEmpty, "Simplified-only glyphs in zh-Hant:\n\(hant.joined(separator: "\n"))")
    }

    /// The leak test's own logic, split out so the control test can hand it
    /// a string of its own.
    private static func leaks(in values: [String: String], language: MxAppLanguage) -> [String] {
        let list = language == .zhHant ? Self.simplifiedOnlyGlyphs : Self.traditionalOnlyGlyphs
        return values.sorted(by: { $0.key < $1.key }).compactMap { key, value in
            let hits = value.filter { list.contains($0) }
            return hits.isEmpty ? nil : "\"\(key)\": \(String(hits)) in \"\(value)\""
        }
    }

    /// The control for the test above: the glyph lists are not lists of
    /// letters that never occur, and the detector does see a leaked
    /// character when there is one. The witness glyphs are in the *own*
    /// column's real values, and a string of the other script handed to the
    /// detector is reported.
    @Test("control: the glyph lists bite on real table values and on a planted leak")
    func glyphListsHaveTeeth() throws {
        for (glyph, key, language) in Self.glyphWitnesses {
            let lang = language == .zhHant ? "zh-Hant" : "zh-Hans"
            let value = try table(lang, "Localizable")[key] ?? ""
            #expect(value.contains(glyph), "\(key) in \(lang) no longer contains \(glyph); this witness is stale")
            let own = language == .zhHant ? Self.traditionalOnlyGlyphs : Self.simplifiedOnlyGlyphs
            #expect(own.contains(glyph), "\(glyph) is missing from the \(lang) own-glyph list")
        }
        // A planted leak, each way: the zh-Hans value of a key read as if it
        // were zh-Hant is reported, and so is a zh-Hant value read as zh-Hans.
        let plantedHant = ["tab.alarms": "闹钟"]
        #expect(Self.leaks(in: plantedHant, language: .zhHant) == ["\"tab.alarms\": 闹钟 in \"闹钟\""])
        let plantedHans = ["tab.alarms": "鬧鐘"]
        #expect(Self.leaks(in: plantedHans, language: .zhHans) == ["\"tab.alarms\": 鬧鐘 in \"鬧鐘\""])
        // The lists are disjoint: no character is in both.
        #expect(Self.simplifiedOnlyGlyphs.allSatisfy { !Self.traditionalOnlyGlyphs.contains($0) })
    }

    /// Every glyph in either list must be one the system's script transform
    /// actually rewrites: a character that is the same in both scripts
    /// cannot mark a string as being in the wrong column, and listing it
    /// only makes the leak test fail on correct strings. Both lists were
    /// found to contain such characters (four by M12, twenty-eight more on
    /// 2026-12-26); this is what stops them coming back.
    ///
    /// The transform is exercised first on the witness glyphs, which are
    /// known to convert — so that a transform that silently did nothing
    /// would fail here as well, not pass by leaving every glyph unchanged.
    @Test("every listed glyph has a different form in the other script")
    func everyListedGlyphConvertsBetweenScripts() {
        let toTraditional = StringTransform("Hans-Hant")
        let toSimplified = StringTransform("Hant-Hans")
        func converts(_ glyph: Character, _ transform: StringTransform) -> Bool {
            String(glyph).applyingTransform(transform, reverse: false) != String(glyph)
        }
        // Control: the witnesses convert, so the transforms are live.
        for (glyph, _, language) in Self.glyphWitnesses {
            let transform = language == .zhHant ? toSimplified : toTraditional
            #expect(converts(glyph, transform), "\(glyph) no longer converts; this witness is stale")
        }
        for glyph in Self.simplifiedOnlyGlyphs {
            #expect(converts(glyph, toTraditional), "\(glyph) is in simplifiedOnlyGlyphs but Hans-Hant leaves it unchanged — it is the same in both scripts and must not be listed")
        }
        for glyph in Self.traditionalOnlyGlyphs {
            #expect(converts(glyph, toSimplified), "\(glyph) is in traditionalOnlyGlyphs but Hant-Hans leaves it unchanged — it is the same in both scripts and must not be listed")
        }
    }

    /// Every key of `Localizable`, in all three languages: present in all
    /// three, with the same format placeholders.
    @Test("every key is in all three languages and the format placeholders agree")
    func everyKeyInThreeLanguagesPresenceAndPlaceholders() throws {
        let en = try table("en", "Localizable")
        let hans = try table("zh-Hans", "Localizable")
        let hant = try table("zh-Hant", "Localizable")
        let keys = Set(en.keys).union(hans.keys).union(hant.keys)
        // The table this milestone ships; a key count that moves is a table
        // that moved. 144 = 143 (M9-A) - settings.note + app.name (M9-B)
        // + editor.snoozeMinutes (M9-C1); 150 = 144 + 6 sound.* (M9-C2);
        // 149 = 150 - ring.noAds (M10-A: the "no ads" note left the page);
        // 152 = 149 + editor.previewVolumeNote + editor.soundPlaying +
        // editor.previewVolume (M10-B: the preview volume slider's caption,
        // "Playing" on the row, and the slider's own name);
        // 153 = 152 + settings.privacyOptions (M11: the Settings row that
        // opens the ad consent form, where the user can change their choice);
        // 170 = 153 + 16 ad.* + settings.aboutAds (M12: the ⓘ on the banner,
        // the ad-information panel, its four reasons, the confirmation block,
        // and the Settings row that opens the panel without a banner).
        #expect(keys.count == 170, "keys: \(keys.count)")
        #expect(Set(en.keys) == Set(hans.keys) && Set(hans.keys) == Set(hant.keys),
                "the three languages do not cover the same keys")
        // R15 (M12): the keys this milestone adds, named — a count that is
        // right for the wrong reason (one tuple deleted, another duplicated
        // in effect) would pass the arithmetic above.
        let m12 = ["ad.info.button", "ad.panel.title", "ad.panel.about", "ad.panel.manage",
                   "ad.panel.manage.note", "ad.panel.preferences", "ad.panel.report",
                   "ad.panel.reason.1", "ad.panel.reason.2", "ad.panel.reason.3", "ad.panel.reason.4",
                   "ad.panel.confirm", "ad.panel.cancel", "ad.reported.note", "ad.reported.link",
                   "ad.panel.done", "settings.aboutAds"]
        #expect(m12.allSatisfy { en[$0]?.isEmpty == false && hans[$0]?.isEmpty == false && hant[$0]?.isEmpty == false },
                "an M12 key is missing or empty in a language")
        let placeholder = try NSRegularExpression(pattern: "%[0-9]*(?:l|ll|h)?[d@fsuU]")
        var empty: [String] = [], placeholderDrift: [String] = []
        for key in keys.sorted() {
            let e = en[key] ?? "", s = hans[key] ?? "", t = hant[key] ?? ""
            if e.isEmpty || s.isEmpty || t.isEmpty { empty.append(key) }
            func specs(_ v: String) -> [String] {
                placeholder.matches(in: v, range: NSRange(v.startIndex..., in: v)).map { (v as NSString).substring(with: $0.range) }
            }
            if !(specs(e).sorted() == specs(s).sorted() && specs(s).sorted() == specs(t).sorted()) {
                placeholderDrift.append("\"\(key)\": en \(specs(e)) zh-Hans \(specs(s)) zh-Hant \(specs(t))")
            }
        }
        // `settings.icp` is the one key that is empty by design in every language.
        #expect(empty == ["settings.icp"], "empty values: \(empty)")
        #expect(placeholderDrift.isEmpty, "format placeholders differ between languages:\n\(placeholderDrift.joined(separator: "\n"))")
    }

    /// The same CJK/Latin spacing rule, over the zh-Hant table.
    @Test("zh-Hant puts a space between CJK and Latin letters or digits")
    func zhHantSpacing() throws {
        let zh = try table("zh-Hant", "Localizable")
        let cjk = "\u{3400}-\u{4DBF}\u{4E00}-\u{9FFF}"
        let placeholder = try NSRegularExpression(pattern: "%[0-9]*l?[d@fsuU]")
        let adjacent = try NSRegularExpression(pattern: "(?:[\(cjk)][A-Za-z0-9]|[A-Za-z0-9][\(cjk)])")
        var offenders: [String] = []
        for (key, value) in zh.sorted(by: { $0.key < $1.key }) {
            let visible = placeholder.stringByReplacingMatches(in: value, range: NSRange(value.startIndex..., in: value), withTemplate: "")
            if let first = adjacent.firstMatch(in: visible, range: NSRange(visible.startIndex..., in: visible)),
               let hit = Range(first.range, in: visible) {
                offenders.append("\"\(key)\": …\(visible[hit])… in \"\(value)\"")
            }
        }
        #expect(offenders.isEmpty, "CJK and Latin/digit with no space between:\n\(offenders.joined(separator: "\n"))")
    }

    /// The words the user ruled on (brief §0.1), verbatim from the table in
    /// zh-Hant — Apple's own zh-HK wording of the Clock app, not a script
    /// conversion of the Simplified column.
    @Test("the ruled zh-Hant words are in the table, verbatim")
    func ruledHantWords() throws {
        let hant = try table("zh-Hant", "Localizable")
        #expect(hant["editor.snooze"] == "延遲響鬧")
        #expect(hant["ring.snooze"] == "延遲響鬧 %lld 分鐘")
        #expect(hant["repeat.weekdays"] == "平日")
        #expect(hant["repeat.weekends"] == "週末")
        #expect(hant["empty.hint"] == "點一下 + 製作第一個鬧鐘")
        #expect(hant["clock.add"] == "加入城市")
        #expect(hant["editor.save"] == "儲存")
        #expect(hant["toast.copied"] == "已複製")
        #expect(hant["settings.privacy"] == "私隱政策")
        #expect(hant["clock.searchLabel"] == "搜尋城市或時區")
        #expect(hant["tab.settings"] == "設定")
        #expect(hant["sound.system"] == "預設")
        #expect(hant["sw.reset"] == "重設")
        #expect(hant["sw.lap"] == "分圈")
        #expect(hant["sw.split"] == "分段")
        #expect(hant["sw.start"] == "開始")
        // … and they are NOT what the Simplified column says.
        #expect(try table("zh-Hans", "Localizable")["sw.lap"] == "计次")
        #expect(try table("zh-Hans", "Localizable")["editor.save"] == "保存")
    }

    /// M9-C2: the six bundled sounds' names, verbatim in all three languages
    /// — every one a `nameKey` of `AlarmSound` resolves to a non-empty string.
    @Test("the six sound names are in the table in all three languages")
    func soundNamesInThreeLanguages() throws {
        let en = try table("en", "Localizable")
        let hans = try table("zh-Hans", "Localizable")
        let hant = try table("zh-Hant", "Localizable")
        let expected: [(key: String, en: String, hans: String, hant: String)] = [
            ("sound.dawn", "Dawn", "拂晓", "拂曉"),
            ("sound.chime", "Morning chime", "晨钟", "晨鐘"),
            ("sound.birdsong", "Birdsong", "鸟鸣", "鳥鳴"),
            ("sound.sunrise", "Sunrise", "日出", "日出"),
            ("sound.cockcrow", "Rooster", "晨鸡", "晨雞"),
            ("sound.breeze", "Morning breeze", "晨风", "晨風"),
        ]
        for row in expected {
            #expect(en[row.key] == row.en, "\(row.key) en")
            #expect(hans[row.key] == row.hans, "\(row.key) zh-Hans")
            #expect(hant[row.key] == row.hant, "\(row.key) zh-Hant")
        }
        // Every case has a row in the table. The six new keys are exactly the
        // `nameKey`s of the six new cases; `.system` is the seventh case and
        // its key is the older `sound.system`.
        let bundled = AlarmSound.allCases.filter { $0 != .system }
        #expect(Set(expected.map(\.key)) == Set(bundled.map(\.nameKey)))
        for nameKey in AlarmSound.allCases.map(\.nameKey) {
            #expect(en[nameKey]?.isEmpty == false, "\(nameKey) en")
            #expect(hans[nameKey]?.isEmpty == false, "\(nameKey) zh-Hans")
            #expect(hant[nameKey]?.isEmpty == false, "\(nameKey) zh-Hant")
        }
    }

    /// M10-B: the caption under the preview volume slider, verbatim in all
    /// three languages. It is the one thing that says the slider is **not**
    /// the alarm's volume — the user took it for one (12-24) — so its
    /// wording is pinned, not just its presence.
    @Test("the preview volume caption says it is the preview's, not the alarm's")
    func previewVolumeCaptionInThreeLanguages() throws {
        let en = try table("en", "Localizable")
        let hans = try table("zh-Hans", "Localizable")
        let hant = try table("zh-Hant", "Localizable")
        #expect(en["editor.previewVolumeNote"] == "Preview volume only. The alarm itself rings at the system volume.")
        #expect(hans["editor.previewVolumeNote"] == "仅用于试听。闹钟响起时的音量由系统决定。")
        #expect(hant["editor.previewVolumeNote"] == "只用於試聽。鬧鐘響鬧時的音量由系統決定。")
        // No format placeholder: the caption has no number in it.
        for value in [en["editor.previewVolumeNote"], hans["editor.previewVolumeNote"], hant["editor.previewVolumeNote"]] {
            #expect(value?.contains("%") == false)
        }
        // "Playing", on the row whose sound is playing — same wording in
        // both Chinese scripts (no HK variant of the word).
        #expect(en["editor.soundPlaying"] == "Playing")
        #expect(hans["editor.soundPlaying"] == "正在播放")
        #expect(hant["editor.soundPlaying"] == "正在播放")
        // The slider's own name, for VoiceOver.
        #expect(en["editor.previewVolume"] == "Preview volume")
        #expect(hans["editor.previewVolume"] == "试听音量")
        #expect(hant["editor.previewVolume"] == "試聽音量")
    }

    /// User ruling 4: the snooze button on the system ringing card, the
    /// Dynamic Island and the widget says 延遲 — two characters, symmetric
    /// with 停止. Everywhere else the full 延遲響鬧.
    @Test("the system snooze button says 延遲 and its stop button 停止, in zh-Hant")
    func systemSnoozeButtonIsShort() throws {
        let hant = try table("zh-Hant", "Localizable")
        #expect(hant["alarm.activity.snoozeButton"] == "延遲")
        #expect(hant["alarm.activity.stopButton"] == "停止")
        #expect(hant["alarm.activity.snoozeButton"]?.count == 2)
        #expect(hant["alarm.activity.snoozing"] == "延遲響鬧中")
        // The in-app ringing page keeps the full form (ruling 4: "其餘所有地方").
        #expect(hant["ring.snooze"] == "延遲響鬧 %lld 分鐘")
        // The same text AlarmKit is handed, through the resolver the app uses.
        let strings = AlarmSystemStrings.resolve(language: .zhHant)
        #expect(strings.language == .zhHant)
        #expect(strings.snoozeButton == "延遲")
        #expect(strings.stopTitle == "停止")
        #expect(strings.activityTitle == "鬧鐘")
        #expect(strings.snoozeTitle == "延遲響鬧中")
        #expect(strings.pausedTitle == "已暫停")
        #expect(strings.pauseTitle == "暫停")
        #expect(strings.resumeTitle == "繼續")
    }

    /// The five approved Simplified-Chinese fixes (brief §2).
    @Test("the five approved zh-Hans fixes are in the table")
    func simplifiedFixes() throws {
        let zh = try table("zh-Hans", "Localizable")
        #expect(zh["toast.saved"] == "闹钟已保存")
        #expect(zh["editor.save"] == "保存")
        #expect(zh["clock.searchPlaceholder"] == "例如：东京")
        #expect(zh["clock.added"] == "已添加城市")
        #expect(zh["clock.addedAlready"] == "已添加")
        // The English column was not touched by them.
        let en = try table("en", "Localizable")
        #expect(en["clock.searchPlaceholder"] == "For example: Tokyo")
        #expect(en["editor.save"] == "Save")
    }

    /// A string resolved in zh-Hant comes from the zh-Hant `.lproj`, never
    /// the zh-Hans one: the two columns differ on this key, so the wrong
    /// bundle is detectable.
    @Test("the zh-Hant lproj bundle is a different one from zh-Hans, and is the one .zhHant reads")
    func hantBundleIsDistinct() {
        let hantPath = Bundle.main.path(forResource: "zh-Hant", ofType: "lproj")
        let hansPath = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj")
        #expect(hantPath != nil, "no zh-Hant.lproj in the app bundle")
        #expect(hansPath != nil)
        #expect(hantPath != hansPath)
        #expect(MxAppLanguage.zhHant.string("tab.stopwatch", in: .main) == "秒錶")
        #expect(MxAppLanguage.zhHans.string("tab.stopwatch", in: .main) == "秒表")
        #expect(MxAppLanguage.en.string("tab.stopwatch", in: .main) == "Stopwatch")
    }
}
