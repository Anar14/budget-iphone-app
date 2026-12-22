import Foundation

/// The question the app sends to Google Gemini when neither the person's shop rules nor the built-in
/// shop list know a shop, and the way its answer is read back. Only the shop name, the category names
/// and the person's own shop rules ("bravo → Groceries") are sent: no amounts, dates, cards or notes.
/// Kept here, with no Apple-only code, so it can be tested on any machine. web/ai.js does the same.
public enum AICategoryPrompt {
    /// One category the model may answer with.
    public struct Choice: Equatable, Sendable {
        public var id: String
        /// The name as the person sees it ("Groceries", "Ərzaq", "Продукты" or their own name).
        public var name: String
        /// The built-in key ("groceries"), nil for the person's own categories.
        public var systemKey: String?

        public init(id: String, name: String, systemKey: String? = nil) {
            self.id = id
            self.name = name
            self.systemKey = systemKey
        }
    }

    /// A shop the person already sorted, shown to the model as an example of their habits.
    public struct Example: Equatable, Sendable {
        public var shop: String
        public var category: String

        public init(shop: String, category: String) {
            self.shop = shop
            self.category = category
        }
    }

    /// The most examples sent with one question: enough to show the person's habits, short enough to stay fast.
    public static let maxExamples = 30

    public static let instructions = """
        You sort card payments into budget categories. You get the shop name exactly as the bank wrote it. \
        Names may be in Azerbaijani, Russian or English, written in Latin or Cyrillic letters, \
        and may include a branch, a city or a payment company. \
        Answer with one category from the list. \
        If the name does not tell you what kind of place it is, answer "Other" and set sure to false.
        """

    /// The question for one shop.
    public static func prompt(merchant: String, choices: [Choice], examples: [Example]) -> String {
        var lines: [String] = []
        lines.append("Categories:")
        for c in choices { lines.append("- " + label(c)) }
        let shown = examples.prefix(maxExamples)
        if !shown.isEmpty {
            lines.append("")
            lines.append("How this person sorted other shops:")
            for e in shown { lines.append("- \(e.shop) → \(e.category)") }
        }
        lines.append("")
        lines.append("Shop: \(merchant.trimmingCharacters(in: .whitespacesAndNewlines))")
        return lines.joined(separator: "\n")
    }

    /// The names the model may answer with. A name that two categories share is kept once (the first),
    /// so every answer points to one category.
    public static func unique(_ choices: [Choice]) -> [Choice] {
        var seen = Set<String>()
        return choices.filter { c in
            let key = fold(label(c))
            guard !key.isEmpty, !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
    }

    static func label(_ c: Choice) -> String {
        c.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The category the answer names, or nil when it names none, says Other, or the model wasn't sure.
    /// Exact names first, then the same name ignoring case and accents ("Erzaq" for "Ərzaq").
    public static func choice(forAnswer answer: String, sure: Bool, in choices: [Choice]) -> Choice? {
        guard sure else { return nil }
        let a = answer.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'.«»")))
        guard !a.isEmpty else { return nil }
        let found = choices.first { label($0) == a }
            ?? choices.first { fold(label($0)) == fold(a) }
            ?? choices.first { $0.systemKey != nil && fold($0.systemKey!) == fold(a) }
        guard let found, found.systemKey != "other", found.systemKey != "otherIncome" else { return nil }
        return found
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ə", with: "e")
            .replacingOccurrences(of: "ı", with: "i")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Gemini (generativelanguage.googleapis.com, generateContent)

    /// Small, fast and cheap; free on the Gemini API free tier.
    public static let defaultModel = "gemini-3.1-flash-lite"

    public static func geminiURL(model: String = defaultModel, key: String) -> URL? {
        var c = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")
        c?.queryItems = [URLQueryItem(name: "key", value: key)]
        return c?.url
    }

    /// The request body: the model may only answer {"category": one of `labels`, "sure": true/false}.
    public static func geminiBody(prompt: String, labels: [String]) -> [String: Any] {
        let category: [String: Any] = ["type": "STRING", "enum": labels]
        let sure: [String: Any] = ["type": "BOOLEAN", "description": "True only when the shop name clearly shows what kind of place it is"]
        let properties: [String: Any] = ["category": category, "sure": sure]
        let schema: [String: Any] = [
            "type": "OBJECT",
            "properties": properties,
            "required": ["category", "sure"],
            "propertyOrdering": ["category", "sure"],
        ]
        let config: [String: Any] = [
            "temperature": 0,
            "responseMimeType": "application/json",
            "responseSchema": schema,
        ]
        return [
            "systemInstruction": ["parts": [["text": instructions]]] as [String: Any],
            "contents": [["role": "user", "parts": [["text": prompt]]] as [String: Any]],
            "generationConfig": config,
        ]
    }

    /// Reads {"category": …, "sure": …} out of a generateContent answer (already parsed from JSON).
    public static func geminiAnswer(_ response: Any) -> (category: String, sure: Bool)? {
        guard let r = response as? [String: Any],
              let candidates = r["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return nil }
        var text = parts.compactMap { $0["text"] as? String }.joined()
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = text.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        }
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let category = obj["category"] as? String else { return nil }
        let sure = (obj["sure"] as? Bool) ?? ((obj["sure"] as? NSNumber)?.boolValue ?? false)
        return (category, sure)
    }
}
