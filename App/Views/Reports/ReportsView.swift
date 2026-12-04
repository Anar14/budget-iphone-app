import SwiftUI
import SwiftData
import Charts
import BudgetKit

struct ReportsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var kind: PeriodKind = .month
    @State private var anchor = Date()
    @State private var editing: Entry?
    /// The category picked on the ring or in the list; its payments open under its row.
    @State private var selectedCategory: String?
    /// The ring's raw selection while a finger is on it.
    @State private var ringValue: Int?
    /// The bar under the finger while scrubbing (nil when nothing is touched).
    @State private var scrubKey: String?
    /// The day the read-out under the bars shows; stays after the finger lifts.
    @State private var pickedDay: Date?
    /// When the bars were last scrubbed, so that a scrub is not also taken as a swipe to another month.
    @State private var lastScrub = Date.distantPast
    /// The place opened in "Top places" (its payments show under it).
    @State private var pickedPlace: String?
    /// Which side the new period slides in from.
    @State private var direction: Edge = .trailing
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
                    Button { go(-1) } label: {
                        Image(systemName: "chevron.left").frame(width: 44, height: 44)
                            .background(Color.chip, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel(L.t("reports.previous"))
                    Spacer()
                    Text(periodTitle(period)).font(.headline).multilineTextAlignment(.center)
                        .id(period.start)
                        .transition(.push(from: direction))
                    Spacer()
                    Button { go(1) } label: {
                        Image(systemName: "chevron.right").frame(width: 44, height: 44)
                            .background(Color.chip, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(!canGoNext)
                    .accessibilityLabel(L.t("reports.next"))
                }
                .buttonStyle(.plain)
                .clipped()

                let colors = chartColors(s)
                totalsCard(s, colors: colors)
                categoryCard(s, colors: colors)
                if kind == .day {
                    dayEntries
                } else {
                    topPlaces(s, colors: colors)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.reports"))
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
        // Swipe left or right to move between periods (dragging on the bars picks days instead).
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) * 2, abs(v.translation.width) > 80,
                  Date().timeIntervalSince(lastScrub) > 0.4 else { return }
            go(v.translation.width < 0 ? 1 : -1)
        })
        .sensoryFeedback(.selection, trigger: period.start)
        .onChange(of: kind) { _, _ in
            selectedCategory = nil
            pickedDay = nil
        }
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

    /// Moves to the next or previous period; the numbers count to their new values and the bars move.
    private func go(_ step: Int) {
        if step > 0 && !canGoNext { return }
        direction = step > 0 ? .trailing : .leading
        withAnimation(.snappy(duration: 0.35)) {
            anchor = period.shifted(by: step, calendar: calendar).start
            selectedCategory = nil
            pickedDay = nil
            pickedPlace = nil
        }
    }

    /// Every category in the ring gets a colour of its own, even when two share one in Settings.
    private func chartColors(_ s: ReportSummary) -> [String: String] {
        let ids = Set(s.byCategory.map(\.categoryID))
        var items = categories.filter { ids.contains($0.id.uuidString) }.map { (id: $0.id.uuidString, hex: $0.colorHex) }
        let known = Set(items.map(\.id))
        for c in s.byCategory where !known.contains(c.categoryID) { items.append((id: c.categoryID, hex: "5C636E")) }
        return ChartColors.distinct(items)
    }

    private func applyJump() {
        guard let j = jump else { return }
        kind = .month
        anchor = j
        jump = nil
    }

    /// Places for the picked category (or all spending), with the entries behind each.
    private func places(_ s: ReportSummary) -> [(name: String, amountMinor: Int, entries: [Entry])] {
        var groups: [String: (name: String, amount: Int, list: [Entry])] = [:]
        for e in entries where e.kind == .expense && !e.isSettleUp && period.contains(e.date) {
            if let sel = selectedCategory, (e.category?.id.uuidString ?? "") != sel { continue }
            let name = e.merchant.isEmpty ? e.note : e.merchant
            let key = MerchantNormalizer.key(name)
            guard !key.isEmpty else { continue }
            let g = groups[key]
            groups[key] = (g?.name ?? name, (g?.amount ?? 0) + e.amountMinor, (g?.list ?? []) + [e])
        }
        return groups.values
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.name < $1.name }
            .prefix(selectedCategory == nil ? 3 : 6)
            .map { (name: $0.name, amountMinor: $0.amount, entries: Array($0.list.reversed())) }
    }

    /// "Top places": follows the category picked above, and each place opens to show its payments.
    @ViewBuilder private func topPlaces(_ s: ReportSummary, colors: [String: String]) -> some View {
        let top = places(s)
        let most = max(1, top.first?.amountMinor ?? 1)
        let tint = selectedCategory.map { Color(hex: colors[$0] ?? "5C636E") }
        if !top.isEmpty || selectedCategory != nil {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    SectionTitle(text: L.t("reports.topPlaces"))
                    if let sel = selectedCategory {
                        Circle().fill(tint ?? .secondary).frame(width: 9, height: 9)
                        Text(category(sel)?.displayName ?? L.t("cat.other")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                if top.isEmpty, let sel = selectedCategory {
                    Text(L.t("reports.noPlaces", category(sel)?.displayName ?? L.t("cat.other")))
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 50)
                }
                ForEach(Array(top.enumerated()), id: \.offset) { i, m in
                    let open = pickedPlace == m.name
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { pickedPlace = open ? nil : m.name }
                    } label: {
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
                                    Text(visitsText(m.entries.count)).font(.footnote).foregroundStyle(.secondary)
                                    Meter(value: Double(m.amountMinor) / Double(most),
                                          color: tint ?? (i == 0 ? Color.gold : Color.brandFill.opacity(0.5)), height: 4)
                                }
                            }
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(open ? 90 : 0))
                        }
                        .frame(minHeight: 56)
                        .padding(.horizontal, open ? 8 : 0)
                        .background(open ? Color.chip : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, open ? -8 : 0)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(open ? .isSelected : [])
                    if open {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(m.entries) { e in
                                Button { editing = e } label: { EntryRow(entry: e) }.buttonStyle(.plain)
                                Divider()
                            }
                        }
                        .padding(.leading, 12)
                        .overlay(alignment: .leading) { Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 2) }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    if i < top.count - 1 { Divider() }
                }
            }
            .card()
        }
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
    private func totalsCard(_ s: ReportSummary, colors: [String: String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let day = pickedDay, kind != .day {
                daySummary(day, s)
            } else {
                periodSummary(s)
            }
            if kind != .day {
                Divider().padding(.vertical, 4)
                Text(L.t("reports.dailyAvg", L.number(s.dailyAverageMinor)))
                    .font(.footnote).foregroundStyle(.secondary)
                bars(s)
                dayReadout(colors: colors)
            }
        }
        .animation(.snappy(duration: 0.3), value: pickedDay)
        .padding(.vertical, 10)
        .card()
    }

    /// The top of the totals card for a day picked on the bars: that day's spending against the period's
    /// daily average and the daily budget, and its income and savings.
    @ViewBuilder private func daySummary(_ day: Date, _ s: ReportSummary) -> some View {
        let list = entries.filter { calendar.isDate($0.date, inSameDayAs: day) }
        let spent = list.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountMinor }
        let income = list.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountMinor }
        let count = list.filter { $0.kind == .expense }.count
        let avg = s.dailyAverageMinor
        HStack {
            Text(L.t("reports.spent") + " · " + L.dayTitle(day)).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Spacer()
            Button {
                withAnimation(.snappy(duration: 0.3)) { pickedDay = nil }
            } label: {
                Label(L.t("reports.wholePeriod"), systemImage: "xmark").font(.footnote.weight(.semibold))
            }
        }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(L.number(spent))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(spent)))
                .minimumScaleFactor(0.6).lineLimit(1)
            Text("AZN").font(.headline).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            if avg > 0 && spent > 0 {
                let pct = Int((Double(spent - avg) / Double(avg) * 100).rounded())
                Pill(text: "\(pct > 0 ? "+" : (pct < 0 ? "−" : ""))\(abs(pct))%",
                     systemImage: pct > 0 ? "arrow.up" : (pct < 0 ? "arrow.down" : nil),
                     color: pct > 0 ? .warning : .positive,
                     background: pct > 0 ? .warningTint : .positiveTint)
                    .accessibilityLabel(L.t("reports.vsDayAvg", "\(pct)%"))
            }
        }
        .accessibilityElement(children: .combine)
        Text(dayLine(spent: spent, count: count, day: day, avg: avg))
            .font(.footnote).foregroundStyle(.secondary)
        HStack(alignment: .top) {
            figure(L.t("common.income"), "+" + L.number(income), color: .positive)
            figure(L.t("reports.saved"), L.number(income - spent), color: income - spent < 0 ? .negative : .primary)
        }
        .padding(.top, 4)
    }

    private func dayLine(spent: Int, count: Int, day: Date, avg: Int) -> String {
        var parts = [L.t("reports.payCount", "\(count)")]
        if let daily = dailyBudgetMinor {
            parts.append(spent > daily ? L.t("reports.overDayBudget", L.number(spent - daily)) : L.t("reports.underDayBudget", L.number(daily - spent)))
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private func periodSummary(_ s: ReportSummary) -> some View {
            Text(L.t("reports.spent")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.number(s.spentMinor, fraction: 0))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(s.spentMinor)))
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("AZN").font(.headline).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                changePill(s)
            }
            .accessibilityElement(children: .combine)
            let prev = previousSpent(s)
            if prev > 0 && s.comparisonIsFair {
                Text(L.t("reports.sameDays", comparedTitle(s), L.money(prev, fraction: 0)))
                    .font(.footnote).foregroundStyle(.secondary)
            } else if prev > 0 && s.spentMinor > 0 {
                // "+4175%" against a month the app barely knows says nothing.
                Text(L.t("reports.cmpFew", comparedTitle(s)))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            HStack(alignment: .top) {
                figure(L.t("common.income"), "+" + L.number(s.incomeMinor, fraction: 0), color: .positive)
                figure(L.t("reports.saved"), L.number(s.savedMinor, fraction: 0), color: s.savedMinor < 0 ? .negative : .primary)
            }
            .padding(.top, 4)
    }

    /// Spending against the same stretch of the previous period: green when lower, amber when higher.
    @ViewBuilder private func changePill(_ s: ReportSummary) -> some View {
        let previous = previousSpent(s)
        if previous > 0 && s.comparisonIsFair {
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
                .contentTransition(.numericText())
                .minimumScaleFactor(0.6).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The monthly budget spread over the month, for the dashed line on the bars. Nil without a budget.
    private var dailyBudgetMinor: Int? {
        guard kind != .day, settings.monthlyBudgetMinor > 0 else { return nil }
        let month = Period.containing(period.start, kind: .month, calendar: calendar)
        return settings.monthlyBudgetMinor / max(1, month.days(calendar: calendar).count)
    }

    private struct KeyedBar: Identifiable {
        let key: String
        let index: Int
        let bar: Bar
        var id: String { key }
    }

    private func keyedBars(_ s: ReportSummary) -> [KeyedBar] {
        s.bars.enumerated().map { i, b in
            KeyedBar(key: kind == .week ? L.shortWeekday(b.day) : "\(calendar.component(.day, from: b.day))", index: i, bar: b)
        }
    }

    private func barColor(_ b: Bar, daily: Int?) -> Color {
        if let d = pickedDay, calendar.isDate(d, inSameDayAs: b.day) { return Color.gold }
        if calendar.isDateInToday(b.day) { return Color.brandFill }
        if let daily, b.amountMinor > daily { return Color.warning.opacity(0.55) }
        return Color.brandFill.opacity(0.3)
    }

    /// Spending per day. Drag a finger across to read each day below; a dashed line marks the daily budget.
    private func bars(_ s: ReportSummary) -> some View {
        let keyed = keyedBars(s)
        let daily = dailyBudgetMinor
        let top = max(s.bars.map(\.amountMinor).max() ?? 0, Int(Double(daily ?? 0) * 1.15), 100)
        let labels = keyed.filter { kind == .week || $0.index % 7 == 0 }.map(\.key)
        return VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(keyed) { k in
                    BarMark(x: .value("Day", k.key), y: .value("AZN", Double(k.bar.amountMinor) / 100))
                        .foregroundStyle(barColor(k.bar, daily: daily))
                        .cornerRadius(3)
                }
                if let daily {
                    RuleMark(y: .value("Budget", Double(daily) / 100))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(Color.secondary)
                }
            }
            .chartYScale(domain: 0...(Double(top) / 100))
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: labels) { _ in
                    AxisValueLabel()
                }
            }
            .chartXSelection(value: $scrubKey)
            .frame(height: 150)
            .onChange(of: scrubKey) { _, key in
                lastScrub = Date()
                guard let key, let b = keyed.first(where: { $0.key == key })?.bar, b.day <= Date() else { return }
                if pickedDay.map({ !calendar.isDate($0, inSameDayAs: b.day) }) ?? true {
                    pickedDay = b.day
                }
            }
            .sensoryFeedback(.selection, trigger: pickedDay)

            if let daily {
                HStack(spacing: 6) {
                    DashLine().stroke(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(width: 18, height: 1)
                    Text(L.t("reports.dayBudget", L.number(daily)))
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// What the bars show for the picked day: its total, the biggest payments and a way into the day.
    @ViewBuilder private func dayReadout(colors: [String: String]) -> some View {
        if let day = pickedDay {
            let list = entries.filter { $0.kind == .expense && calendar.isDate($0.date, inSameDayAs: day) }
                .sorted { $0.amountMinor > $1.amountMinor }
            let total = list.reduce(0) { $0 + $1.amountMinor }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(L.dayTitle(day)).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(total > 0 ? "−" + L.money(total) : L.t("reports.dayNone"))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .contentTransition(.numericText())
                }
                ForEach(Array(list.prefix(3))) { e in
                    HStack(spacing: 8) {
                        Circle().fill(Color(hex: colors[e.category?.id.uuidString ?? ""] ?? e.category?.colorHex ?? "5C636E"))
                            .frame(width: 8, height: 8)
                        Text(payTitle(e)).lineLimit(1)
                        Spacer()
                        Text(L.number(e.amountMinor)).monospacedDigit()
                    }
                    .font(.footnote)
                }
                HStack {
                    if list.count > 3 {
                        Text(L.t("reports.morePays", "\(list.count - 3)")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(L.t("reports.openDay")) {
                        anchor = day
                        kind = .day
                    }
                    .font(.footnote.weight(.semibold))
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .background(Color.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .contain)
        } else {
            Text(L.t("reports.scrubHint")).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func payTitle(_ e: Entry) -> String {
        if !e.merchant.isEmpty && !e.isSettleUp { return e.merchant }
        if !e.note.isEmpty { return e.note }
        return e.category?.displayName ?? L.t("cat.other")
    }

    private func barLabel(_ day: Date, index: Int) -> String {
        if kind == .week { return L.shortWeekday(day) }
        return index % 7 == 0 ? "\(calendar.component(.day, from: day))" : ""
    }

    /// The category whose slice holds this point of the ring's value scale.
    private func categoryAt(_ value: Int, in s: ReportSummary) -> String? {
        var acc = 0
        for c in s.byCategory {
            acc += c.amountMinor
            if value < acc { return c.categoryID }
        }
        return s.byCategory.last?.categoryID
    }

    private func toggle(_ id: String) {
        withAnimation(.snappy(duration: 0.25)) {
            selectedCategory = selectedCategory == id ? nil : id
            pickedPlace = nil
        }
    }

    /// A ring of where the money went, then one row per category. A slice and its row go together:
    /// tapping either picks the category, lifts its slice and lists its payments under the row.
    private func categoryCard(_ s: ReportSummary, colors: [String: String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("reports.byCategory"))
            if s.byCategory.isEmpty {
                Text(L.t("reports.noSpend")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ring(s, colors: colors)

                let hasChange = s.byCategory.contains { $0.change != nil }
                Text((hasChange ? L.t("reports.vs", comparedTitle(s)) + "\n" : "") + L.t("reports.tapSlice"))
                    .font(.footnote).foregroundStyle(.secondary).padding(.bottom, 4)
                ForEach(s.byCategory, id: \.categoryID) { c in
                    categoryRow(c, colors: colors)
                    if selectedCategory == c.categoryID {
                        categoryPayments(c.categoryID)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
        }
        .card()
    }

    private func ring(_ s: ReportSummary, colors: [String: String]) -> some View {
        let picked = s.byCategory.first { $0.categoryID == selectedCategory }
        return Chart(s.byCategory, id: \.categoryID) { c in
            let on = selectedCategory == nil || selectedCategory == c.categoryID
            SectorMark(angle: .value("AZN", c.amountMinor),
                       innerRadius: .ratio(0.62),
                       outerRadius: .ratio(selectedCategory == c.categoryID ? 1 : 0.92),
                       angularInset: 1.5)
                .cornerRadius(3)
                .foregroundStyle(Color(hex: colors[c.categoryID] ?? "5C636E"))
                .opacity(on ? 1 : 0.3)
        }
        .chartAngleSelection(value: $ringValue)
        .onChange(of: ringValue) { old, new in
            guard let new, let id = categoryAt(new, in: s) else { return }
            // A new touch on the picked slice lets it go; sliding the finger round picks as it goes.
            if old == nil { toggle(id) } else if id != selectedCategory {
                withAnimation(.snappy(duration: 0.25)) { selectedCategory = id; pickedPlace = nil }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedCategory)
        .chartBackground { _ in
            VStack(spacing: 0) {
                if let p = picked {
                    Text(category(p.categoryID)?.displayName ?? L.t("cat.other"))
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                        .frame(maxWidth: 96)
                    Text(L.number(p.amountMinor, fraction: 0)).font(.title3.weight(.bold)).monospacedDigit()
                        .contentTransition(.numericText(value: Double(p.amountMinor)))
                    Text("\(Int((p.share * 100).rounded()))%").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(L.number(s.spentMinor, fraction: 0)).font(.title3.weight(.bold)).monospacedDigit()
                        .contentTransition(.numericText(value: Double(s.spentMinor)))
                    Text("AZN").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .frame(height: 190)
        .padding(.vertical, 8)
        .accessibilityHidden(true)
    }

    private func categoryRow(_ c: CategoryTotal, colors: [String: String]) -> some View {
        let cat = category(c.categoryID)
        let on = selectedCategory == c.categoryID
        return Button { toggle(c.categoryID) } label: {
            HStack(spacing: 12) {
                CategoryIcon(icon: cat?.icon ?? "tag", colorHex: colors[c.categoryID] ?? cat?.colorHex ?? "5C636E")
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
                    .rotationEffect(.degrees(on ? 90 : 0))
            }
            .padding(.vertical, 8)
            .padding(.horizontal, on ? 8 : 0)
            .background(on ? Color.chip : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, on ? -8 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The picked category's payments in this period, newest first, and a link to all of them.
    private func categoryPayments(_ id: String) -> some View {
        let list = entries.filter { e in
            e.kind == .expense && period.contains(e.date) && (e.category?.id.uuidString ?? "") == id
        }.reversed()
        let cat = category(id)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(list.prefix(5))) { e in
                Button { editing = e } label: { EntryRow(entry: e) }.buttonStyle(.plain)
                Divider()
            }
            NavigationLink {
                EntryListView(categoryID: cat?.id, period: period, periodTitle: periodTitle(period))
            } label: {
                Text(L.t("reports.seeAllN", "\(list.count)")).font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .padding(.leading, 12)
        .overlay(alignment: .leading) { Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 2) }
        .padding(.bottom, 6)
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

/// A straight line across the middle of its frame, for the dashed "daily budget" key.
private struct DashLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
