import Foundation
import SwiftData
import BudgetKit

enum WalletKind: String, Codable, CaseIterable {
    case card, cash
}

enum EntryKind: String, Codable, CaseIterable, Identifiable {
    case expense, income, transfer
    var id: String { rawValue }
}

enum EntrySource: String, Codable {
    case manual, applePay, sms, spendee, subscription
}

enum CategoryKind: String, Codable {
    case expense, income
}

@Model
final class Wallet {
    var id: UUID = UUID()
    var name: String = ""
    var kindRaw: String = WalletKind.card.rawValue
    /// Balance before the first entry in the app, in qəpik.
    var startingBalanceMinor: Int = 0
    var sortOrder: Int = 0
    var isArchived: Bool = false
    /// Words that appear in the Apple Pay card name for this wallet, for example "Kapital" or "4821".
    var cardMatch: String = ""
    var createdAt: Date = Date()
    /// Id shared with the website and other devices (cloud sync). Nil until first synced.
    var cloudID: String?

    @Relationship(deleteRule: .nullify, inverse: \Entry.wallet) var entries: [Entry]? = []
    @Relationship(deleteRule: .nullify, inverse: \Entry.toWallet) var incomingTransfers: [Entry]? = []
    @Relationship(deleteRule: .nullify, inverse: \Subscription.wallet) var subscriptions: [Subscription]? = []

    init(name: String, kind: WalletKind, startingBalanceMinor: Int = 0, sortOrder: Int = 0, cardMatch: String = "") {
        self.id = UUID()
        self.name = name
        self.kindRaw = kind.rawValue
        self.startingBalanceMinor = startingBalanceMinor
        self.sortOrder = sortOrder
        self.cardMatch = cardMatch
        self.createdAt = Date()
    }

    var kind: WalletKind {
        get { WalletKind(rawValue: kindRaw) ?? .card }
        set { kindRaw = newValue.rawValue }
    }

    var isCash: Bool { kind == .cash }

    /// Current balance in qəpik: starting balance plus everything that came in, minus everything that went out.
    var balanceMinor: Int {
        var total = startingBalanceMinor
        for e in entries ?? [] {
            switch e.kind {
            case .income: total += e.amountMinor
            case .expense, .transfer: total -= e.amountMinor
            }
        }
        for e in incomingTransfers ?? [] where e.kind == .transfer {
            total += e.amountMinor
        }
        return total
    }

    var displayName: String {
        if kind == .cash && (name.isEmpty || name == "Cash") { return L.t("wallet.cash") }
        return name
    }
}

@Model
final class Category {
    var id: UUID = UUID()
    /// For the built-in categories ("restaurant", "bankFees" …), so the name follows the app language.
    var systemKey: String?
    /// Set when the person renames a category or adds their own.
    var customName: String?
    var kindRaw: String = CategoryKind.expense.rawValue
    var icon: String = "tag"
    var colorHex: String = "5C636E"
    var sortOrder: Int = 0
    var isArchived: Bool = false
    /// Optional monthly limit in qəpik (Plan tab).
    var monthlyLimitMinor: Int?
    /// Id shared with the website and other devices (cloud sync). Nil until first synced.
    var cloudID: String?

    @Relationship(deleteRule: .nullify, inverse: \Entry.category) var entries: [Entry]? = []
    @Relationship(deleteRule: .cascade, inverse: \MerchantRule.category) var rules: [MerchantRule]? = []
    @Relationship(deleteRule: .nullify, inverse: \Subscription.category) var subscriptions: [Subscription]? = []

    init(systemKey: String?, customName: String? = nil, kind: CategoryKind, icon: String, colorHex: String, sortOrder: Int) {
        self.id = UUID()
        self.systemKey = systemKey
        self.customName = customName
        self.kindRaw = kind.rawValue
        self.icon = icon
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }

    var kind: CategoryKind {
        get { CategoryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var displayName: String {
        // A name the person typed follows the app language too when it is a common one ("İdman" → "Sport").
        if let n = customName?.trimmingCharacters(in: .whitespaces), !n.isEmpty { return CategoryNames.localized(n) }
        if let key = systemKey { return L.t("cat.\(key)") }
        return "?"
    }
}

@Model
final class Entry {
    var id: UUID = UUID()
    var date: Date = Date()
    var kindRaw: String = EntryKind.expense.rawValue
    /// Always positive, in qəpik. This is the AZN the bank actually took (or gave).
    var amountMinor: Int = 0
    /// For payments in another currency: the original amount and currency, for example 20.00 USD.
    var originalAmountMinor: Int?
    var originalCurrency: String?
    /// True when the AZN amount was estimated from a rate and should be checked against the bank.
    var needsAZNCheck: Bool = false
    var merchant: String = ""
    var note: String = ""
    var tagsText: String = ""
    var sourceRaw: String = EntrySource.manual.rawValue
    /// "Settle up with a friend": a payment to a friend that counts as spending in the category.
    var isSettleUp: Bool = false
    var friendName: String = ""
    /// "Split with friends": who owes what back, as text (see `SplitBill`). Empty for a normal entry.
    /// When set, `amountMinor` is what counts now: everything paid minus what friends already paid back.
    var splitText: String = ""
    /// Set when an automatic payment looks like a subscription; the app asks the person to confirm.
    var suggestedSubscriptionID: UUID?
    /// An Apple Pay payment the app placed by itself from its built-in shop list. Listed under
    /// Settings › Shop rules › "Check guessed payments" until the person confirms or changes the category.
    var categoryGuessed: Bool = false
    /// For a payment read from a bank notification (Birbank screenshot): card, amount, balance and time
    /// (see `BankReference`), so the same notification is never added twice. Empty for everything else.
    var bankRef: String = ""
    /// Id shared with the website and other devices (cloud sync). Nil until first synced.
    var cloudID: String?
    var createdAt: Date = Date()

    var wallet: Wallet?
    var toWallet: Wallet?
    var category: Category?

    init(date: Date, kind: EntryKind, amountMinor: Int, wallet: Wallet?, category: Category?, source: EntrySource = .manual) {
        self.id = UUID()
        self.date = date
        self.kindRaw = kind.rawValue
        self.amountMinor = amountMinor
        self.wallet = wallet
        self.category = category
        self.sourceRaw = source.rawValue
        self.createdAt = Date()
    }

    var kind: EntryKind {
        get { EntryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var source: EntrySource {
        get { EntrySource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    /// An Apple Pay (or bank notification) payment the app couldn't place, so it went to Other. Shown as "Needs a category"
    /// until the person picks one (which also teaches the app that shop). Manual Other entries are fine as they are.
    var needsCategory: Bool {
        (source == .applePay || source == .sms) && kind == .expense && category?.systemKey == "other"
    }

    var split: SplitBill? {
        get { kind == .expense ? SplitBill(text: splitText) : nil }
        set {
            splitText = newValue?.text ?? ""
            if let newValue { amountMinor = newValue.countedMinor }
        }
    }

    var isForeign: Bool {
        if let c = originalCurrency, c != "AZN", originalAmountMinor != nil { return true }
        return false
    }

    /// Positive for income, negative for spending, zero for transfers between own wallets.
    var signedMinor: Int {
        switch kind {
        case .expense: return -amountMinor
        case .income: return amountMinor
        case .transfer: return 0
        }
    }

    var tags: [String] {
        tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// The main line shown in lists.
    var title: String {
        if kind == .transfer {
            if toWallet?.isCash == true && wallet?.isCash == false { return L.t("entry.atm") }
            return merchant.isEmpty ? L.t("kind.transfer") : merchant
        }
        if isSettleUp {
            let name = friendName.isEmpty ? L.t("add.friend") : friendName
            return L.t("entry.settleTitle", name)
        }
        if !merchant.isEmpty { return merchant }
        if !note.isEmpty { return note }
        return category?.displayName ?? L.t("cat.other")
    }

    /// The place and note the person typed that are not already the main line,
    /// for example the note on an entry that has a merchant, or the place on a settle-up.
    /// Nil when there is nothing extra to show.
    var detailLine: String? {
        let shown = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts: [String] = []
        for raw in [merchant, note] {
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty || text == shown || parts.contains(text) { continue }
            parts.append(text)
        }
        // A transfer to cash is titled "ATM"; its merchant is usually just "ATM" too.
        if kind == .transfer && title == L.t("entry.atm") { parts.removeAll { $0.caseInsensitiveCompare("ATM") == .orderedSame } }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

@Model
final class Subscription {
    var id: UUID = UUID()
    var name: String = ""
    /// Price in minor units of `currency`.
    var amountMinor: Int = 0
    var currency: String = "AZN"
    var billingDay: Int = 1
    /// The next unpaid due date (start of day).
    var nextDueDate: Date = Date()
    var lastPaidDate: Date?
    var isActive: Bool = true
    /// Id shared with the website and other devices (cloud sync). Nil until first synced.
    var cloudID: String?
    var createdAt: Date = Date()

    var wallet: Wallet?
    var category: Category?

    init(name: String, amountMinor: Int, currency: String, billingDay: Int, nextDueDate: Date, wallet: Wallet?, category: Category?) {
        self.id = UUID()
        self.name = name
        self.amountMinor = amountMinor
        self.currency = currency
        self.billingDay = billingDay
        self.nextDueDate = nextDueDate
        self.wallet = wallet
        self.category = category
        self.createdAt = Date()
    }
}

/// "Bravo always means Groceries": learned when the person changes a merchant's category,
/// and shown under Settings › Shop rules. `alwaysAsk` means "don't guess this shop, ask me every time".
@Model
final class MerchantRule {
    var merchantKey: String = ""
    var updatedAt: Date = Date()
    var category: Category?
    var alwaysAsk: Bool = false

    init(merchantKey: String, category: Category?, alwaysAsk: Bool = false) {
        self.merchantKey = merchantKey
        self.category = category
        self.alwaysAsk = alwaysAsk
        self.updatedAt = Date()
    }
}

@Model
final class SavingsGoal {
    var id: UUID = UUID()
    var name: String = ""
    var targetMinor: Int = 0
    var savedMinor: Int = 0
    /// Id shared with the website and other devices (cloud sync). Nil until first synced.
    var cloudID: String?
    /// A reached goal the person put away; it is folded under "Archived".
    var isArchived: Bool = false
    var createdAt: Date = Date()

    init(name: String, targetMinor: Int) {
        self.id = UUID()
        self.name = name
        self.targetMinor = targetMinor
        self.createdAt = Date()
    }
}
