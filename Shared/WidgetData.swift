import Foundation

/// What the Home Screen widget shows. The app writes it after each change, with every text already
/// in the app's language, so the widget needs no database and no translations of its own.
struct WidgetData: Codable, Equatable {
    /// The day these numbers are for (start of day).
    var day: Date
    var spentTodayMinor: Int
    /// Nil when no monthly budget is set.
    var safeTodayMinor: Int?
    var isOverBudget: Bool
    /// Spent this month ÷ budget, and how far through the month we are, both 0...1+.
    var spentRatio: Double
    var paceRatio: Double

    var todayLabel: String
    var spentTodayLabel: String
    var safeLabel: String
    var spentTodayText: String
    var safeText: String
    var paceText: String
    var staleText: String
    var addLabel: String
}

enum WidgetStore {
    /// The App Group in the project. Signing tools can rename it: AltStore registers it under your
    /// free Apple ID as "group.az.anar.budget.<TEAM ID>" and lists the real names in Info.plist
    /// under ALTAppGroups. The app and the widget must use the same real name, or the widget sees nothing.
    static let projectAppGroup = "group.az.anar.budget"
    private static let key = "widgetData"

    /// The group this install can really open, found once.
    static let appGroup: String = {
        var candidates: [String] = []
        if let alt = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            candidates += alt.filter { $0.hasPrefix(projectAppGroup) } + alt
        }
        candidates.append(projectAppGroup)
        let fm = FileManager.default
        return candidates.first { fm.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil } ?? projectAppGroup
    }()

    private static let defaults: UserDefaults? = UserDefaults(suiteName: appGroup)

    static func save(_ data: WidgetData) {
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        defaults?.set(encoded, forKey: key)
    }

    static func load() -> WidgetData? {
        guard let raw = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: raw)
    }
}
