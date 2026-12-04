import Foundation

/// Colours for charts where each category needs its own colour. Categories keep their own colour
/// unless an earlier one in the list already uses the same or a very similar one (for example a
/// new "Fitness" category left on the first colour, which is also Restaurant's orange); then the
/// later one borrows the first spare colour from `spare`.
public enum ChartColors {
    public static let spare = [
        "D2551E", "2F8A4E", "1F6FB2", "6A4BC4", "B8336A", "0E7C86", "C27A0E", "4F5BD5",
        "C4314B", "8E3A8A", "3F4A56", "C9A227", "5C7CFA", "9C4A1A", "2B9348", "D6336C",
        "3B7DD8", "F08C00", "8D6E63", "A61E4D", "7A7274"
    ]

    /// Two colours closer than this (in RGB) look the same in a small ring.
    static let minDistance = 60.0

    /// `items` in a stable order (the category list's order), each with its colour as "RRGGBB".
    /// Returns a colour for every id.
    public static func distinct(_ items: [(id: String, hex: String)]) -> [String: String] {
        var used: [String] = []
        var out: [String: String] = [:]
        for item in items {
            var hex = normalized(item.hex)
            if used.contains(where: { distance($0, hex) < minDistance }),
               let free = spare.first(where: { c in used.allSatisfy { distance($0, c) >= minDistance } }) ?? farthest(from: used) {
                hex = free
            }
            used.append(hex)
            out[item.id] = hex
        }
        return out
    }

    static func normalized(_ hex: String) -> String {
        hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
    }

    static func rgb(_ hex: String) -> (Double, Double, Double) {
        let v = Int(normalized(hex), radix: 16) ?? 0
        return (Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF))
    }

    /// "Redmean" colour difference: cheap, and closer to what the eye sees than plain RGB distance.
    static func distance(_ a: String, _ b: String) -> Double {
        let x = rgb(a), y = rgb(b)
        let r = (x.0 + y.0) / 2, dr = x.0 - y.0, dg = x.1 - y.1, db = x.2 - y.2
        return ((2 + r / 256) * dr * dr + 4 * dg * dg + (2 + (255 - r) / 256) * db * db).squareRoot()
    }

    /// When every spare colour is close to one already used, the one furthest from all of them.
    static func farthest(from used: [String]) -> String? {
        spare.max { a, b in
            (used.map { distance($0, a) }.min() ?? 0) < (used.map { distance($0, b) }.min() ?? 0)
        }
    }

    /// The first colour from `choices` that no existing category uses closely, for a new category.
    public static func unused(_ choices: [String], taken: [String]) -> String? {
        choices.first { c in taken.allSatisfy { distance($0, c) >= minDistance } }
    }
}
