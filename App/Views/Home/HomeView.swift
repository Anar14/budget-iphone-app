import SwiftUI
import SwiftData
import BudgetKit

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo

    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: \Subscription.nextDueDate) private var subscriptions: [Subscription]

    @State private var editing: Entry?
    @State private var paying: Subscription?
    @State private var payingFrom: Entry?
    @State private var addingWallet = false
    /// Tapping a wallet card shows only that wallet's entries below; nil shows everything.
    @State private var walletFilter: UUID?
    /// Bumped after "No, it's income" so the payback question disappears.
    @State private var paybackAnswered = 0

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }
    private var cards: [Wallet] { wallets.filter { $0.kind == .card } }
    private var cashWallets: [Wallet] { wallets.filter { $0.kind == .cash } }
    private var today: Date { Date() }
    private var month: Period { Period.containing(today, kind: .month) }

    private var monthEntries: [Entry] { entries.filter { month.contains($0.date) } }
    private var spent: Int { monthEntries.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountMinor } }
    private var income: Int { monthEntries.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountMinor } }

    private var dueSoon: [Subscription] {
        subscriptions.filter { s in
            s.isActive && SubscriptionSchedule.daysUntil(due: s.nextDueDate, today: today) <= 3
        }
    }

    private var needsAttention: [Entry] {
        entries.prefix(300).filter { $0.needsAZNCheck || $0.suggestedSubscriptionID != nil || $0.needsCategory }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.capitalized(L.fullDate(today)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                if wallets.isEmpty {
                    emptyWallets
                } else {
                    walletCarousel
                }

                if let m = MonthlySummary.readyMonth(context) {
                    MonthlySummaryCard(monthStart: m)
                }

                safeToSpendHero
                monthFigures

                if !needsAttention.isEmpty { attentionCard }

                paybackCard
                owedCard

                if !dueSoon.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionTitle(text: L.t("home.dueSoon"))
                        ForEach(dueSoon) { s in
                            SubscriptionRow(subscription: s) { paying = s }
                            if s.id != dueSoon.last?.id { Divider() }
                        }
                    }
                    .card()
                }

                latestSection
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.home"))
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
        .sheet(item: $paying, onDismiss: { payingFrom = nil }) { s in MarkPaidView(subscription: s, existing: payingFrom) }
        .sheet(isPresented: $addingWallet) { NavigationStack { EditWalletView(wallet: nil) } }
    }

    // MARK: Pieces

    private var emptyWallets: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("home.noWallets")).font(.body)
            Button(L.t("wallets.add")) { addingWallet = true }
                .buttonStyle(PrimaryButtonStyle(wide: false))
        }
        .padding(.vertical, 10)
        .card()
    }

    // MARK: Wallets carousel

    private var walletCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                if !cards.isEmpty {
                    Button { withAnimation(.easeOut(duration: 0.2)) { walletFilter = nil } } label: {
                        WalletCard(title: L.t("home.allCards"), systemImage: "creditcard.and.123",
                                   balanceMinor: cards.reduce(0) { $0 + $1.balanceMinor },
                                   footnote: L.t("home.nCards", "\(cards.count)"), isTotal: true,
                                   selected: walletFilter == nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L.t("a11y.showWallet"))
                }
                ForEach(cards + cashWallets) { w in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { walletFilter = walletFilter == w.id ? nil : w.id }
                    } label: {
                        WalletCard(title: w.displayName, systemImage: w.isCash ? "banknote" : "creditcard",
                                   balanceMinor: w.balanceMinor, footnote: nil, isTotal: false,
                                   selected: walletFilter == w.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L.t("a11y.showWallet"))
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .scrollTargetBehavior(.viewAligned)
        .padding(.horizontal, -16)
        .accessibilityLabel(L.t("home.wallets"))
    }

    // MARK: Safe to spend

    @ViewBuilder private var safeToSpendHero: some View {
        if settings.monthlyBudgetMinor > 0 {
            let budget = settings.monthlyBudgetMinor
            let safe = SafeToSpend.perDay(budgetMinor: budget, spentThisMonthMinor: spent, today: today)
            let dayOfMonth = month.elapsedDays(today: today)
            let monthDays = max(1, month.days().count)
            let expected = budget * dayOfMonth / monthDays
            let ahead = spent - expected
            let pill = spent > budget ? L.t("home.overBudget")
                : (ahead >= 100 ? L.t("home.aheadPace", L.number(ahead, fraction: 0)) : L.t("home.onPace"))
            SafeToSpendHero(perDayMinor: safe.perDayMinor,
                            hint: L.t("home.safeHint", L.number(budget, fraction: 0), "\(safe.daysLeft)"),
                            spentRatio: Double(spent) / Double(budget),
                            paceRatio: Double(dayOfMonth) / Double(monthDays),
                            spentLine: L.t("home.spentOf", L.number(spent), L.number(budget, fraction: 0)),
                            pill: pill,
                            isOver: spent > budget,
                            spentMinor: spent)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("home.safe")).font(.subheadline.weight(.semibold)).foregroundStyle(Color.goldText)
                Text(L.t("home.setBudgetHint")).font(.footnote).foregroundStyle(.secondary)
                NavigationLink { PlanView() } label: { Text(L.t("plan.setBudget")) }
                    .buttonStyle(PrimaryButtonStyle(wide: false))
                    .padding(.top, 4)
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    private var monthFigures: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("home.spentIn", L.monthName(today))).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                Text(L.money(spent)).font(.headline).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("common.income")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                Text("+" + L.money(income)).font(.headline).monospacedDigit().foregroundStyle(Color.positive)
                    .minimumScaleFactor(0.7).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .padding(.vertical, 10)
        .card()
    }

    private var attentionCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("home.attention"))
            ForEach(needsAttention) { e in
                if let subID = e.suggestedSubscriptionID, let sub = subscriptions.first(where: { $0.id == subID }) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L.t("home.isThisSub", sub.name)).font(.body.weight(.semibold))
                        Text("\(e.title) · \(L.money(e.amountMinor)) · \(L.dayTitle(e.date))")
                            .font(.footnote).foregroundStyle(.secondary)
                        HStack {
                            Button(L.t("home.yesMarkPaid")) {
                                payingFrom = e
                                paying = sub
                            }
                            .buttonStyle(PrimaryButtonStyle(wide: false))
                            Button(L.t("common.no")) {
                                e.suggestedSubscriptionID = nil
                                try? context.save()
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                    .padding(.vertical, 10)
                } else if e.needsCategory && !e.needsAZNCheck {
                    Button { editing = e } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(L.t("home.pickCategory", e.title), systemImage: "tag")
                                .font(.body.weight(.semibold))
                            Text(L.t("home.pickCategoryHint", L.money(e.amountMinor), L.dayTitle(e.date)))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else if e.needsAZNCheck {
                    Button { editing = e } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("home.checkAZN", e.title)).font(.body.weight(.semibold))
                            if let orig = e.originalAmountMinor, let cur = e.originalCurrency {
                                Text(L.t("home.checkAZNHint", L.money(orig, currency: cur), L.money(e.amountMinor)))
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if e.id != needsAttention.last?.id { Divider() }
            }
        }
        .card()
    }

    // MARK: Split with friends

    @ViewBuilder private var paybackCard: some View {
        let _ = paybackAnswered
        if let sug = SplitService.suggestion(entries) {
            let name = SplitService.friendName(sug.owed.friend, index: sug.owed.index)
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: L.t("home.attention"))
                Text(L.t("home.isPayback", name, sug.owed.entry.title)).font(.body.weight(.semibold))
                Text(L.t("home.isPaybackHint", L.money(sug.income.amountMinor), sug.income.wallet?.displayName ?? "", sug.income.title))
                    .font(.footnote).foregroundStyle(.secondary)
                HStack {
                    Button(L.t("home.yesPayback")) {
                        let action = SplitService.link(income: sug.income, to: sug.owed.entry, friend: sug.owed.index, context)
                        undo.show(L.t("toast.linked"), undo: action)
                    }
                    .buttonStyle(PrimaryButtonStyle(wide: false))
                    Button(L.t("home.noIncome")) {
                        SplitService.dismiss(sug.income)
                        paybackAnswered += 1
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(.vertical, 10)
            .card()
        }
    }

    @ViewBuilder private var owedCard: some View {
        let owed = SplitService.owed(entries)
        if !owed.isEmpty {
            NavigationLink { OwedView() } label: {
                HStack(spacing: 12) {
                    Image(systemName: "person.2.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.gold, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("owed.title")).font(.body.weight(.semibold))
                        Text(SplitService.names(owed))
                            .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Text(L.money(owed.reduce(0) { $0 + $1.friend.amountMinor }))
                        .font(.body.weight(.semibold)).monospacedDigit()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .background(Color.goldTint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Latest, grouped by day

    private var latestSection: some View {
        let wallet = walletFilter
        let recent = Array(entries.lazy.filter { wallet == nil || $0.wallet?.id == wallet || $0.toWallet?.id == wallet }.prefix(8))
        let cal = Calendar.budget()
        var days: [Date] = []
        for e in recent {
            let d = cal.startOfDay(for: e.date)
            if days.last != d { days.append(d) }
        }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L.t("home.latest"))
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(L.t("common.seeAll")) { EntryListView(walletFilter: wallets.first { $0.id == walletFilter }) }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .padding(.top, 8)
            if recent.isEmpty {
                Text(L.t("home.noEntries"))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
                    .card()
            }
            ForEach(days, id: \.self) { day in
                let items = recent.filter { cal.isDate($0.date, inSameDayAs: day) }
                DayHeader(day: day, spentMinor: items.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountMinor })
                VStack(spacing: 0) {
                    ForEach(items) { e in
                        Button { editing = e } label: { EntryRow(entry: e) }
                            .buttonStyle(.plain)
                        if e.id != items.last?.id { Divider() }
                    }
                }
                .card()
            }
        }
    }
}

/// One wallet in the Home carousel. The "All cards" total uses a gold tint.
struct WalletCard: View {
    let title: String
    let systemImage: String
    let balanceMinor: Int
    let footnote: String?
    let isTotal: Bool
    var selected = false
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(title).lineLimit(2)
            } icon: {
                Image(systemName: systemImage)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(isTotal ? Color.goldText : Color.secondary)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(L.number(balanceMinor))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text("AZN").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                if let footnote { Text(footnote).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .padding(12)
        .frame(width: width, alignment: .leading)
        .frame(minHeight: 104)
        .background(isTotal ? Color.goldTint : Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? Color.brand : Color.clear, lineWidth: 1.5))
        .shadow(color: .cardShadow, radius: 8, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(L.spokenMoney(balanceMinor))")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Burgundy card with today's safe-to-spend amount and a gold pacing bar.
/// The white tick marks how much of the budget should be used by today.
struct SafeToSpendHero: View {
    let perDayMinor: Int
    let hint: String
    let spentRatio: Double
    let paceRatio: Double
    let spentLine: String
    let pill: String
    let isOver: Bool
    /// This month's spending; when it changes (a payment came in) the amount counts to its new value,
    /// the bar fills and a small "−12.50 AZN" shows for a moment.
    var spentMinor: Int = 0

    @State private var delta: Int?
    @State private var deltaToken = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t("home.safe"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.onHero2)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(L.number(perDayMinor))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(perDayMinor)))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("AZN").font(.title3.weight(.semibold)).opacity(0.85)
            }
            Text(hint).font(.footnote).opacity(0.85)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.18))
                    Capsule().fill(isOver ? Color(hex: "FF8A80") : Color.gold)
                        .frame(width: max(0, min(1, spentRatio)) * geo.size.width)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.white)
                        .frame(width: 2, height: 20)
                        .offset(x: max(0, min(1, paceRatio)) * geo.size.width - 1)
                }
            }
            .frame(height: 10)
            .padding(.top, 12)
            .accessibilityHidden(true)
            .animation(.easeOut(duration: 0.9), value: spentRatio)
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(spentLine).monospacedDigit()
                    Spacer(minLength: 8)
                    pillView
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(spentLine).monospacedDigit()
                    pillView
                }
            }
            .font(.footnote)
            .padding(.top, 8)
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [.heroTop, .heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(alignment: .topTrailing) {
            ButaShape()
                .stroke(Color.gold.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 120, height: 150)
                .offset(x: 26, y: -20)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .topTrailing) {
            if let d = delta {
                Text((d > 0 ? "−" : "+") + L.money(abs(d)))
                    .font(.footnote.weight(.bold)).monospacedDigit()
                    .foregroundStyle(Color.onHero2)
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .padding(16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
        .animation(.snappy(duration: 0.8), value: perDayMinor)
        .onChange(of: spentMinor) { old, new in
            guard old != new else { return }
            deltaToken += 1
            let token = deltaToken
            withAnimation(.snappy) { delta = new - old }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.2))
                if token == deltaToken { withAnimation(.easeOut) { delta = nil } }
            }
        }
    }

    private var pillView: some View {
        Text(pill)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .foregroundStyle(Color.onHero2)
            .background(Color.white.opacity(0.14), in: Capsule())
    }
}

/// "TODAY            −33.40 AZN" above each day's card.
struct DayHeader: View {
    let day: Date
    let spentMinor: Int

    var body: some View {
        HStack {
            Text(L.dayTitle(day).uppercased(with: L.locale))
            Spacer()
            if spentMinor > 0 { Text("−" + L.money(spentMinor)).monospacedDigit() }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The buta (paisley) from the app icon, drawn as a single curl for the hero card's watermark.
struct ButaShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 120, sy = rect.height / 150
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(70, 10))
        path.addCurve(to: p(108, 84), control1: p(102, 14), control2: p(116, 50))
        path.addCurve(to: p(38, 134), control1: p(100, 120), control2: p(66, 142))
        path.addCurve(to: p(12, 80), control1: p(14, 127), control2: p(4, 102))
        path.addCurve(to: p(58, 66), control1: p(20, 58), control2: p(46, 52))
        path.addCurve(to: p(48, 92), control1: p(68, 77), control2: p(62, 94))
        return path
    }
}
