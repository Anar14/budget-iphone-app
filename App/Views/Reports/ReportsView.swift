import SwiftUI
import SwiftData
import Charts
import BudgetKit

struct ReportsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var kind: PeriodKind = .month
    @State private var anchor = Date()
    @State private var editing: Entry?
    /// Set from outside (the monthly summary) to open a given month.
    @Binding var jump: Date?

    init(jump: Binding<Date?> = .constant(nil)) {
        _jump = jump
    }

    private let calendar = Calendar.budget()
    private var period: Period { Period.containing(anchor, kind: kind, calendar: calendar) }
    private var canGoNext: Bool { period.end <= Date() }

    private var summary: ReportSummary {
        let plain = entries.map { e in
            ReportEntry(date: e.date,
                        kind: ReportKind(rawValue: e.kindRaw) ?? .expense,
                        amountMinor: e.amountMinor,
                        categoryID: e.category?.id.uuidString,
                        merchant: e.isSettleUp ? "" : (e.merchant.isEmpty ? e.note : e.merchant))
        }
        return ReportBuilder.build(entries: plain, period: period, today: Date(), calendar: calendar)
    }

    var body: some View {
        let s = summary
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                statisticsLink

                Segmented(options: [(PeriodKind.day, L.t("reports.day")), (.week, L.t("reports.week")), (.month, L.t("reports.month"))],
                          selection: $kind, label: L.t("tab.reports"))

                HStack {
                    Button { anchor = period.shifted(by: -1, calendar: calendar).start } label: {
                        Image(systemName: "chevron.left").frame(width: 44, height: 44)
                            .background(Color.chip, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel(L.t("reports.previous"))
                    Spacer()
                    Text(periodTitle(period)).font(.headline).multilineTextAlignment(.center)
                    Spacer()
                    Button { anchor = period.shifted(by: 1, calendar: calendar).start } label: {
                        Image(systemName: "chevron.right").frame(width: 44, height: 44)
                            .background(Color.chip, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(!canGoNext)
                    .accessibilityLabel(L.t("reports.next"))
                }
                .buttonStyle(.plain)

                totalsCard(s)
                categoryCard(s)
                if kind == .day {
                    dayEntries
                } else if !s.topMerchants.isEmpty {
                    topPlaces(s)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.reports"))
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
        // Swipe left or right to move between periods.
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) * 2, abs(v.translation.width) > 80 else { return }
            if v.translation.width < 0 {
                if canGoNext { anchor = period.shifted(by: 1, calendar: calendar).start }
            } else {
                anchor = period.shifted(by: -1, calendar: calendar).start
            }
        })
        .sensoryFeedback(.selection, trigger: period.start)
        .onAppear(perform: applyJump)
        .onChange(of: jump) { _, _ in applyJump() }
    }

    /// Statistics stay out of the way until someone opens them.
    private var statisticsLink: some View {
        NavigationLink {
            StatisticsView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.bar.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.goldText)
                    .frame(width: 40, height: 40)
                    .background(Color.goldTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("stats.title")).font(.body.weight(.semibold)).foregroundStyle(Color.primary)
                    Text(L.t("stats.open")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("statistics")
    }

    private func applyJump() {
        guard let j = jump else { return }
        kind = .month
        anchor = j
        jump = nil
    }

    private func topPlaces(_ s: ReportSummary) -> some View {
        let top = Array(s.topMerchants.prefix(3))
        let most = max(1, top.first?.amountMinor ?? 1)
        return VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("reports.topPlaces"))
            ForEach(Array(top.enumerated()), id: \.offset) { i, m in
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 30, height: 30)
                        .foregroundStyle(i == 0 ? Color.goldText : Color.secondary)
                        .background(i == 0 ? Color.goldTint : Color.chip, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(m.name).font(.body.weight(.semibold)).lineLimit(1)
                            Spacer()
                            Text(L.number(m.amountMinor)).font(.body.weight(.semibold)).monospacedDigit()
                        }
                        HStack(spacing: 8) {
                            Text(visitsText(m.visits)).font(.footnote).foregroundStyle(.secondary)
                            Meter(value: Double(m.amountMinor) / Double(most), color: i == 0 ? Color.gold : Color.brandFill.opacity(0.5), height: 4)
                        }
                    }
                }
                .frame(minHeight: 56)
                .accessibilityElement(children: .combine)
                if i < top.count - 1 { Divider() }
            }
        }
        .card()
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

    // MARK: Pieces

    private func previousSpent(_ s: ReportSummary) -> Int {
        entries.filter { $0.kind == .expense && s.comparedWith.contains($0.date) }.reduce(0) { $0 + $1.amountMinor }
    }

    /// The spent figure big, the change against the same days before, then income and saved small.
    private func totalsCard(_ s: ReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("reports.spent")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.number(s.spentMinor, fraction: 0))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("AZN").font(.headline).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                changePill(s)
            }
            .accessibilityElement(children: .combine)
            let prev = previousSpent(s)
            if prev > 0 {
                Text(L.t("reports.sameDays", comparedTitle(s), L.money(prev, fraction: 0)))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            HStack(alignment: .top) {
                figure(L.t("common.income"), "+" + L.number(s.incomeMinor, fraction: 0), color: .positive)
                figure(L.t("reports.saved"), L.number(s.savedMinor, fraction: 0), color: s.savedMinor < 0 ? .negative : .primary)
            }
            .padding(.top, 4)
            if kind != .day {
                Divider().padding(.vertical, 4)
                Text(L.t("reports.dailyAvg", L.number(s.dailyAverageMinor)))
                    .font(.footnote).foregroundStyle(.secondary)
                bars(s)
                Text(L.t("reports.tapBar")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
        .card()
    }

    /// Spending against the same stretch of the previous period: green when lower, amber when higher.
    @ViewBuilder private func changePill(_ s: ReportSummary) -> some View {
        let previous = previousSpent(s)
        if previous > 0 {
            let pct = Int((Double(s.spentMinor - previous) / Double(previous) * 100).rounded())
            Pill(text: "\(pct > 0 ? "+" : (pct < 0 ? "−" : ""))\(abs(pct))%",
                 systemImage: pct > 0 ? "arrow.up" : (pct < 0 ? "arrow.down" : nil),
                 color: pct > 0 ? .warning : .positive,
                 background: pct > 0 ? .warningTint : .positiveTint)
                .accessibilityLabel(L.t("reports.change", "\(pct > 0 ? "+" : (pct < 0 ? "−" : ""))\(abs(pct))%", comparedTitle(s)))
        }
    }

    private func figure(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit().foregroundStyle(color)
                .minimumScaleFactor(0.6).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func bars(_ s: ReportSummary) -> some View {
        let maxValue = max(1, s.bars.map(\.amountMinor).max() ?? 1)
        let height: CGFloat = 140
        return VStack(spacing: 3) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(s.bars, id: \.day) { bar in
                    let future = bar.day > Date()
                    Button {
                        anchor = bar.day
                        kind = .day
                    } label: {
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 3)
                                .fill(calendar.isDateInToday(bar.day) ? Color.brandFill : Color.brandFill.opacity(0.3))
                                .frame(height: CGFloat(bar.amountMinor) / CGFloat(maxValue) * height)
                        }
                        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(future)
                    .accessibilityLabel("\(L.dayTitle(bar.day)): \(L.spokenMoney(bar.amountMinor))")
                }
            }
            .overlay(alignment: .bottom) { Divider() }
            HStack(spacing: 2) {
                ForEach(Array(s.bars.enumerated()), id: \.offset) { i, bar in
                    Text(barLabel(bar.day, index: i))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func barLabel(_ day: Date, index: Int) -> String {
        if kind == .week { return L.shortWeekday(day) }
        return index % 7 == 0 ? "\(calendar.component(.day, from: day))" : ""
    }

    /// A ring of where the money went, then one row per category. Tapping opens those entries.
    private func categoryCard(_ s: ReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("reports.byCategory"))
            if s.byCategory.isEmpty {
                Text(L.t("reports.noSpend")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                Chart(s.byCategory, id: \.categoryID) { c in
                    SectorMark(angle: .value("AZN", c.amountMinor), innerRadius: .ratio(0.62), angularInset: 1.5)
                        .cornerRadius(3)
                        .foregroundStyle(Color(hex: category(c.categoryID)?.colorHex ?? "5C636E"))
                }
                .chartBackground { _ in
                    VStack(spacing: 0) {
                        Text(L.number(s.spentMinor, fraction: 0)).font(.title3.weight(.bold)).monospacedDigit()
                        Text("AZN").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(height: 180)
                .padding(.vertical, 8)
                .accessibilityHidden(true)

                Text(L.t("reports.vs", comparedTitle(s)))
                    .font(.footnote).foregroundStyle(.secondary).padding(.bottom, 4)
                ForEach(s.byCategory, id: \.categoryID) { c in
                    let cat = category(c.categoryID)
                    NavigationLink {
                        EntryListView(categoryID: cat?.id, period: period, periodTitle: periodTitle(period))
                    } label: {
                        HStack(spacing: 12) {
                            CategoryIcon(cat)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cat?.displayName ?? L.t("cat.other")).font(.body.weight(.semibold)).foregroundStyle(Color.primary)
                                Text("\(Int((c.share * 100).rounded()))%").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(L.number(c.amountMinor)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Color.primary)
                                if let ch = c.change {
                                    let pct = Int((ch * 100).rounded())
                                    Text((pct > 0 ? "+" : (pct < 0 ? "−" : "")) + "\(abs(pct))%")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(pct > 0 ? Color.warning : Color.positive)
                                }
                            }
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .card()
    }

    private func category(_ id: String?) -> Category? {
        categories.first { $0.id.uuidString == id }
    }

    private var dayEntries: some View {
        let list = entries.filter { period.contains($0.date) }.reversed()
        return VStack(spacing: 0) {
            if list.isEmpty {
                Text(L.t("reports.noSpend")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            }
            ForEach(Array(list)) { e in
                Button { editing = e } label: { EntryRow(entry: e) }.buttonStyle(.plain)
                Divider()
            }
        }
        .card()
    }

    // MARK: Titles

    private func periodTitle(_ p: Period) -> String {
        switch p.kind {
        case .day: return L.dayTitle(p.start)
        case .month: return L.monthYear(p.start)
        case .week:
            return L.dayRange(p.start, calendar.date(byAdding: .day, value: -1, to: p.end)!)
        }
    }

    private func comparedTitle(_ s: ReportSummary) -> String {
        let c = s.comparedWith
        if kind == .day { return L.dayTitle(c.start) }
        let full = Period.containing(c.start, kind: kind, calendar: calendar)
        if c.end == full.end { return periodTitle(full) }
        return L.dayRange(c.start, calendar.date(byAdding: .day, value: -1, to: c.end)!)
    }
}
