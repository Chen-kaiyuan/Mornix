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
    /// Script resolution, most reliable first:
    ///   1. an explicit `Hant` / `Hans` subtag, in either spelling
    ///      (`zh-Hant`, `zh_Hant`, `zh-Hant-HK`, `zh-Hans-CN`, `zh-Hant_TW`)
    ///   2. otherwise the region's own script — `zh-HK`, `zh_TW`, `zh-MO`
    ///      are Traditional, `zh-CN`, `zh-SG` Simplified
    ///   3. a bare `zh` is Simplified (the project's ruling; historically
    ///      Apple has used it for either)
    ///
    /// Anything else (`yue`, `ja`, …) is `nil`, and the caller falls back.
    static func from(identifier: String?) -> MxAppLanguage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        // Subtags in canonical form: hyphens and underscores alike, case-folded.
        let tags = identifier.lowercased()
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .map(String.init)
        guard let language = tags.first else { return nil }
        if language == "zh" {
            let traditionalRegions: Set<String> = ["hk", "tw", "mo"]
            if tags.contains("hant") { return .zhHant }
            if tags.contains("hans") { return .zhHans }
            if tags.contains(where: { traditionalRegions.contains($0) }) { return .zhHant }
            return .zhHans
        }
        if language == "en" { return .en }
        return nil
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
