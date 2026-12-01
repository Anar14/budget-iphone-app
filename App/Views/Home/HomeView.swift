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
        entries.prefix(300).filter { $0.needsAZNCheck || $0.suggestedSubscriptionID != nil }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.capitalized(L.date(today, "EEEEdMMMM")))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                if wallets.isEmpty {
                    emptyWallets
                } else {
                    cardsHero
                    if !cashWallets.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(cashWallets) { w in walletRow(w, onBrand: false) }
                        }
                        .card()
                    }
                }

                monthCard

                if !needsAttention.isEmpty { attentionCard }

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

                latestCard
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

    private var cardsHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L.t("home.allCards"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.88))
                .padding(.top, 10)
            Text(L.money(cards.reduce(0) { $0 + $1.balanceMinor }))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(.bottom, 4)
                .accessibilityLabel(L.t("home.allCards") + ", " + L.spokenMoney(cards.reduce(0) { $0 + $1.balanceMinor }))
            ForEach(cards) { w in
                Divider().overlay(Color.white.opacity(0.25))
                walletRow(w, onBrand: true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func walletRow(_ w: Wallet, onBrand: Bool) -> some View {
        NavigationLink {
            EntryListView(walletFilter: w)
        } label: {
            HStack(spacing: 12) {
                PlainIcon(systemName: w.isCash ? "banknote" : "creditcard", tinted: onBrand)
                Text(w.displayName)
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(L.number(w.balanceMinor))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(onBrand ? Color.white : Color.secondary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(onBrand ? Color.white : Color.primary)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(w.displayName), \(L.spokenMoney(w.balanceMinor))")
        .accessibilityHint(L.t("a11y.showWallet"))
    }

    private var monthCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t("home.spentIn", L.monthName(today)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            Text(L.money(spent))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            HStack(spacing: 4) {
                Text(L.t("common.income") + ":")
                Text("+" + L.money(income)).foregroundStyle(Color.positive).monospacedDigit()
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)

            if settings.monthlyBudgetMinor > 0 {
                let safe = SafeToSpend.perDay(budgetMinor: settings.monthlyBudgetMinor, spentThisMonthMinor: spent, today: today)
                Divider().padding(.vertical, 6)
                Text(L.t("home.safe")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Text(L.money(safe.perDayMinor))
                    .font(.title.weight(.bold))
                    .monospacedDigit()
                Text(L.t("home.safeHint", L.number(settings.monthlyBudgetMinor, fraction: 0), "\(safe.daysLeft)"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 8)
        .card()
        .accessibilityElement(children: .combine)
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

    private var latestCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionTitle(text: L.t("home.latest"))
                Spacer()
                NavigationLink(L.t("common.seeAll")) { EntryListView(walletFilter: nil) }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
            }
            if entries.isEmpty {
                Text(L.t("home.noEntries"))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
            }
            ForEach(entries.prefix(6)) { e in
                Button { editing = e } label: { EntryRow(entry: e) }
                    .buttonStyle(.plain)
                if e.id != entries.prefix(6).last?.id { Divider() }
            }
        }
        .card()
    }
}
