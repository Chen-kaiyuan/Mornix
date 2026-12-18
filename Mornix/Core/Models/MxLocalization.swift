import Foundation

/// The app's supported languages (brief §4.7): Simplified Chinese and English,
/// with English the default fallback (AGENT-GUIDE §1).
enum MxAppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Follow the device language; falls back to English if it is neither.
    case system
    case zhHans = "zh-Hans"
    case en

    var id: String { rawValue }

    /// Localisation key of the option's name on the Settings page.
    var titleKey: String {
        switch self {
        case .system: "settings.language.system"
        case .zhHans: "settings.language.zh"
        case .en: "settings.language.en"
        }
    }

    /// The language actually in effect for a setting, given the device's
    /// preferred languages (first entry of `AppleLanguages`).
    static func resolve(_ setting: MxAppLanguage, preferredLanguages: [String]) -> MxAppLanguage {
        if setting != .system { return setting }
        return from(identifier: preferredLanguages.first) ?? .en
    }

    /// Map an arbitrary language tag (`zh-Hans-CN`, `zh_CN`, `en-GB`, …) onto a
    /// supported language, or `nil` when neither matches.
    static func from(identifier: String?) -> MxAppLanguage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        if identifier.hasPrefix("zh") { return .zhHans }
        if identifier.hasPrefix("en") { return .en }
        return nil
    }

    /// The `Locale` the app renders in for this language: language only, so
    /// region-specific formats (12/24h) do not leak in through the back door —
    /// the hour cycle is a separate setting.
    var locale: Locale {
        switch self {
        case .system: Locale.current
        case .zhHans: Locale(identifier: "zh_CN")
        case .en: Locale(identifier: "en_US")
        }
    }

    /// The `.lproj` folder inside `bundle` for this language.
    func lprojBundle(in bundle: Bundle) -> Bundle {
        guard let path = bundle.path(forResource: rawValue, ofType: "lproj") else { return bundle }
        return Bundle(path: path) ?? bundle
    }

    /// A string from `bundle`'s table in this language.
    func string(_ key: String, in bundle: Bundle) -> String {
        lprojBundle(in: bundle).localizedString(forKey: key, value: nil, table: nil)
    }
}

/// A localised string for the Foundation-only logic layer (which cannot use
/// SwiftUI's `Text(key)`), in the given `locale`'s language.
///
/// Uses `Bundle.main`, i.e. the host app's string table. Unit tests exercise
/// the logic with explicit `Locale`s and get the same strings the UI shows.
func MxLocalizedString(_ key: String, locale: Locale) -> String {
    let language = MxAppLanguage.from(identifier: locale.identifier) ?? .en
    return language.string(key, in: .main)
}
