import Foundation

public enum ReportKind: String, Sendable {
    case expense, income, transfer
}

/// A plain copy of an entry, so reports can be built and tested without the database.
public struct ReportEntry: Sendable {
    public var date: Date
    public var kind: ReportKind
    /// Always positive, in qəpik.
    public var amountMinor: Int
    public var categoryID: String?
    public var merchant: String

    public init(date: Date, kind: ReportKind, amountMinor: Int, categoryID: String?, merchant: String) {
        self.date = date
        self.kind = kind
        self.amountMinor = amountMinor
        self.categoryID = categoryID
        self.merchant = merchant
    }
}

public struct CategoryTotal: Equatable, Sendable {
    public var categoryID: String
    public var amountMinor: Int
    /// Share of all spending in the period, 0...1.
    public var share: Double
    /// Change against the same stretch of the previous period, for example 0.35 = +35%.
    /// Nil when there was nothing to compare with.
    public var change: Double?
}

public struct MerchantTotal: Equatable, Sendable {
    public var name: String
    public var amountMinor: Int
    /// How many payments went to this place in the period.
    public var visits: Int

    public init(name: String, amountMinor: Int, visits: Int = 1) {
        self.name = name
        self.amountMinor = amountMinor
        self.visits = visits
    }
}

public struct Bar: Equatable, Sendable {
    public var day: Date
    public var amountMinor: Int
}

public struct ReportSummary: Sendable {
    public var period: Period
    public var spentMinor: Int
    public var incomeMinor: Int
    public var savedMinor: Int { incomeMinor - spentMinor }
    public var byCategory: [CategoryTotal]
    public var topMerchants: [MerchantTotal]
    public var bars: [Bar]
    /// Days counted for the daily average (days so far for the current period).
    public var dayCount: Int
    /// The stretch of the previous period used for comparison.
    public var comparedWith: Period
    /// False when the history does not reach far enough back to cover most of `comparedWith`
    /// (for example the first weeks of using the app): a "+4175%" against a month with two
    /// entries says nothing, so percentages are left out.
    public var comparisonIsFair: Bool
    public var dailyAverageMinor: Int { dayCount > 0 ? spentMinor / dayCount : 0 }
}

public enum ReportBuilder {
    /// Builds the numbers for a period. For a period still in progress, the comparison uses the
    /// same number of days from the previous period, so "+35%" is fair mid-month.
    public static func build(entries: [ReportEntry], period: Period, today: Date, calendar: Calendar = .budget()) -> ReportSummary {
        let inPeriod = entries.filter { period.contains($0.date) }
        let expenses = inPeriod.filter { $0.kind == .expense }
        let spent = expenses.reduce(0) { $0 + $1.amountMinor }
        let income = inPeriod.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountMinor }

        // Comparison window.
        let previous = period.shifted(by: -1, calendar: calendar)
        var compareEnd = previous.end
        let elapsed = period.elapsedDays(today: today, calendar: calendar)
        let total = period.days(calendar: calendar).count
        if period.kind != .day, elapsed < total, elapsed > 0 {
            let candidate = calendar.date(byAdding: .day, value: elapsed, to: previous.start)!
            compareEnd = min(candidate, previous.end)
        }
        let compared = Period(kind: period.kind, start: previous.start, end: compareEnd)
        let previousExpenses = entries.filter { $0.kind == .expense && compared.contains($0.date) }
        let fair = ReportBuilder.historyCovers(compared, historyStart: entries.map(\.date).min(), calendar: calendar)

        var byCat: [String: Int] = [:]
        for e in expenses { byCat[e.categoryID ?? "", default: 0] += e.amountMinor }
        var prevByCat: [String: Int] = [:]
        for e in previousExpenses { prevByCat[e.categoryID ?? "", default: 0] += e.amountMinor }

        let categories = byCat.map { (pair: (key: String, value: Int)) -> CategoryTotal in
            let id = pair.key
            let amount = pair.value
            let prev = prevByCat[id] ?? 0
            return CategoryTotal(
                categoryID: id,
                amountMinor: amount,
                share: spent > 0 ? Double(amount) / Double(spent) : 0,
                change: fair && prev > 0 ? Double(amount - prev) / Double(prev) : nil
            )
        }
        .sorted { $0.amountMinor != $1.amountMinor ? $0.amountMinor > $1.amountMinor : $0.categoryID < $1.categoryID }

        var merchants: [String: (name: String, amount: Int, visits: Int)] = [:]
        for e in expenses {
            let key = MerchantNormalizer.key(e.merchant)
            guard !key.isEmpty else { continue }
            let existing = merchants[key]
            merchants[key] = (existing?.name ?? e.merchant, (existing?.amount ?? 0) + e.amountMinor, (existing?.visits ?? 0) + 1)
        }
        let top = merchants.values
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.name < $1.name }
            .prefix(5)
            .map { MerchantTotal(name: $0.name, amountMinor: $0.amount, visits: $0.visits) }

        var bars: [Bar] = []
        if period.kind != .day {
            var perDay: [Date: Int] = [:]
            for e in expenses { perDay[calendar.startOfDay(for: e.date), default: 0] += e.amountMinor }
            bars = period.days(calendar: calendar).map { Bar(day: $0, amountMinor: perDay[$0] ?? 0) }
        }

        return ReportSummary(
            period: period,
            spentMinor: spent,
            incomeMinor: income,
            byCategory: categories,
            topMerchants: Array(top),
            bars: bars,
            dayCount: max(1, elapsed),
            comparedWith: compared,
            comparisonIsFair: fair
        )
    }

    /// True when the history starts early enough to cover at least three quarters of the window.
    public static func historyCovers(_ window: Period, historyStart: Date?, calendar: Calendar = .budget()) -> Bool {
        guard let first = historyStart else { return false }
        let start = calendar.startOfDay(for: first)
        if start <= window.start { return true }
        guard start < window.end else { return false }
        let total = window.end.timeIntervalSince(window.start)
        guard total > 0 else { return false }
        return window.end.timeIntervalSince(start) / total >= 0.75
    }
}
