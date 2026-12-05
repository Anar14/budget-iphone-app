import XCTest
import SwiftData
import BudgetKit
@testable import Budget

/// The shared cloud records: what one device sends, another must rebuild exactly.
@MainActor
final class CloudRecordsTests: XCTestCase {
    private func makeStore() -> (AppDatabase, AppSettings) {
        (AppDatabase(inMemory: true), AppSettings(defaults: UserDefaults(suiteName: "cloud-\(UUID().uuidString)")!))
    }

    private func copy(_ records: [String: CloudRecord], into ctx: ModelContext, settings: AppSettings) {
        var lookup = CloudRecords.Lookup(ctx)
        let order = records.sorted { (CloudRecords.kindOrder[$0.value.kind] ?? 9, $0.key) < (CloudRecords.kindOrder[$1.value.kind] ?? 9, $1.key) }
        for (cid, r) in order { CloudRecords.apply(cid: cid, kind: r.kind, d: r.d, ctx, settings: settings, lookup: &lookup) }
        try? ctx.save()
    }

    func testRecordsRebuildTheSameDataOnAnotherDevice() throws {
        L.setLanguage(.en)
        let (a, sa) = makeStore()
        let ctx = a.context
        let kapital = Wallet(name: "Kapital Bank", kind: .card, startingBalanceMinor: 100_000, sortOrder: 0, cardMatch: "Kapital")
        let cash = Wallet(name: "Cash", kind: .cash, startingBalanceMinor: 2_000, sortOrder: 1)
        ctx.insert(kapital); ctx.insert(cash)
        let pets = Budget.Category(systemKey: nil, customName: "Pets", kind: .expense, icon: "ph-paw-print", colorHex: "0E7C86", sortOrder: 30)
        pets.monthlyLimitMinor = 5_000
        ctx.insert(pets)
        let groceries = try XCTUnwrap(EntryService.category(key: "groceries", ctx))
        let e1 = Entry(date: Date(), kind: .expense, amountMinor: 1_234, wallet: kapital, category: groceries)
        e1.merchant = "Bravo"; e1.note = "milk"
        let e2 = Entry(date: Date(), kind: .expense, amountMinor: 3_400, wallet: kapital, category: pets)
        e2.originalCurrency = "USD"; e2.originalAmountMinor = 2_000; e2.needsAZNCheck = true
        let atm = Entry(date: Date(), kind: .transfer, amountMinor: 10_000, wallet: kapital, category: nil)
        atm.toWallet = cash
        let dinner = Entry(date: Date(), kind: .expense, amountMinor: 3_000, wallet: kapital, category: groceries)
        dinner.split = SplitBill(paidMinor: 3_000, friends: [.init(name: "Rashad", amountMinor: 1_000, status: .paid), .init(name: "Elvin", amountMinor: 1_000)])
        [e1, e2, atm, dinner].forEach { ctx.insert($0) }
        let sub = Subscription(name: "Netflix", amountMinor: 999, currency: "USD", billingDay: 14, nextDueDate: Date(), wallet: kapital, category: groceries)
        ctx.insert(sub)
        let goal = SavingsGoal(name: "MacBook", targetMinor: 250_000); goal.savedMinor = 60_000
        ctx.insert(goal)
        ctx.insert(MerchantRule(merchantKey: "bravo", category: groceries))
        sa.monthlyBudgetMinor = 120_000
        try ctx.save()

        let sent = CloudRecords.all(ctx, settings: sa).records
        XCTAssertEqual(sent.values.filter { $0.kind == "entry" }.count, 4)
        XCTAssertEqual(sent["c-groceries"]?.kind, "category", "built-in categories share their id")

        // Through JSON text, as in the cloud.
        var received: [String: CloudRecord] = [:]
        for (cid, r) in sent {
            let data = try JSONSerialization.data(withJSONObject: r.d, options: [.sortedKeys])
            received[cid] = CloudRecord(kind: r.kind, d: try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any]))
        }
        let (b, sb) = makeStore()
        copy(received, into: b.context, settings: sb)

        let rebuilt = CloudRecords.all(b.context, settings: sb).records
        XCTAssertEqual(Set(rebuilt.keys), Set(sent.keys))
        for (cid, r) in sent {
            XCTAssertEqual(rebuilt[cid]?.fingerprint, r.fingerprint, "record \(cid) (\(r.kind)) changed on the way")
        }
        let wallets = try b.context.fetch(FetchDescriptor<Wallet>())
        XCTAssertEqual(wallets.first { $0.name == "Kapital Bank" }?.balanceMinor, kapital.balanceMinor)
        XCTAssertEqual(sb.monthlyBudgetMinor, 120_000)
        XCTAssertEqual(try b.context.fetchCount(FetchDescriptor<Budget.Category>()), 30, "29 built-in plus Pets, no duplicates")
        let split = try XCTUnwrap(try b.context.fetch(FetchDescriptor<Entry>()).compactMap(\.split).first)
        XCTAssertEqual(split.owedMinor, 1_000)
        XCTAssertEqual(split.countedMinor, 2_000)
        XCTAssertEqual(dinner.amountMinor, 2_000, "Rashad paid back, so 20 AZN counts")
        XCTAssertNil(sent.values.first { $0.kind == "entry" && ($0.d["amount"] as? Int) == 1_234 }?.d["split"], "a normal entry has no split key")
    }

    func testWebsiteSplitIsUnderstood() throws {
        let (a, sa) = makeStore()
        let ctx = a.context
        let records: [String: CloudRecord] = [
            "w-1": CloudRecord(kind: "wallet", d: ["name": "ABB", "kind": "card", "open": 42_050, "hidden": false, "order": 0]),
            "e-1": CloudRecord(kind: "entry", d: ["date": "2026-12-05", "time": "20:10", "type": "expense", "amount": 1_000, "wallet": "w-1", "to": NSNull(),
                                                 "category": "c-restaurant", "cur": "AZN", "orig": NSNull(), "merchant": "Firuzə", "note": "",
                                                 "settle": false, "friend": "", "source": "manual",
                                                 "split": ["paid": 3_000, "f": [["n": "Rashad", "a": 1_000, "s": "p"], ["n": "Elvin", "a": 1_000, "s": "p"]]]])
        ]
        copy(records, into: ctx, settings: sa)
        let e = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Entry>()).first)
        XCTAssertEqual(e.amountMinor, 1_000)
        XCTAssertEqual(e.split?.paidMinor, 3_000)
        XCTAssertEqual(e.split?.owedMinor, 0)
    }

    func testWebsiteRecordIsUnderstood() throws {
        let (a, sa) = makeStore()
        let ctx = a.context
        // As web/sync.js writes them.
        let records: [String: CloudRecord] = [
            "w-1": CloudRecord(kind: "wallet", d: ["name": "ABB", "kind": "card", "open": 42_050, "hidden": false, "order": 0]),
            "e-1": CloudRecord(kind: "entry", d: ["date": "2026-11-20", "time": "18:10", "type": "expense", "amount": 2_000, "wallet": "w-1", "to": NSNull(),
                                                 "category": "c-publicTransport", "cur": "AZN", "orig": NSNull(), "merchant": "BakuCard", "note": "",
                                                 "settle": false, "friend": "", "source": "manual"]),
            "s-1": CloudRecord(kind: "subscription", d: ["name": "Claude", "amount": 2_000, "cur": "USD", "day": 18, "wallet": "w-1", "category": "c-subscriptions",
                                                        "paid": ["2026-11": "2026-11-18"], "next": "2026-12-18", "last": "2026-11-18", "active": true])
        ]
        copy(records, into: ctx, settings: sa)
        let e = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Entry>()).first)
        XCTAssertEqual(e.amountMinor, 2_000)
        XCTAssertEqual(e.category?.systemKey, "publicTransport")
        XCTAssertEqual(e.wallet?.name, "ABB")
        XCTAssertEqual(e.title, "BakuCard")
        XCTAssertEqual(CloudRecords.dayF.string(from: e.date), "2026-11-20")
        XCTAssertEqual(CloudRecords.timeF.string(from: e.date), "18:10")
        let s = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Subscription>()).first)
        XCTAssertEqual(s.amountMinor, 2_000)
        XCTAssertEqual(CloudRecords.dayF.string(from: s.nextDueDate), "2026-12-18")
    }
}
