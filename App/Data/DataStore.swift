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
        .init(key: "restaurant", kind: .expense, icon: "fork.knife", color: "D9480F"),
        .init(key: "groceries", kind: .expense, icon: "cart", color: "2B8A3E"),
        .init(key: "publicTransport", kind: .expense, icon: "bus", color: "1864AB"),
        .init(key: "car", kind: .expense, icon: "car", color: "495057"),
        .init(key: "shopping", kind: .expense, icon: "bag", color: "C2255C"),
        .init(key: "home", kind: .expense, icon: "house", color: "9C4A1A"),
        .init(key: "bills", kind: .expense, icon: "bolt", color: "B35C00"),
        .init(key: "subscriptions", kind: .expense, icon: "arrow.triangle.2.circlepath", color: "6741D9"),
        .init(key: "health", kind: .expense, icon: "heart", color: "C92A2A"),
        .init(key: "entertainment", kind: .expense, icon: "play", color: "0B7285"),
        .init(key: "travel", kind: .expense, icon: "globe", color: "1971C2"),
        .init(key: "education", kind: .expense, icon: "book", color: "4C6EF5"),
        .init(key: "gifts", kind: .expense, icon: "gift", color: "A61E4D"),
        .init(key: "bankFees", kind: .expense, icon: "percent", color: "5C636E"),
        .init(key: "other", kind: .expense, icon: "ellipsis", color: "5C636E"),
        .init(key: "salary", kind: .income, icon: "arrow.down.to.line", color: "2B8A3E"),
        .init(key: "giftsReceived", kind: .income, icon: "gift", color: "2B8A3E"),
        .init(key: "refunds", kind: .income, icon: "arrow.uturn.backward", color: "2B8A3E"),
        .init(key: "otherIncome", kind: .income, icon: "ellipsis", color: "2B8A3E")
    ]

    static let colorChoices = ["D9480F", "2B8A3E", "1864AB", "495057", "C2255C", "9C4A1A", "B35C00", "6741D9",
                               "C92A2A", "0B7285", "1971C2", "4C6EF5", "A61E4D", "5C636E"]
    static let iconChoices = ["tag", "fork.knife", "cart", "bus", "car", "bag", "house", "bolt", "heart", "play", "globe",
                              "book", "gift", "percent", "pawprint", "figure.and.child.holdinghands", "tshirt", "wrench",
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
}
