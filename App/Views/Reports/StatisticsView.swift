import SwiftUI
import SwiftData
import BudgetKit

/// Opened from the Statistics button on Reports; none of this shows until someone taps it.
/// Built for a short history: each figure says what it is based on, and charts grow week by week.
/// The numbers come from BudgetKit's `Statistics`, the same rules as the website.
struct StatisticsView: View {
    @Environment(AppSettings.self) private var settings
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Subscription.nextDueDate) private var subscriptions: [Subscription]

    @State private var trendKind: PeriodKind?
    @State private var editing: Entry?

    private let calendar = Calendar.budget()

    private var plain: [StatEntry] {
        entries.map { e in
            StatEntry(date: e.date,
                      kind: ReportKind(rawValue: e.kindRaw) ?? .expense,
                      amountMinor: e.amountMinor,
                      categoryID: e.category?.id.uuidString,
                      merchant: e.isSettleUp ? "" : (e.merchant.isEmpty ? e.note : e.merchant),
                      isSubscription: e.source == .subscription,
                      id: e.id.uuidString)
        }
    }

    private var activeSubs: [Subscription] { subscriptions.filter(\.isActive) }
    private func azn(_ s: Subscription) -> Int { settings.rates.toAZN(minor: s.amountMinor, currency: s.currency) ?? s.amountMinor }

    var body: some View {
        let all = plain
        let today = Date()
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let first = Statistics.firstDay(all, today: today, calendar: calendar) {
                    let history = Statistics.historyDays(all, today: today, calendar: calendar)
                    Text(basisLine(history, first)).font(.footnote).foregroundStyle(.secondary)
                    comparisonSection(Statistics.monthComparison(all, today: today, calendar: calendar))
                    forecastSection(all, today: today)
                    trendSection(all, today: today)
                    topSection(all, today: today, history: history)
                    weekdaySection(all, today: today)
                    subscriptionSection
                } else {
                    Text(L.t("stats.empty")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 80).card()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("stats.title"))
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
    }

    // MARK: Pieces

    private func basisLine(_ history: Int, _ first: Date) -> String {
        var s = L.t("stats.basis", "\(history)", L.shortDay(first))
        if history < 60 { s += " " + L.t("stats.short") }
        return s
    }

    private func moveLine(_ m: CategoryMove) -> String {
        let before: String = m.previousMinor >= 50 ? L.t("stats.wasAbout", L.number(m.previousMinor)) : L.t("stats.cmpNew")
        return L.number(m.amountMinor) + " · " + before
    }

    private func forecastNote(_ f: Forecast) -> String {
        var s = L.t("stats.fcBasis", "\(f.basisDays)")
        if f.upcomingMinor > 0 { s += " " + L.t("stats.fcSubs", L.number(f.upcomingMinor)) }
        if f.isRough { s += " " + L.t("stats.fcRough") }
        return s
    }

    private func weekdayNote(_ from: Date, _ days: Int) -> String {
        var s = L.t("stats.wdBasis", L.shortDay(from))
        if days < 28 { s += " " + L.t("stats.wdFew") }
        return s
    }

    private func labeled(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .font(.footnote)
    }

    private func trendLabel(_ p: TrendPoint, _ kind: PeriodKind) -> String {
        let name: String = kind == .week ? L.shortDay(p.period.start) : L.monthYear(p.period.start)
        return name + ": " + L.spokenMoney(p.spentMinor)
    }

    private func paymentLine(_ date: Date, _ cat: Category?) -> String {
        let name: String = cat?.displayName ?? L.t("cat.other")
        return L.shortDay(date) + " · " + name
    }

    private func changeText(_ pct: Int) -> String {
        let sign: String = pct > 0 ? "+" : (pct < 0 ? "−" : "")
        return sign + "\(abs(pct))%"
    }

    private func header(_ icon: String, _ title: String, _ sub: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.goldText)
                .frame(width: 36, height: 36)
                .background(Color.goldTint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.title3.weight(.semibold))
                if let sub { Text(sub).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func big(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("AZN").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func hint(_ s: String) -> some View {
        Text(s).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func subLabel(_ s: String) -> some View {
        Text(s).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 10)
    }

    private func category(_ id: String?) -> Category? { categories.first { $0.id.uuidString == id } }

    private func signed(_ minor: Int) -> String {
        let sign: String = minor > 0 ? "+" : (minor < 0 ? "−" : "")
        return sign + L.number(abs(minor))
    }

    private func endOfThisMonth(_ today: Date) -> Date {
        calendar.date(byAdding: .day, value: -1, to: Period.containing(today, kind: .month, calendar: calendar).end)!
    }

    // MARK: 1. This month vs last month

    private func comparisonSection(_ c: MonthComparison) -> some View {
        let thisName = L.dayRange(c.current.start, calendar.date(byAdding: .day, value: -1, to: c.current.end)!)
        return VStack(alignment: .leading, spacing: 8) {
            header("arrow.up.arrow.down", L.t("stats.cmpTitle"), thisName)
            VStack(alignment: .leading, spacing: 8) {
                if c.coverage == .none {
                    Text(L.t("stats.cmpNone")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    let prevName = L.dayRange(c.previous.start, calendar.date(byAdding: .day, value: -1, to: c.previous.end)!)
                    HStack(alignment: .top) {
                        big(L.t("stats.perDayNow"), L.number(c.perDayMinor))
                        if let ch = c.change {
                            let pct = Int((ch * 100).rounded())
                            if abs(pct) < 3 {
                                Pill(text: L.t("stats.cmpSame"), color: .secondary, background: .chip)
                            } else {
                                Pill(text: L.t(pct > 0 ? "stats.cmpMore" : "stats.cmpLess", "\(abs(pct))"),
                                     systemImage: pct > 0 ? "arrow.up" : "arrow.down",
                                     color: pct > 0 ? .warning : .positive,
                                     background: pct > 0 ? .warningTint : .positiveTint)
                            }
                        }
                    }
                    let most = max(1, c.perDayMinor, c.previousPerDayMinor)
                    compareBar(prevName, c.previousPerDayMinor, most, Color.brandTint)
                    compareBar(thisName, c.perDayMinor, most, Color.brandFill)
                    HStack(spacing: 14) {
                        labeled(thisName, L.number(c.spentMinor))
                        labeled(prevName, L.number(c.previousSpentMinor))
                    }
                    if let full = c.lastMonthFullMinor {
                        labeled(L.t("stats.lastMonthAll", L.monthName(c.previous.start)), L.number(full))
                    }
                    hint(c.coverage == .partial ? L.t("stats.cmpPartial", L.shortDay(c.previous.start)) : L.t("stats.cmpFull"))
                    if c.days < 7 { hint(L.t("stats.cmpEarly")) }
                    if !c.moves.isEmpty {
                        subLabel(L.t("stats.cmpCats"))
                        ForEach(c.moves, id: \.categoryID) { m in
                            let cat = category(m.categoryID)
                            NavigationLink {
                                EntryListView(categoryID: cat?.id, period: c.current, periodTitle: thisName)
                            } label: {
                                HStack(spacing: 12) {
                                    CategoryIcon(cat)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(cat?.displayName ?? L.t("cat.other")).font(.body.weight(.semibold)).foregroundStyle(Color.primary)
                                        Text(moveLine(m)).font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(signed(m.differenceMinor)).font(.body.weight(.semibold)).monospacedDigit()
                                        .foregroundStyle(m.differenceMinor > 0 ? Color.warning : Color.positive)
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    private func compareBar(_ label: String, _ value: Int, _ most: Int, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Text(label).font(.footnote).foregroundStyle(.secondary).frame(minWidth: 70, alignment: .leading)
            Meter(value: Double(value) / Double(most), color: color, height: 10)
            Text(L.number(value)).font(.footnote.weight(.semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(L.spokenMoney(value))")
    }

    // MARK: 2. Daily average and forecast

    private func forecastSection(_ all: [StatEntry], today: Date) -> some View {
        let month = Period.containing(today, kind: .month, calendar: calendar)
        let upcoming = activeSubs.filter { $0.nextDueDate < month.end }.reduce(0) { $0 + azn($1) }
        let f = Statistics.forecast(all, today: today, upcomingSubscriptionsMinor: upcoming, calendar: calendar)
        let budget = settings.monthlyBudgetMinor
        let scale = CGFloat(max(f.projectedMinor, budget, 1))
        return VStack(alignment: .leading, spacing: 8) {
            header("calendar", L.t("stats.fcTitle"), L.monthYear(today))
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    big(L.t("stats.fcDaily"), L.number(f.dailyMinor))
                    big(L.t("stats.fcEnd", L.shortDay(endOfThisMonth(today))), "≈ " + L.number(f.projectedMinor, fraction: 0))
                }
                GeometryReader { geo in
                    let w = geo.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.chip)
                        HStack(spacing: 0) {
                            Rectangle().fill(Color.brandFill).frame(width: w * CGFloat(f.spentMinor) / scale)
                            Rectangle().fill(Color.brandFill.opacity(0.28)).frame(width: w * CGFloat(f.projectedMinor - f.spentMinor) / scale)
                        }
                        .clipShape(Capsule())
                        if budget > 0 {
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.gold)
                                .frame(width: 3, height: 20)
                                .offset(x: min(w - 3, w * CGFloat(budget) / scale - 1.5))
                        }
                    }
                }
                .frame(height: 12)
                .padding(.vertical, 6)
                .accessibilityHidden(true)
                legend(Color.brandFill, L.t("stats.fcSoFar"), L.number(f.spentMinor))
                legend(Color.brandFill.opacity(0.28), L.t("stats.fcStill"), L.number(f.projectedMinor - f.spentMinor))
                if budget > 0 {
                    legend(Color.gold, L.t("plan.budget"), L.number(budget, fraction: 0))
                    let diff = budget - f.projectedMinor
                    Pill(text: L.t(diff >= 0 ? "stats.fcUnder" : "stats.fcOver", L.number(abs(diff), fraction: 0)),
                         color: diff >= 0 ? .positive : .warning, background: diff >= 0 ? .positiveTint : .warningTint)
                }
                hint(forecastNote(f))
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    private func legend(_ color: Color, _ label: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(label).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
    }

    // MARK: 3. Trends

    private func trendSection(_ all: [StatEntry], today: Date) -> some View {
        let months = Statistics.trend(all, kind: .month, count: 6, today: today, calendar: calendar)
        let kind = trendKind ?? (months.count >= 4 ? .month : .week)
        let points = kind == .week ? Statistics.trend(all, kind: .week, count: 8, today: today, calendar: calendar) : months
        let most = max(1, points.map { max($0.spentMinor, kind == .month ? $0.incomeMinor : 0) }.max() ?? 1)
        let full = points.filter { !$0.isPartial }
        let height: CGFloat = 140
        return VStack(alignment: .leading, spacing: 8) {
            header("chart.bar.fill", L.t("stats.trTitle"))
            VStack(alignment: .leading, spacing: 10) {
                Segmented(options: [(PeriodKind.week, L.t("stats.trWeeks")), (.month, L.t("stats.trMonths"))],
                          selection: Binding(get: { kind }, set: { trendKind = $0 }), label: L.t("stats.trTitle"))
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(points, id: \.period.start) { p in
                        VStack(spacing: 3) {
                            Text(L.number(p.spentMinor, fraction: 0)).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                            HStack(alignment: .bottom, spacing: 3) {
                                bar(p.spentMinor, most, height, p.isPartial ? Color.brandFill.opacity(0.3) : Color.brandFill, dashed: p.isPartial)
                                if kind == .month { bar(p.incomeMinor, most, height, Color.gold.opacity(p.isPartial ? 0.5 : 1), dashed: false) }
                            }
                            .frame(height: height, alignment: .bottom)
                            Text(kind == .week ? L.shortDay(p.period.start) : L.shortMonth(p.period.start))
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(trendLabel(p, kind))
                    }
                }
                HStack(spacing: 14) {
                    legend(Color.brandFill, L.t("reports.spent"), "")
                    if kind == .month { legend(Color.gold, L.t("common.income"), "") }
                    if points.contains(where: \.isPartial) { legend(Color.brandFill.opacity(0.3), L.t("stats.trPartial"), "") }
                }
                if full.count >= 2 {
                    hint(L.t(kind == .week ? "stats.trAvgW" : "stats.trAvgM",
                             L.number(full.reduce(0) { $0 + $1.spentMinor } / full.count, fraction: 0)))
                }
                if kind == .month {
                    ForEach(months.reversed(), id: \.period.start) { m in
                        Divider()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(L.monthYear(m.period.start)).font(.body.weight(.semibold))
                                    if m.isPartial { Pill(text: L.t("stats.trPartialShort"), color: .secondary, background: .chip) }
                                }
                                Text("\(L.t("reports.spent")) \(L.number(m.spentMinor, fraction: 0)) · \(L.t("common.income")) \(L.number(m.incomeMinor, fraction: 0))")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let r = m.savingsRate {
                                let pct = Int((r * 100).rounded())
                                VStack(alignment: .trailing, spacing: 0) {
                                    Text(changeText(pct))
                                        .font(.body.weight(.semibold)).foregroundStyle(pct < 0 ? Color.negative : Color.positive)
                                    Text(L.t("stats.trSaved")).font(.footnote).foregroundStyle(.secondary)
                                }
                            } else {
                                Text("—").foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if points.count < (kind == .week ? 8 : 6) { hint(L.t("stats.trGrow")) }
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    private func bar(_ value: Int, _ most: Int, _ height: CGFloat, _ color: Color, dashed: Bool) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
            .fill(color)
            .overlay {
                if dashed {
                    UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                        .stroke(Color.brandFill.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .frame(maxWidth: 30)
            .frame(height: max(2, CGFloat(value) / CGFloat(most) * height))
    }

    // MARK: 4. Top spending

    private func topSection(_ all: [StatEntry], today: Date, history: Int) -> some View {
        let todayStart = calendar.startOfDay(for: today)
        let days = max(1, min(30, history))
        let window = Period(kind: .day, start: calendar.date(byAdding: .day, value: -(days - 1), to: todayStart)!,
                            end: calendar.date(byAdding: .day, value: 1, to: todayStart)!)
        let cats = Statistics.categories(all, in: window)
        let pays = Statistics.biggestPayments(all, in: window)
        let places = Statistics.frequentPlaces(all, in: window)
        let most = max(1, cats.first?.amountMinor ?? 1)
        let windowName = L.dayRange(window.start, todayStart)
        return VStack(alignment: .leading, spacing: 8) {
            header("trophy.fill", L.t("stats.topTitle"), windowName)
            VStack(alignment: .leading, spacing: 0) {
                if cats.isEmpty {
                    Text(L.t("reports.noSpend")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    subLabel(L.t("stats.topCats"))
                    ForEach(cats, id: \.categoryID) { c in
                        let cat = category(c.categoryID)
                        NavigationLink {
                            EntryListView(categoryID: cat?.id, period: window, periodTitle: windowName)
                        } label: {
                            HStack(spacing: 12) {
                                CategoryIcon(cat)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(cat?.displayName ?? L.t("cat.other")).font(.body.weight(.semibold)).foregroundStyle(Color.primary)
                                    Meter(value: Double(c.amountMinor) / Double(most), color: Color(hex: cat?.colorHex ?? "5C636E"), height: 4)
                                }
                                Text(L.number(c.amountMinor)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Color.primary)
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                    }
                    subLabel(L.t("stats.topPay"))
                    ForEach(pays, id: \.id) { p in
                        let cat = category(p.categoryID)
                        Button {
                            editing = entries.first { $0.id.uuidString == p.id }
                        } label: {
                            HStack(spacing: 12) {
                                CategoryIcon(cat)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entries.first { $0.id.uuidString == p.id }?.title ?? (cat?.displayName ?? ""))
                                        .font(.body.weight(.semibold)).lineLimit(1)
                                    Text(paymentLine(p.date, cat)).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(L.number(p.amountMinor)).font(.body.weight(.semibold)).monospacedDigit()
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                    }
                    if !places.isEmpty {
                        subLabel(L.t("stats.topOften"))
                        ForEach(Array(places.enumerated()), id: \.offset) { i, p in
                            HStack(spacing: 12) {
                                Text("\(i + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 30, height: 30)
                                    .foregroundStyle(i == 0 ? Color.goldText : Color.secondary)
                                    .background(i == 0 ? Color.goldTint : Color.chip, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.name).font(.body.weight(.semibold)).lineLimit(1)
                                    Text(placeLine(p))
                                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text(L.number(p.amountMinor)).font(.body.weight(.semibold)).monospacedDigit()
                            }
                            .padding(.vertical, 6)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .padding(.bottom, 10)
            .card()
        }
    }

    private func placeLine(_ p: PlaceCount) -> String {
        visitsText(p.visits) + " · " + L.t("stats.avgEach", L.number(p.amountMinor / p.visits))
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

    // MARK: 5. By weekday

    private func weekdaySection(_ all: [StatEntry], today: Date) -> some View {
        let r = Statistics.weekdays(all, today: today, calendar: calendar)
        let best = r.averages.max { $0.averageMinor < $1.averageMinor }
        let most = max(1, best?.averageMinor ?? 1)
        // Any date with the right weekday, for its name.
        func sample(_ weekday: Int) -> Date {
            let base = calendar.startOfDay(for: today)
            let diff = (weekday - calendar.component(.weekday, from: base) + 7) % 7
            return calendar.date(byAdding: .day, value: diff, to: base)!
        }
        let height: CGFloat = 110
        return VStack(alignment: .leading, spacing: 8) {
            header("calendar.day.timeline.left", L.t("stats.wdTitle"))
            VStack(alignment: .leading, spacing: 10) {
                if r.dayCount < 14 {
                    Text(L.t("stats.wdNeed")).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    if let best {
                        Text(L.t("stats.wdTop", L.weekdayName(sample(best.weekday)), L.number(best.averageMinor)))
                            .font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(r.averages, id: \.weekday) { w in
                            let on = w.weekday == best?.weekday
                            VStack(spacing: 3) {
                                Text(L.number(w.averageMinor, fraction: 0)).font(.caption2.weight(on ? .bold : .regular))
                                    .foregroundStyle(on ? Color.primary : Color.secondary).lineLimit(1).minimumScaleFactor(0.7)
                                UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                                    .fill(on ? Color.brandFill : Color.brandTint)
                                    .frame(maxWidth: 30)
                                    .frame(height: max(2, CGFloat(w.averageMinor) / CGFloat(most) * height))
                                    .frame(height: height, alignment: .bottom)
                                Text(L.shortWeekday(sample(w.weekday))).font(.caption2.weight(on ? .bold : .regular))
                                    .foregroundStyle(on ? Color.primary : Color.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(L.weekdayName(sample(w.weekday)) + ": " + L.spokenMoney(w.averageMinor))
                        }
                    }
                    hint(weekdayNote(r.from ?? today, r.dayCount))
                }
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    // MARK: 6. Subscriptions

    private var subscriptionSection: some View {
        let list = activeSubs.map { ($0, azn($0)) }.sorted { $0.1 > $1.1 }
        let month = list.reduce(0) { $0 + $1.1 }
        return VStack(alignment: .leading, spacing: 8) {
            header("arrow.triangle.2.circlepath", L.t("tab.subscriptions"))
            VStack(alignment: .leading, spacing: 8) {
                if list.isEmpty {
                    Text(L.t("stats.subNone")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    HStack(alignment: .top) {
                        big(L.t("stats.subMonth"), L.number(month))
                        big(L.t("stats.subYear"), L.number(month * 12, fraction: 0))
                    }
                    ForEach(list.indices, id: \.self) { i in
                        let s = list[i].0, a = list[i].1
                        Divider()
                        HStack(spacing: 12) {
                            CategoryIcon(s.category)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.body.weight(.semibold)).lineLimit(1)
                                Text(L.t("stats.subYearEach", L.number(a * 12, fraction: 0))).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(L.number(a)).font(.body.weight(.semibold)).monospacedDigit()
                                Text("\(month > 0 ? Int((Double(a) / Double(month) * 100).rounded()) : 0)%").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if list.contains(where: { $0.0.currency != "AZN" }) { hint(L.t("stats.subRates")) }
                }
            }
            .padding(.vertical, 10)
            .card()
        }
    }
}
