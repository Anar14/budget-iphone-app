import XCTest
@testable import BudgetKit

final class MoneyTests: XCTestCase {
    func testFormatting() {
        XCTAssertEqual(MoneyFormat.number(124050), "1,240.50")
        XCTAssertEqual(MoneyFormat.amount(-1250, signed: true), "−12.50 AZN")
        XCTAssertEqual(MoneyFormat.amount(150000, signed: true), "+1,500.00 AZN")
        XCTAssertEqual(MoneyFormat.number(124050, style: .european), "1\u{202F}240,50")
        XCTAssertEqual(MoneyFormat.number(61230, fraction: 0), "612")
        XCTAssertEqual(MoneyFormat.number(61250, fraction: 0), "613")
        XCTAssertEqual(MoneyFormat.number(5, currency: "AZN"), "0.05")
        XCTAssertEqual(MoneyFormat.plain(123456789), "1234567.89")
        XCTAssertEqual(MoneyFormat.number(1000000000), "10,000,000.00")
    }

    func testRates() {
        let r = ExchangeRates.defaults
        XCTAssertEqual(r.toAZN(minor: 2000, currency: "USD"), 3400)
        XCTAssertEqual(r.toAZN(minor: 1250, currency: "AZN"), 1250)
        XCTAssertNil(r.toAZN(minor: 100, currency: "XYZ"))
    }
}

final class AmountParserTests: XCTestCase {
    func check(_ s: String, _ minor: Int, _ cur: String?, negative: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let r = AmountParser.parse(s)
        XCTAssertEqual(r?.minor, minor, s, file: file, line: line)
        XCTAssertEqual(r?.currency, cur, s, file: file, line: line)
        XCTAssertEqual(r?.isNegative, negative, s, file: file, line: line)
    }

    func testCommonForms() {
        check("12.50", 1250, nil)
        check("12,50", 1250, nil)
        check("12,5", 1250, nil)
        check("₼12.50", 1250, "AZN")
        check("AZN 1 234,56", 123456, "AZN")
        check("1,234.56 AZN", 123456, "AZN")
        check("1.234,56 €", 123456, "EUR")
        check("$9.99", 999, "USD")
        check("-18.50", 1850, nil, negative: true)
        check("1,234", 123400, nil)
        check("0,500", 50, nil)
        check("20 USD", 2000, "USD")
        check("US$20.00", 2000, "USD")
        check("1 500", 150000, nil)
        check("12 man", 1200, "AZN")
        check("12,50 man.", 1250, "AZN")
    }

    func testBankNamesAreNotCurrencies() {
        // Kapital Bank / ABB cards in Wallet: the bank name is not a currency.
        check("0.89 ABB", 89, nil)
        check("ABB 0,89", 89, nil)
        check("0.89 ABB AZN", 89, "AZN")
        check("0.89 ABB USD", 89, "USD")
        XCTAssertFalse(Currency.isKnown("ABB"))
        XCTAssertTrue(Currency.isKnown("CHF"))
    }

    func testRejectsNonsense() {
        XCTAssertNil(AmountParser.parse(""))
        XCTAssertNil(AmountParser.parse("abc"))
    }
}

final class PeriodTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = s.count > 10 ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd"
        return f.date(from: s)!
    }

    func testWeekStartsMonday() {
        // Thursday 17 December 2026
        let p = Period.containing(date("2026-12-17 15:00"), kind: .week, calendar: cal)
        XCTAssertEqual(p.start, date("2026-12-14"))
        XCTAssertEqual(p.end, date("2026-12-21"))
        // A Sunday belongs to the week that started on the Monday before.
        let s = Period.containing(date("2026-12-20 23:00"), kind: .week, calendar: cal)
        XCTAssertEqual(s.start, date("2026-12-14"))
        // Monday starts a new week.
        let m = Period.containing(date("2026-12-21 00:30"), kind: .week, calendar: cal)
        XCTAssertEqual(m.start, date("2026-12-21"))
    }

    func testMonthAndShift() {
        let p = Period.containing(date("2026-12-17"), kind: .month, calendar: cal)
        XCTAssertEqual(p.start, date("2026-12-01"))
        XCTAssertEqual(p.end, date("2027-01-01"))
        XCTAssertEqual(p.shifted(by: -1, calendar: cal).start, date("2026-11-01"))
        XCTAssertEqual(p.days(calendar: cal).count, 31)
        XCTAssertEqual(p.elapsedDays(today: date("2026-12-17 10:00"), calendar: cal), 17)
        let w = Period.containing(date("2026-12-17"), kind: .week, calendar: cal)
        XCTAssertEqual(w.shifted(by: 1, calendar: cal).start, date("2026-12-21"))
    }

    func testSafeToSpend() {
        let r = SafeToSpend.perDay(budgetMinor: 120000, spentThisMonthMinor: 61230, today: date("2026-12-17 12:00"), calendar: cal)
        XCTAssertEqual(r.daysLeft, 15)
        XCTAssertEqual(r.perDayMinor, (120000 - 61230) / 15)
    }
}

final class CSVTests: XCTestCase {
    func testQuotesAndNewlines() {
        let rows = CSV.parse("a,b,c\r\n\"x, y\",\"he said \"\"hi\"\"\",\"line1\nline2\"\r\n")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[1], ["x, y", "he said \"hi\"", "line1\nline2"])
    }

    func testSemicolonAndBOM() {
        let rows = CSV.parse("\u{FEFF}a;b\n1;2\n")
        XCTAssertEqual(rows, [["a", "b"], ["1", "2"]])
    }

    func testRoundTrip() {
        let table = [["Date", "Note"], ["2026-12-01", "Coffee, large \"to go\""]]
        XCTAssertEqual(CSV.parse(CSV.write(table)), table)
    }
}

final class SpendeeTests: XCTestCase {
    let sample = """
    Date,Wallet,Type,Category,Amount,Currency,Note,Labels,Author
    2026-11-28 14:30:00,Main Wallet,Expense,Food & Drink,-18.50,AZN,Lunch at cafe,dining,User
    2026-11-28 09:00:00,Main Wallet,Income,Salary,1500,AZN,,,User
    2026-11-27 20:00:00,Main Wallet,Expense,Groceries,"-1,234.50",AZN,Bravo,"food,weekly",User
    bad-date,Main Wallet,Expense,Groceries,-5,AZN,,,User
    2026-11-26 10:00:00,Main Wallet,Transfer,,-100,AZN,,,User
    2026-11-25 10:00:00,Main Wallet,Expense,Shopping,-9.99,USD,AliExpress,,User
    """

    func testParse() throws {
        let r = try SpendeeImporter.parse(text: sample, timeZone: TimeZone(identifier: "Asia/Baku")!)
        XCTAssertEqual(r.rows.count, 4)
        XCTAssertEqual(r.problems.count, 2)
        XCTAssertEqual(r.rows[0].kind, .expense)
        XCTAssertEqual(r.rows[0].amountMinor, 1850)
        XCTAssertEqual(r.rows[0].labels, ["dining"])
        XCTAssertEqual(r.rows[1].kind, .income)
        XCTAssertEqual(r.rows[2].amountMinor, 123450)
        XCTAssertEqual(r.rows[2].labels, ["food", "weekly"])
        XCTAssertEqual(r.rows[3].currency, "USD")
        XCTAssertEqual(r.total(.expense)["AZN"], 1850 + 123450)
        XCTAssertEqual(r.wallets, ["Main Wallet"])
        XCTAssertEqual(r.categories.count, 4)
    }

    /// The newer Spendee layout: date only, "Amount (AZN)", "Account/Label", no Wallet or Currency.
    func testNewerLayout() throws {
        let text = "\u{FEFF}Date,Category,Note,Account/Label,Type,Amount (AZN)\r\n"
            + "2026-10-30,Food & Drink,Bulku,,Expense,-1.74\r\n"
            + "2026-11-01,Car,Maşın yumaq,,Expense,-1.00\r\n"
            + "2026-11-02,Grocery,Atistirmaliq al market,Visa Classic debit,Expense,-1.20\r\n"
            + "2026-11-03,Healthcare,Аптека,Birbank Cashback,Expense,-12.40\r\n"
            + "2026-11-05,Other,Maaş,,Income,850.00\r\n"
        let tz = TimeZone(identifier: "Asia/Baku")!
        let r = try SpendeeImporter.parse(text: text, timeZone: tz)
        XCTAssertEqual(r.problems.count, 0)
        XCTAssertEqual(r.rows.count, 5)
        XCTAssertEqual(r.rows[0].amountMinor, 174)
        XCTAssertEqual(r.rows[0].currency, "AZN")
        XCTAssertEqual(r.rows[0].wallet, "")
        XCTAssertEqual(r.rows[2].wallet, "Visa Classic debit")
        XCTAssertEqual(r.rows[3].note, "Аптека")
        XCTAssertEqual(r.rows[4].kind, .income)
        XCTAssertEqual(r.wallets, ["", "Birbank Cashback", "Visa Classic debit"])
        // Date-only rows stay on the same calendar day.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        XCTAssertEqual(cal.component(.day, from: r.rows[0].date), 30)
        XCTAssertEqual(cal.component(.hour, from: r.rows[0].date), 12)
    }

    func testMissingColumns() {
        XCTAssertThrowsError(try SpendeeImporter.parse(text: "Foo,Bar\n1,2"))
    }

    func testCategorySuggestions() {
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Food & Drink", kind: .expense), "restaurant")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Groceries", kind: .expense), "groceries")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Transport", kind: .expense), "publicTransport")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Car", kind: .expense), "car")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Salary", kind: .income), "salary")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Something odd", kind: .expense), "other")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Grocery", kind: .expense), "groceries")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Healthcare", kind: .expense), "health")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Public transport", kind: .expense), "publicTransport")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Subscriptions", kind: .expense), "subscriptions")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Gifts", kind: .expense), "gifts")
        XCTAssertEqual(SpendeeCategoryMatcher.suggest("Family & Personal", kind: .expense), "other")
    }
}

final class CategorizerTests: XCTestCase {
    func testNormalizer() {
        XCTAssertEqual(MerchantNormalizer.key("BRAVO SUPERMARKET #12, Baku"), "bravo supermarket")
        XCTAssertEqual(MerchantNormalizer.key("Azərişıq"), "azerisiq")
        XCTAssertEqual(MerchantNormalizer.key("Araz Market"), "araz")
    }

    func testDoubledMerchantNames() {
        XCTAssertEqual(MerchantNormalizer.undoubled("KafeKafe"), "Kafe")
        XCTAssertEqual(MerchantNormalizer.undoubled("Kosk 98Kosk98"), "Kosk 98")
        XCTAssertEqual(MerchantNormalizer.undoubled("Bravo Bravo"), "Bravo")
        XCTAssertEqual(MerchantNormalizer.undoubled(" Wolt\nWolt "), "Wolt")
        XCTAssertEqual(MerchantNormalizer.undoubled("Bravo Supermarket"), "Bravo Supermarket")
        XCTAssertEqual(MerchantNormalizer.undoubled("Bonbon"), "Bonbon")
        XCTAssertEqual(MerchantNormalizer.undoubled("Coffee Moffie"), "Coffee Moffie")
        XCTAssertEqual(MerchantNormalizer.undoubled("AAAA"), "AAAA")
        XCTAssertEqual(MerchantNormalizer.undoubled(""), "")
        let cat = MerchantCategorizer()
        XCTAssertEqual(cat.suggest(merchant: MerchantNormalizer.undoubled("KafeKafe")), .system("restaurant"))
    }

    func testBuiltIn() {
        let c = MerchantCategorizer()
        XCTAssertEqual(c.suggest(merchant: "Bravo"), .system("groceries"))
        XCTAssertEqual(c.suggest(merchant: "WOLT"), .system("restaurant"))
        XCTAssertEqual(c.suggest(merchant: "Bolt Food"), .system("restaurant"))
        XCTAssertEqual(c.suggest(merchant: "Bolt"), .system("taxi"))
        XCTAssertEqual(c.suggest(merchant: "BakuCard"), .system("publicTransport"))
        XCTAssertEqual(c.suggest(merchant: "AZERCELL"), .system("mobileInternet"))
        XCTAssertEqual(c.suggest(merchant: "GOLDS GYM"), .system("sport"))
        XCTAssertEqual(c.suggest(merchant: "AZPETROL 15"), .system("car"))
        XCTAssertEqual(c.suggest(merchant: "CLAUDE.AI SUBSCRIPTION"), .system("subscriptions"))
        XCTAssertNil(c.suggest(merchant: "Unknown Place"))
        XCTAssertNil(c.suggest(merchant: ""))
    }

    func testWiderShopList() {
        let c = MerchantCategorizer()
        XCTAssertEqual(c.suggest(merchant: "IST PETROL MMC"), .system("car"))
        XCTAssertEqual(c.suggest(merchant: "SOCAR PETROLEUM AQS 41"), .system("car"))
        XCTAssertEqual(c.suggest(merchant: "AZPARKING"), .system("car"))
        XCTAssertEqual(c.suggest(merchant: "Al Market"), .system("groceries"))
        XCTAssertEqual(c.suggest(merchant: "Zeytun Aptek 5"), .system("health"))
        XCTAssertEqual(c.suggest(merchant: "Embawood"), .system("home"))
        XCTAssertEqual(c.suggest(merchant: "iTicket.az"), .system("entertainment"))
        XCTAssertEqual(c.suggest(merchant: "Libraff"), .system("education"))
        XCTAssertEqual(c.suggest(merchant: "АПТЕКА 36"), .system("health"))
        // Longer words win: Amazon Prime is a subscription, Amazon is shopping.
        XCTAssertEqual(c.suggest(merchant: "AMAZON PRIME"), .system("subscriptions"))
        XCTAssertEqual(c.suggest(merchant: "AMAZON.COM"), .system("shopping"))
        // The list is sorted longest first and has no empty words.
        let lengths = MerchantCategorizer.builtIn.map { $0.keyword.count }
        XCTAssertEqual(lengths, lengths.sorted(by: >))
        XCTAssertFalse(MerchantCategorizer.builtIn.contains { $0.keyword.count < 2 })
    }

    func testLearnedWins() {
        let c = MerchantCategorizer(learnedRules: ["bravo": "my-id"])
        XCTAssertEqual(c.suggest(merchant: "Bravo"), .learned("my-id"))
        XCTAssertEqual(c.suggest(merchant: "BRAVO Supermarket"), .learned("my-id"))
    }

    func testLearnedRuleIsTheWholeName() {
        let c = MerchantCategorizer(learnedRules: ["park bulvar": "shopping-id", "bravo supermarket": "groceries-id"])
        XCTAssertEqual(c.suggest(merchant: "Park Bulvar Mall"), .learned("shopping-id"))
        // Sharing only the first word isn't the same shop.
        XCTAssertEqual(c.suggest(merchant: "Park Cinema"), .system("entertainment"))
        XCTAssertNil(c.suggest(merchant: "Park Inn"))
        // A shorter name of the same shop still uses the rule.
        XCTAssertEqual(c.suggest(merchant: "BRAVO"), .learned("groceries-id"))
        XCTAssertEqual(c.suggest(merchant: "Bravo Supermarket Narimanov"), .learned("groceries-id"))
        // The longest matching rule wins.
        let d = MerchantCategorizer(learnedRules: ["bravo": "a", "bravo supermarket": "b"])
        XCTAssertEqual(d.suggest(merchant: "Bravo Supermarket 28 May"), .learned("b"))
        XCTAssertEqual(d.suggest(merchant: "Bravo Express"), .learned("a"))
    }

    func testAlwaysAsk() {
        let c = MerchantCategorizer(learnedRules: ["bravo": MerchantCategorizer.askMarker])
        XCTAssertEqual(c.suggest(merchant: "Bravo Supermarket"), .ask)
        XCTAssertEqual(c.suggest(merchant: "Wolt"), .system("restaurant"))
    }

    func testBuiltInMatchesWholeWords() {
        let c = MerchantCategorizer()
        XCTAssertNil(c.suggest(merchant: "METROPOL"))
        XCTAssertEqual(c.suggest(merchant: "Metro 28 May"), .system("publicTransport"))
        // An Apple Store purchase isn't a subscription; App Store bills are.
        XCTAssertNil(c.suggest(merchant: "Apple Store"))
        XCTAssertNil(c.suggest(merchant: "Apple cinnamon tea"))
        XCTAssertEqual(c.suggest(merchant: "APPLE.COM/BILL"), .system("subscriptions"))
        XCTAssertEqual(c.suggest(merchant: "Gold Apple"), .system("beauty"))
        // Common endings and long words glued to other text still match.
        XCTAssertEqual(c.suggest(merchant: "Aptekler"), .system("health"))
        XCTAssertEqual(c.suggest(merchant: "Supermarketi Narimanov"), .system("groceries"))
        XCTAssertEqual(c.suggest(merchant: "AZPETROLSTATION 4"), .system("car"))
        XCTAssertEqual(c.suggest(merchant: "OBAMA CAFE BAR"), .system("restaurant"))  // not Oba groceries
    }
}

final class MatchingTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    func testDuplicates() {
        let w = UUID()
        let a = DuplicateDetector.Candidate(id: UUID(), amountMinor: 1250, date: date("2026-12-17 13:40"), walletID: w)
        let b = DuplicateDetector.Candidate(id: UUID(), amountMinor: 1250, date: date("2026-12-17 15:00"), walletID: w)
        XCTAssertEqual(DuplicateDetector.findDuplicate(amountMinor: 1250, date: date("2026-12-17 13:45"), walletID: w, among: [a, b]), a.id)
        XCTAssertNil(DuplicateDetector.findDuplicate(amountMinor: 1250, date: date("2026-12-17 14:20"), walletID: w, among: [a, b]))
        XCTAssertNil(DuplicateDetector.findDuplicate(amountMinor: 1300, date: date("2026-12-17 13:41"), walletID: w, among: [a]))
        XCTAssertNil(DuplicateDetector.findDuplicate(amountMinor: 1250, date: date("2026-12-17 13:41"), walletID: UUID(), among: [a]))
    }

    func testSubscriptionDates() {
        // Billing day 31 in February moves to the 28th.
        let feb = SubscriptionSchedule.dueDate(billingDay: 31, inMonthOf: date("2027-02-10 10:00"), calendar: cal)
        XCTAssertEqual(feb, cal.startOfDay(for: date("2027-02-28 00:00")))
        let first = SubscriptionSchedule.firstDue(billingDay: 14, onOrAfter: date("2026-12-17 10:00"), calendar: cal)
        XCTAssertEqual(first, cal.startOfDay(for: date("2027-01-14 00:00")))
        let next = SubscriptionSchedule.nextDue(after: date("2026-12-18 00:00"), billingDay: 18, calendar: cal)
        XCTAssertEqual(next, cal.startOfDay(for: date("2027-01-18 00:00")))
        XCTAssertEqual(SubscriptionSchedule.status(due: date("2026-12-14 00:00"), today: date("2026-12-17 09:00"), calendar: cal), .overdue)
        XCTAssertEqual(SubscriptionSchedule.status(due: date("2026-12-17 00:00"), today: date("2026-12-17 09:00"), calendar: cal), .dueToday)
        XCTAssertEqual(SubscriptionSchedule.daysUntil(due: date("2026-12-18 00:00"), today: date("2026-12-17 23:00"), calendar: cal), 1)
        XCTAssertEqual(SubscriptionSchedule.reminderDate(due: date("2026-12-18 00:00"), calendar: cal), date("2026-12-17 10:00"))
    }

    func testSubscriptionMatcher() {
        XCTAssertTrue(SubscriptionMatcher.matches(subscriptionName: "Claude", subscriptionMinor: 2000, subscriptionCurrency: "USD",
                                                  merchant: "CLAUDE.AI SUBSCRIPTION", paymentMinor: 2000, paymentCurrency: "USD"))
        XCTAssertTrue(SubscriptionMatcher.matches(subscriptionName: "Netflix", subscriptionMinor: 999, subscriptionCurrency: "USD",
                                                  merchant: "Netflix.com", paymentMinor: 1720, paymentCurrency: "AZN"))
        XCTAssertFalse(SubscriptionMatcher.matches(subscriptionName: "Netflix", subscriptionMinor: 999, subscriptionCurrency: "USD",
                                                   merchant: "Bravo", paymentMinor: 999, paymentCurrency: "USD"))
        XCTAssertFalse(SubscriptionMatcher.matches(subscriptionName: "Phone", subscriptionMinor: 1500, subscriptionCurrency: "AZN",
                                                   merchant: "Phone shop", paymentMinor: 50000, paymentCurrency: "AZN"))
    }
}

final class ReportTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    func testMonthReport() {
        let entries = [
            ReportEntry(date: date("2026-12-01 10:00"), kind: .income, amountMinor: 150000, categoryID: "salary", merchant: ""),
            ReportEntry(date: date("2026-12-02 12:00"), kind: .expense, amountMinor: 18000, categoryID: "restaurant", merchant: "Wolt"),
            ReportEntry(date: date("2026-12-03 12:00"), kind: .expense, amountMinor: 15000, categoryID: "groceries", merchant: "Bravo"),
            ReportEntry(date: date("2026-12-04 12:00"), kind: .expense, amountMinor: 5000, categoryID: "groceries", merchant: "BRAVO"),
            ReportEntry(date: date("2026-12-04 13:00"), kind: .transfer, amountMinor: 10000, categoryID: nil, merchant: "ATM"),
            ReportEntry(date: date("2026-11-02 12:00"), kind: .expense, amountMinor: 10000, categoryID: "restaurant", merchant: "Wolt"),
            ReportEntry(date: date("2026-11-25 12:00"), kind: .expense, amountMinor: 99999, categoryID: "restaurant", merchant: "Late")
        ]
        let period = Period.containing(date("2026-12-10 10:00"), kind: .month, calendar: cal)
        let r = ReportBuilder.build(entries: entries, period: period, today: date("2026-12-10 10:00"), calendar: cal)
        XCTAssertEqual(r.spentMinor, 38000)
        XCTAssertEqual(r.incomeMinor, 150000)
        XCTAssertEqual(r.savedMinor, 112000)
        XCTAssertEqual(r.byCategory.first?.categoryID, "groceries")
        XCTAssertEqual(r.byCategory.first?.amountMinor, 20000)
        // Compared with 1–10 November only, so the late-November entry is left out.
        let restaurant = r.byCategory.first { $0.categoryID == "restaurant" }
        XCTAssertEqual(restaurant?.change ?? 0, 0.8, accuracy: 0.0001)
        XCTAssertEqual(r.topMerchants.first, MerchantTotal(name: "Bravo", amountMinor: 20000, visits: 2))
        XCTAssertEqual(r.bars.count, 31)
        XCTAssertEqual(r.dayCount, 10)
        XCTAssertEqual(r.dailyAverageMinor, 3800)
    }
}

final class ExportTests: XCTestCase {
    func testXLSXIsAZip() {
        let row = ExportRow(date: Date(timeIntervalSince1970: 0), type: "Expense", category: "Groceries & more <ok>", wallet: "Cash",
                            toWallet: "", amountMinor: -1250, originalAmountMinor: nil, originalCurrency: nil,
                            merchant: "Bravo", note: "", tags: "", source: "Manual")
        let data = Exporter.xlsx([row])
        XCTAssertEqual(Array(data.prefix(4)), [0x50, 0x4B, 0x03, 0x04])
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("Groceries &amp; more &lt;ok&gt;"))
        XCTAssertTrue(text.contains("<v>-12.50</v>"))
        // End of central directory record is present.
        XCTAssertTrue(data.suffix(22).starts(with: [0x50, 0x4B, 0x05, 0x06]))
    }

    func testCRC() {
        XCTAssertEqual(CRC32.checksum(Data("123456789".utf8)), 0xCBF43926)
    }

    func testColumnNames() {
        XCTAssertEqual(XLSXWriter.columnName(0), "A")
        XCTAssertEqual(XLSXWriter.columnName(25), "Z")
        XCTAssertEqual(XLSXWriter.columnName(26), "AA")
    }

    func testCSV() {
        let row = ExportRow(date: Date(timeIntervalSince1970: 0), type: "Expense", category: "Restaurant", wallet: "ABB",
                            toWallet: "", amountMinor: -3400, originalAmountMinor: 2000, originalCurrency: "USD",
                            merchant: "Claude", note: "a, b", tags: "", source: "Apple Pay")
        let text = String(decoding: Exporter.csv([row], timeZone: TimeZone(identifier: "UTC")!), as: UTF8.self)
        XCTAssertTrue(text.contains("1970-01-01,00:00,Expense,Restaurant,ABB,,-34.00,20.00,USD,Claude,\"a, b\",,Apple Pay"))
    }
}

final class AICategoryPromptTests: XCTestCase {
    let choices: [AICategoryPrompt.Choice] = [
        .init(id: "1", name: "Ərzaq", systemKey: "groceries"),
        .init(id: "2", name: "Restoran və kafe", systemKey: "restaurant"),
        .init(id: "3", name: "Digər", systemKey: "other"),
        .init(id: "4", name: "Balaca", systemKey: nil),
    ]

    func testPromptListsCategoriesExamplesAndShop() {
        let p = AICategoryPrompt.prompt(merchant: "  CHAYKHANA NAVRUZ ", choices: choices,
                                        examples: [.init(shop: "bravo", category: "Ərzaq")])
        XCTAssertTrue(p.contains("- Ərzaq\n- Restoran və kafe\n- Digər\n- Balaca"))
        XCTAssertTrue(p.contains("- bravo → Ərzaq"))
        XCTAssertTrue(p.hasSuffix("Shop: CHAYKHANA NAVRUZ"))
    }

    func testPromptWithoutExamplesHasNoExampleBlock() {
        let p = AICategoryPrompt.prompt(merchant: "X", choices: choices, examples: [])
        XCTAssertFalse(p.contains("How this person"))
    }

    func testExamplesAreCapped() {
        let many = (0..<50).map { AICategoryPrompt.Example(shop: "shop\($0)", category: "Ərzaq") }
        let p = AICategoryPrompt.prompt(merchant: "X", choices: choices, examples: many)
        XCTAssertEqual(p.components(separatedBy: "→").count - 1, AICategoryPrompt.maxExamples)
    }

    func testAnswerMatching() {
        XCTAssertEqual(AICategoryPrompt.choice(forAnswer: "Ərzaq", sure: true, in: choices)?.id, "1")
        XCTAssertEqual(AICategoryPrompt.choice(forAnswer: " erzaq.", sure: true, in: choices)?.id, "1")
        XCTAssertEqual(AICategoryPrompt.choice(forAnswer: "\"Restoran və kafe\"", sure: true, in: choices)?.id, "2")
        XCTAssertEqual(AICategoryPrompt.choice(forAnswer: "restaurant", sure: true, in: choices)?.id, "2")
        XCTAssertEqual(AICategoryPrompt.choice(forAnswer: "Balaca", sure: true, in: choices)?.id, "4")
    }

    func testUnsureOtherOrUnknownAnswersGiveNothing() {
        XCTAssertNil(AICategoryPrompt.choice(forAnswer: "Ərzaq", sure: false, in: choices))
        XCTAssertNil(AICategoryPrompt.choice(forAnswer: "Digər", sure: true, in: choices))
        XCTAssertNil(AICategoryPrompt.choice(forAnswer: "Travel", sure: true, in: choices))
        XCTAssertNil(AICategoryPrompt.choice(forAnswer: "", sure: true, in: choices))
    }

    func testUniqueKeepsFirstOfSameName() {
        let list = choices + [.init(id: "5", name: "erzaq ", systemKey: nil)]
        XCTAssertEqual(AICategoryPrompt.unique(list).map(\.id), ["1", "2", "3", "4"])
    }

    func testGeminiBodyLimitsTheAnswerToTheCategories() throws {
        let body = AICategoryPrompt.geminiBody(prompt: "Shop: X", labels: ["Ərzaq", "Digər"])
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: body))
        let config = body["generationConfig"] as? [String: Any]
        let schema = config?["responseSchema"] as? [String: Any]
        let props = schema?["properties"] as? [String: Any]
        let category = props?["category"] as? [String: Any]
        XCTAssertEqual(category?["enum"] as? [String], ["Ərzaq", "Digər"])
    }

    func testGeminiURL() {
        let url = AICategoryPrompt.geminiURL(key: "abc")
        XCTAssertEqual(url?.absoluteString, "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-lite:generateContent?key=abc")
    }

    func testGeminiAnswerParsing() throws {
        let json = #"{"candidates":[{"content":{"role":"model","parts":[{"text":"{\"category\": \"Ərzaq\", \"sure\": true}"}]}}]}"#
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let a = AICategoryPrompt.geminiAnswer(obj)
        XCTAssertEqual(a?.category, "Ərzaq")
        XCTAssertEqual(a?.sure, true)

        let fenced = #"{"candidates":[{"content":{"parts":[{"text":"```json\n{\"category\":\"Digər\",\"sure\":false}\n```"}]}}]}"#
        let b = AICategoryPrompt.geminiAnswer(try JSONSerialization.jsonObject(with: Data(fenced.utf8)))
        XCTAssertEqual(b?.category, "Digər")
        XCTAssertEqual(b?.sure, false)

        XCTAssertNil(AICategoryPrompt.geminiAnswer(["error": ["message": "bad key"]]))
    }
}
