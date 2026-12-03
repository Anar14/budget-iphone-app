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
        Seed.addNewBuiltIns(container.mainContext)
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
        .init(key: "groceries", kind: .expense, icon: "ph-shopping-cart", color: "2F8A4E"),
        .init(key: "restaurant", kind: .expense, icon: "ph-fork-knife", color: "D2551E"),
        .init(key: "bakery", kind: .expense, icon: "ph-cookie", color: "B5651D"),
        .init(key: "publicTransport", kind: .expense, icon: "ph-bus", color: "1F6FB2"),
        .init(key: "taxi", kind: .expense, icon: "ph-taxi", color: "C9A227"),
        .init(key: "car", kind: .expense, icon: "ph-car", color: "3F4A56"),
        .init(key: "home", kind: .expense, icon: "ph-house", color: "9C4A1A"),
        .init(key: "bills", kind: .expense, icon: "ph-lightning", color: "C27A0E"),
        .init(key: "mobileInternet", kind: .expense, icon: "ph-wifi-high", color: "3B7DD8"),
        .init(key: "subscriptions", kind: .expense, icon: "ph-repeat", color: "6A4BC4"),
        .init(key: "shopping", kind: .expense, icon: "ph-shopping-bag", color: "B8336A"),
        .init(key: "clothing", kind: .expense, icon: "ph-t-shirt", color: "8E3A8A"),
        .init(key: "beauty", kind: .expense, icon: "ph-sparkle", color: "D6336C"),
        .init(key: "health", kind: .expense, icon: "ph-heart", color: "C4314B"),
        .init(key: "sport", kind: .expense, icon: "ph-barbell", color: "2B9348"),
        .init(key: "entertainment", kind: .expense, icon: "ph-film-slate", color: "0E7C86"),
        .init(key: "travel", kind: .expense, icon: "ph-airplane", color: "4F5BD5"),
        .init(key: "education", kind: .expense, icon: "ph-book-open", color: "5C7CFA"),
        .init(key: "kids", kind: .expense, icon: "ph-baby", color: "F08C00"),
        .init(key: "pets", kind: .expense, icon: "ph-paw-print", color: "8D6E63"),
        .init(key: "gifts", kind: .expense, icon: "ph-gift", color: "A61E4D"),
        .init(key: "bankFees", kind: .expense, icon: "ph-percent", color: "8A6A3A"),
        .init(key: "other", kind: .expense, icon: "ph-dots-three", color: "7A7274"),
        .init(key: "salary", kind: .income, icon: "ph-arrow-down", color: "2F8A4E"),
        .init(key: "freelance", kind: .income, icon: "ph-laptop", color: "2F8A4E"),
        .init(key: "cashbackInterest", kind: .income, icon: "ph-coins", color: "2F8A4E"),
        .init(key: "giftsReceived", kind: .income, icon: "ph-gift", color: "2F8A4E"),
        .init(key: "refunds", kind: .income, icon: "ph-arrows-left-right", color: "2F8A4E"),
        .init(key: "otherIncome", kind: .income, icon: "ph-dots-three", color: "2F8A4E")
    ]

    /// Built-in categories added in an update, and the common names (tools/category_names.py keys)
    /// of a category the person may already have made for the same thing. If they have one, the
    /// built-in is not added, and payments meant for it go to theirs instead.
    static let addedLater: [String: Set<String>] = [
        "taxi": ["taxi"],
        "bakery": ["bakery"],
        "mobileInternet": ["mobileInternet", "mobile", "internet"],
        "clothing": ["clothing"],
        "beauty": ["beauty", "salon", "hair", "nails", "cosmetics", "personalCare"],
        "sport": ["sport", "fitness"],
        "kids": ["kids", "babyGoods", "toys"],
        "pets": ["pets", "vet"],
        "freelance": ["freelance"],
        "cashbackInterest": ["cashbackInterest", "cashback", "interest"]
    ]

    static let colorChoices = ["D2551E", "2F8A4E", "1F6FB2", "3F4A56", "B8336A", "9C4A1A", "C27A0E", "6A4BC4",
                               "C4314B", "0E7C86", "4F5BD5", "5C7CFA", "A61E4D", "8A6A3A", "7A7274"]

    /// The colours the built-in categories had before the burgundy redesign.
    static let previousColors: [String: String] = ["restaurant": "D9480F", "groceries": "2B8A3E", "publicTransport": "1864AB", "car": "495057", "shopping": "C2255C", "home": "9C4A1A", "bills": "B35C00", "subscriptions": "6741D9", "health": "C92A2A", "entertainment": "0B7285", "travel": "1971C2", "education": "4C6EF5", "gifts": "A61E4D", "bankFees": "5C636E", "other": "5C636E", "salary": "2B8A3E", "giftsReceived": "2B8A3E", "refunds": "2B8A3E", "otherIncome": "2B8A3E"]

    @MainActor
    static func insertCategoriesIfNeeded(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard existing == 0 else { return }
        for (i, s) in categories.enumerated() {
            context.insert(Category(systemKey: s.key, kind: s.kind, icon: s.icon, colorHex: s.color, sortOrder: i))
        }
        try? context.save()
    }

    /// A category the person made themselves that stands for the built-in `key` ("Fitness" for Sport).
    @MainActor
    static func customStandIn(for key: String, among all: [Category]) -> Category? {
        guard let names = addedLater[key], let seed = categories.first(where: { $0.key == key }) else { return nil }
        return all.first { c in
            guard c.systemKey == nil, !c.isArchived, c.kind == seed.kind, let n = c.customName,
                  let k = CategoryNames.key(for: n) else { return false }
            return names.contains(k)
        }
    }

    /// Existing installs: adds the built-in categories that came in later (Taxi, Sport …), keeping
    /// everything the person has. Skipped when they already made their own category for it.
    @MainActor
    static func addNewBuiltIns(_ context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<Category>()), !all.isEmpty else { return }
        var next = (all.map(\.sortOrder).max() ?? 0) + 1
        var changed = false
        for s in categories where addedLater[s.key] != nil {
            guard !all.contains(where: { $0.systemKey == s.key }), customStandIn(for: s.key, among: all) == nil else { continue }
            context.insert(Category(systemKey: s.key, kind: s.kind, icon: s.icon, colorHex: s.color, sortOrder: next))
            next += 1
            changed = true
        }
        if changed { try? context.save() }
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
        // The solid icon set from the design: SF Symbols used before move to the matching drawing.
        for c in all where !c.icon.hasPrefix("ph-") {
            c.icon = CategoryIcons.fromSymbol[c.icon] ?? "ph-tag"
            changed = true
        }
        if changed { try? context.save() }
    }
}
