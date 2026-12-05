import Foundation
import SwiftData
import BudgetKit

/// "Split with friends": paying back, forgiving, and noticing an incoming payment that is a payback.
///
/// The expense keeps counting the full amount until a friend pays back; each payback makes it smaller.
/// Paybacks are never income: money that comes back into the same wallet just shrinks the expense,
/// and money that comes back into another wallet is a transfer from the expense's wallet, so every
/// wallet's balance still follows the real money.
@MainActor
enum SplitService {
    /// One friend who still owes, on one expense.
    struct Owed: Identifiable {
        let entry: Entry
        let index: Int
        let friend: SplitBill.Friend
        var id: String { "\(entry.id.uuidString)-\(index)" }
    }

    static func owed(_ entries: [Entry]) -> [Owed] {
        var out: [Owed] = []
        for e in entries {
            guard let s = e.split else { continue }
            for (i, f) in s.friends.enumerated() where f.status == .owed { out.append(Owed(entry: e, index: i, friend: f)) }
        }
        return out
    }

    static func owedTotal(_ entries: [Entry]) -> Int { owed(entries).reduce(0) { $0 + $1.friend.amountMinor } }

    /// "Rashad, Elvin": each name once, in order.
    static func names(_ list: [Owed]) -> String {
        var seen: [String] = []
        for o in list { let n = friendName(o.friend, index: o.index); if !seen.contains(n) { seen.append(n) } }
        return seen.joined(separator: ", ")
    }

    static func friendName(_ f: SplitBill.Friend, index: Int) -> String {
        let n = f.name.trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? L.t("split.friendN", "\(index + 1)") : n
    }

    /// The friend paid back into `wallet`. Returns the undo action.
    static func markPaidBack(_ entry: Entry, friend i: Int, into wallet: Wallet?, _ context: ModelContext) -> () -> Void {
        guard var s = entry.split, s.friends.indices.contains(i) else { return {} }
        let before = EntryService.Snapshot(entry)
        let f = s.friends[i]
        s.friends[i].status = .paid
        entry.split = s
        var transfer: Entry?
        if let wallet, let from = entry.wallet, wallet.id != from.id {
            // Inserted first, then linked, so both wallets see it straight away.
            let t = Entry(date: Date(), kind: .transfer, amountMinor: f.amountMinor, wallet: nil, category: nil)
            t.merchant = L.t("split.paybackTransfer", friendName(f, index: i))
            context.insert(t)
            t.wallet = from
            t.toWallet = wallet
            transfer = t
        }
        try? context.save()
        return {
            before.apply(to: entry, context)
            if let transfer { context.delete(transfer) }
            try? context.save()
        }
    }

    /// The friend won't pay: their part stays the person's spending and leaves "Owed to me".
    static func forgive(_ entry: Entry, friend i: Int, _ context: ModelContext) -> () -> Void {
        guard var s = entry.split, s.friends.indices.contains(i) else { return {} }
        let before = EntryService.Snapshot(entry)
        s.friends[i].status = .forgiven
        entry.split = s
        try? context.save()
        return {
            before.apply(to: entry, context)
            try? context.save()
        }
    }

    /// An incoming payment that was saved as income is this friend's payback: it stops counting as income.
    /// Into the expense's own wallet it is removed (the expense gets smaller instead);
    /// into another wallet it becomes a transfer from the expense's wallet.
    static func link(income: Entry, to entry: Entry, friend i: Int, _ context: ModelContext) -> () -> Void {
        guard var s = entry.split, s.friends.indices.contains(i) else { return {} }
        let beforeEntry = EntryService.Snapshot(entry)
        let beforeIncome = EntryService.Snapshot(income)
        s.friends[i].status = .paid
        entry.split = s
        let sameWallet = income.wallet == nil || entry.wallet == nil || income.wallet?.id == entry.wallet?.id
        if sameWallet {
            context.delete(income)
        } else {
            income.kind = .transfer
            income.toWallet = income.wallet
            income.wallet = entry.wallet
            income.category = nil
            if income.merchant.isEmpty { income.merchant = L.t("split.paybackTransfer", friendName(s.friends[i], index: i)) }
        }
        try? context.save()
        return {
            beforeEntry.apply(to: entry, context)
            if sameWallet { beforeIncome.restore(context) } else { beforeIncome.apply(to: income, context) }
            try? context.save()
        }
    }

    // MARK: "Is this Elvin paying you back?"

    struct Suggestion {
        let income: Entry
        let owed: Owed
    }

    private static let dismissedKey = "split.dismissedPaybacks"

    static var dismissed: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: dismissedKey) ?? [])
    }

    /// "No, it's income": don't ask about this payment again on this phone.
    static func dismiss(_ income: Entry) {
        var d = dismissed
        d.insert(income.id.uuidString)
        UserDefaults.standard.set(Array(d.suffix(200)), forKey: dismissedKey)
    }

    /// An income from the last 30 days with exactly the amount a friend owes, received after the expense.
    /// `entries` newest first.
    static func suggestion(_ entries: [Entry], now: Date = Date()) -> Suggestion? {
        let owedList = owed(entries)
        guard !owedList.isEmpty else { return nil }
        let skip = dismissed
        let since = now.addingTimeInterval(-30 * 86_400)
        for inc in entries where inc.kind == .income && inc.date >= since && !skip.contains(inc.id.uuidString) {
            if let o = owedList.first(where: { $0.friend.amountMinor == inc.amountMinor && $0.entry.date <= inc.date }) {
                return Suggestion(income: inc, owed: o)
            }
        }
        return nil
    }
}
