import Foundation
import SwiftData

/// One shared database, used by the app screens and by the Apple Pay shortcut action.
@MainActor
final class AppDatabase {
    static let shared = AppDatabase(inMemory: DemoData.isOn)

    let container: ModelContainer

    static let schema = Schema([
        Wallet.self, Category.self, Entry.self, Subscription.self, MerchantRule.self, SavingsGoal.self
    ])

    init(inMemory: Bool = false) {
        let config = ModelConfiguration(schema: Self.schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: Self.schema, configurations: [config])
        } catch {
            fatalError("Could not open the database: \(error)")
        }
        Seed.insertCategoriesIfNeeded(container.mainContext)
        Seed.updateCategoryColors(container.mainContext)
        if DemoData.isOn && inMemory { DemoData.seed(container.mainContext, settings: .shared) }
    }

    var context: ModelContext { container.mainContext }
}

enum Seed {
    struct CategorySeed {
        let key: String
        let kind: CategoryKind
        let icon: String
        let color: String
    }

    /// The starting list from the plan. Names come from the language files ("cat.<key>").
    static let categories: [CategorySeed] = [
        .init(key: "restaurant", kind: .expense, icon: "fork.knife", color: "D2551E"),
        .init(key: "groceries", kind: .expense, icon: "cart.fill", color: "2F8A4E"),
        .init(key: "publicTransport", kind: .expense, icon: "bus.fill", color: "1F6FB2"),
        .init(key: "car", kind: .expense, icon: "car.fill", color: "3F4A56"),
        .init(key: "shopping", kind: .expense, icon: "bag.fill", color: "B8336A"),
        .init(key: "home", kind: .expense, icon: "house.fill", color: "9C4A1A"),
        .init(key: "bills", kind: .expense, icon: "bolt.fill", color: "C27A0E"),
        .init(key: "subscriptions", kind: .expense, icon: "arrow.triangle.2.circlepath", color: "6A4BC4"),
        .init(key: "health", kind: .expense, icon: "heart.fill", color: "C4314B"),
        .init(key: "entertainment", kind: .expense, icon: "play.fill", color: "0E7C86"),
        .init(key: "travel", kind: .expense, icon: "airplane", color: "4F5BD5"),
        .init(key: "education", kind: .expense, icon: "book.fill", color: "5C7CFA"),
        .init(key: "gifts", kind: .expense, icon: "gift.fill", color: "A61E4D"),
        .init(key: "bankFees", kind: .expense, icon: "percent", color: "8A6A3A"),
        .init(key: "other", kind: .expense, icon: "ellipsis", color: "7A7274"),
        .init(key: "salary", kind: .income, icon: "arrow.down.to.line", color: "2F8A4E"),
        .init(key: "giftsReceived", kind: .income, icon: "gift", color: "2F8A4E"),
        .init(key: "refunds", kind: .income, icon: "arrow.uturn.backward", color: "2F8A4E"),
        .init(key: "otherIncome", kind: .income, icon: "ellipsis", color: "2F8A4E")
    ]

    static let colorChoices = ["D2551E", "2F8A4E", "1F6FB2", "3F4A56", "B8336A", "9C4A1A", "C27A0E", "6A4BC4",
                               "C4314B", "0E7C86", "4F5BD5", "5C7CFA", "A61E4D", "8A6A3A", "7A7274"]

    /// The colours the built-in categories had before the burgundy redesign.
    static let previousColors: [String: String] = ["restaurant": "D9480F", "groceries": "2B8A3E", "publicTransport": "1864AB", "car": "495057", "shopping": "C2255C", "home": "9C4A1A", "bills": "B35C00", "subscriptions": "6741D9", "health": "C92A2A", "entertainment": "0B7285", "travel": "1971C2", "education": "4C6EF5", "gifts": "A61E4D", "bankFees": "5C636E", "other": "5C636E", "salary": "2B8A3E", "giftsReceived": "2B8A3E", "refunds": "2B8A3E", "otherIncome": "2B8A3E"]
    /// The symbols the built-in categories had before they matched the design page.
    static let previousIcons: [String: String] = ["groceries": "cart", "publicTransport": "bus", "car": "car", "shopping": "bag", "home": "house", "bills": "bolt", "health": "heart", "entertainment": "play", "travel": "globe", "education": "book", "gifts": "gift"]
    static let iconChoices = ["tag", "fork.knife", "cart.fill", "bus.fill", "car.fill", "bag.fill", "house.fill", "bolt.fill", "heart.fill", "play.fill", "globe",
                              "book.fill", "gift.fill", "percent", "pawprint", "figure.and.child.holdinghands", "tshirt", "wrench",
                              "airplane", "cup.and.saucer", "dumbbell", "graduationcap", "stethoscope", "creditcard"]

    @MainActor
    static func insertCategoriesIfNeeded(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard existing == 0 else { return }
        for (i, s) in categories.enumerated() {
            context.insert(Category(systemKey: s.key, kind: s.kind, icon: s.icon, colorHex: s.color, sortOrder: i))
        }
        try? context.save()
    }

    /// Moves built-in categories that still have their original colour to the new palette.
    /// A colour the person picked by hand is left alone.
    @MainActor
    static func updateCategoryColors(_ context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<Category>()) else { return }
        var changed = false
        for c in all {
            guard let key = c.systemKey, let old = previousColors[key],
                  c.colorHex.uppercased() == old,
                  let seed = categories.first(where: { $0.key == key }), seed.color != old else { continue }
            c.colorHex = seed.color
            changed = true
        }
        // The design page's symbols: filled ones, and a plane for travel. A symbol picked by hand stays.
        for c in all {
            guard let key = c.systemKey, let seed = categories.first(where: { $0.key == key }),
                  c.icon != seed.icon, previousIcons[key] == c.icon else { continue }
            c.icon = seed.icon
            changed = true
        }
        if changed { try? context.save() }
    }
}
