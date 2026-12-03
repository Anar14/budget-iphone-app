import Foundation

/// Shows a category name the person typed in the app's current language, when it is a common name
/// we know in all three languages (see tools/category_names.py). Anything else stays exactly as typed.
enum CategoryNames {
    private static let stopWords: Set<String> = ["and", "ve", "и", "the", "for", "of"]

    /// Same rules as norm() in tools/category_names.py and catNorm() on the website.
    static func normalize(_ text: String) -> String {
        let folded = text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { $0.properties.generalCategory != .nonspacingMark }
        var s = String(String.UnicodeScalarView(folded))
        s = s.replacingOccurrences(of: "ı", with: "i").replacingOccurrences(of: "ə", with: "e")
        let words = s.split { !($0.isLetter || $0.isNumber) }.map(String.init).filter { !stopWords.contains($0) }
        return words.joined(separator: " ")
    }

    /// The dictionary key for a typed name, if it is one we know.
    static func key(for typed: String) -> String? {
        CategoryNameTable.lookup[normalize(typed)]?.key
    }

    /// The name to show in `language`. A name already written in that language is kept as typed,
    /// so "Gym" stays "Gym" in English even though the dictionary's word is "Fitness".
    static func localized(_ typed: String, in language: AppLanguage = L.language) -> String {
        guard let hit = CategoryNameTable.lookup[normalize(typed)],
              let names = CategoryNameTable.display[hit.key] else { return typed }
        if hit.langs.split(separator: ",").contains(Substring(language.rawValue)) { return typed }
        switch language {
        case .en: return names.en
        case .az: return names.az
        case .ru: return names.ru
        }
    }
}
