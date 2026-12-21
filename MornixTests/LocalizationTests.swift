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
    private static let languages = ["en", "zh-Hans"]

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

    @Test("en and zh-Hans both ship every Localizable key")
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

    @Test("InfoPlist carries NSAlarmKitUsageDescription and CFBundleDisplayName in both languages")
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
    }

    @Test("the main Info.plist has an NSAlarmKitUsageDescription default")
    func mainBundleDefault() throws {
        let value = try #require(Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String)
        #expect(!value.isEmpty)
    }

    @Test("the app declares en and zh-Hans as localisations")
    func declaredLocalisations() {
        let lprojs = Set(Bundle.main.localizations)
        #expect(lprojs.contains("en"), "localizations: \(lprojs.sorted())")
        #expect(lprojs.contains("zh-Hans"), "localizations: \(lprojs.sorted())")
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
}
