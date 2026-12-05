import Foundation

public enum MerchantNormalizer {
    /// Turns "BRAVO SUPERMARKET #12, Baku" and "Bravo" into comparable keys.
    public static func key(_ merchant: String) -> String {
        let folded = merchant
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .replacingOccurrences(of: "ə", with: "e")
            .replacingOccurrences(of: "ı", with: "i")
        var cleaned = ""
        for ch in folded {
            if ch.isLetter || ch == " " {
                cleaned.append(ch)
            } else if ch.isNumber {
                continue
            } else {
                cleaned.append(" ")
            }
        }
        let stop: Set<String> = ["llc", "mmc", "ltd", "inc", "ojsc", "asc", "qsc", "co", "the", "baku", "baki", "az", "aze", "azerbaijan", "www", "com", "store", "shop", "magaza", "market"]
        let words = cleaned.split(separator: " ").map(String.init).filter { !$0.isEmpty && !stop.contains($0) }
        // Keep at most the first three words: "bravo supermarket narimanov" → "bravo supermarket narimanov".
        return words.prefix(3).joined(separator: " ")
    }

    /// Some Shortcuts automations send the shop name twice in a row ("KafeKafe", "Kosk 98Kosk98"),
    /// when the Merchant field holds both Merchant and Transaction. Keeps one copy.
    /// Spaces don't count when comparing the halves; letter case does, so "Bonbon" stays as it is.
    public static func undoubled(_ merchant: String) -> String {
        let s = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let chars = Array(s)
        func compact<C: Sequence>(_ c: C) -> String where C.Element == Character {
            String(c.filter { !$0.isWhitespace })
        }
        guard compact(chars).count >= 6 else { return s }
        for i in 1..<chars.count {
            let left = compact(chars[..<i])
            guard left.count >= 3 else { continue }
            let right = compact(chars[i...])
            if right.count < left.count { break }
            if left == right {
                return String(chars[..<i]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return s
    }

    /// The first word, used for looser matching ("bravo").
    public static func firstWord(_ key: String) -> String {
        String(key.split(separator: " ").first ?? "")
    }
}

/// Guesses a category from the merchant name: first from what the person taught it,
/// then from a built-in list of shops and services in Azerbaijan and online (tools/merchants.py).
public struct MerchantCategorizer: Sendable {
    public enum Suggestion: Equatable, Sendable {
        /// A category the person picked before for this merchant (the app's own id string).
        case learned(String)
        /// A built-in category key such as "groceries".
        case system(String)
    }

    /// Normalized merchant key → category id.
    public var learnedRules: [String: String]

    public init(learnedRules: [String: String] = [:]) {
        self.learnedRules = learnedRules
    }

    // The built-in list (`builtIn`) is in MerchantList.generated.swift, made by tools/merchants.py.


    public func suggest(merchant: String) -> Suggestion? {
        let key = MerchantNormalizer.key(merchant)
        guard !key.isEmpty else { return nil }
        if let id = learnedRules[key] { return .learned(id) }
        // A learned rule for "bravo" also covers "bravo supermarket".
        let first = MerchantNormalizer.firstWord(key)
        if first.count >= 3 {
            let candidates = learnedRules.filter { MerchantNormalizer.firstWord($0.key) == first }
            if let best = candidates.sorted(by: { $0.key.count < $1.key.count }).first {
                return .learned(best.value)
            }
        }
        let padded = " " + key + " "
        for (keyword, category) in Self.builtIn {
            if keyword.count <= 4 {
                if padded.contains(" " + keyword + " ") { return .system(category) }
            } else if key.contains(keyword) {
                return .system(category)
            }
        }
        return nil
    }
}
