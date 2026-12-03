import XCTest
@testable import BudgetKit

/// Statistics with a short history: about five weeks of entries, like a new user's.
final class StatisticsTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = s.count > 10 ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd"
        return f.date(from: s)!
    }

    func exp(_ d: String, _ minor: Int, _ cat: String = "food", _ merchant: String = "", sub: Bool = false) -> StatEntry {
        StatEntry(date: date(d + " 12:00"), kind: .expense, amountMinor: minor, categoryID: cat, merchant: merchant, isSubscription: sub)
    }

    func testNoEntries() {
        let today = date("2026-12-10 18:00")
        XCTAssertNil(Statistics.firstDay([], today: today, calendar: cal))
        XCTAssertEqual(Statistics.monthComparison([], today: today, calendar: cal).coverage, .none)
        XCTAssertTrue(Statistics.trend([], kind: .week, count: 8, today: today, calendar: cal).isEmpty)
        XCTAssertEqual(Statistics.weekdays([], today: today, calendar: cal).dayCount, 0)
    }

    func testComparisonWithFullLastMonth() {
        // 10 AZN every day from 1 November; this month 20 AZN a day.
        var e: [StatEntry] = []
        for d in 1...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        for d in 1...10 { e.append(exp(String(format: "2026-12-%02d", d), 2000)) }
        let c = Statistics.monthComparison(e, today: date("2026-12-10 18:00"), calendar: cal)
        XCTAssertEqual(c.coverage, .full)
        XCTAssertEqual(c.days, 10)
        XCTAssertEqual(c.previousDays, 10)
        XCTAssertEqual(c.previousSpentMinor, 10_000)
        XCTAssertEqual(c.spentMinor, 20_000)
        XCTAssertEqual(c.change!, 1.0, accuracy: 0.0001)
        XCTAssertEqual(c.lastMonthFullMinor, 30_000)
    }

    func testComparisonWhenHistoryStartsInsideLastMonth() {
        // History starts on 5 November: last month counts from the 5th, per day.
        var e: [StatEntry] = []
        for d in 5...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        for d in 1...10 { e.append(exp(String(format: "2026-12-%02d", d), 1000)) }
        let c = Statistics.monthComparison(e, today: date("2026-12-10 18:00"), calendar: cal)
        XCTAssertEqual(c.coverage, .partial)
        XCTAssertEqual(c.previous.start, date("2026-11-05"))
        XCTAssertEqual(c.previousDays, 6)
        XCTAssertEqual(c.change!, 0, accuracy: 0.0001)
        XCTAssertNil(c.lastMonthFullMinor)
    }

    func testComparisonWhenHistoryStartsAfterTheSameDays() {
        // Started on 23 November, today is 2 December: use 23–30 November.
        var e: [StatEntry] = []
        for d in 23...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        e.append(exp("2026-12-01", 3000))
        let c = Statistics.monthComparison(e, today: date("2026-12-02 09:00"), calendar: cal)
        XCTAssertEqual(c.coverage, .partial)
        XCTAssertEqual(c.previousDays, 8)
        XCTAssertEqual(c.previousPerDayMinor, 1000)
        XCTAssertEqual(c.perDayMinor, 1500)
        XCTAssertEqual(c.change!, 0.5, accuracy: 0.0001)
    }

    func testComparisonWhenStartedThisMonth() {
        let e = [exp("2026-12-03", 1000)]
        let c = Statistics.monthComparison(e, today: date("2026-12-10 18:00"), calendar: cal)
        XCTAssertEqual(c.coverage, .none)
        XCTAssertNil(c.change)
    }

    func testCategoryMovesAreScaledToTheSameDays() {
        // Last month 6 days of 10 AZN restaurant from the 25th; this month 2 days, 40 AZN in total.
        var e: [StatEntry] = []
        for d in 25...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000, "rest")) }
        e.append(exp("2026-12-01", 4000, "rest"))
        let c = Statistics.monthComparison(e, today: date("2026-12-02 10:00"), calendar: cal)
        XCTAssertEqual(c.moves.first?.categoryID, "rest")
        XCTAssertEqual(c.moves.first?.previousMinor, 2000)
        XCTAssertEqual(c.moves.first?.differenceMinor, 2000)
    }

    func testForecastLeavesOutSubscriptionsAndAddsUnpaidOnes() {
        // 12 days of history, 10 AZN a day, plus a 50 AZN subscription payment.
        var e: [StatEntry] = []
        for d in 20...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        e.append(exp("2026-12-01", 1000))
        e.append(exp("2026-12-01", 5000, "health", "Fit Club", sub: true))
        let f = Statistics.forecast(e, today: date("2026-12-01 20:00"), upcomingSubscriptionsMinor: 3400, calendar: cal)
        XCTAssertEqual(f.basisDays, 12)
        XCTAssertEqual(f.dailyMinor, 1000)
        XCTAssertEqual(f.daysLeft, 30)
        XCTAssertEqual(f.spentMinor, 6000)
        XCTAssertEqual(f.projectedMinor, 6000 + 30_000 + 3400)
        XCTAssertTrue(f.isRough)
    }

    func testForecastUsesTheLast30Days() {
        var e: [StatEntry] = []
        for d in 1...30 { e.append(exp(String(format: "2026-10-%02d", d), 9000)) }
        for d in 1...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        let f = Statistics.forecast(e, today: date("2026-11-30 20:00"), upcomingSubscriptionsMinor: 0, calendar: cal)
        XCTAssertEqual(f.basisDays, 30)
        XCTAssertEqual(f.dailyMinor, 1000)
        XCTAssertEqual(f.daysLeft, 0)
        XCTAssertFalse(f.isRough)
    }

    func testTrendShowsOnlyWeeksWithHistory() {
        // Started on Wednesday 18 November; today is Wednesday 2 December.
        let e = [exp("2026-11-18", 1000), exp("2026-11-25", 2000), exp("2026-12-02", 500)]
        let w = Statistics.trend(e, kind: .week, count: 8, today: date("2026-12-02 12:00"), calendar: cal)
        XCTAssertEqual(w.map(\.spentMinor), [1000, 2000, 500])
        XCTAssertEqual(w.map(\.isPartial), [true, false, true])
        let m = Statistics.trend(e, kind: .month, count: 6, today: date("2026-12-02 12:00"), calendar: cal)
        XCTAssertEqual(m.count, 2)
        XCTAssertTrue(m.allSatisfy(\.isPartial))
    }

    func testSavingsRate() {
        let p = TrendPoint(period: Period.containing(date("2026-11-10"), kind: .month, calendar: cal), spentMinor: 80_000, incomeMinor: 100_000, isPartial: false)
        XCTAssertEqual(p.savingsRate!, 0.2, accuracy: 0.0001)
    }

    func testWeekdaysUseFinishedDaysAndSkipSubscriptions() {
        // Monday 23 November to Sunday 6 December: two of each weekday; today (7 Dec) is left out.
        var e: [StatEntry] = []
        for d in 23...30 { e.append(exp(String(format: "2026-11-%02d", d), 1000)) }
        for d in 1...6 { e.append(exp(String(format: "2026-12-%02d", d), 1000)) }
        e.append(exp("2026-12-05", 6000))                // a big Saturday
        e.append(exp("2026-12-01", 5000, sub: true))    // a subscription on a Tuesday: not counted
        e.append(exp("2026-12-07", 9999))                // today: not counted
        let r = Statistics.weekdays(e, today: date("2026-12-07 15:00"), calendar: cal)
        XCTAssertEqual(r.dayCount, 14)
        XCTAssertEqual(r.averages.first?.weekday, 2) // Monday first
        XCTAssertEqual(r.averages.first { $0.weekday == 7 }?.averageMinor, 4000)
        XCTAssertEqual(r.averages.first { $0.weekday == 3 }?.averageMinor, 1000)
    }

    func testTopSpending() {
        let e = [exp("2026-12-01", 500, "food", "Wolt"), exp("2026-12-02", 700, "food", "WOLT"), exp("2026-12-02", 9000, "shop", "Trendyol"),
                 exp("2026-12-03", 300, "food", "Bravo")]
        let p = Period(kind: .month, start: date("2026-12-01"), end: date("2026-12-04"))
        XCTAssertEqual(Statistics.biggestPayments(e, in: p, limit: 2).map(\.amountMinor), [9000, 700])
        XCTAssertEqual(Statistics.frequentPlaces(e, in: p), [PlaceCount(name: "Wolt", visits: 2, amountMinor: 1200)])
        XCTAssertEqual(Statistics.categories(e, in: p).map(\.categoryID), ["shop", "food"])
    }
}
