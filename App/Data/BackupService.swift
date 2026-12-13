import Foundation
import SwiftData

/// One .json file with everything in the app, and a way to put it back.
@MainActor
enum BackupService {
    struct File: Codable {
        var version = 1
        var createdAt = Date()
        var wallets: [WalletDTO] = []
        var categories: [CategoryDTO] = []
        var entries: [EntryDTO] = []
        var subscriptions: [SubscriptionDTO] = []
        var rules: [RuleDTO] = []
        var goals: [GoalDTO] = []
        var monthlyBudgetMinor: Int?
    }

    struct WalletDTO: Codable {
        var id: UUID, name: String, kind: String, startingBalanceMinor: Int, sortOrder: Int, isArchived: Bool, cardMatch: String, createdAt: Date
    }
    struct CategoryDTO: Codable {
        var id: UUID, systemKey: String?, customName: String?, kind: String, icon: String, colorHex: String, sortOrder: Int, isArchived: Bool, monthlyLimitMinor: Int?
    }
    struct EntryDTO: Codable {
        var id: UUID, date: Date, kind: String, amountMinor: Int, originalAmountMinor: Int?, originalCurrency: String?
        var needsAZNCheck: Bool, merchant: String, note: String, tagsText: String, source: String
        var isSettleUp: Bool, friendName: String, createdAt: Date
        var splitText: String?
        var categoryGuessed: Bool?
        var bankRef: String?
        var wallet: UUID?, toWallet: UUID?, category: UUID?
    }
    struct SubscriptionDTO: Codable {
        var id: UUID, name: String, amountMinor: Int, currency: String, billingDay: Int, nextDueDate: Date
        var lastPaidDate: Date?, isActive: Bool, createdAt: Date, wallet: UUID?, category: UUID?
    }
    struct RuleDTO: Codable {
        var merchantKey: String, updatedAt: Date, category: UUID?
        var alwaysAsk: Bool?
    }
    struct GoalDTO: Codable {
        var id: UUID, name: String, targetMinor: Int, savedMinor: Int, isArchived: Bool?, createdAt: Date
    }

    private static func all<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    /// Writes the backup to a temporary file and returns its address for the share sheet.
    static func makeFile(_ context: ModelContext, settings: AppSettings) throws -> URL {
        var f = File()
        f.wallets = all(Wallet.self, context).map {
            WalletDTO(id: $0.id, name: $0.name, kind: $0.kindRaw, startingBalanceMinor: $0.startingBalanceMinor, sortOrder: $0.sortOrder,
                      isArchived: $0.isArchived, cardMatch: $0.cardMatch, createdAt: $0.createdAt)
        }
        f.categories = all(Category.self, context).map {
            CategoryDTO(id: $0.id, systemKey: $0.systemKey, customName: $0.customName, kind: $0.kindRaw, icon: $0.icon, colorHex: $0.colorHex,
                        sortOrder: $0.sortOrder, isArchived: $0.isArchived, monthlyLimitMinor: $0.monthlyLimitMinor)
        }
        f.entries = all(Entry.self, context).map {
            EntryDTO(id: $0.id, date: $0.date, kind: $0.kindRaw, amountMinor: $0.amountMinor, originalAmountMinor: $0.originalAmountMinor,
                     originalCurrency: $0.originalCurrency, needsAZNCheck: $0.needsAZNCheck, merchant: $0.merchant, note: $0.note,
                     tagsText: $0.tagsText, source: $0.sourceRaw, isSettleUp: $0.isSettleUp, friendName: $0.friendName, createdAt: $0.createdAt, splitText: $0.splitText.isEmpty ? nil : $0.splitText,
                     categoryGuessed: $0.categoryGuessed ? true : nil, bankRef: $0.bankRef.isEmpty ? nil : $0.bankRef,
                     wallet: $0.wallet?.id, toWallet: $0.toWallet?.id, category: $0.category?.id)
        }
        f.subscriptions = all(Subscription.self, context).map {
            SubscriptionDTO(id: $0.id, name: $0.name, amountMinor: $0.amountMinor, currency: $0.currency, billingDay: $0.billingDay,
                            nextDueDate: $0.nextDueDate, lastPaidDate: $0.lastPaidDate, isActive: $0.isActive, createdAt: $0.createdAt,
                            wallet: $0.wallet?.id, category: $0.category?.id)
        }
        f.rules = all(MerchantRule.self, context).map { RuleDTO(merchantKey: $0.merchantKey, updatedAt: $0.updatedAt, category: $0.category?.id, alwaysAsk: $0.alwaysAsk ? true : nil) }
        f.goals = all(SavingsGoal.self, context).map {
            GoalDTO(id: $0.id, name: $0.name, targetMinor: $0.targetMinor, savedMinor: $0.savedMinor, isArchived: $0.isArchived, createdAt: $0.createdAt)
        }
        f.monthlyBudgetMinor = settings.monthlyBudgetMinor

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try enc.encode(f)
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("qepik-quruş-\(day.string(from: Date())).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    /// Reads a backup file. Throws when it is not one.
    static func read(_ url: URL) throws -> File {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try dec.decode(File.self, from: data)
    }

    /// Replaces everything in the app with the backup.
    static func restore(_ f: File, _ context: ModelContext, settings: AppSettings) {
        for e in all(Entry.self, context) { context.delete(e) }
        for s in all(Subscription.self, context) { context.delete(s) }
        for r in all(MerchantRule.self, context) { context.delete(r) }
        for g in all(SavingsGoal.self, context) { context.delete(g) }
        for c in all(Category.self, context) { context.delete(c) }
        for w in all(Wallet.self, context) { context.delete(w) }
        try? context.save()

        var wallets: [UUID: Wallet] = [:]
        for d in f.wallets {
            let w = Wallet(name: d.name, kind: WalletKind(rawValue: d.kind) ?? .card, startingBalanceMinor: d.startingBalanceMinor,
                           sortOrder: d.sortOrder, cardMatch: d.cardMatch)
            w.id = d.id
            w.isArchived = d.isArchived
            w.createdAt = d.createdAt
            context.insert(w)
            wallets[d.id] = w
        }
        var categories: [UUID: Category] = [:]
        for d in f.categories {
            let c = Category(systemKey: d.systemKey, customName: d.customName, kind: CategoryKind(rawValue: d.kind) ?? .expense,
                             icon: d.icon, colorHex: d.colorHex, sortOrder: d.sortOrder)
            c.id = d.id
            c.isArchived = d.isArchived
            c.monthlyLimitMinor = d.monthlyLimitMinor
            context.insert(c)
            categories[d.id] = c
        }
        for d in f.entries {
            let e = Entry(date: d.date, kind: EntryKind(rawValue: d.kind) ?? .expense, amountMinor: d.amountMinor,
                          wallet: d.wallet.flatMap { wallets[$0] }, category: d.category.flatMap { categories[$0] },
                          source: EntrySource(rawValue: d.source) ?? .manual)
            e.id = d.id
            e.toWallet = d.toWallet.flatMap { wallets[$0] }
            e.originalAmountMinor = d.originalAmountMinor
            e.originalCurrency = d.originalCurrency
            e.needsAZNCheck = d.needsAZNCheck
            e.merchant = d.merchant
            e.note = d.note
            e.tagsText = d.tagsText
            e.isSettleUp = d.isSettleUp
            e.friendName = d.friendName
            e.splitText = d.splitText ?? ""
            e.categoryGuessed = d.categoryGuessed ?? false
            e.bankRef = d.bankRef ?? ""
            e.createdAt = d.createdAt
            context.insert(e)
        }
        for d in f.subscriptions {
            let s = Subscription(name: d.name, amountMinor: d.amountMinor, currency: d.currency, billingDay: d.billingDay,
                                 nextDueDate: d.nextDueDate, wallet: d.wallet.flatMap { wallets[$0] }, category: d.category.flatMap { categories[$0] })
            s.id = d.id
            s.lastPaidDate = d.lastPaidDate
            s.isActive = d.isActive
            s.createdAt = d.createdAt
            context.insert(s)
        }
        for d in f.rules {
            let ask = d.alwaysAsk ?? false
            let c = d.category.flatMap({ categories[$0] })
            guard ask || c != nil else { continue }
            let r = MerchantRule(merchantKey: d.merchantKey, category: ask ? nil : c, alwaysAsk: ask)
            r.updatedAt = d.updatedAt
            context.insert(r)
        }
        for d in f.goals {
            let g = SavingsGoal(name: d.name, targetMinor: d.targetMinor)
            g.id = d.id
            g.savedMinor = d.savedMinor
            g.isArchived = d.isArchived ?? false
            g.createdAt = d.createdAt
            context.insert(g)
        }
        if let b = f.monthlyBudgetMinor { settings.monthlyBudgetMinor = b }
        try? context.save()
        NotificationService.rescheduleSubscriptions(context)
    }
}
