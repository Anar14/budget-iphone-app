import Foundation

public enum PeriodKind: String, CaseIterable, Codable, Sendable {
    case day, week, month
}

public extension Calendar {
    /// Gregorian calendar with weeks starting on Monday, as in Azerbaijan.
    static func budget(timeZone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        c.timeZone = timeZone
        return c
    }
}

/// A day, a Monday-to-Sunday week, or a calendar month. `end` is exclusive.
public struct Period: Hashable, Sendable {
    public let kind: PeriodKind
    public let start: Date
    public let end: Date

    public init(kind: PeriodKind, start: Date, end: Date) {
        self.kind = kind
        self.start = start
        self.end = end
    }

    public static func containing(_ date: Date, kind: PeriodKind, calendar: Calendar = .budget()) -> Period {
        let start: Date
        let end: Date
        switch kind {
        case .day:
            start = calendar.startOfDay(for: date)
            end = calendar.date(byAdding: .day, value: 1, to: start)!
        case .week:
            let day = calendar.startOfDay(for: date)
            let weekday = calendar.component(.weekday, from: day) // 1 = Sunday
            let offset = (weekday - calendar.firstWeekday + 7) % 7
            start = calendar.date(byAdding: .day, value: -offset, to: day)!
            end = calendar.date(byAdding: .day, value: 7, to: start)!
        case .month:
            let comps = calendar.dateComponents([.year, .month], from: date)
            start = calendar.date(from: comps)!
            end = calendar.date(byAdding: .month, value: 1, to: start)!
        }
        return Period(kind: kind, start: start, end: end)
    }

    public func shifted(by n: Int, calendar: Calendar = .budget()) -> Period {
        let moved: Date
        switch kind {
        case .day: moved = calendar.date(byAdding: .day, value: n, to: start)!
        case .week: moved = calendar.date(byAdding: .day, value: 7 * n, to: start)!
        case .month: moved = calendar.date(byAdding: .month, value: n, to: start)!
        }
        return Period.containing(moved, kind: kind, calendar: calendar)
    }

    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Each day in the period, from the first.
    public func days(calendar: Calendar = .budget()) -> [Date] {
        var out: [Date] = []
        var d = start
        while d < end {
            out.append(d)
            d = calendar.date(byAdding: .day, value: 1, to: d)!
        }
        return out
    }

    /// Number of days from the start of the period up to and including `today`,
    /// or the whole period when it is already over.
    public func elapsedDays(today: Date, calendar: Calendar = .budget()) -> Int {
        let total = days(calendar: calendar).count
        if today >= end { return total }
        if today < start { return 0 }
        let todayStart = calendar.startOfDay(for: today)
        let n = calendar.dateComponents([.day], from: start, to: todayStart).day ?? 0
        return min(total, n + 1)
    }
}

public enum SafeToSpend {
    /// What can still be spent per day for the rest of the month, today included.
    public static func perDay(budgetMinor: Int, spentThisMonthMinor: Int, today: Date, calendar: Calendar = .budget()) -> (perDayMinor: Int, daysLeft: Int) {
        let month = Period.containing(today, kind: .month, calendar: calendar)
        let total = month.days(calendar: calendar).count
        let elapsed = month.elapsedDays(today: today, calendar: calendar)
        let daysLeft = max(1, total - elapsed + 1)
        let remaining = max(0, budgetMinor - spentThisMonthMinor)
        return (remaining / daysLeft, daysLeft)
    }
}
