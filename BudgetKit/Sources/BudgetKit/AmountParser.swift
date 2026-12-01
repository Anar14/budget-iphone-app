import Foundation

/// Reads amounts the way people and Apple Pay write them:
/// "12.50", "12,50", "₼12.50", "AZN 1 234,56", "$9.99", "-18.50", "1,234.56".
public enum AmountParser {
    public struct Result: Equatable, Sendable {
        /// Absolute amount in minor units of `currency` (or of AZN when no currency was found).
        public var minor: Int
        /// Currency found in the text, if any.
        public var currency: String?
        /// True when the text had a minus sign.
        public var isNegative: Bool
    }

    public static func parse(_ raw: String, defaultCurrency: String = Currency.main) -> Result? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        // Split into the number part and anything else (currency symbol or code).
        var numberChars = ""
        var other = ""
        var negative = false
        var seenDigit = false
        for ch in text {
            if ch.isASCII && ch.isNumber {
                numberChars.append(ch)
                seenDigit = true
            } else if ch == "." || ch == "," || ch == "'" {
                if seenDigit { numberChars.append(ch) }
            } else if ch == " " || ch == "\u{00A0}" || ch == "\u{202F}" || ch == "\u{2009}" {
                // Spaces inside a number are thousands separators: "1 234,56".
                if seenDigit { numberChars.append(" ") }
                other.append(" ")
            } else if ch == "-" || ch == "−" || ch == "–" {
                if !seenDigit { negative = true }
            } else {
                other.append(ch)
            }
        }
        numberChars = numberChars.trimmingCharacters(in: CharacterSet(charactersIn: " .,'"))
        guard !numberChars.isEmpty else { return nil }

        // Spaces between digit groups are separators only when followed by three digits.
        let pieces = numberChars.split(separator: " ", omittingEmptySubsequences: true)
        if pieces.count > 1 {
            var merged = String(pieces[0])
            for p in pieces.dropFirst() {
                let digitsOnlyPrefix = p.prefix(while: { $0.isNumber })
                if digitsOnlyPrefix.count == 3 {
                    merged += p
                } else {
                    break // "12 50" style is unusual; keep the first group only.
                }
            }
            numberChars = merged
        }

        guard let value = decimalValue(numberChars) else { return nil }
        let currencyCode = other
            .split(separator: " ")
            .compactMap { Currency.code(forSymbolOrCode: String($0)) }
            .first
            ?? Currency.code(forSymbolOrCode: other.replacingOccurrences(of: " ", with: ""))
        let cur = currencyCode ?? defaultCurrency
        let scale = Currency.scale(cur)
        let minor = Int((value * Double(scale)).rounded())
        return Result(minor: minor, currency: currencyCode, isNegative: negative)
    }

    /// Works out which of "," and "." is the decimal separator.
    static func decimalValue(_ s: String) -> Double? {
        let cleaned = s.replacingOccurrences(of: "'", with: "")
        let lastDot = cleaned.lastIndex(of: ".")
        let lastComma = cleaned.lastIndex(of: ",")
        var normalized: String
        switch (lastDot, lastComma) {
        case (nil, nil):
            normalized = cleaned
        case let (dot?, comma?):
            // Both appear: the later one is the decimal separator.
            if dot > comma {
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            } else {
                normalized = cleaned.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            }
        case let (dot?, nil):
            normalized = resolveSingle(cleaned, separator: ".", at: dot)
        case let (nil, comma?):
            normalized = resolveSingle(cleaned, separator: ",", at: comma)
        }
        return Double(normalized)
    }

    /// With only one kind of separator: "12,50" is decimal, "1,234" and "1.234.567" are grouping.
    private static func resolveSingle(_ s: String, separator: Character, at last: String.Index) -> String {
        let occurrences = s.filter { $0 == separator }.count
        let after = s[s.index(after: last)...]
        let before = s[..<last]
        let sepString = String(separator)
        if occurrences > 1 {
            return s.replacingOccurrences(of: sepString, with: "")
        }
        if after.count == 3 && !(before == "0" || before.isEmpty) {
            return s.replacingOccurrences(of: sepString, with: "")
        }
        return s.replacingOccurrences(of: sepString, with: ".")
    }
}
