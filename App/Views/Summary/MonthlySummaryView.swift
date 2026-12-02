import SwiftUI
import SwiftData
import BudgetKit

/// The numbers for "How last month went", shown on the 1st.
@MainActor
struct MonthlySummary {
    let month: Period
    let previous: Period
    let spentMinor: Int
    let previousSpentMinor: Int
    let incomeMinor: Int
    let budgetMinor: Int
    let topCategory: (category: Category?, amountMinor: Int)?
    let biggestChange: (category: Category?, change: Double)?
    let mostVisited: (name: String, visits: Int)?
    let entryCount: Int

    var savedMinor: Int { incomeMinor - spentMinor }
    var change: Double? { previousSpentMinor > 0 ? Double(spentMinor - previousSpentMinor) / Double(previousSpentMinor) : nil }

    /// The month a summary is waiting for: on the 1st to the 3rd, for the month that just ended,
    /// when it has at least 5 entries and has not been shown yet.
    static func dueMonth(_ context: ModelContext, settings: AppSettings, now: Date = Date()) -> Date? {
        guard let last = readyMonth(context, now: now), settings.lastSummaryShown != last else { return nil }
        return last
    }

    /// The month that ended, while its summary is still offered (the 1st to the 3rd).
    static func readyMonth(_ context: ModelContext, now: Date = Date()) -> Date? {
        let cal = Calendar.budget()
        guard cal.component(.day, from: now) <= 3 else { return nil }
        let last = Period.containing(now, kind: .month, calendar: cal).shifted(by: -1, calendar: cal)
        let start = last.start, end = last.end
        let count = (try? context.fetchCount(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.date >= start && $0.date < end }))) ?? 0
        return count >= 5 ? last.start : nil
    }

    static func build(monthStart: Date, _ context: ModelContext, settings: AppSettings) -> MonthlySummary {
        let cal = Calendar.budget()
        let month = Period.containing(monthStart, kind: .month, calendar: cal)
        let previous = month.shifted(by: -1, calendar: cal)
        let all = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        let inMonth = all.filter { month.contains($0.date) }
        let expenses = inMonth.filter { $0.kind == .expense }
        let prevExpenses = all.filter { $0.kind == .expense && previous.contains($0.date) }

        var byCat: [UUID?: (Category?, Int)] = [:]
        for e in expenses {
            let key = e.category?.id
            byCat[key] = (e.category, (byCat[key]?.1 ?? 0) + e.amountMinor)
        }
        var prevByCat: [UUID?: Int] = [:]
        for e in prevExpenses { prevByCat[e.category?.id, default: 0] += e.amountMinor }

        let top = byCat.values.max { $0.1 < $1.1 }
        var biggest: (Category?, Double)?
        for (key, value) in byCat {
            guard let prev = prevByCat[key], prev > 0 else { continue }
            let ch = Double(value.1 - prev) / Double(prev)
            if biggest == nil || abs(ch) > abs(biggest!.1) { biggest = (value.0, ch) }
        }

        var visits: [String: (String, Int)] = [:]
        for e in expenses where !e.isSettleUp {
            let key = MerchantNormalizer.key(e.merchant)
            guard !key.isEmpty else { continue }
            visits[key] = (visits[key]?.0 ?? e.merchant, (visits[key]?.1 ?? 0) + 1)
        }
        let most = visits.values.filter { $0.1 > 1 }.max { $0.1 < $1.1 }

        return MonthlySummary(
            month: month,
            previous: previous,
            spentMinor: expenses.reduce(0) { $0 + $1.amountMinor },
            previousSpentMinor: prevExpenses.reduce(0) { $0 + $1.amountMinor },
            incomeMinor: inMonth.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountMinor },
            budgetMinor: settings.monthlyBudgetMinor,
            topCategory: top.map { (category: $0.0, amountMinor: $0.1) },
            biggestChange: biggest.map { (category: $0.0, change: $0.1) },
            mostVisited: most.map { (name: $0.0, visits: $0.1) },
            entryCount: inMonth.count
        )
    }
}

/// "How last month went": the spent figure against the month before, four tiles, and a way into the report.
struct MonthlySummaryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    let monthStart: Date
    let onSeeReport: (Date) -> Void

    var body: some View {
        let s = MonthlySummary.build(monthStart: monthStart, context, settings: settings)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hero(s)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        budgetTile(s)
                        tile(L.t("summary.saved"), L.money(s.savedMinor, fraction: 0), L.t("summary.savedSub"),
                             color: s.savedMinor < 0 ? .negative : .goldText)
                        if let top = s.topCategory {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L.t("summary.top")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    CategoryIcon(top.category).scaleEffect(0.7).frame(width: 28, height: 28)
                                    Text(L.number(top.amountMinor, fraction: 0)).font(.headline).monospacedDigit()
                                }
                                Text(top.category?.displayName ?? L.t("cat.other")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                            .padding(12)
                            .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.line, lineWidth: 1))
                            .accessibilityElement(children: .combine)
                        }
                        if let ch = s.biggestChange {
                            let pct = Int((ch.change * 100).rounded())
                            tile(L.t("summary.change"), ch.category?.displayName ?? L.t("cat.other"),
                                 (pct > 0 ? "+" : (pct < 0 ? "−" : "")) + "\(abs(pct))%", color: pct > 0 ? .warning : .positive)
                        }
                    }
                    if let m = s.mostVisited {
                        Label(L.t("summary.mostVisited", m.name, visitsText(m.visits)), systemImage: "trophy")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .card()
                    }
                    Button { onSeeReport(s.month.start) } label: {
                        Text(L.t("summary.seeReport", L.monthName(s.month.start)))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button(L.t("summary.done")) { dismiss() }
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .padding(16)
            }
            .background(Color.screen)
            .navigationTitle(L.t("summary.title", L.monthName(s.month.start)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
    }

    private func hero(_ s: MonthlySummary) -> some View {
        let most = max(1, max(s.spentMinor, s.previousSpentMinor))
        return VStack(alignment: .leading, spacing: 10) {
            Text(L.t("summary.sub")).font(.footnote.weight(.semibold)).foregroundStyle(Color.onHero2)
            Text(L.t("summary.spent", L.monthName(s.month.start))).font(.subheadline).foregroundStyle(.white.opacity(0.85))
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.number(s.spentMinor, fraction: 0))
                    .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
                Text("AZN").font(.headline).foregroundStyle(.white.opacity(0.8))
                Spacer()
                if let ch = s.change {
                    let pct = Int((ch * 100).rounded())
                    Text((pct > 0 ? "+" : (pct < 0 ? "−" : "")) + "\(abs(pct))%")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .foregroundStyle(Color.heroBottom)
                        .background(Color.onHero2, in: Capsule())
                }
            }
            compareBar(L.monthName(s.previous.start), s.previousSpentMinor, of: most, strong: false)
            compareBar(L.monthName(s.month.start), s.spentMinor, of: most, strong: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [.heroTop, .heroBottom], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(alignment: .topTrailing) {
            ButaShape()
                .stroke(Color.gold.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 120, height: 150)
                .offset(x: 26, y: -20)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func compareBar(_ label: String, _ value: Int, of most: Int, strong: Bool) -> some View {
        HStack(spacing: 8) {
            Text(L.capitalized(label)).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85)).frame(width: 76, alignment: .leading)
            GeometryReader { geo in
                Capsule().fill(strong ? Color.gold : Color.white.opacity(0.35))
                    .frame(width: max(4, geo.size.width * CGFloat(value) / CGFloat(most)))
            }
            .frame(height: 10)
            Text(L.number(value, fraction: 0)).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.white)
        }
    }

    @ViewBuilder private func budgetTile(_ s: MonthlySummary) -> some View {
        if s.budgetMinor > 0 {
            let diff = s.budgetMinor - s.spentMinor
            tile(L.t("summary.budget"), L.money(abs(diff), fraction: 0), diff >= 0 ? L.t("summary.under") : L.t("summary.over"),
                 color: diff >= 0 ? .positive : .negative)
        } else {
            tile(L.t("summary.budget"), "—", L.t("summary.noBudget"), color: .secondary)
        }
    }

    private func tile(_ title: String, _ value: String, _ sub: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.headline).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
        .padding(12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func visitsText(_ n: Int) -> String {
        let key: String
        switch L.language {
        case .ru:
            if n % 10 == 1 && n % 100 != 11 { key = "reports.visitsOne" }
            else if (2...4).contains(n % 10) && !(12...14).contains(n % 100) { key = "reports.visitsFew" }
            else { key = "reports.visitsMany" }
        default:
            key = n == 1 ? "reports.visitsOne" : "reports.visitsMany"
        }
        return L.t(key, "\(n)")
    }
}

/// On Home from the 1st to the 3rd: "October summary is ready".
struct MonthlySummaryCard: View {
    @Environment(\.openMonthlySummary) private var open
    let monthStart: Date

    var body: some View {
        Button { open(monthStart) } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.headline)
                    .foregroundStyle(Color.goldText)
                    .frame(width: 40, height: 40)
                    .background(Color.goldTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                Text(L.t("summary.card", L.capitalized(L.monthName(monthStart)))).font(.body.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
    }
}
