import Foundation
import SwiftData
import BudgetKit

/// Sample data like the design mock-up. Used only when the app is started with "-demoData"
/// (for screenshots and trying the app); it lives in memory and is never saved.
@MainActor
enum DemoData {
    /// Which category each sample subscription belongs to.
    static let subCategory = ["Netflix": "entertainment", "Azercell": "bills", "Fit Club": "health", "Spotify": "entertainment"]

    nonisolated static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-demoData") }

    /// "-lang az" picks the language for screenshots.
    nonisolated static var requestedLanguage: AppLanguage? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-lang"), i + 1 < args.count else { return nil }
        return AppLanguage(rawValue: args[i + 1])
    }

    struct Random {
        var seed: UInt64
        mutating func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        mutating func pick<T>(_ a: [T]) -> T { a[Int(next() * Double(a.count)) % a.count] }
    }

    static func seed(_ context: ModelContext, settings: AppSettings) {
        settings.onboardingDone = true
        settings.faceIDEnabled = false
        settings.monthlyBudgetMinor = 120_000
        if let lang = requestedLanguage { settings.language = lang }

        let cal = Calendar.budget()
        let kapital = Wallet(name: "Kapital Bank", kind: .card, startingBalanceMinor: 60_000, sortOrder: 0, cardMatch: "Kapital")
        let abb = Wallet(name: "ABB", kind: .card, startingBalanceMinor: 90_000, sortOrder: 1, cardMatch: "ABB")
        let cash = Wallet(name: "Cash", kind: .cash, startingBalanceMinor: 30_000, sortOrder: 2)
        [kapital, abb, cash].forEach { context.insert($0) }

        func cat(_ key: String) -> Category? { EntryService.category(key: key, context) }
        func add(_ day: Date, _ hour: Int, _ kind: EntryKind, _ minor: Int, _ w: Wallet, _ c: String?, _ merchant: String = "",
                 source: EntrySource = .applePay, to: Wallet? = nil, usd: Int? = nil) {
            let date = cal.date(byAdding: .minute, value: hour * 60 + Int.random(in: 0..<50), to: day)!
            let e = Entry(date: date, kind: kind, amountMinor: minor, wallet: w, category: c.flatMap(cat), source: source)
            e.merchant = merchant
            e.toWallet = to
            if let usd { e.originalAmountMinor = usd; e.originalCurrency = "USD" }
            context.insert(e)
        }

        var r = Random(seed: 20261217)
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -45, to: today)!
        var d = start
        while d <= today {
            let weekday = cal.component(.weekday, from: d)
            if r.next() < 0.55 {
                add(d, 13, .expense, Int((5 + r.next() * 30) * 100), r.pick([kapital, kapital, abb, cash]), "groceries",
                    r.pick(["Bravo", "Bravo", "Araz Market", "Bazarstore"]))
            }
            if weekday != 1 && weekday != 7 && r.next() < 0.45 {
                add(d, 8, .expense, r.pick([200, 400, 600]), cash, "publicTransport", "BakuCard", source: .manual)
            }
            if r.next() < 0.5 {
                let m = r.pick([("Wolt", 1200, kapital), ("Coffee Moffie", 450, kapital), ("Mado", 2600, abb)])
                add(d, 19, .expense, m.1 + Int(r.next() * 1200), m.2, "restaurant", m.0)
            }
            if r.next() < 0.1 { add(d, 18, .expense, 2500 + Int(r.next() * 2000), abb, "car", "Azpetrol") }
            if r.next() < 0.07 { add(d, 16, .expense, 2000 + Int(r.next() * 7000), kapital, "shopping", r.pick(["Trendyol", "Kontakt Home"])) }
            if cal.component(.day, from: d) == 1 {
                add(d, 10, .income, 150_000, kapital, "salary", "", source: .manual)
            }
            if cal.component(.day, from: d) == 5 {
                add(d, 18, .transfer, 10_000, abb, nil, "", source: .manual, to: cash)
                add(d, 18, .expense, 50, abb, "bankFees", "", source: .manual)
            }
            if cal.component(.day, from: d) == 10 {
                add(d, 11, .expense, 3110, kapital, "bills", "Azərişıq", source: .manual)
            }
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        // A payment to a friend, and a foreign payment still waiting for the real AZN amount.
        let settle = Entry(date: cal.date(byAdding: .hour, value: -30, to: Date())!, kind: .expense, amountMinor: 3000, wallet: abb,
                           category: cat("restaurant"), source: .manual)
        settle.isSettleUp = true
        settle.friendName = "Rashad"
        context.insert(settle)
        let ali = Entry(date: cal.date(byAdding: .hour, value: -5, to: Date())!, kind: .expense, amountMinor: 2108, wallet: kapital,
                        category: cat("shopping"), source: .applePay)
        ali.merchant = "AliExpress"
        ali.originalAmountMinor = 1240
        ali.originalCurrency = "USD"
        ali.needsAZNCheck = true
        context.insert(ali)

        // Subscriptions: one overdue, one due tomorrow, one later, one paid. Each in its own category, so each has its own icon.
        func sub(_ name: String, _ minor: Int, _ cur: String, dueInDays: Int, _ w: Wallet, paid: Bool = false) {
            let due = cal.date(byAdding: .day, value: dueInDays, to: today)!
            let s = Subscription(name: name, amountMinor: minor, currency: cur, billingDay: cal.component(.day, from: due),
                                 nextDueDate: due, wallet: w, category: cat(DemoData.subCategory[name] ?? "subscriptions"))
            if paid { s.lastPaidDate = cal.date(byAdding: .day, value: -3, to: today) }
            context.insert(s)
        }
        sub("Netflix", 999, "USD", dueInDays: -3, abb)
        sub("Claude", 2000, "USD", dueInDays: 1, kapital)
        sub("Azercell", 1500, "AZN", dueInDays: 5, kapital)
        sub("Fit Club", 5000, "AZN", dueInDays: 27, cash, paid: true)

        if let r = cat("restaurant") { r.monthlyLimitMinor = 25_000 }
        let goal = SavingsGoal(name: settings.language == .ru ? "Новый ноутбук" : (settings.language == .az ? "Yeni noutbuk" : "New laptop"), targetMinor: 150_000)
        goal.savedMinor = 45_000
        context.insert(goal)
        try? context.save()
    }
}
