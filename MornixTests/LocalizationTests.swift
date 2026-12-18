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
}
