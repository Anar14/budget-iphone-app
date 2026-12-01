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

    /// "Today", "Yesterday" or "Monday, 14 December".
    static func dayTitle(_ d: Date, calendar: Calendar = .budget()) -> String {
        if calendar.isDateInToday(d) { return t("common.today") }
        if calendar.isDateInYesterday(d) { return t("common.yesterday") }
        return capitalized(date(d, "EEEEdMMMM"))
    }

    static func shortDay(_ d: Date) -> String { date(d, "dMMM") }

    static func monthName(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "LLLL"
        let m = f.string(from: d)
        return language == .ru ? m.lowercased() : capitalized(m)
    }
}
