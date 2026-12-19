import Foundation

/// One city of the world clock's catalogue (M3, brief appendix).
struct City: Identifiable, Hashable, Sendable {
    /// IANA time zone identifier — the city's identity and its persisted form.
    let tz: String
    let nameZh: String
    let nameEn: String
    let countryZh: String
    let countryEn: String
    /// Lower-case search aliases, space separated (names, countries, variants).
    let aliases: String

    var id: String { tz }

    func name(in language: MxAppLanguage) -> String {
        language == .zhHans ? nameZh : nameEn
    }

    func country(in language: MxAppLanguage) -> String {
        language == .zhHans ? countryZh : countryEn
    }
}

/// The 40 cities the world clock can show (AGENT-GUIDE §5 M3 task 1; the
/// table is the brief's appendix). Order is the catalogue order, which is
/// also the order of the add-city sheet when nothing is typed.
enum CityCatalogue {
    static let all: [City] = [
        City(tz: "Asia/Shanghai", nameZh: "北京", nameEn: "Beijing", countryZh: "中国", countryEn: "China",
             aliases: "北京 上海 beijing shanghai china 中国"),
        City(tz: "Asia/Hong_Kong", nameZh: "香港", nameEn: "Hong Kong", countryZh: "中国", countryEn: "China",
             aliases: "香港 hong kong hk 中国"),
        City(tz: "Asia/Taipei", nameZh: "台北", nameEn: "Taipei", countryZh: "中国", countryEn: "China",
             aliases: "台北 taipei 台湾 中国"),
        City(tz: "Asia/Tokyo", nameZh: "东京", nameEn: "Tokyo", countryZh: "日本", countryEn: "Japan",
             aliases: "东京 tokyo japan 日本"),
        City(tz: "Asia/Seoul", nameZh: "首尔", nameEn: "Seoul", countryZh: "韩国", countryEn: "South Korea",
             aliases: "首尔 seoul korea 韩国"),
        City(tz: "Asia/Singapore", nameZh: "新加坡", nameEn: "Singapore", countryZh: "新加坡", countryEn: "Singapore",
             aliases: "新加坡 singapore 狮城"),
        City(tz: "Asia/Kuala_Lumpur", nameZh: "吉隆坡", nameEn: "Kuala Lumpur", countryZh: "马来西亚", countryEn: "Malaysia",
             aliases: "吉隆坡 kuala lumpur kl malaysia 马来西亚"),
        City(tz: "Asia/Bangkok", nameZh: "曼谷", nameEn: "Bangkok", countryZh: "泰国", countryEn: "Thailand",
             aliases: "曼谷 bangkok thailand 泰国"),
        City(tz: "Asia/Jakarta", nameZh: "雅加达", nameEn: "Jakarta", countryZh: "印度尼西亚", countryEn: "Indonesia",
             aliases: "雅加达 jakarta indonesia 印尼"),
        City(tz: "Asia/Manila", nameZh: "马尼拉", nameEn: "Manila", countryZh: "菲律宾", countryEn: "Philippines",
             aliases: "马尼拉 manila philippines 菲律宾"),
        City(tz: "Asia/Kolkata", nameZh: "加尔各答", nameEn: "Kolkata", countryZh: "印度", countryEn: "India",
             aliases: "加尔各答 kolkata calcutta india 印度"),
        City(tz: "Asia/Kathmandu", nameZh: "加德满都", nameEn: "Kathmandu", countryZh: "尼泊尔", countryEn: "Nepal",
             aliases: "加德满都 kathmandu nepal 尼泊尔"),
        City(tz: "Asia/Dubai", nameZh: "迪拜", nameEn: "Dubai", countryZh: "阿联酋", countryEn: "United Arab Emirates",
             aliases: "迪拜 dubai uae 阿联酋"),
        City(tz: "Asia/Tel_Aviv", nameZh: "特拉维夫", nameEn: "Tel Aviv", countryZh: "以色列", countryEn: "Israel",
             aliases: "特拉维夫 tel aviv israel 以色列"),
        City(tz: "Europe/Moscow", nameZh: "莫斯科", nameEn: "Moscow", countryZh: "俄罗斯", countryEn: "Russia",
             aliases: "莫斯科 moscow russia 俄罗斯"),
        City(tz: "Europe/Istanbul", nameZh: "伊斯坦布尔", nameEn: "Istanbul", countryZh: "土耳其", countryEn: "Türkiye",
             aliases: "伊斯坦布尔 istanbul turkey turkiye 土耳其"),
        City(tz: "Africa/Cairo", nameZh: "开罗", nameEn: "Cairo", countryZh: "埃及", countryEn: "Egypt",
             aliases: "开罗 cairo egypt 埃及"),
        City(tz: "Africa/Johannesburg", nameZh: "约翰内斯堡", nameEn: "Johannesburg", countryZh: "南非", countryEn: "South Africa",
             aliases: "约翰内斯堡 johannesburg south africa 南非"),
        City(tz: "Europe/Athens", nameZh: "雅典", nameEn: "Athens", countryZh: "希腊", countryEn: "Greece",
             aliases: "雅典 athens greece 希腊"),
        City(tz: "Europe/Berlin", nameZh: "柏林", nameEn: "Berlin", countryZh: "德国", countryEn: "Germany",
             aliases: "柏林 berlin germany 德国"),
        City(tz: "Europe/Paris", nameZh: "巴黎", nameEn: "Paris", countryZh: "法国", countryEn: "France",
             aliases: "巴黎 paris france 法国"),
        City(tz: "Europe/Amsterdam", nameZh: "阿姆斯特丹", nameEn: "Amsterdam", countryZh: "荷兰", countryEn: "Netherlands",
             aliases: "阿姆斯特丹 amsterdam netherlands holland 荷兰"),
        City(tz: "Europe/Zurich", nameZh: "苏黎世", nameEn: "Zurich", countryZh: "瑞士", countryEn: "Switzerland",
             aliases: "苏黎世 zurich switzerland 瑞士"),
        City(tz: "Europe/Madrid", nameZh: "马德里", nameEn: "Madrid", countryZh: "西班牙", countryEn: "Spain",
             aliases: "马德里 madrid spain 西班牙"),
        City(tz: "Europe/Rome", nameZh: "罗马", nameEn: "Rome", countryZh: "意大利", countryEn: "Italy",
             aliases: "罗马 rome italy 意大利"),
        City(tz: "Europe/London", nameZh: "伦敦", nameEn: "London", countryZh: "英国", countryEn: "United Kingdom",
             aliases: "伦敦 uk britain england 英国"),
        City(tz: "Europe/Dublin", nameZh: "都柏林", nameEn: "Dublin", countryZh: "爱尔兰", countryEn: "Ireland",
             aliases: "都柏林 dublin ireland 爱尔兰"),
        City(tz: "America/New_York", nameZh: "纽约", nameEn: "New York", countryZh: "美国", countryEn: "United States",
             aliases: "纽约 new york nyc usa us 美国"),
        City(tz: "America/Toronto", nameZh: "多伦多", nameEn: "Toronto", countryZh: "加拿大", countryEn: "Canada",
             aliases: "多伦多 toronto canada 加拿大"),
        City(tz: "America/Chicago", nameZh: "芝加哥", nameEn: "Chicago", countryZh: "美国", countryEn: "United States",
             aliases: "芝加哥 chicago usa 美国"),
        City(tz: "America/Denver", nameZh: "丹佛", nameEn: "Denver", countryZh: "美国", countryEn: "United States",
             aliases: "丹佛 denver usa 美国"),
        City(tz: "America/Los_Angeles", nameZh: "旧金山", nameEn: "San Francisco", countryZh: "美国", countryEn: "United States",
             aliases: "旧金山 san francisco sf la los angeles usa 美国"),
        City(tz: "America/Vancouver", nameZh: "温哥华", nameEn: "Vancouver", countryZh: "加拿大", countryEn: "Canada",
             aliases: "温哥华 vancouver canada 加拿大"),
        City(tz: "America/Mexico_City", nameZh: "墨西哥城", nameEn: "Mexico City", countryZh: "墨西哥", countryEn: "Mexico",
             aliases: "墨西哥城 mexico city mexico 墨西哥"),
        City(tz: "America/Sao_Paulo", nameZh: "圣保罗", nameEn: "São Paulo", countryZh: "巴西", countryEn: "Brazil",
             aliases: "圣保罗 sao paulo brazil 巴西"),
        City(tz: "America/Argentina/Buenos_Aires", nameZh: "布宜诺斯艾利斯", nameEn: "Buenos Aires", countryZh: "阿根廷", countryEn: "Argentina",
             aliases: "布宜诺斯艾利斯 buenos aires argentina 阿根廷"),
        City(tz: "Australia/Sydney", nameZh: "悉尼", nameEn: "Sydney", countryZh: "澳大利亚", countryEn: "Australia",
             aliases: "悉尼 sydney australia 澳洲 澳大利亚"),
        City(tz: "Australia/Melbourne", nameZh: "墨尔本", nameEn: "Melbourne", countryZh: "澳大利亚", countryEn: "Australia",
             aliases: "墨尔本 melbourne australia 澳大利亚"),
        City(tz: "Australia/Adelaide", nameZh: "阿德莱德", nameEn: "Adelaide", countryZh: "澳大利亚", countryEn: "Australia",
             aliases: "阿德莱德 adelaide australia 澳大利亚"),
        City(tz: "Pacific/Auckland", nameZh: "奥克兰", nameEn: "Auckland", countryZh: "新西兰", countryEn: "New Zealand",
             aliases: "奥克兰 auckland new zealand nz 新西兰"),
    ]

    /// The four cities a fresh install shows (AGENT-GUIDE §5 M3 task 1).
    static let defaults: [String] = [
        "Asia/Shanghai", "Europe/London", "America/New_York", "Australia/Sydney",
    ]

    static func city(for tz: String) -> City? {
        all.first { $0.tz == tz }
    }

    /// Every catalogue entry whose `tz` this system's time zone database does
    /// not know. Empty on a healthy system; the app logs it at launch and
    /// carries on without those cities (the brief: never crash).
    static func unsupportedTimeZones() -> [String] {
        all.filter { TimeZone(identifier: $0.tz) == nil }.map(\.tz)
    }
}
