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
        /// The person said "always ask me" for this shop (one that sells everything, like Bravo).
        case ask
    }

    /// The learned-rule value for "always ask me" instead of a category id.
    public static let askMarker = "?"

    /// Normalized merchant key → category id.
    public var learnedRules: [String: String]

    public init(learnedRules: [String: String] = [:]) {
        self.learnedRules = learnedRules
    }

    // The built-in list (`builtIn`) is in MerchantList.generated.swift, made by tools/merchants.py.


    public func suggest(merchant: String) -> Suggestion? {
        let key = MerchantNormalizer.key(merchant)
        guard !key.isEmpty else { return nil }
        if let id = learnedRule(for: key) { return id == Self.askMarker ? .ask : .learned(id) }
        let words = key.split(separator: " ").map(String.init)
        for (keyword, category) in Self.builtIn where Self.matches(keyword: keyword, in: words) {
            return .system(category)
        }
        return nil
    }

    /// The learned rule for a simplified shop name: the same name, or a rule that is the start of it in whole
    /// words ("bravo" covers "bravo supermarket"), or a rule that starts with it ("bravo supermarket" covers "bravo").
    /// "park bulvar" does not cover "park cinema": sharing only the first word is not enough.
    public func learnedRule(for key: String) -> String? {
        if let id = learnedRules[key] { return id }
        let words = key.split(separator: " ")
        var best: (words: Int, id: String)?
        var longer: (length: Int, id: String)?
        for (ruleKey, id) in learnedRules {
            let rule = ruleKey.split(separator: " ")
            guard !rule.isEmpty else { continue }
            if rule.count < words.count, Array(words.prefix(rule.count)) == rule {
                if best == nil || rule.count > best!.words { best = (rule.count, id) }
            } else if rule.count > words.count, Array(rule.prefix(words.count)) == words {
                if longer == nil || ruleKey.count < longer!.length { longer = (ruleKey.count, id) }
            }
        }
        return best?.id ?? longer?.id
    }

    /// Common Azerbaijani and Russian word endings that may follow a shop word: "aptek" → "aptekler".
    static let endings: Set<String> = ["i", "u", "a", "e", "y", "si", "su", "in", "un", "ya", "ye", "da", "de", "dan", "den",
                                       "lar", "ler", "lari", "leri", "liq", "lik", "luq", "luk", "ligi", "ci", "cu", "chi", "xana"]

    /// Whole words only, so "metro" doesn't match "metropol". The last word may carry a common ending
    /// (4+ letters) or anything at all after a long word (7+ letters: "azpetrol" in "azpetrolstation").
    static func matches(keyword: String, in words: [String]) -> Bool {
        let kw = keyword.split(separator: " ").map(String.init)
        guard let last = kw.last, kw.count <= words.count else { return false }
        for i in 0...(words.count - kw.count) {
            if kw.count > 1, Array(words[i..<(i + kw.count - 1)]) != Array(kw.dropLast()) { continue }
            let word = words[i + kw.count - 1]
            if word == last { return true }
            if last.count >= 4, word.hasPrefix(last) {
                if last.count >= 7 || endings.contains(String(word.dropFirst(last.count))) { return true }
            }
        }
        return false
    }
}
