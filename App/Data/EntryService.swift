import Foundation
import SwiftData
import BudgetKit

/// The rules for adding entries: category guesses, learning, duplicates, Apple Pay capture and limits.
@MainActor
enum EntryService {
    static var calendar: Calendar { .budget() }

    // MARK: Lookups

    static func wallets(_ context: ModelContext, includeArchived: Bool = false) -> [Wallet] {
        let all = (try? context.fetch(FetchDescriptor<Wallet>(sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]))) ?? []
        return includeArchived ? all : all.filter { !$0.isArchived }
    }

    static func categories(_ context: ModelContext, kind: CategoryKind? = nil, includeArchived: Bool = false) -> [Category] {
        let all = (try? context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        return all.filter { (includeArchived || !$0.isArchived) && (kind == nil || $0.kind == kind) }
    }

    static func category(key: String, _ context: ModelContext) -> Category? {
        let all = categories(context, includeArchived: true)
        // A newer built-in (Taxi, Sport …) may stand in the person's own category ("Taksi", "Fitness").
        return all.first { $0.systemKey == key } ?? Seed.customStandIn(for: key, among: all)
    }

    static func otherCategory(for kind: CategoryKind, _ context: ModelContext) -> Category? {
        category(key: kind == .income ? "otherIncome" : "other", context)
    }

    /// Categories in the order the person uses them most (last 90 days), then the usual order.
    static func categoriesByUse(kind: CategoryKind, _ context: ModelContext) -> [Category] {
        let list = categories(context, kind: kind)
        let since = calendar.date(byAdding: .day, value: -90, to: Date())!
        let entryKind = kind == .income ? EntryKind.income.rawValue : EntryKind.expense.rawValue
        let recent = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= since && $0.kindRaw == entryKind }))) ?? []
        var counts: [UUID: Int] = [:]
        for e in recent { if let id = e.category?.id { counts[id, default: 0] += 1 } }
        return list.enumerated().sorted { a, b in
            let ca = counts[a.element.id] ?? 0, cb = counts[b.element.id] ?? 0
            return ca != cb ? ca > cb : a.offset < b.offset
        }.map(\.element)
    }

    // MARK: Auto-categorisation

    static func categorizer(_ context: ModelContext) -> MerchantCategorizer {
        let rules = (try? context.fetch(FetchDescriptor<MerchantRule>())) ?? []
        var map: [String: String] = [:]
        for r in rules {
            if r.alwaysAsk { map[r.merchantKey] = MerchantCategorizer.askMarker }
            else if let c = r.category, !c.isArchived { map[r.merchantKey] = c.id.uuidString }
        }
        return MerchantCategorizer(learnedRules: map)
    }

    /// The category for a shop name, and whether it came from the built-in shop list (a guess worth checking).
    static func suggestion(merchant: String, kind: CategoryKind, _ context: ModelContext) -> (category: Category, builtIn: Bool)? {
        guard let s = categorizer(context).suggest(merchant: merchant) else { return nil }
        let found: Category?
        switch s {
        case .learned(let id): found = categories(context).first { $0.id.uuidString == id }
        case .system(let key): found = category(key: key, context)
        case .ask: return nil
        }
        guard let c = found, c.kind == kind, !c.isArchived else { return nil }
        if case .system = s { return (c, true) }
        return (c, false)
    }

    static func suggestCategory(merchant: String, kind: CategoryKind, _ context: ModelContext) -> Category? {
        suggestion(merchant: merchant, kind: kind, context)?.category
    }

    /// "If you change Bravo from Other to Groceries once, every later Bravo payment goes to Groceries."
    /// A shop set to "Always ask me" keeps that setting; change it under Settings › Shop rules.
    static func learn(merchant: String, category: Category, _ context: ModelContext) {
        let key = MerchantNormalizer.key(merchant)
        guard !key.isEmpty else { return }
        let existing = (try? context.fetch(FetchDescriptor<MerchantRule>(predicate: #Predicate<MerchantRule> { $0.merchantKey == key }))) ?? []
        if let rule = existing.first {
            if rule.alwaysAsk { return }
            rule.category = category
            rule.updatedAt = Date()
            for extra in existing.dropFirst() { context.delete(extra) }
        } else {
            context.insert(MerchantRule(merchantKey: key, category: category))
        }
    }

    /// Whether this shop is set to "Always ask me".
    static func isAlwaysAsk(merchant: String, _ context: ModelContext) -> Bool {
        categorizer(context).suggest(merchant: merchant) == .ask
    }

    /// Sets a shop rule to a category, or to "Always ask me" (category nil).
    static func setRule(_ rule: MerchantRule, category: Category?) {
        rule.alwaysAsk = category == nil
        rule.category = category
        rule.updatedAt = Date()
    }

    /// Other expenses or incomes from exactly the same shop name that are in a different category:
    /// offered as "Also move 6 earlier Bravo payments to Groceries?".
    static func samePlaceEntries(as entry: Entry, otherThan category: Category, _ context: ModelContext) -> [Entry] {
        let key = MerchantNormalizer.key(entry.merchant)
        guard !key.isEmpty, entry.kind != .transfer else { return [] }
        let kindRaw = entry.kindRaw
        let id = entry.id
        let all = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.kindRaw == kindRaw && $0.id != id }))) ?? []
        return all.filter { e in
            e.category?.id != category.id && !e.isSettleUp && !e.merchant.isEmpty && MerchantNormalizer.key(e.merchant) == key
        }
    }

    // MARK: Wallets

    // MARK: Wallets

    /// Finds the wallet for an Apple Pay card name such as "Kapital Bank Visa •••• 4821".
    static func wallet(forCard card: String, _ context: ModelContext) -> Wallet? {
        let cards = wallets(context).filter { $0.kind == .card }
        let text = card.lowercased()
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        for w in cards {
            let words = w.cardMatch.lowercased().split(whereSeparator: { $0 == "," || $0 == " " }).map(String.init).filter { $0.count >= 2 }
            if words.contains(where: { text.contains($0) }) { return w }
        }
        for w in cards where !w.name.isEmpty {
            let first = w.name.lowercased().split(separator: " ").first.map(String.init) ?? w.name.lowercased()
            if text.contains(w.name.lowercased()) || (first.count >= 3 && text.contains(first)) { return w }
        }
        return nil
    }

    static func lastUsedWallet(_ context: ModelContext, settings: AppSettings) -> Wallet? {
        let all = wallets(context)
        if let id = settings.lastWalletID, let w = all.first(where: { $0.id.uuidString == id }) { return w }
        return all.first(where: { $0.isCash }) ?? all.first
    }

    // MARK: Apple Pay capture

    enum CaptureResult {
        case recorded(Entry)
        case duplicate(Entry)
    }

    enum CaptureError: LocalizedError {
        case badAmount(String)
        var errorDescription: String? {
            switch self {
            case .badAmount(let s): return L.t("capture.badAmount", s)
            }
        }
    }

    /// Called by the Shortcuts "Transaction" automation through the Log Payment action.
    @discardableResult
    static func capturePayment(amountText: String, merchant rawMerchant: String, card: String, date: Date = Date(),
                               _ context: ModelContext, settings: AppSettings = .shared) throws -> CaptureResult {
        // "KafeKafe" → "Kafe": the automation sometimes sends the name twice.
        let merchant = MerchantNormalizer.undoubled(rawMerchant)
        guard let parsed = AmountParser.parse(amountText), parsed.minor > 0 else {
            throw CaptureError.badAmount(amountText)
        }
        let currency = parsed.currency ?? "AZN"
        let targetWallet = self.wallet(forCard: card, context) ?? wallets(context).first { $0.kind == .card } ?? wallets(context).first

        // Refunds arrive with a minus sign; they are income.
        let kind: EntryKind = parsed.isNegative ? .income : .expense
        var aznMinor = parsed.minor
        var needsCheck = false
        if currency != "AZN" {
            // Converted with the app's rate; only ask for a check when there is no rate.
            if let converted = settings.rates.toAZN(minor: parsed.minor, currency: currency) {
                aznMinor = converted
            } else {
                needsCheck = true
            }
        }

        // Duplicate check: same AZN amount within ten minutes.
        let from = date.addingTimeInterval(-DuplicateDetector.window)
        let to = date.addingTimeInterval(DuplicateDetector.window)
        let nearby = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= from && $0.date <= to }))) ?? []
        let candidates = nearby.filter { $0.kind == kind }.map {
            DuplicateDetector.Candidate(id: $0.id, amountMinor: $0.amountMinor, date: $0.date, walletID: $0.wallet?.id)
        }
        if let dupID = DuplicateDetector.findDuplicate(amountMinor: aznMinor, date: date, walletID: targetWallet?.id, among: candidates),
           let dup = nearby.first(where: { $0.id == dupID }) {
            if dup.merchant.isEmpty { dup.merchant = merchant }
            try? context.save()
            return .duplicate(dup)
        }

        let catKind: CategoryKind = kind == .income ? .income : .expense
        let guess = suggestion(merchant: merchant, kind: catKind, context)
        let category = guess?.category
            ?? (kind == .income ? self.category(key: "refunds", context) : nil)
            ?? otherCategory(for: catKind, context)
        let entry = Entry(date: date, kind: kind, amountMinor: aznMinor, wallet: targetWallet, category: category, source: .applePay)
        entry.merchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.categoryGuessed = kind == .expense && guess?.builtIn == true
        if currency != "AZN" {
            entry.originalAmountMinor = parsed.minor
            entry.originalCurrency = currency
            entry.needsAZNCheck = needsCheck
        }
        if kind == .expense, let sub = matchingSubscription(merchant: entry.merchant, minor: parsed.minor, currency: currency, context) {
            entry.suggestedSubscriptionID = sub.id
        }
        context.insert(entry)
        try? context.save()
        settings.lastAutoCapture = Date()
        if kind == .expense { checkLimit(for: entry, context, settings: settings) }
        return .recorded(entry)
    }

    /// Older versions read a bank name next to the amount ("0.89 ABB") as a currency.
    /// Those payments were really in AZN: drop the fake currency and the "Check AZN" warning.
    static func repairFakeCurrencies(_ context: ModelContext) {
        let flagged = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.originalCurrency != nil }))) ?? []
        var changed = false
        for e in flagged {
            guard let cur = e.originalCurrency, !Currency.isKnown(cur) else { continue }
            if let orig = e.originalAmountMinor, e.needsAZNCheck { e.amountMinor = orig }
            e.originalAmountMinor = nil
            e.originalCurrency = nil
            e.needsAZNCheck = false
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Apple Pay payments saved with the shop name twice ("KafeKafe") get one name back,
    /// and the ones still waiting for a category get one from the shop name.
    static func repairDoubledMerchants(_ context: ModelContext) {
        var changed = false
        // First the shops the person already taught under a doubled name ("kafekafe" → "kafe"),
        // so their choice also places the old payments below and the next ones.
        let rules = (try? context.fetch(FetchDescriptor<MerchantRule>())) ?? []
        for rule in rules {
            let fixed = MerchantNormalizer.undoubled(rule.merchantKey)
            guard fixed != rule.merchantKey, !fixed.isEmpty else { continue }
            if let other = rules.first(where: { $0 !== rule && $0.merchantKey == fixed }) {
                // Keep the newer choice.
                if rule.updatedAt > other.updatedAt { other.category = rule.category; other.updatedAt = rule.updatedAt }
                context.delete(rule)
            } else {
                rule.merchantKey = fixed
            }
            changed = true
        }
        if changed { try? context.save() }
        let applePay = EntrySource.applePay.rawValue
        let captured = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.sourceRaw == applePay }))) ?? []
        for e in captured {
            let fixed = MerchantNormalizer.undoubled(e.merchant)
            guard fixed != e.merchant.trimmingCharacters(in: .whitespacesAndNewlines) else { continue }
            e.merchant = fixed
            if e.needsCategory, let c = suggestCategory(merchant: fixed, kind: .expense, context) {
                e.category = c
            }
            changed = true
        }
        if changed { try? context.save() }
    }

    static func matchingSubscription(merchant: String, minor: Int, currency: String, _ context: ModelContext) -> Subscription? {
        let subs = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        return subs.first { s in
            s.isActive
                && abs(SubscriptionSchedule.daysUntil(due: s.nextDueDate, today: Date(), calendar: calendar)) <= 7
                && SubscriptionMatcher.matches(subscriptionName: s.name, subscriptionMinor: s.amountMinor, subscriptionCurrency: s.currency,
                                               merchant: merchant, paymentMinor: minor, paymentCurrency: currency)
        }
    }

    // MARK: Subscriptions

    /// The day a payment is recorded on unless the person picks another: the due date once it has come,
    /// so a bill marked late still lands on the day it was taken, otherwise today.
    static func defaultPayDate(_ sub: Subscription, now: Date = Date()) -> Date {
        let today = calendar.startOfDay(for: now)
        return sub.nextDueDate <= today ? sub.nextDueDate : now
    }

    /// The entry that paid this subscription on its last paid day, if there is one.
    static func paymentEntry(for sub: Subscription, _ context: ModelContext) -> Entry? {
        guard let paid = sub.lastPaidDate else { return nil }
        let entries = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        return entries.first { $0.kind == .expense && $0.merchant.caseInsensitiveCompare(sub.name) == .orderedSame && calendar.isDate($0.date, inSameDayAs: paid) }
    }

    /// Records the payment and moves the subscription to next month.
    @discardableResult
    static func markPaid(_ sub: Subscription, wallet: Wallet?, aznMinor: Int, date: Date = Date(), existing: Entry? = nil, _ context: ModelContext) -> Entry {
        let entry: Entry
        if let existing {
            entry = existing
            entry.suggestedSubscriptionID = nil
            if entry.category == nil || entry.category?.systemKey == "other" {
                entry.category = sub.category ?? category(key: "subscriptions", context)
            }
        } else {
            entry = Entry(date: date, kind: .expense, amountMinor: aznMinor, wallet: wallet,
                          category: sub.category ?? category(key: "subscriptions", context), source: .subscription)
            entry.merchant = sub.name
            if sub.currency != "AZN" {
                entry.originalAmountMinor = sub.amountMinor
                entry.originalCurrency = sub.currency
            }
            context.insert(entry)
        }
        sub.lastPaidDate = date
        sub.nextDueDate = SubscriptionSchedule.nextDue(after: sub.nextDueDate, billingDay: sub.billingDay, calendar: calendar)
        try? context.save()
        NotificationService.rescheduleSubscriptions(context)
        return entry
    }

    /// When the entry that paid a subscription gets a new date, the subscription's
    /// "paid {date}" follows it, so Subscriptions shows the same day as the history.
    /// Returns the subscriptions it changed, so Undo can put their old date back.
    @discardableResult
    static func paymentDateChanged(_ entry: Entry, from oldDate: Date, oldMerchant: String, _ context: ModelContext) -> [Subscription] {
        guard entry.kind == .expense, !calendar.isDate(oldDate, inSameDayAs: entry.date) else { return [] }
        let name = oldMerchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return [] }
        let subs = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        var changed: [Subscription] = []
        for s in subs where s.name.caseInsensitiveCompare(name) == .orderedSame {
            if let paid = s.lastPaidDate, calendar.isDate(paid, inSameDayAs: oldDate) {
                s.lastPaidDate = entry.date
                changed.append(s)
            }
        }
        return changed
    }

    // MARK: Totals

    static func spentMinor(in period: Period, category: Category? = nil, _ context: ModelContext) -> Int {
        let start = period.start, end = period.end
        let expense = EntryKind.expense.rawValue
        let list = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= start && $0.date < end && $0.kindRaw == expense }))) ?? []
        return list.filter { category == nil || $0.category?.id == category?.id }.reduce(0) { $0 + $1.amountMinor }
    }

    static func incomeMinor(in period: Period, _ context: ModelContext) -> Int {
        let start = period.start, end = period.end
        let income = EntryKind.income.rawValue
        let list = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= start && $0.date < end && $0.kindRaw == income }))) ?? []
        return list.reduce(0) { $0 + $1.amountMinor }
    }

    /// Sends the 80% warning once per category per month.
    static func checkLimit(for entry: Entry, _ context: ModelContext, settings: AppSettings = .shared) {
        guard settings.notifyLimits, entry.kind == .expense, let cat = entry.category, let limit = cat.monthlyLimitMinor, limit > 0 else { return }
        let month = Period.containing(entry.date, kind: .month, calendar: calendar)
        let spent = spentMinor(in: month, category: cat, context)
        let before = spent - entry.amountMinor
        let threshold = limit * 8 / 10
        if before < threshold && spent >= threshold {
            NotificationService.sendLimitWarning(category: cat.displayName, spentMinor: spent, limitMinor: limit)
        }
    }

    // MARK: Undo

    /// Everything needed to put a deleted entry back.
    struct Snapshot {
        let id: UUID, date: Date, kind: EntryKind, amountMinor: Int
        let originalAmountMinor: Int?, originalCurrency: String?, needsAZNCheck: Bool
        let merchant: String, note: String, tagsText: String, source: EntrySource
        let isSettleUp: Bool, friendName: String, createdAt: Date, splitText: String
        let walletID: UUID?, toWalletID: UUID?, categoryID: UUID?

        init(_ e: Entry) {
            id = e.id; date = e.date; kind = e.kind; amountMinor = e.amountMinor
            originalAmountMinor = e.originalAmountMinor; originalCurrency = e.originalCurrency; needsAZNCheck = e.needsAZNCheck
            merchant = e.merchant; note = e.note; tagsText = e.tagsText; source = e.source
            isSettleUp = e.isSettleUp; friendName = e.friendName; createdAt = e.createdAt; splitText = e.splitText
            walletID = e.wallet?.id; toWalletID = e.toWallet?.id; categoryID = e.category?.id
        }

        @MainActor
        func apply(to e: Entry, _ context: ModelContext) {
            let ws = EntryService.wallets(context, includeArchived: true)
            let cs = EntryService.categories(context, includeArchived: true)
            e.date = date; e.kind = kind; e.amountMinor = amountMinor
            e.originalAmountMinor = originalAmountMinor; e.originalCurrency = originalCurrency; e.needsAZNCheck = needsAZNCheck
            e.merchant = merchant; e.note = note; e.tagsText = tagsText; e.source = source
            e.isSettleUp = isSettleUp; e.friendName = friendName; e.splitText = splitText
            e.wallet = ws.first { $0.id == walletID }
            e.toWallet = ws.first { $0.id == toWalletID }
            e.category = cs.first { $0.id == categoryID }
        }

        @MainActor
        func restore(_ context: ModelContext) {
            let e = Entry(date: date, kind: kind, amountMinor: amountMinor, wallet: nil, category: nil, source: source)
            e.id = id
            e.createdAt = createdAt
            apply(to: e, context)
            context.insert(e)
            try? context.save()
        }
    }

    static func delete(_ entries: [Entry], _ context: ModelContext, undo: UndoCenter) {
        let snaps = entries.map(Snapshot.init)
        for e in entries { context.delete(e) }
        try? context.save()
        undo.show(L.t("toast.deleted")) {
            for s in snaps { s.restore(context) }
        }
    }
}
