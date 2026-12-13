import XCTest
import UIKit
import SwiftData
import BudgetKit
@testable import Budget

/// Tests for the database rules, run on an iPhone simulator in the cloud build.
@MainActor
final class AppTests: XCTestCase {
    var store: AppDatabase!
    var context: ModelContext { store.context }
    var settings: AppSettings!

    override func setUp() async throws {
        store = AppDatabase(inMemory: true)
        settings = AppSettings(defaults: UserDefaults(suiteName: "tests-\(UUID().uuidString)")!)
        L.setLanguage(.en)
    }

    private func makeWallets() -> (Wallet, Wallet, Wallet) {
        let kapital = Wallet(name: "Kapital Bank", kind: .card, startingBalanceMinor: 100_000, sortOrder: 0, cardMatch: "Kapital")
        let abb = Wallet(name: "ABB", kind: .card, startingBalanceMinor: 50_000, sortOrder: 1, cardMatch: "ABB, 4821")
        let cash = Wallet(name: "Cash", kind: .cash, startingBalanceMinor: 2_000, sortOrder: 2)
        [kapital, abb, cash].forEach { context.insert($0) }
        try? context.save()
        return (kapital, abb, cash)
    }

    func testCategoriesAreSeeded() {
        let all = EntryService.categories(context)
        XCTAssertEqual(all.count, 29)
        XCTAssertNotNil(EntryService.category(key: "bankFees", context))
        XCTAssertNotNil(EntryService.category(key: "publicTransport", context))
        XCTAssertNotNil(EntryService.category(key: "car", context))
    }

    func testNewBuiltInsReachOldInstalls() {
        // An install from before: no Taxi, Sport … but the person made "Fitness" themselves.
        for c in EntryService.categories(context, includeArchived: true) where Seed.addedLater[c.systemKey ?? ""] != nil {
            context.delete(c)
        }
        let fitness = Category(systemKey: nil, customName: "Fitness", kind: .expense, icon: "ph-barbell", colorHex: "2B9348", sortOrder: 40)
        context.insert(fitness)
        try? context.save()

        Seed.addNewBuiltIns(context)
        XCTAssertNotNil(EntryService.category(key: "taxi", context)?.systemKey)
        XCTAssertNotNil(EntryService.category(key: "cashbackInterest", context)?.systemKey)
        // No second Sport next to their Fitness; gym payments go to Fitness.
        XCTAssertEqual(EntryService.category(key: "sport", context)?.id, fitness.id)
        XCTAssertEqual(EntryService.categories(context).count, 29)
        // Running it again adds nothing.
        Seed.addNewBuiltIns(context)
        XCTAssertEqual(EntryService.categories(context).count, 29)
    }

    func testCategoryIconsAreBundledAndUsed() {
        let names = CategoryIcons.groups.flatMap(\.icons)
        XCTAssertGreaterThan(names.count, 100)
        for n in names { XCTAssertNotNil(UIImage(named: n), "missing icon image \(n)") }
        for c in EntryService.categories(context) { XCTAssertTrue(names.contains(c.icon), "\(c.icon) is not in the icon set") }
        for v in CategoryIcons.fromSymbol.values { XCTAssertTrue(names.contains(v)) }
    }

    func testTransferIsNotSpendingAndMovesMoney() {
        let (_, abb, cash) = makeWallets()
        let atm = Entry(date: Date(), kind: .transfer, amountMinor: 10_000, wallet: abb, category: nil)
        atm.toWallet = cash
        context.insert(atm)
        let fee = Entry(date: Date(), kind: .expense, amountMinor: 50, wallet: abb, category: EntryService.category(key: "bankFees", context))
        context.insert(fee)
        try? context.save()

        XCTAssertEqual(abb.balanceMinor, 50_000 - 10_000 - 50)
        XCTAssertEqual(cash.balanceMinor, 2_000 + 10_000)
        let month = Period.containing(Date(), kind: .month)
        XCTAssertEqual(EntryService.spentMinor(in: month, context), 50, "Only the fee counts as spending")
        XCTAssertEqual(atm.title, "Cash from ATM")
    }

    func testApplePayCaptureUsesCardAndCategory() throws {
        let (kapital, abb, _) = makeWallets()
        let r1 = try EntryService.capturePayment(amountText: "₼12.50", merchant: "BRAVO SUPERMARKET", card: "ABB Visa •••• 4821", context, settings: settings)
        guard case .recorded(let e1) = r1 else { return XCTFail("should record") }
        XCTAssertEqual(e1.amountMinor, 1250)
        XCTAssertEqual(e1.wallet?.id, abb.id)
        XCTAssertEqual(e1.category?.systemKey, "groceries")
        XCTAssertEqual(e1.source, .applePay)

        let r2 = try EntryService.capturePayment(amountText: "5,00 AZN", merchant: "Coffee Moffie", card: "Kapital Bank Mastercard", context, settings: settings)
        guard case .recorded(let e2) = r2 else { return XCTFail("should record") }
        XCTAssertEqual(e2.wallet?.id, kapital.id)
        XCTAssertEqual(e2.category?.systemKey, "restaurant")
    }

    func testBirbankScreenshotImport() throws {
        let (_, abb, _) = makeWallets()
        let birbank = Wallet(name: "Birbank", kind: .card, startingBalanceMinor: 0, sortOrder: 3)
        context.insert(birbank)
        abb.cardMatch = "ABB, 7603"
        let cal = Calendar.budget()
        let at = { (d: Int, h: Int, m: Int) in cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))! }
        // Apple Pay already saved the fuel.
        let fuel = Entry(date: at(12, 23, 41), kind: .expense, amountMinor: 5000, wallet: birbank, category: nil, source: .applePay)
        context.insert(fuel)
        try context.save()

        let lines = [
            "Purchase Yesterday, 23:40", "PAN: 416973******3865", "Amount: 50.0 AZN", "Azpetrol", "Balance: 87.24 AZN",
            "Purchase Yesterday, 20:03", "PAN: 416973******3865", "Amount: 2.2 AZN", "TURAN MARKET", "Balance: 137.24 AZN",
            "Card to Card Yesterday, 19:08", "PAN: 416973******3865", "Amount: 20.0 AZN", "Transfer from • 7603", "Balance: 148.44 AZN",
            "Transport payment Yesterday, 13:19", "Bus No. 67", "Fare: 0.60 AZN", "Payment date: 12.12.2026 13:14", "Balance: 128.44 AZN",
        ]
        let payments = BankNotificationParser.parse(lines: lines, reference: at(13, 9, 50), calendar: cal).payments
        XCTAssertEqual(BankImportService.defaultWallet(card: "3865", context)?.id, birbank.id)
        let first = BankImportService.matches(payments, context)
        XCTAssertEqual(first, [.recorded(fuel.id), .new, .new, .new])

        for (p, m) in zip(payments, first) {
            if m == .new { BankImportService.save(p, merchant: p.merchant, amountMinor: p.amountMinor, wallet: birbank, context, settings: settings) }
            else { BankImportService.link(p, to: fuel.id, merchant: p.merchant, context) }
        }
        BankImportService.remember(card: "3865", on: birbank)
        try context.save()
        XCTAssertEqual(fuel.merchant, "Azpetrol")
        XCTAssertTrue(birbank.cardMatch.contains("3865"))

        let all = try context.fetch(FetchDescriptor<Entry>())
        XCTAssertEqual(all.count, 4)
        let bus = all.first { $0.merchant == "Bus 67" }
        XCTAssertEqual(bus?.category?.systemKey, "publicTransport")
        XCTAssertEqual(bus?.source, .sms)
        // Money from the ABB card (•7603) is a transfer between own wallets, not income.
        let transfer = all.first { $0.kind == .transfer }
        XCTAssertEqual(transfer?.wallet?.id, abb.id)
        XCTAssertEqual(transfer?.toWallet?.id, birbank.id)
        XCTAssertEqual(transfer?.amountMinor, 2000)

        // The same screenshot again adds nothing.
        let again = BankImportService.matches(payments, context)
        XCTAssertFalse(again.contains(.new))
    }

    func testDuplicateCaptureIsIgnored() throws {
        _ = makeWallets()
        _ = try EntryService.capturePayment(amountText: "20", merchant: "Wolt", card: "Kapital", context, settings: settings)
        let again = try EntryService.capturePayment(amountText: "20", merchant: "Wolt", card: "Kapital", context, settings: settings)
        guard case .duplicate = again else { return XCTFail("should be a duplicate") }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Entry>()), 1)
    }

    func testForeignCaptureIsConverted() throws {
        _ = makeWallets()
        let r = try EntryService.capturePayment(amountText: "$20.00", merchant: "CLAUDE.AI", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.originalAmountMinor, 2000)
        XCTAssertEqual(e.originalCurrency, "USD")
        XCTAssertEqual(e.amountMinor, 3400)
        XCTAssertFalse(e.needsAZNCheck, "converted with the app's rate, no check needed")
    }

    func testForeignCaptureWithoutRateIsFlagged() throws {
        _ = makeWallets()
        let r = try EntryService.capturePayment(amountText: "10.00 CHF", merchant: "SBB", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.originalCurrency, "CHF")
        XCTAssertTrue(e.needsAZNCheck)
    }

    func testBankNameNextToAmountIsAZN() throws {
        _ = makeWallets()
        let r = try EntryService.capturePayment(amountText: "0.89 ABB", merchant: "Al Market", card: "Kapital Bank", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.amountMinor, 89)
        XCTAssertNil(e.originalCurrency)
        XCTAssertFalse(e.needsAZNCheck)
    }

    func testRepairFakeCurrencies() throws {
        let e = Entry(date: Date(), kind: .expense, amountMinor: 89, wallet: nil, category: nil, source: .applePay)
        e.originalAmountMinor = 89; e.originalCurrency = "ABB"; e.needsAZNCheck = true
        let usd = Entry(date: Date(), kind: .expense, amountMinor: 3400, wallet: nil, category: nil, source: .applePay)
        usd.originalAmountMinor = 2000; usd.originalCurrency = "USD"; usd.needsAZNCheck = true
        context.insert(e); context.insert(usd)
        EntryService.repairFakeCurrencies(context)
        XCTAssertNil(e.originalCurrency)
        XCTAssertFalse(e.needsAZNCheck)
        XCTAssertEqual(e.amountMinor, 89)
        XCTAssertEqual(usd.originalCurrency, "USD")
        XCTAssertTrue(usd.needsAZNCheck)
    }

    func testDoubledMerchantNameIsCategorized() throws {
        _ = makeWallets()
        let r = try EntryService.capturePayment(amountText: "4.50", merchant: "KafeKafe", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.merchant, "Kafe")
        XCTAssertEqual(e.category?.systemKey, "restaurant")
    }

    func testRepairDoubledMerchants() throws {
        let other = try XCTUnwrap(EntryService.category(key: "other", context))
        let shopping = try XCTUnwrap(EntryService.category(key: "shopping", context))
        let kafe = Entry(date: Date(), kind: .expense, amountMinor: 450, wallet: nil, category: other, source: .applePay)
        kafe.merchant = "KafeKafe"
        let kiosk = Entry(date: Date(), kind: .expense, amountMinor: 120, wallet: nil, category: shopping, source: .applePay)
        kiosk.merchant = "Kosk 98Kosk98"
        let typed = Entry(date: Date(), kind: .expense, amountMinor: 100, wallet: nil, category: other, source: .manual)
        typed.merchant = "KafeKafe"
        [kafe, kiosk, typed].forEach { context.insert($0) }
        EntryService.repairDoubledMerchants(context)
        XCTAssertEqual(kafe.merchant, "Kafe")
        XCTAssertEqual(kafe.category?.systemKey, "restaurant")
        XCTAssertEqual(kiosk.merchant, "Kosk 98")
        XCTAssertEqual(kiosk.category?.systemKey, "shopping", "a category the person picked stays")
        XCTAssertEqual(typed.merchant, "KafeKafe", "names typed by hand are left alone")
    }

    func testRepairDoubledMerchantRules() throws {
        _ = makeWallets()
        let groceries = try XCTUnwrap(EntryService.category(key: "groceries", context))
        // Yesterday the person picked Groceries for "KafeKafe"; the rule was saved under the doubled name.
        context.insert(MerchantRule(merchantKey: "kafekafe", category: groceries))
        let old = Entry(date: Date(), kind: .expense, amountMinor: 300, wallet: nil,
                        category: EntryService.category(key: "other", context), source: .applePay)
        old.merchant = "KafeKafe"
        context.insert(old)
        try context.save()
        EntryService.repairDoubledMerchants(context)
        let keys = try context.fetch(FetchDescriptor<MerchantRule>()).map(\.merchantKey)
        XCTAssertEqual(keys, ["kafe"])
        XCTAssertEqual(old.category?.systemKey, "groceries")
        let r = try EntryService.capturePayment(amountText: "2.00", merchant: "KafeKafe", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.category?.systemKey, "groceries")
    }

    func testLearningMerchantCategory() throws {
        _ = makeWallets()
        let shopping = try XCTUnwrap(EntryService.category(key: "shopping", context))
        EntryService.learn(merchant: "Bravo", category: shopping, context)
        let r = try EntryService.capturePayment(amountText: "9.99", merchant: "BRAVO", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.category?.id, shopping.id)
    }

    func testCaptureSuggestsSubscription() throws {
        let (kapital, _, _) = makeWallets()
        let due = SubscriptionSchedule.firstDue(billingDay: Calendar.budget().component(.day, from: Date()), onOrAfter: Date())
        let sub = Subscription(name: "Claude", amountMinor: 2000, currency: "USD", billingDay: 1, nextDueDate: due, wallet: kapital,
                               category: EntryService.category(key: "subscriptions", context))
        context.insert(sub)
        let r = try EntryService.capturePayment(amountText: "20 USD", merchant: "CLAUDE.AI SUBSCRIPTION", card: "Kapital", context, settings: settings)
        guard case .recorded(let e) = r else { return XCTFail("should record") }
        XCTAssertEqual(e.suggestedSubscriptionID, sub.id)

        EntryService.markPaid(sub, wallet: kapital, aznMinor: e.amountMinor, existing: e, context)
        XCTAssertNil(e.suggestedSubscriptionID)
        XCTAssertNotNil(sub.lastPaidDate)
        XCTAssertGreaterThan(sub.nextDueDate, due)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Entry>()), 1, "Marking paid from a capture must not add a second entry")
    }

    func testMarkPaidRecordsOnlyThen() throws {
        let (kapital, _, _) = makeWallets()
        let sub = Subscription(name: "Netflix", amountMinor: 999, currency: "USD", billingDay: 14, nextDueDate: Date(), wallet: kapital, category: nil)
        context.insert(sub)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Entry>()), 0)
        let e = EntryService.markPaid(sub, wallet: kapital, aznMinor: 1720, context)
        XCTAssertEqual(e.amountMinor, 1720)
        XCTAssertEqual(e.originalAmountMinor, 999)
        XCTAssertEqual(e.category?.systemKey, "subscriptions")
        XCTAssertEqual(e.source, .subscription)
    }

    func testDeleteAndUndo() throws {
        let (kapital, _, _) = makeWallets()
        let e = Entry(date: Date(), kind: .expense, amountMinor: 700, wallet: kapital, category: EntryService.category(key: "restaurant", context))
        e.merchant = "Mado"
        context.insert(e)
        try context.save()
        let undo = UndoCenter()
        EntryService.delete([e], context, undo: undo)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Entry>()), 0)
        undo.performUndo()
        let back = try context.fetch(FetchDescriptor<Entry>())
        XCTAssertEqual(back.count, 1)
        XCTAssertEqual(back.first?.merchant, "Mado")
        XCTAssertEqual(back.first?.wallet?.id, kapital.id)
        XCTAssertEqual(back.first?.category?.systemKey, "restaurant")
    }

    func testAllLanguagesHaveTheSameKeys() throws {
        func keys(_ lang: String) throws -> Set<String> {
            let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: lang))
            let dict = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
            return Set(dict.keys)
        }
        let en = try keys("en")
        XCTAssertGreaterThan(en.count, 200)
        XCTAssertEqual(try keys("az"), en)
        XCTAssertEqual(try keys("ru"), en)
    }

    /// Dates follow the language picked in the app, with names written out by the app itself.
    func testDatesUseAppLanguage() {
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 19; c.hour = 12
        let thu = Calendar.budget().date(from: c)!
        var e = DateComponents(); e.year = 2026; e.month = 11; e.day = 23; e.hour = 12
        let mon = Calendar.budget().date(from: e)!

        L.setLanguage(.az)
        XCTAssertEqual(L.capitalized(L.fullDate(thu)), "Cümə axşamı, 19 noyabr")
        XCTAssertEqual(L.shortDay(thu), "19 noy")
        XCTAssertEqual(L.monthYear(thu), "Noyabr 2026")
        XCTAssertEqual(L.dayRange(thu, mon), "19–23 noy")

        L.setLanguage(.ru)
        XCTAssertEqual(L.capitalized(L.fullDate(thu)), "Четверг, 19 ноября")
        XCTAssertEqual(L.shortDay(thu), "19 нояб.")
        XCTAssertEqual(L.monthYear(thu), "Ноябрь 2026")

        L.setLanguage(.en)
        XCTAssertEqual(L.fullDate(thu), "Thursday, 19 November")
        XCTAssertEqual(L.shortDay(thu), "19 Nov")
        XCTAssertEqual(L.shortWeekday(thu), "Thu")
    }

    // MARK: Split with friends (Anar's example: 30 AZN, Rashad and Elvin owe 10 AZN each)

    private func dinner(_ wallet: Wallet) throws -> Entry {
        let e = Entry(date: Date().addingTimeInterval(-3_600), kind: .expense, amountMinor: 3_000, wallet: wallet,
                      category: EntryService.category(key: "restaurant", context))
        e.merchant = "Firuzə"
        e.split = SplitBill(paidMinor: 3_000, friends: [.init(name: "Rashad", amountMinor: 1_000), .init(name: "Elvin", amountMinor: 1_000)])
        context.insert(e)
        try context.save()
        return e
    }

    func testSplitCountsFullAmountUntilPaidBack() throws {
        let (kapital, _, cash) = makeWallets()
        let e = try dinner(kapital)
        XCTAssertEqual(e.amountMinor, 3_000)
        XCTAssertEqual(SplitService.owedTotal([e]), 2_000)

        // Rashad pays back on the same card: the expense gets smaller, no income, no extra entry.
        _ = SplitService.markPaidBack(e, friend: 0, into: kapital, context)
        XCTAssertEqual(e.amountMinor, 2_000)
        XCTAssertEqual(kapital.balanceMinor, 100_000 - 2_000)

        // Elvin pays back in cash: the card stays at 30 out and 10 back, cash gets 10 AZN.
        let undo = SplitService.markPaidBack(e, friend: 1, into: cash, context)
        XCTAssertEqual(e.amountMinor, 1_000, "the record ends at my own 10 AZN")
        XCTAssertEqual(kapital.balanceMinor, 100_000 - 3_000 + 1_000)
        XCTAssertEqual(cash.balanceMinor, 2_000 + 1_000)
        XCTAssertEqual(EntryService.incomeMinor(in: Period.containing(Date(), kind: .month), context), 0, "paybacks are not income")
        XCTAssertEqual(SplitService.owedTotal([e]), 0)

        undo()
        XCTAssertEqual(e.amountMinor, 2_000)
        XCTAssertEqual(cash.balanceMinor, 2_000)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Entry>()), 1)
    }

    func testForgivenStaysSpending() throws {
        let (kapital, _, _) = makeWallets()
        let e = try dinner(kapital)
        _ = SplitService.forgive(e, friend: 1, context)
        XCTAssertEqual(e.amountMinor, 3_000)
        XCTAssertEqual(SplitService.owedTotal([e]), 1_000)
    }

    func testIncomingPaymentLinkedAsPayback() throws {
        let (kapital, abb, _) = makeWallets()
        let e = try dinner(kapital)
        let inc = Entry(date: Date(), kind: .income, amountMinor: 1_000, wallet: abb, category: EntryService.otherCategory(for: .income, context))
        inc.merchant = "E. Mammadov"
        context.insert(inc)
        try context.save()

        let all = try context.fetch(FetchDescriptor<Entry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
        let sug = try XCTUnwrap(SplitService.suggestion(all))
        XCTAssertEqual(sug.income.id, inc.id)

        _ = SplitService.link(income: inc, to: sug.owed.entry, friend: sug.owed.index, context)
        XCTAssertEqual(e.amountMinor, 2_000)
        XCTAssertEqual(inc.kind, .transfer, "money into another card becomes a transfer from the card that paid")
        XCTAssertEqual(EntryService.incomeMinor(in: Period.containing(Date(), kind: .month), context), 0)
        XCTAssertEqual(kapital.balanceMinor, 100_000 - 3_000)
        XCTAssertEqual(abb.balanceMinor, 50_000 + 1_000)
    }
}
