import SwiftUI
import SwiftData
import BudgetKit

struct ReportsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var kind: PeriodKind = .month
    @State private var anchor = Date()
    @State private var editing: Entry?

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
                    VStack(alignment: .leading, spacing: 0) {
                        SectionTitle(text: L.t("reports.topPlaces"))
                        ForEach(Array(s.topMerchants.prefix(3).enumerated()), id: \.offset) { i, m in
                            HStack {
                                Text(m.name).font(.body.weight(.semibold))
                                Spacer()
                                Text(L.money(m.amountMinor)).monospacedDigit()
                            }
                            .frame(minHeight: 48)
                            .accessibilityElement(children: .combine)
                            if i < min(3, s.topMerchants.count) - 1 { Divider() }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.reports"))
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
    }

    // MARK: Pieces

    private func totalsCard(_ s: ReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                figure(L.t("reports.spent"), L.number(s.spentMinor, fraction: 0), color: .primary)
                figure(L.t("common.income"), "+" + L.number(s.incomeMinor, fraction: 0), color: .positive)
                figure(L.t("reports.saved"), L.number(s.savedMinor, fraction: 0), color: .primary)
            }
            changePill(s)
            if kind != .day {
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
        let previous = entries.filter { $0.kind == .expense && s.comparedWith.contains($0.date) }.reduce(0) { $0 + $1.amountMinor }
        if previous > 0 {
            let pct = Int((Double(s.spentMinor - previous) / Double(previous) * 100).rounded())
            Pill(text: L.t("reports.change", "\(pct > 0 ? "+" : (pct < 0 ? "−" : ""))\(abs(pct))%", comparedTitle(s)),
                 systemImage: pct > 0 ? "arrow.up" : (pct < 0 ? "arrow.down" : nil),
                 color: pct > 0 ? .warning : .positive,
                 background: pct > 0 ? .warningTint : .positiveTint)
        }
    }

    private func figure(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(color)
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
        if kind == .week { return L.capitalized(L.date(day, "EEE")).replacingOccurrences(of: ".", with: "") }
        return index % 7 == 0 ? "\(calendar.component(.day, from: day))" : ""
    }

    private func categoryCard(_ s: ReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("reports.byCategory"))
            if s.byCategory.isEmpty {
                Text(L.t("reports.noSpend")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                Text(L.t("reports.vs", comparedTitle(s)))
                    .font(.footnote).foregroundStyle(.secondary).padding(.bottom, 4)
                let top = s.byCategory.first?.amountMinor ?? 1
                ForEach(s.byCategory, id: \.categoryID) { c in
                    let cat = categories.first { $0.id.uuidString == c.categoryID }
                    HStack(spacing: 12) {
                        CategoryIcon(cat)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(cat?.displayName ?? L.t("cat.other")).font(.body.weight(.semibold))
                                Spacer()
                                Text(L.number(c.amountMinor)).font(.body.weight(.semibold)).monospacedDigit()
                            }
                            Meter(value: Double(c.amountMinor) / Double(max(1, top)), color: Color(hex: cat?.colorHex ?? "5C636E"))
                            HStack {
                                Text("\(Int((c.share * 100).rounded()))%")
                                Spacer()
                                if let ch = c.change {
                                    let pct = Int((ch * 100).rounded())
                                    Text((pct > 0 ? "+" : "") + "\(pct)%")
                                        .fontWeight(.semibold)
                                        .foregroundStyle(pct > 0 ? Color.warning : Color.positive)
                                }
                            }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .card()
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
        case .month: return L.capitalized(L.date(p.start, "LLLLyyyy"))
        case .week:
            let f = DateIntervalFormatter()
            f.locale = L.locale
            f.dateTemplate = "dMMM"
            return f.string(from: p.start, to: calendar.date(byAdding: .day, value: -1, to: p.end)!)
        }
    }

    private func comparedTitle(_ s: ReportSummary) -> String {
        let c = s.comparedWith
        if kind == .day { return L.dayTitle(c.start) }
        let full = Period.containing(c.start, kind: kind, calendar: calendar)
        if c.end == full.end { return periodTitle(full) }
        let f = DateIntervalFormatter()
        f.locale = L.locale
        f.dateTemplate = "dMMM"
        return f.string(from: c.start, to: calendar.date(byAdding: .day, value: -1, to: c.end)!)
    }
}
