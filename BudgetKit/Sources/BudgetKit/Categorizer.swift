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

    /// The first word, used for looser matching ("bravo").
    public static func firstWord(_ key: String) -> String {
        String(key.split(separator: " ").first ?? "")
    }
}

/// Guesses a category from the merchant name: first from what the person taught it,
/// then from a short built-in list of well-known places in Azerbaijan and online.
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

    public static let builtIn: [(keyword: String, category: String)] = [
        ("bravo", "groceries"), ("araz", "groceries"), ("bazarstore", "groceries"), ("bazar store", "groceries"),
        ("oba", "groceries"), ("neptun", "groceries"), ("rahat", "groceries"), ("al market", "groceries"),
        ("spar", "groceries"), ("grandmart", "groceries"), ("carrefour", "groceries"),
        ("wolt food", "restaurant"), ("wolt", "restaurant"), ("bolt food", "restaurant"), ("mcdonald", "restaurant"),
        ("kfc", "restaurant"), ("starbucks", "restaurant"), ("coffee", "restaurant"), ("cafe", "restaurant"),
        ("kafe", "restaurant"), ("restoran", "restaurant"), ("restaurant", "restaurant"), ("burger", "restaurant"),
        ("pizza", "restaurant"), ("papa john", "restaurant"), ("dominos", "restaurant"), ("mado", "restaurant"),
        ("bolt", "publicTransport"), ("uber", "publicTransport"), ("yango", "publicTransport"), ("taxi", "publicTransport"),
        ("metro", "publicTransport"), ("bakikart", "publicTransport"), ("bakucard", "publicTransport"),
        ("azpetrol", "car"), ("socar", "car"), ("lukoil", "car"), ("parking", "car"), ("avtoyuma", "car"),
        ("netflix", "subscriptions"), ("spotify", "subscriptions"), ("apple", "subscriptions"), ("icloud", "subscriptions"),
        ("claude", "subscriptions"), ("anthropic", "subscriptions"), ("openai", "subscriptions"), ("chatgpt", "subscriptions"),
        ("youtube", "subscriptions"), ("google", "subscriptions"),
        ("azercell", "bills"), ("bakcell", "bills"), ("nar mobile", "bills"), ("azerisiq", "bills"), ("azeriqaz", "bills"),
        ("azersu", "bills"), ("citynet", "bills"), ("aile", "bills"),
        ("aptek", "health"), ("pharm", "health"), ("zeytun", "health"), ("clinic", "health"), ("klinika", "health"),
        ("trendyol", "shopping"), ("aliexpress", "shopping"), ("amazon", "shopping"), ("temu", "shopping"),
        ("kontakt", "shopping"), ("irshad", "shopping"), ("baku electronics", "shopping"), ("lc waikiki", "shopping"),
        ("zara", "shopping"), ("park cinema", "entertainment"), ("cinemaplus", "entertainment"), ("steam", "entertainment"),
        ("azal", "travel"), ("booking", "travel"), ("airbnb", "travel"), ("hotel", "travel"),
        ("udemy", "education"), ("coursera", "education"), ("ali and nino", "education")
    ]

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
