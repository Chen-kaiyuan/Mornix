import Foundation

/// The app's supported languages (AGENT-GUIDE §1): Simplified Chinese,
/// Traditional Chinese (Hong Kong wording, M8-C1) and English, with English
/// the default fallback.
///
/// The case order is the Settings page's menu order: Follow system, 简体中文,
/// 繁體中文, English (`allCases`).
enum MxAppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Follow the device language; falls back to English if it is neither.
    case system
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en

    var id: String { rawValue }

    /// Localisation key of the option's name on the Settings page.
    var titleKey: String {
        switch self {
        case .system: "settings.language.system"
        case .zhHans: "settings.language.zh"
        case .zhHant: "settings.language.zhHant"
        case .en: "settings.language.en"
        }
    }

    /// The language actually in effect for a setting, given the device's
    /// preferred languages (first entry of `AppleLanguages`).
    static func resolve(_ setting: MxAppLanguage, preferredLanguages: [String]) -> MxAppLanguage {
        if setting != .system { return setting }
        return from(identifier: preferredLanguages.first) ?? .en
    }

    /// Map an arbitrary language tag (`zh-Hans-CN`, `zh_TW`, `en-GB`, …) onto a
    /// supported language, or `nil` when neither matches.
    ///
    /// Chinese is told apart by *script*, because both variants share the
    /// `zh` language code (M8-C1). The two spellings of a tag in this code
    /// base are both accepted: `AppleLanguages` uses hyphens (`zh-Hant-HK`)
    /// while a `Locale` hands its identifier back with underscores
    /// (`zh_HK`, what `.zhHant.locale` is) — and this function is on the path
    /// of every Foundation-layer string (`MxLocalizedString`), so a hyphen-only
    /// match would quietly fall the whole layer back to English.
    ///
    /// Resolution, by lower-cased prefix after the normalisation above:
    ///   1. `zh-hant…` → Traditional
    ///   2. `zh-tw` / `zh-hk` / `zh-mo` (with or without a further subtag) →
    ///      Traditional, the script of those regions
    ///   3. any other `zh…` — the bare `zh`, `zh-hans`, `zh-cn`, `zh-sg` →
    ///      Simplified (the project's ruling for a script-less tag)
    ///   4. `en…` → English
    ///
    /// Anything else (`yue`, `ja`, …) is `nil`, and the caller falls back.
    static func from(identifier: String?) -> MxAppLanguage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        // `AppleLanguages` spells a tag with hyphens (`zh-Hant-HK`) while a
        // `Locale` hands its identifier back with underscores (`zh_HK`): one
        // spelling, lower-cased, and the prefixes below match either.
        let tag = identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if tag == "zh-hant" || tag.hasPrefix("zh-hant-") { return .zhHant }
        for region in ["tw", "hk", "mo"] where tag == "zh-\(region)" || tag.hasPrefix("zh-\(region)-") {
            return .zhHant
        }
        if tag.hasPrefix("zh") { return .zhHans }
        if tag.hasPrefix("en") { return .en }
        return nil
    }

    /// Whether this language is written in Chinese — either script. The one
    /// place the app asks "is this Chinese?", so the script split (and the
    /// hyphen / underscore compatibility) lives in `from(identifier:)` alone.
    var isChineseScript: Bool {
        self == .zhHans || self == .zhHant
    }

    /// `isChineseScript` for the language a `Locale` is in — `false` for
    /// every other language, as an unknown tag maps to no language of the app.
    static func usesChineseText(locale: Locale) -> Bool {
        from(identifier: locale.identifier)?.isChineseScript == true
    }

    /// The `Locale` the app renders in for this language: language only, so
    /// region-specific formats (12/24h) do not leak in through the back door —
    /// the hour cycle is a separate setting.
    var locale: Locale {
        switch self {
        case .system: Locale.current
        case .zhHans: Locale(identifier: "zh_CN")
        case .zhHant: Locale(identifier: "zh_HK")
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
