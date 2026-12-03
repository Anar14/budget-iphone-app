import Foundation

/// The Statistics screen (opened from Reports). Everything here works with a short history:
/// comparisons use only days that have entries, charts show only the weeks or months that exist,
/// and each result says how many days it is based on. The website (web/app.js, statsData) uses the same rules.
public struct StatEntry: Sendable {
    public var date: Date
    public var kind: ReportKind
    /// Always positive, in qəpik.
    public var amountMinor: Int
    public var categoryID: String?
    public var merchant: String
    /// Subscription payments are left out of "per day" figures, so a 50 AZN gym fee does not look like a daily habit.
    public var isSubscription: Bool
    /// An identifier the app can use to open the entry, for example its UUID.
    public var id: String

    public init(date: Date, kind: ReportKind, amountMinor: Int, categoryID: String?, merchant: String, isSubscription: Bool = false, id: String = "") {
        self.date = date
        self.kind = kind
        self.amountMinor = amountMinor
        self.categoryID = categoryID
        self.merchant = merchant
        self.isSubscription = isSubscription
        self.id = id
    }
}

/// How much of last month's comparison stretch the history covers.
public enum Coverage: Equatable, Sendable {
    /// Every day of the stretch is after the first entry.
    case full
    /// The history starts inside last month, so only days from the first entry count.
    case partial
    /// The history starts this month: nothing to compare with yet.
    case none
}

public struct CategoryMove: Equatable, Sendable {
    public var categoryID: String
    public var amountMinor: Int
    /// Last month's amount at this month's pace: scaled to the same number of days.
    public var previousMinor: Int
    public var differenceMinor: Int { amountMinor - previousMinor }
}

public struct MonthComparison: Sendable {
    /// From the 1st of this month up to and including today.
    public var current: Period
    /// The days of last month it is compared with (end exclusive).
    public var previous: Period
    public var coverage: Coverage
    public var spentMinor: Int
    public var previousSpentMinor: Int
    public var days: Int
    public var previousDays: Int
    /// The whole of last month, when the history covers all of it.
    public var lastMonthFullMinor: Int?
    public var moves: [CategoryMove]

    public var perDayMinor: Int { days > 0 ? spentMinor / days : 0 }
    public var previousPerDayMinor: Int { previousDays > 0 ? previousSpentMinor / previousDays : 0 }
    /// Per day against per day, so a partial last month is still fair. 0.35 = 35% more.
    public var change: Double? {
        guard coverage != .none, previousDays > 0, previousSpentMinor > 0, days > 0 else { return nil }
        let now = Double(spentMinor) / Double(days), before = Double(previousSpentMinor) / Double(previousDays)
        return (now - before) / before
    }
}

public struct Forecast: Sendable {
    public var month: Period
    public var spentMinor: Int
    /// Everyday spending per day (no subscriptions) over `basisDays`.
    public var dailyMinor: Int
    public var basisDays: Int
    /// Days after today until the month ends.
    public var daysLeft: Int
    /// Subscriptions still to pay this month.
    public var upcomingMinor: Int
    public var projectedMinor: Int { spentMinor + dailyMinor * daysLeft + upcomingMinor }
    /// Fewer than two weeks of entries.
    public var isRough: Bool
}

public struct TrendPoint: Equatable, Sendable {
    public var period: Period
    public var spentMinor: Int
    public var incomeMinor: Int
    /// The period is still running, or the history starts inside it.
    public var isPartial: Bool
    /// Share of income kept, for example 0.2 = 20%. Nil without income.
    public var savingsRate: Double? {
        incomeMinor > 0 ? Double(incomeMinor - spentMinor) / Double(incomeMinor) : nil
    }
}

public struct WeekdayAverage: Equatable, Sendable {
    /// Calendar weekday: 1 = Sunday … 7 = Saturday.
    public var weekday: Int
    public var averageMinor: Int
    public var dayCount: Int
}

public struct PlaceCount: Equatable, Sendable {
    public var name: String
    public var visits: Int
    public var amountMinor: Int
}

public enum Statistics {
    /// The day of the first entry up to today, or nil when there is none.
    public static func firstDay(_ entries: [StatEntry], today: Date, calendar: Calendar = .budget()) -> Date? {
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))!
        return entries.filter { $0.date < end }.map(\.date).min().map { calendar.startOfDay(for: $0) }
    }

    /// Days from the first entry to today, both included.
    public static func historyDays(_ entries: [StatEntry], today: Date, calendar: Calendar = .budget()) -> Int {
        guard let first = firstDay(entries, today: today, calendar: calendar) else { return 0 }
        return days(from: first, to: calendar.startOfDay(for: today), calendar: calendar) + 1
    }

    static func days(from a: Date, to b: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }

    static func spent(_ entries: [StatEntry], in p: Period, everydayOnly: Bool = false) -> Int {
        entries.filter { $0.kind == .expense && p.contains($0.date) && !(everydayOnly && $0.isSubscription) }
            .reduce(0) { $0 + $1.amountMinor }
    }

    /// This month so far against the same days of last month. When the history starts inside those days,
    /// only the days from the first entry count; when it starts after them, the rest of last month is used.
    public static func monthComparison(_ entries: [StatEntry], today: Date, calendar: Calendar = .budget()) -> MonthComparison {
        let todayStart = calendar.startOfDay(for: today)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: todayStart)!
        let month = Period.containing(today, kind: .month, calendar: calendar)
        let current = Period(kind: .month, start: month.start, end: tomorrow)
        let dayCount = days(from: month.start, to: todayStart, calendar: calendar) + 1
        let last = month.shifted(by: -1, calendar: calendar)
        let lastLength = last.days(calendar: calendar).count
        var pEnd = calendar.date(byAdding: .day, value: min(dayCount, lastLength), to: last.start)!
        let first = firstDay(entries, today: today, calendar: calendar)

        var coverage = Coverage.none
        var pStart = last.start
        if let first {
            if first >= pEnd && first < last.end { pEnd = last.end }
            if first < pEnd {
                coverage = first > last.start ? .partial : .full
                pStart = max(first, last.start)
            }
        }
        let previous = Period(kind: .month, start: pStart, end: pEnd)
        let previousDays = coverage == .none ? 0 : days(from: pStart, to: pEnd, calendar: calendar)

        var now: [String: Int] = [:], before: [String: Int] = [:]
        for e in entries where e.kind == .expense {
            if current.contains(e.date) { now[e.categoryID ?? "", default: 0] += e.amountMinor }
            if previousDays > 0, previous.contains(e.date) { before[e.categoryID ?? "", default: 0] += e.amountMinor }
        }
        var moves: [CategoryMove] = []
        for id in Set(now.keys).union(before.keys) {
            var prev = 0
            if previousDays > 0 {
                let scaled: Double = Double(before[id] ?? 0) * Double(dayCount) / Double(previousDays)
                prev = Int(scaled.rounded())
            }
            let move = CategoryMove(categoryID: id, amountMinor: now[id] ?? 0, previousMinor: prev)
            if abs(move.differenceMinor) >= 100 { moves.append(move) }
        }
        moves.sort { (a: CategoryMove, b: CategoryMove) -> Bool in
            let x = abs(a.differenceMinor), y = abs(b.differenceMinor)
            if x != y { return x > y }
            return a.categoryID < b.categoryID
        }

        var lastFull: Int?
        if let first, first <= last.start { lastFull = spent(entries, in: last) }

        return MonthComparison(
            current: current,
            previous: previous,
            coverage: coverage,
            spentMinor: spent(entries, in: current),
            previousSpentMinor: coverage == .none ? 0 : spent(entries, in: previous),
            days: dayCount,
            previousDays: previousDays,
            lastMonthFullMinor: lastFull,
            moves: Array(moves.prefix(4))
        )
    }

    /// Everyday spending per day over the last 30 days (or all days, when fewer), carried to the end of the month,
    /// plus subscriptions not yet paid this month.
    public static func forecast(_ entries: [StatEntry], today: Date, upcomingSubscriptionsMinor: Int, calendar: Calendar = .budget()) -> Forecast {
        let todayStart = calendar.startOfDay(for: today)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: todayStart)!
        let month = Period.containing(today, kind: .month, calendar: calendar)
        let history = historyDays(entries, today: today, calendar: calendar)
        let basis = max(1, min(30, history))
        let window = Period(kind: .day, start: calendar.date(byAdding: .day, value: -(basis - 1), to: todayStart)!, end: tomorrow)
        let elapsed = month.elapsedDays(today: today, calendar: calendar)
        return Forecast(
            month: month,
            spentMinor: spent(entries, in: Period(kind: .month, start: month.start, end: tomorrow)),
            dailyMinor: spent(entries, in: window, everydayOnly: true) / basis,
            basisDays: basis,
            daysLeft: month.days(calendar: calendar).count - elapsed,
            upcomingMinor: upcomingSubscriptionsMinor,
            isRough: history < 14
        )
    }

    /// The last `count` weeks or months, oldest first, leaving out those that end before the first entry.
    public static func trend(_ entries: [StatEntry], kind: PeriodKind, count: Int, today: Date, calendar: Calendar = .budget()) -> [TrendPoint] {
        guard let first = firstDay(entries, today: today, calendar: calendar) else { return [] }
        let now = Period.containing(today, kind: kind, calendar: calendar)
        let todayStart = calendar.startOfDay(for: today)
        var out: [TrendPoint] = []
        for i in stride(from: count - 1, through: 0, by: -1) {
            let p = now.shifted(by: -i, calendar: calendar)
            if p.end <= first { continue }
            let income = entries.filter { $0.kind == .income && p.contains($0.date) }.reduce(0) { $0 + $1.amountMinor }
            out.append(TrendPoint(period: p, spentMinor: spent(entries, in: p), incomeMinor: income,
                                  isPartial: p.start < first || p.end > calendar.date(byAdding: .day, value: 1, to: todayStart)!))
        }
        return out
    }

    /// Average everyday spending for each day of the week, Monday first, over finished days
    /// (not today) of up to the last 12 weeks. `dayCount` is how many days were looked at.
    public static func weekdays(_ entries: [StatEntry], today: Date, calendar: Calendar = .budget()) -> (averages: [WeekdayAverage], dayCount: Int, from: Date?) {
        let order = [2, 3, 4, 5, 6, 7, 1]
        guard let first = firstDay(entries, today: today, calendar: calendar) else {
            return (order.map { WeekdayAverage(weekday: $0, averageMinor: 0, dayCount: 0) }, 0, nil)
        }
        let todayStart = calendar.startOfDay(for: today)
        let from = max(first, calendar.date(byAdding: .day, value: -84, to: todayStart)!)
        let total = max(0, days(from: from, to: todayStart, calendar: calendar))
        var count: [Int: Int] = [:], sum: [Int: Int] = [:]
        var d = from
        for _ in 0..<total {
            count[calendar.component(.weekday, from: d), default: 0] += 1
            d = calendar.date(byAdding: .day, value: 1, to: d)!
        }
        for e in entries where e.kind == .expense && !e.isSubscription && e.date >= from && e.date < todayStart {
            sum[calendar.component(.weekday, from: e.date), default: 0] += e.amountMinor
        }
        let list = order.map { w in
            WeekdayAverage(weekday: w, averageMinor: (count[w] ?? 0) > 0 ? (sum[w] ?? 0) / count[w]! : 0, dayCount: count[w] ?? 0)
        }
        return (list, total, from)
    }

    /// The largest single payments in a period.
    public static func biggestPayments(_ entries: [StatEntry], in p: Period, limit: Int = 5) -> [StatEntry] {
        let spending = entries.filter { $0.kind == .expense && p.contains($0.date) }
        let sorted = spending.sorted { (a: StatEntry, b: StatEntry) -> Bool in
            a.amountMinor != b.amountMinor ? a.amountMinor > b.amountMinor : a.date > b.date
        }
        return Array(sorted.prefix(limit))
    }

    /// Places paid more than once in a period, most visits first.
    public static func frequentPlaces(_ entries: [StatEntry], in p: Period, limit: Int = 5) -> [PlaceCount] {
        var places: [String: PlaceCount] = [:]
        for e in entries where e.kind == .expense && p.contains(e.date) {
            let key = MerchantNormalizer.key(e.merchant)
            guard !key.isEmpty else { continue }
            var c = places[key] ?? PlaceCount(name: e.merchant, visits: 0, amountMinor: 0)
            c.visits += 1
            c.amountMinor += e.amountMinor
            places[key] = c
        }
        let repeated = places.values.filter { $0.visits > 1 }
        let sorted = repeated.sorted { (a: PlaceCount, b: PlaceCount) -> Bool in
            if a.visits != b.visits { return a.visits > b.visits }
            if a.amountMinor != b.amountMinor { return a.amountMinor > b.amountMinor }
            return a.name < b.name
        }
        return Array(sorted.prefix(limit))
    }

    /// Spending per category in a period, largest first.
    public static func categories(_ entries: [StatEntry], in p: Period, limit: Int = 5) -> [(categoryID: String, amountMinor: Int)] {
        var by: [String: Int] = [:]
        for e in entries where e.kind == .expense && p.contains(e.date) { by[e.categoryID ?? "", default: 0] += e.amountMinor }
        let sorted = by.sorted { (a: (key: String, value: Int), b: (key: String, value: Int)) -> Bool in
            a.value != b.value ? a.value > b.value : a.key < b.key
        }
        return sorted.prefix(limit).map { (categoryID: $0.key, amountMinor: $0.value) }
    }
}
