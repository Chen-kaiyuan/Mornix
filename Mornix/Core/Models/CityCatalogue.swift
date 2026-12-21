import Foundation

/// One city of the world clock's catalogue (M3, brief appendix).
struct City: Identifiable, Hashable, Sendable {
    /// IANA time zone identifier — the city's identity and its persisted form.
    let tz: String
    let nameZh: String
    let nameEn: String
    /// Traditional Chinese (Hong Kong wording, M8-C1): 雪梨 for Sydney,
    /// 三藩市 for San Francisco, 南韓 for South Korea — not a script
    /// conversion of the Simplified column.
    let nameZhHant: String
    let countryZh: String
    let countryEn: String
    let countryZhHant: String
    /// Lower-case search aliases, space separated (names, countries, variants).
    let aliases: String

    var id: String { tz }

    func name(in language: MxAppLanguage) -> String {
        switch language {
        case .zhHant: nameZhHant
        case .zhHans: nameZh
        case .system, .en: nameEn
        }
    }

    func country(in language: MxAppLanguage) -> String {
        switch language {
        case .zhHant: countryZhHant
        case .zhHans: countryZh
        case .system, .en: countryEn
        }
    }
}

/// The 40 cities the world clock can show (AGENT-GUIDE §5 M3 task 1; the
/// table is the brief's appendix). Order is the catalogue order, which is
/// also the order of the add-city sheet when nothing is typed.
enum CityCatalogue {
    static let all: [City] = [
        City(tz: "Asia/Shanghai", nameZh: "北京", nameEn: "Beijing", nameZhHant: "北京",
             countryZh: "中国", countryEn: "China", countryZhHant: "中國",
             aliases: "北京 上海 beijing shanghai china 中国"),
        City(tz: "Asia/Hong_Kong", nameZh: "香港", nameEn: "Hong Kong", nameZhHant: "香港",
             countryZh: "中国", countryEn: "China", countryZhHant: "中國",
             aliases: "香港 hong kong hk 中国"),
        City(tz: "Asia/Taipei", nameZh: "台北", nameEn: "Taipei", nameZhHant: "台北",
             countryZh: "中国", countryEn: "China", countryZhHant: "中國",
             aliases: "台北 taipei 台湾 中国"),
        City(tz: "Asia/Tokyo", nameZh: "东京", nameEn: "Tokyo", nameZhHant: "東京",
             countryZh: "日本", countryEn: "Japan", countryZhHant: "日本",
             aliases: "东京 tokyo japan 日本"),
        City(tz: "Asia/Seoul", nameZh: "首尔", nameEn: "Seoul", nameZhHant: "首爾",
             countryZh: "韩国", countryEn: "South Korea", countryZhHant: "南韓",
             aliases: "首尔 seoul korea 韩国"),
        City(tz: "Asia/Singapore", nameZh: "新加坡", nameEn: "Singapore", nameZhHant: "新加坡",
             countryZh: "新加坡", countryEn: "Singapore", countryZhHant: "新加坡",
             aliases: "新加坡 singapore 狮城"),
        City(tz: "Asia/Kuala_Lumpur", nameZh: "吉隆坡", nameEn: "Kuala Lumpur", nameZhHant: "吉隆坡",
             countryZh: "马来西亚", countryEn: "Malaysia", countryZhHant: "馬來西亞",
             aliases: "吉隆坡 kuala lumpur kl malaysia 马来西亚"),
        City(tz: "Asia/Bangkok", nameZh: "曼谷", nameEn: "Bangkok", nameZhHant: "曼谷",
             countryZh: "泰国", countryEn: "Thailand", countryZhHant: "泰國",
             aliases: "曼谷 bangkok thailand 泰国"),
        City(tz: "Asia/Jakarta", nameZh: "雅加达", nameEn: "Jakarta", nameZhHant: "雅加達",
             countryZh: "印度尼西亚", countryEn: "Indonesia", countryZhHant: "印尼",
             aliases: "雅加达 jakarta indonesia 印尼"),
        City(tz: "Asia/Manila", nameZh: "马尼拉", nameEn: "Manila", nameZhHant: "馬尼拉",
             countryZh: "菲律宾", countryEn: "Philippines", countryZhHant: "菲律賓",
             aliases: "马尼拉 manila philippines 菲律宾"),
        City(tz: "Asia/Kolkata", nameZh: "加尔各答", nameEn: "Kolkata", nameZhHant: "加爾各答",
             countryZh: "印度", countryEn: "India", countryZhHant: "印度",
             aliases: "加尔各答 kolkata calcutta india 印度"),
        City(tz: "Asia/Kathmandu", nameZh: "加德满都", nameEn: "Kathmandu", nameZhHant: "加德滿都",
             countryZh: "尼泊尔", countryEn: "Nepal", countryZhHant: "尼泊爾",
             aliases: "加德满都 kathmandu nepal 尼泊尔"),
        City(tz: "Asia/Dubai", nameZh: "迪拜", nameEn: "Dubai", nameZhHant: "杜拜",
             countryZh: "阿联酋", countryEn: "United Arab Emirates", countryZhHant: "阿聯酋",
             aliases: "迪拜 dubai uae 阿联酋"),
        City(tz: "Asia/Tel_Aviv", nameZh: "特拉维夫", nameEn: "Tel Aviv", nameZhHant: "特拉維夫",
             countryZh: "以色列", countryEn: "Israel", countryZhHant: "以色列",
             aliases: "特拉维夫 tel aviv israel 以色列"),
        City(tz: "Europe/Moscow", nameZh: "莫斯科", nameEn: "Moscow", nameZhHant: "莫斯科",
             countryZh: "俄罗斯", countryEn: "Russia", countryZhHant: "俄羅斯",
             aliases: "莫斯科 moscow russia 俄罗斯"),
        City(tz: "Europe/Istanbul", nameZh: "伊斯坦布尔", nameEn: "Istanbul", nameZhHant: "伊斯坦堡",
             countryZh: "土耳其", countryEn: "Türkiye", countryZhHant: "土耳其",
             aliases: "伊斯坦布尔 istanbul turkey turkiye 土耳其"),
        City(tz: "Africa/Cairo", nameZh: "开罗", nameEn: "Cairo", nameZhHant: "開羅",
             countryZh: "埃及", countryEn: "Egypt", countryZhHant: "埃及",
             aliases: "开罗 cairo egypt 埃及"),
        City(tz: "Africa/Johannesburg", nameZh: "约翰内斯堡", nameEn: "Johannesburg", nameZhHant: "約翰內斯堡",
             countryZh: "南非", countryEn: "South Africa", countryZhHant: "南非",
             aliases: "约翰内斯堡 johannesburg south africa 南非"),
        City(tz: "Europe/Athens", nameZh: "雅典", nameEn: "Athens", nameZhHant: "雅典",
             countryZh: "希腊", countryEn: "Greece", countryZhHant: "希臘",
             aliases: "雅典 athens greece 希腊"),
        City(tz: "Europe/Berlin", nameZh: "柏林", nameEn: "Berlin", nameZhHant: "柏林",
             countryZh: "德国", countryEn: "Germany", countryZhHant: "德國",
             aliases: "柏林 berlin germany 德国"),
        City(tz: "Europe/Paris", nameZh: "巴黎", nameEn: "Paris", nameZhHant: "巴黎",
             countryZh: "法国", countryEn: "France", countryZhHant: "法國",
             aliases: "巴黎 paris france 法国"),
        City(tz: "Europe/Amsterdam", nameZh: "阿姆斯特丹", nameEn: "Amsterdam", nameZhHant: "阿姆斯特丹",
             countryZh: "荷兰", countryEn: "Netherlands", countryZhHant: "荷蘭",
             aliases: "阿姆斯特丹 amsterdam netherlands holland 荷兰"),
        City(tz: "Europe/Zurich", nameZh: "苏黎世", nameEn: "Zurich", nameZhHant: "蘇黎世",
             countryZh: "瑞士", countryEn: "Switzerland", countryZhHant: "瑞士",
             aliases: "苏黎世 zurich switzerland 瑞士"),
        City(tz: "Europe/Madrid", nameZh: "马德里", nameEn: "Madrid", nameZhHant: "馬德里",
             countryZh: "西班牙", countryEn: "Spain", countryZhHant: "西班牙",
             aliases: "马德里 madrid spain 西班牙"),
        City(tz: "Europe/Rome", nameZh: "罗马", nameEn: "Rome", nameZhHant: "羅馬",
             countryZh: "意大利", countryEn: "Italy", countryZhHant: "意大利",
             aliases: "罗马 rome italy 意大利"),
        City(tz: "Europe/London", nameZh: "伦敦", nameEn: "London", nameZhHant: "倫敦",
             countryZh: "英国", countryEn: "United Kingdom", countryZhHant: "英國",
             aliases: "伦敦 uk britain england 英国"),
        City(tz: "Europe/Dublin", nameZh: "都柏林", nameEn: "Dublin", nameZhHant: "都柏林",
             countryZh: "爱尔兰", countryEn: "Ireland", countryZhHant: "愛爾蘭",
             aliases: "都柏林 dublin ireland 爱尔兰"),
        City(tz: "America/New_York", nameZh: "纽约", nameEn: "New York", nameZhHant: "紐約",
             countryZh: "美国", countryEn: "United States", countryZhHant: "美國",
             aliases: "纽约 new york nyc usa us 美国"),
        City(tz: "America/Toronto", nameZh: "多伦多", nameEn: "Toronto", nameZhHant: "多倫多",
             countryZh: "加拿大", countryEn: "Canada", countryZhHant: "加拿大",
             aliases: "多伦多 toronto canada 加拿大"),
        City(tz: "America/Chicago", nameZh: "芝加哥", nameEn: "Chicago", nameZhHant: "芝加哥",
             countryZh: "美国", countryEn: "United States", countryZhHant: "美國",
             aliases: "芝加哥 chicago usa 美国"),
        City(tz: "America/Denver", nameZh: "丹佛", nameEn: "Denver", nameZhHant: "丹佛",
             countryZh: "美国", countryEn: "United States", countryZhHant: "美國",
             aliases: "丹佛 denver usa 美国"),
        City(tz: "America/Los_Angeles", nameZh: "旧金山", nameEn: "San Francisco", nameZhHant: "三藩市",
             countryZh: "美国", countryEn: "United States", countryZhHant: "美國",
             aliases: "旧金山 san francisco sf la los angeles usa 美国"),
        City(tz: "America/Vancouver", nameZh: "温哥华", nameEn: "Vancouver", nameZhHant: "溫哥華",
             countryZh: "加拿大", countryEn: "Canada", countryZhHant: "加拿大",
             aliases: "温哥华 vancouver canada 加拿大"),
        City(tz: "America/Mexico_City", nameZh: "墨西哥城", nameEn: "Mexico City", nameZhHant: "墨西哥城",
             countryZh: "墨西哥", countryEn: "Mexico", countryZhHant: "墨西哥",
             aliases: "墨西哥城 mexico city mexico 墨西哥"),
        City(tz: "America/Sao_Paulo", nameZh: "圣保罗", nameEn: "São Paulo", nameZhHant: "聖保羅",
             countryZh: "巴西", countryEn: "Brazil", countryZhHant: "巴西",
             aliases: "圣保罗 sao paulo brazil 巴西"),
        City(tz: "America/Argentina/Buenos_Aires", nameZh: "布宜诺斯艾利斯", nameEn: "Buenos Aires", nameZhHant: "布宜諾斯艾利斯",
             countryZh: "阿根廷", countryEn: "Argentina", countryZhHant: "阿根廷",
             aliases: "布宜诺斯艾利斯 buenos aires argentina 阿根廷"),
        City(tz: "Australia/Sydney", nameZh: "悉尼", nameEn: "Sydney", nameZhHant: "雪梨",
             countryZh: "澳大利亚", countryEn: "Australia", countryZhHant: "澳洲",
             aliases: "悉尼 sydney australia 澳洲 澳大利亚"),
        City(tz: "Australia/Melbourne", nameZh: "墨尔本", nameEn: "Melbourne", nameZhHant: "墨爾本",
             countryZh: "澳大利亚", countryEn: "Australia", countryZhHant: "澳洲",
             aliases: "墨尔本 melbourne australia 澳大利亚"),
        City(tz: "Australia/Adelaide", nameZh: "阿德莱德", nameEn: "Adelaide", nameZhHant: "阿德萊德",
             countryZh: "澳大利亚", countryEn: "Australia", countryZhHant: "澳洲",
             aliases: "阿德莱德 adelaide australia 澳大利亚"),
        City(tz: "Pacific/Auckland", nameZh: "奥克兰", nameEn: "Auckland", nameZhHant: "奧克蘭",
             countryZh: "新西兰", countryEn: "New Zealand", countryZhHant: "紐西蘭",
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
