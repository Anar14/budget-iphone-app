import Foundation
import SwiftData
import WidgetKit
import BudgetKit

/// Writes today's numbers for the Home Screen widget and asks it to redraw.
@MainActor
enum WidgetSnapshot {
    static func refresh(_ context: ModelContext, settings: AppSettings) {
        let cal = Calendar.budget()
        let now = Date()
        let today = Period.containing(now, kind: .day, calendar: cal)
        let month = Period.containing(now, kind: .month, calendar: cal)
        let monthStart = month.start, monthEnd = month.end
        let expense = EntryKind.expense.rawValue
        let entries = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> {
            $0.date >= monthStart && $0.date < monthEnd && $0.kindRaw == expense
        }))) ?? []
        let spentMonth = entries.reduce(0) { $0 + $1.amountMinor }
        let spentToday = entries.filter { today.contains($0.date) }.reduce(0) { $0 + $1.amountMinor }

        let budget = settings.monthlyBudgetMinor
        let monthDays = max(1, month.days(calendar: cal).count)
        let dayOfMonth = month.elapsedDays(today: now, calendar: cal)
        var safe: Int?
        var paceText = ""
        if budget > 0 {
            // Spending before today counts against the budget; today's spending comes off today's share.
            let before = spentMonth - spentToday
            let perDay = SafeToSpend.perDay(budgetMinor: budget, spentThisMonthMinor: before, today: now, calendar: cal).perDayMinor
            safe = max(0, perDay - spentToday)
            let expected = budget * dayOfMonth / monthDays
            paceText = spentMonth > budget ? L.t("home.overBudget")
                : (spentMonth - expected >= 100 ? L.t("home.aheadPace", L.number(spentMonth - expected, fraction: 0)) : L.t("home.onPace"))
        }

        let data = WidgetData(
            day: today.start,
            spentTodayMinor: spentToday,
            safeTodayMinor: safe,
            isOverBudget: budget > 0 && spentMonth > budget,
            spentRatio: budget > 0 ? Double(spentMonth) / Double(budget) : 0,
            paceRatio: Double(dayOfMonth) / Double(monthDays),
            todayLabel: L.capitalized(L.dayTitle(now)),
            spentTodayLabel: L.t("widget.spentToday"),
            safeLabel: L.t("widget.safeShort"),
            spentTodayText: L.number(spentToday),
            safeText: safe.map { L.number($0) } ?? "",
            paceText: paceText,
            staleText: L.t("widget.open"),
            addLabel: L.t("common.add")
        )
        guard data != WidgetStore.load() else { return }
        WidgetStore.save(data)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
