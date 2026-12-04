import XCTest
@testable import BudgetKit

final class ComparisonFairnessTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    /// History that starts at the end of October says nothing about October: no "+4175%".
    func testNewHistoryIsNotCompared() {
        let entries = [
            ReportEntry(date: date("2026-10-28 10:00"), kind: .expense, amountMinor: 2175, categoryID: "restaurant", merchant: "A"),
            ReportEntry(date: date("2026-11-03 10:00"), kind: .expense, amountMinor: 92984, categoryID: "restaurant", merchant: "B")
        ]
        let period = Period.containing(date("2026-11-15 10:00"), kind: .month, calendar: cal)
        let r = ReportBuilder.build(entries: entries, period: period, today: date("2026-12-04 10:00"), calendar: cal)
        XCTAssertFalse(r.comparisonIsFair)
        XCTAssertNil(r.byCategory.first?.change)
    }

    func testFullHistoryIsCompared() {
        let entries = [
            ReportEntry(date: date("2026-09-20 10:00"), kind: .expense, amountMinor: 1000, categoryID: "groceries", merchant: "A"),
            ReportEntry(date: date("2026-10-28 10:00"), kind: .expense, amountMinor: 1000, categoryID: "restaurant", merchant: "A"),
            ReportEntry(date: date("2026-11-03 10:00"), kind: .expense, amountMinor: 3000, categoryID: "restaurant", merchant: "B")
        ]
        let period = Period.containing(date("2026-11-15 10:00"), kind: .month, calendar: cal)
        let r = ReportBuilder.build(entries: entries, period: period, today: date("2026-12-04 10:00"), calendar: cal)
        XCTAssertTrue(r.comparisonIsFair)
        XCTAssertEqual(r.byCategory.first?.change ?? 0, 2.0, accuracy: 0.0001)
    }

    func testCoverageThreshold() {
        let window = Period(kind: .month, start: date("2026-10-01 00:00"), end: date("2026-10-11 00:00"))
        XCTAssertTrue(ReportBuilder.historyCovers(window, historyStart: date("2026-10-02 15:00"), calendar: cal))
        XCTAssertFalse(ReportBuilder.historyCovers(window, historyStart: date("2026-10-05 09:00"), calendar: cal))
        XCTAssertFalse(ReportBuilder.historyCovers(window, historyStart: nil, calendar: cal))
    }
}

final class ChartColorTests: XCTestCase {
    func testSameColourIsReplaced() {
        let c = ChartColors.distinct([(id: "restaurant", hex: "D2551E"), (id: "groceries", hex: "#2f8a4e"), (id: "fitness", hex: "D2551E")])
        XCTAssertEqual(c["restaurant"], "D2551E")
        XCTAssertEqual(c["groceries"], "2F8A4E")
        XCTAssertNotEqual(c["fitness"], "D2551E")
        XCTAssertEqual(Set(c.values).count, 3)
    }

    func testCloseColourIsReplaced() {
        // Restaurant orange and Bakery brown look alike in a small ring.
        let c = ChartColors.distinct([(id: "restaurant", hex: "D2551E"), (id: "bakery", hex: "B5651D")])
        XCTAssertNotEqual(c["bakery"], "B5651D")
    }

    func testDistinctColoursAreKept() {
        let items = [(id: "a", hex: "2F8A4E"), (id: "b", hex: "1F6FB2"), (id: "c", hex: "6A4BC4")]
        let c = ChartColors.distinct(items)
        for i in items { XCTAssertEqual(c[i.id], i.hex) }
    }

    func testUnusedColourForNewCategory() {
        XCTAssertEqual(ChartColors.unused(["D2551E", "2F8A4E", "1F6FB2"], taken: ["D2551E", "2F8A4E"]), "1F6FB2")
    }
}
