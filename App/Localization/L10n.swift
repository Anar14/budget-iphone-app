import Foundation
import BudgetKit

enum AppLanguage: String, CaseIterable, Identifiable {
    case az, en, ru
    var id: String { rawValue }

    /// Each language's name written in that language, as on the mock-up.
    var nativeName: String {
        switch self {
        case .az: return "Azərbaycan"
        case .en: return "English"
        case .ru: return "Русский"
        }
    }

    var locale: Locale {
        switch self {
        case .az: return Locale(identifier: "az_Latn_AZ")
        case .en: return Locale(identifier: "en_GB")
        case .ru: return Locale(identifier: "ru_RU")
        }
    }

    static var fromDevice: AppLanguage {
        let preferred = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        return AppLanguage(rawValue: String(preferred)) ?? .en
    }
}

/// The app's own language switch. The person can pick a language inside the app
/// (Settings → Language), so texts are looked up in that language's bundle.
enum L {
    private(set) static var language: AppLanguage = .en
    private static var bundle: Bundle = .main
    private static let english: Bundle = {
        if let p = Bundle.main.path(forResource: "en", ofType: "lproj"), let b = Bundle(path: p) { return b }
        return .main
    }()

    static func setLanguage(_ lang: AppLanguage) {
        language = lang
        if let p = Bundle.main.path(forResource: lang.rawValue, ofType: "lproj"), let b = Bundle(path: p) {
            bundle = b
        } else {
            bundle = english
        }
    }

    static var locale: Locale { language.locale }
    static var numberStyle: NumberStyle { NumberStyle.forLanguage(language.rawValue) }

    /// Looks up a text. Extra values replace %@ in order.
    static func t(_ key: String, _ args: CVarArg...) -> String {
        let fallback = english.localizedString(forKey: key, value: key, table: nil)
        let format = bundle.localizedString(forKey: key, value: fallback, table: nil)
        if args.isEmpty { return format }
        return String(format: format, locale: locale, arguments: args)
    }

    // MARK: Money and dates in the current language

    static func money(_ minor: Int, currency: String = "AZN", signed: Bool = false, fraction: Int? = nil) -> String {
        MoneyFormat.amount(minor, currency: currency, style: numberStyle, signed: signed, fraction: fraction)
    }

    static func number(_ minor: Int, currency: String = "AZN", fraction: Int? = nil) -> String {
        MoneyFormat.number(minor, currency: currency, style: numberStyle, fraction: fraction)
    }

    /// Amount for VoiceOver: "minus 12.50 manat" style, using words instead of symbols.
    static func spokenMoney(_ minor: Int, currency: String = "AZN", signed: Bool = false) -> String {
        let body = MoneyFormat.number(abs(minor), currency: currency, style: numberStyle)
        let sign = signed ? (minor < 0 ? L.t("a11y.minus") + " " : (minor > 0 ? L.t("a11y.plus") + " " : "")) : ""
        return sign + body + " " + currency
    }

    /// Used for the time of day ("14:05"); names of months and days come from `DateNames` below.
    static func date(_ d: Date, _ template: String) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }

    static func capitalized(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.uppercased() + s.dropFirst()
    }

    private static var names: DateNames { DateNames.for(language) }
    private static func parts(_ d: Date) -> (day: Int, month: Int, weekday: Int, year: Int) {
        let c = Calendar.budget().dateComponents([.day, .month, .weekday, .year], from: d)
        return (c.day ?? 1, (c.month ?? 1) - 1, (c.weekday ?? 1) - 1, c.year ?? 2000)
    }

    /// Weekday first in every language: "Thursday, 19 November" · "cümə axşamı, 19 noyabr" · "четверг, 19 ноября".
    static func fullDate(_ d: Date, withYear: Bool = false) -> String {
        let p = parts(d), n = names
        let year = withYear ? " \(p.year)" : ""
        return "\(n.weekdays[p.weekday]), \(p.day) \(n.monthsInDate[p.month])\(year)"
    }

    /// "Today", "Yesterday" or the full date, e.g. "Cümə axşamı, 19 noyabr".
    static func dayTitle(_ d: Date, calendar: Calendar = .budget()) -> String {
        if calendar.isDateInToday(d) { return t("common.today") }
        if calendar.isDateInYesterday(d) { return t("common.yesterday") }
        let otherYear = calendar.component(.year, from: d) != calendar.component(.year, from: Date())
        return capitalized(fullDate(d, withYear: otherYear))
    }

    /// "19 Nov" · "19 noy" · "19 нояб."
    static func shortDay(_ d: Date) -> String {
        let p = parts(d)
        return "\(p.day) \(names.shortMonths[p.month])"
    }

    /// "17–23 Nov" within one month, "28 Oct – 3 Nov" across two.
    static func dayRange(_ a: Date, _ b: Date) -> String {
        let p = parts(a), q = parts(b)
        if p.month == q.month && p.year == q.year { return "\(p.day)–\(q.day) \(names.shortMonths[q.month])" }
        return "\(shortDay(a)) – \(shortDay(b))"
    }

    /// "November 2026" · "Noyabr 2026" · "Ноябрь 2026"
    static func monthYear(_ d: Date) -> String {
        let p = parts(d)
        return capitalized(names.months[p.month]) + " \(p.year)"
    }

    /// The weekday on its own: "Saturday" · "Şənbə" · "Суббота"
    static func weekdayName(_ d: Date) -> String {
        capitalized(names.weekdays[parts(d).weekday])
    }

    /// "Nov" · "Noy" · "Нояб" for chart labels.
    static func shortMonth(_ d: Date) -> String {
        var s = names.shortMonths[parts(d).month]
        if s.hasSuffix(".") { s.removeLast() }
        return capitalized(s)
    }

    /// Short weekday for chart labels: "Thu" · "C.a" · "Чт"
    static func shortWeekday(_ d: Date) -> String {
        var s = names.shortWeekdays[parts(d).weekday]
        if s.hasSuffix(".") { s.removeLast() }
        return capitalized(s)
    }

    static func monthName(_ d: Date) -> String {
        let m = names.months[parts(d).month]
        return language == .ru ? m : capitalized(m)
    }
}

/// Month and weekday names, written out so dates always follow the app's language
/// (the phone's own date data may not match the language picked in the app).
struct DateNames {
    let months: [String]        // standalone: "noyabr", "ноябрь"
    let monthsInDate: [String]  // inside a date: "19 ноября"
    let shortMonths: [String]
    let weekdays: [String]      // Sunday first
    let shortWeekdays: [String]

    static func `for`(_ lang: AppLanguage) -> DateNames {
        switch lang {
        case .en: return en
        case .az: return az
        case .ru: return ru
        }
    }

    static let en: DateNames = {
        let m = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return DateNames(months: m, monthsInDate: m,
                         shortMonths: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
                         weekdays: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"],
                         shortWeekdays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"])
    }()

    static let az: DateNames = {
        let m = ["yanvar", "fevral", "mart", "aprel", "may", "iyun", "iyul", "avqust", "sentyabr", "oktyabr", "noyabr", "dekabr"]
        return DateNames(months: m, monthsInDate: m,
                         shortMonths: ["yan", "fev", "mar", "apr", "may", "iyn", "iyl", "avq", "sen", "okt", "noy", "dek"],
                         weekdays: ["bazar", "bazar ertəsi", "çərşənbə axşamı", "çərşənbə", "cümə axşamı", "cümə", "şənbə"],
                         shortWeekdays: ["B.", "B.e.", "Ç.a.", "Ç.", "C.a.", "C.", "Ş."])
    }()

    static let ru = DateNames(
        months: ["январь", "февраль", "март", "апрель", "май", "июнь", "июль", "август", "сентябрь", "октябрь", "ноябрь", "декабрь"],
        monthsInDate: ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"],
        shortMonths: ["янв.", "февр.", "мар.", "апр.", "мая", "июн.", "июл.", "авг.", "сент.", "окт.", "нояб.", "дек."],
        weekdays: ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"],
        shortWeekdays: ["вс", "пн", "вт", "ср", "чт", "пт", "сб"])

}
