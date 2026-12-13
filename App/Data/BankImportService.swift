import Foundation
import SwiftData
import BudgetKit

/// Turns payments read from Birbank notifications into entries: which wallet, kind and category,
/// whether each one is already in the app, and saving the ones the person keeps.
@MainActor
enum BankImportService {
    /// What a payment becomes when it is saved.
    struct Plan {
        var kind: EntryKind
        var category: Category?
        /// For transfers: the other wallet (money came from it, or went to it).
        var otherWallet: Wallet?
        var merchant: String
        /// The category came from the built-in shop list: listed under "Check guessed payments".
        var guessed: Bool
    }

    /// The card wallet for a Birbank card: one whose Apple Pay card words have the last four digits,
    /// or one named Birbank, otherwise the first card.
    static func defaultWallet(card: String?, _ context: ModelContext) -> Wallet? {
        let cards = EntryService.wallets(context).filter { $0.kind == .card }
        if let card, !card.isEmpty, let w = cards.first(where: { $0.cardMatch.contains(card) }) { return w }
        return EntryService.wallet(forCard: "Birbank " + (card ?? ""), context) ?? cards.first ?? EntryService.wallets(context).first
    }

    /// Another of the person's own wallets with this card number in its card words.
    static func ownWallet(last4: String?, except: Wallet?, _ context: ModelContext) -> Wallet? {
        guard let last4, last4.count == 4 else { return nil }
        return EntryService.wallets(context).first { $0.id != except?.id && $0.cardMatch.contains(last4) }
    }

    static func plan(_ p: BankPayment, merchant raw: String, wallet: Wallet?, _ context: ModelContext) -> Plan {
        let merchant = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        switch p.kind {
        case .purchase, .transport:
            var category: Category?
            var guessed = false
            if let s = EntryService.suggestion(merchant: merchant, kind: .expense, context) {
                category = s.category
                guessed = s.builtIn
            }
            if p.kind == .transport, category == nil || guessed {
                category = EntryService.category(key: "publicTransport", context) ?? category
                guessed = false
            }
            return Plan(kind: .expense, category: category ?? EntryService.otherCategory(for: .expense, context),
                        merchant: merchant, guessed: guessed)
        case .transferIn:
            let name = merchant.isEmpty ? L.t("bank.fromCard", p.otherCardLast4 ?? "—") : merchant
            if let from = ownWallet(last4: p.otherCardLast4, except: wallet, context) {
                return Plan(kind: .transfer, otherWallet: from, merchant: name, guessed: false)
            }
            return Plan(kind: .income, category: EntryService.otherCategory(for: .income, context), merchant: name, guessed: false)
        case .transferOut:
            let name = merchant.isEmpty ? L.t("bank.toCard", p.otherCardLast4 ?? "—") : merchant
            if let to = ownWallet(last4: p.otherCardLast4, except: wallet, context) {
                return Plan(kind: .transfer, otherWallet: to, merchant: name, guessed: false)
            }
            return Plan(kind: .expense, category: EntryService.otherCategory(for: .expense, context), merchant: name, guessed: false)
        case .cashWithdrawal:
            if let cash = EntryService.wallets(context).first(where: { $0.isCash }) {
                return Plan(kind: .transfer, otherWallet: cash, merchant: merchant.isEmpty ? "ATM" : merchant, guessed: false)
            }
            return Plan(kind: .expense, category: EntryService.otherCategory(for: .expense, context), merchant: merchant, guessed: false)
        case .refund:
            return Plan(kind: .income, category: EntryService.category(key: "refunds", context) ?? EntryService.otherCategory(for: .income, context),
                        merchant: merchant, guessed: false)
        case .income:
            return Plan(kind: .income, category: EntryService.otherCategory(for: .income, context),
                        merchant: merchant.isEmpty ? p.title : merchant, guessed: false)
        }
    }

    /// For each payment: new, imported before, or already in the app (Apple Pay or typed in).
    static func matches(_ payments: [BankPayment], _ context: ModelContext) -> [BankImportMatcher.Match] {
        guard let first = payments.map(\.date).min(), let last = payments.map(\.date).max() else { return [] }
        let from = first.addingTimeInterval(-3 * 86_400)
        let to = last.addingTimeInterval(3 * 86_400)
        let nearby = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= from && $0.date <= to }))) ?? []
        let existing = nearby.map {
            BankImportMatcher.Existing(id: $0.id, amountMinor: $0.amountMinor, originalMinor: $0.originalAmountMinor,
                                       date: $0.date, bankRef: $0.bankRef)
        }
        return BankImportMatcher.match(payments, existing: existing)
    }

    /// Notes on an entry that is already in the app that it came from this notification,
    /// so the next import knows it without guessing. Fills in the shop name if it had none.
    static func link(_ p: BankPayment, to entryID: UUID, merchant: String, _ context: ModelContext) {
        let list = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.id == entryID }))) ?? []
        guard let e = list.first else { return }
        if e.bankRef.isEmpty { e.bankRef = p.reference }
        if e.merchant.isEmpty, !merchant.isEmpty, e.kind != .transfer { e.merchant = merchant }
    }

    /// Saves one payment. `amountMinor` is in the payment's currency (the person may have corrected it).
    @discardableResult
    static func save(_ p: BankPayment, merchant: String, amountMinor: Int, wallet: Wallet?, _ context: ModelContext,
                     settings: AppSettings = .shared) -> Entry {
        let plan = plan(p, merchant: merchant, wallet: wallet, context)
        var azn = amountMinor
        var needsCheck = false
        if p.currency != "AZN" {
            if let converted = settings.rates.toAZN(minor: amountMinor, currency: p.currency) { azn = converted }
            needsCheck = true // The bank's own AZN amount isn't in the notification.
        }
        let entry: Entry
        if plan.kind == .transfer {
            // Money in from another own card goes from that wallet into this one; money out the other way.
            let incoming = p.kind == .transferIn
            entry = Entry(date: p.date, kind: .transfer, amountMinor: azn, wallet: incoming ? plan.otherWallet : wallet,
                          category: nil, source: .sms)
            entry.toWallet = incoming ? wallet : plan.otherWallet
        } else {
            entry = Entry(date: p.date, kind: plan.kind, amountMinor: azn, wallet: wallet, category: plan.category, source: .sms)
        }
        entry.merchant = plan.merchant
        entry.bankRef = p.reference
        entry.categoryGuessed = plan.kind == .expense && plan.guessed
        if p.currency != "AZN" {
            entry.originalAmountMinor = amountMinor
            entry.originalCurrency = p.currency
            entry.needsAZNCheck = needsCheck
        }
        if plan.kind == .expense,
           let sub = EntryService.matchingSubscription(merchant: entry.merchant, minor: amountMinor, currency: p.currency, context) {
            entry.suggestedSubscriptionID = sub.id
        }
        context.insert(entry)
        return entry
    }

    /// Remembers the card number on the wallet, so Apple Pay and the next import find it by itself.
    static func remember(card: String?, on wallet: Wallet?) {
        guard let card, card.count == 4, let wallet, wallet.kind == .card, !wallet.cardMatch.contains(card) else { return }
        let words = wallet.cardMatch.trimmingCharacters(in: .whitespaces)
        wallet.cardMatch = words.isEmpty ? card : words + ", " + card
    }
}
