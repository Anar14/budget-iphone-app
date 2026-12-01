import Foundation

/// Finds an existing entry that describes the same payment (same amount, close in time).
public enum DuplicateDetector {
    public struct Candidate: Sendable {
        public var id: UUID
        public var amountMinor: Int
        public var date: Date
        public var walletID: UUID?

        public init(id: UUID, amountMinor: Int, date: Date, walletID: UUID?) {
            self.id = id
            self.amountMinor = amountMinor
            self.date = date
            self.walletID = walletID
        }
    }

    public static let window: TimeInterval = 10 * 60

    public static func findDuplicate(amountMinor: Int, date: Date, walletID: UUID?, among existing: [Candidate]) -> UUID? {
        existing
            .filter { c in
                c.amountMinor == amountMinor
                    && abs(c.date.timeIntervalSince(date)) <= window
                    && (c.walletID == nil || walletID == nil || c.walletID == walletID)
            }
            .min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }?
            .id
    }
}

public enum SubscriptionSchedule {
    public enum Status: Equatable, Sendable {
        case overdue, dueToday, upcoming
    }

    /// The billing day in the month of `date`, moved to the last day for short months.
    public static func dueDate(billingDay: Int, inMonthOf date: Date, calendar: Calendar = .budget()) -> Date {
        let month = Period.containing(date, kind: .month, calendar: calendar)
        let length = month.days(calendar: calendar).count
        let day = min(max(1, billingDay), length)
        return calendar.date(byAdding: .day, value: day - 1, to: month.start)!
    }

    /// First due date on or after `from` (start of that day).
    public static func firstDue(billingDay: Int, onOrAfter from: Date, calendar: Calendar = .budget()) -> Date {
        let today = calendar.startOfDay(for: from)
        let thisMonth = dueDate(billingDay: billingDay, inMonthOf: today, calendar: calendar)
        if thisMonth >= today { return thisMonth }
        let next = calendar.date(byAdding: .month, value: 1, to: Period.containing(today, kind: .month, calendar: calendar).start)!
        return dueDate(billingDay: billingDay, inMonthOf: next, calendar: calendar)
    }

    /// The due date after paying the one due on `currentDue`.
    public static func nextDue(after currentDue: Date, billingDay: Int, calendar: Calendar = .budget()) -> Date {
        let monthStart = Period.containing(currentDue, kind: .month, calendar: calendar).start
        let next = calendar.date(byAdding: .month, value: 1, to: monthStart)!
        return dueDate(billingDay: billingDay, inMonthOf: next, calendar: calendar)
    }

    public static func status(due: Date, today: Date, calendar: Calendar = .budget()) -> Status {
        let d = calendar.startOfDay(for: due)
        let t = calendar.startOfDay(for: today)
        if d < t { return .overdue }
        if d == t { return .dueToday }
        return .upcoming
    }

    /// Whole days from today to the due date (negative when overdue).
    public static func daysUntil(due: Date, today: Date, calendar: Calendar = .budget()) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: due)).day ?? 0
    }

    /// The reminder goes out the day before, at the given hour.
    public static func reminderDate(due: Date, hour: Int = 10, calendar: Calendar = .budget()) -> Date {
        let dayBefore = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: due))!
        return calendar.date(byAdding: .hour, value: hour, to: dayBefore)!
    }
}

/// Decides whether a captured payment looks like a known subscription.
public enum SubscriptionMatcher {
    public static func matches(subscriptionName: String, subscriptionMinor: Int, subscriptionCurrency: String,
                               merchant: String, paymentMinor: Int, paymentCurrency: String) -> Bool {
        let subKey = MerchantNormalizer.key(subscriptionName)
        let payKey = MerchantNormalizer.key(merchant)
        guard !subKey.isEmpty, !payKey.isEmpty else { return false }
        let nameMatch = payKey.contains(subKey) || subKey.contains(payKey)
            || MerchantNormalizer.firstWord(subKey) == MerchantNormalizer.firstWord(payKey)
        guard nameMatch else { return false }
        guard subscriptionCurrency.uppercased() == paymentCurrency.uppercased() else {
            return true // Different currencies: the name is enough, the person confirms.
        }
        let diff = abs(subscriptionMinor - paymentMinor)
        return Double(diff) <= Double(subscriptionMinor) * 0.15
    }
}
