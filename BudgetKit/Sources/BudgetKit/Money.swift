import Foundation

/// Amounts are stored as whole minor units (qəpik, cents) to avoid rounding errors.
public enum Currency {
    /// Currencies offered in the app's pickers, most common first.
    public static let common = ["AZN", "USD", "EUR", "TRY", "RUB", "GBP", "GEL", "AED"]

    public static let main = "AZN"

    /// Number of digits after the decimal point.
    public static func fractionDigits(_ code: String) -> Int {
        switch code.uppercased() {
        case "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF": return 0
        default: return 2
        }
    }

    public static func scale(_ code: String) -> Int {
        var s = 1
        for _ in 0..<fractionDigits(code) { s *= 10 }
        return s
    }

    /// Recognises symbols and words that banks and Shortcuts put next to amounts.
    public static func code(forSymbolOrCode raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        let lower = s.lowercased()
        let symbols: [String: String] = [
            "₼": "AZN", "man": "AZN", "man.": "AZN", "manat": "AZN", "m": "AZN", "m.": "AZN", "azn": "AZN",
            "ман": "AZN", "ман.": "AZN", "манат": "AZN",
            "$": "USD", "us$": "USD", "usd": "USD",
            "€": "EUR", "eur": "EUR",
            "£": "GBP", "gbp": "GBP",
            "₽": "RUB", "руб": "RUB", "руб.": "RUB", "rub": "RUB", "р.": "RUB",
            "₺": "TRY", "tl": "TRY", "try": "TRY",
            "₾": "GEL", "gel": "GEL",
            "aed": "AED", "د.إ": "AED",
            "¥": "JPY", "jpy": "JPY"
        ]
        if let c = symbols[lower] { return c }
        // Any other three letters count only when they are a real ISO currency code.
        // Bank names such as "ABB" sit next to amounts in Wallet notifications and are not currencies.
        if s.count == 3, s.allSatisfy({ $0.isLetter && $0.isASCII }), isKnown(s) { return s.uppercased() }
        return nil
    }

    /// True for real ISO 4217 currency codes ("USD", "AZN"), false for words such as "ABB".
    public static func isKnown(_ code: String) -> Bool {
        let c = code.uppercased()
        return common.contains(c) || isoCodes.contains(c)
    }

    private static let isoCodes: Set<String> = Set(Locale.commonISOCurrencyCodes)
}

/// Separators used when showing numbers. English: 1,240.50. Azerbaijani and Russian: 1 240,50.
public struct NumberStyle: Equatable, Sendable {
    public var grouping: String
    public var decimal: String

    public init(grouping: String, decimal: String) {
        self.grouping = grouping
        self.decimal = decimal
    }

    public static let english = NumberStyle(grouping: ",", decimal: ".")
    /// Uses a narrow no-break space so a number never wraps onto two lines.
    public static let european = NumberStyle(grouping: "\u{202F}", decimal: ",")

    public static func forLanguage(_ code: String) -> NumberStyle {
        code == "en" ? .english : .european
    }
}

public enum MoneyFormat {
    /// "1,240.50" (no currency). `fraction` defaults to the currency's digits.
    public static func number(_ minor: Int, currency: String = Currency.main, style: NumberStyle = .english, fraction: Int? = nil) -> String {
        let digits = Currency.fractionDigits(currency)
        let scale = Currency.scale(currency)
        let negative = minor < 0
        let absMinor = minor.magnitude
        var whole = Int(absMinor / UInt(scale))
        var frac = Int(absMinor % UInt(scale))
        let wanted = fraction ?? digits
        if wanted < digits {
            // Round half up to the wanted number of digits (used for whole-AZN figures).
            var drop = 1
            for _ in 0..<(digits - wanted) { drop *= 10 }
            let rounded = (frac + drop / 2) / drop
            var limit = 1
            for _ in 0..<wanted { limit *= 10 }
            if rounded >= limit { whole += 1; frac = 0 } else { frac = rounded }
        }
        var groups: [String] = []
        var w = whole
        repeat {
            let part = w % 1000
            w /= 1000
            groups.insert(w > 0 ? String(format: "%03d", part) : String(part), at: 0)
        } while w > 0
        var out = groups.joined(separator: style.grouping)
        if wanted > 0 {
            let fracString = String(frac)
            let padded = String(repeating: "0", count: max(0, min(wanted, digits) - fracString.count)) + fracString
            out += style.decimal + padded
        }
        return negative ? "−" + out : out
    }

    /// "1,240.50 AZN". With `signed`, expenses get a real minus sign and income a plus.
    public static func amount(_ minor: Int, currency: String = Currency.main, style: NumberStyle = .english, signed: Bool = false, fraction: Int? = nil) -> String {
        let body = number(abs(minor), currency: currency, style: style, fraction: fraction)
        let sign: String
        if signed {
            sign = minor < 0 ? "−" : (minor > 0 ? "+" : "")
        } else {
            sign = minor < 0 ? "−" : ""
        }
        return "\(sign)\(body) \(currency)"
    }

    /// Converts a value typed in a text field to minor units using the same rules as `AmountParser`.
    public static func minor(fromDouble value: Double, currency: String = Currency.main) -> Int {
        Int((value * Double(Currency.scale(currency))).rounded())
    }

    public static func double(_ minor: Int, currency: String = Currency.main) -> Double {
        Double(minor) / Double(Currency.scale(currency))
    }

    /// Plain value for text fields and files: "1240.50" (always a dot, no grouping).
    public static func plain(_ minor: Int, currency: String = Currency.main) -> String {
        number(minor, currency: currency, style: NumberStyle(grouping: "", decimal: "."))
    }
}

/// Converts foreign amounts to AZN with rates the user can edit.
public struct ExchangeRates: Codable, Equatable, Sendable {
    /// How many AZN one unit of the currency costs.
    public var aznPerUnit: [String: Double]

    public init(aznPerUnit: [String: Double]) {
        self.aznPerUnit = aznPerUnit
    }

    /// Starting values only. The AZN is pegged to the US dollar at 1.70; the rest are rough
    /// and the person is asked to check the AZN the bank really took.
    public static let defaults = ExchangeRates(aznPerUnit: [
        "AZN": 1, "USD": 1.70, "EUR": 1.95, "GBP": 2.25, "TRY": 0.042,
        "RUB": 0.021, "GEL": 0.63, "AED": 0.463, "JPY": 0.011
    ])

    public func rate(_ currency: String) -> Double? {
        currency.uppercased() == "AZN" ? 1 : aznPerUnit[currency.uppercased()]
    }

    /// Returns the AZN amount in qəpik, or nil when the rate is unknown.
    public func toAZN(minor: Int, currency: String) -> Int? {
        guard let r = rate(currency) else { return nil }
        let value = Double(minor) / Double(Currency.scale(currency)) * r
        return Int((value * 100).rounded())
    }
}
