import SwiftUI
import SwiftData
import BudgetKit

/// One subscription line with its due date and a "Mark as paid" button.
struct SubscriptionRow: View {
    let subscription: Subscription
    var showPayButton = true
    let onPay: () -> Void

    private var status: SubscriptionSchedule.Status {
        SubscriptionSchedule.status(due: subscription.nextDueDate, today: Date())
    }

    private var whenText: String {
        let days = SubscriptionSchedule.daysUntil(due: subscription.nextDueDate, today: Date())
        switch status {
        case .overdue: return L.t("subs.wasDue", L.shortDay(subscription.nextDueDate))
        case .dueToday: return L.t("subs.dueOn", L.t("common.today").lowercased())
        case .upcoming:
            return L.t("subs.dueOn", days == 1 ? L.t("common.tomorrow") : L.shortDay(subscription.nextDueDate))
        }
    }

    private var daysLeft: Int { SubscriptionSchedule.daysUntil(due: subscription.nextDueDate, today: Date()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            info
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { badge; Spacer(minLength: 4); payButton }
                VStack(alignment: .leading, spacing: 8) { badge; payButton }
            }
            .padding(.leading, 50)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 56)
    }

    private var info: some View {
        HStack(spacing: 12) {
            CategoryIcon(subscription.category)
            VStack(alignment: .leading, spacing: 2) {
                Text(subscription.name).font(.body.weight(.semibold)).lineLimit(1)
                if let w = subscription.wallet {
                    Text(w.displayName).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(L.money(subscription.amountMinor, currency: subscription.currency))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(showPayButton ? Color.primary : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// One badge, chosen by date: overdue in red, due today in burgundy, the reminder day in gold.
    @ViewBuilder private var badge: some View {
        if !showPayButton, let paid = subscription.lastPaidDate {
            Pill(text: L.t("subs.paidOn", L.shortDay(paid)), systemImage: "checkmark", color: .positive, background: .positiveTint)
        } else {
            switch status {
            case .overdue:
                Pill(text: L.capitalized(whenText), systemImage: "exclamationmark.triangle.fill", color: .negative, background: .negativeTint)
            case .dueToday:
                Pill(text: L.t("subs.dueToday"), systemImage: "bell.fill", color: .brand, background: .brandTint)
            case .upcoming:
                if daysLeft == 1 {
                    Pill(text: L.t("subs.remindTomorrow"), systemImage: "bell.fill", color: .goldText, background: .goldTint)
                } else {
                    Pill(text: L.capitalized(whenText), systemImage: "calendar", color: .secondary, background: .chip)
                }
            }
        }
    }

    @ViewBuilder private var payButton: some View {
        if showPayButton {
            Button(action: onPay) {
                Label(L.t("subs.markPaid"), systemImage: "checkmark")
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(MarkPaidButtonStyle(filled: status == .overdue))
            .accessibilityLabel(L.t("subs.markPaid") + ", " + subscription.name)
        }
    }
}

/// Mark as paid: filled burgundy when overdue, tinted otherwise. Always a 44 pt target.
struct MarkPaidButtonStyle: ButtonStyle {
    var filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(filled ? Color.white : Color.brand)
            .background(filled ? (configuration.isPressed ? Color.brandPressed : Color.brandFill) : Color.brandTint.opacity(configuration.isPressed ? 0.7 : 1),
                        in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SubscriptionsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Subscription.nextDueDate) private var subscriptions: [Subscription]
    @State private var paying: Subscription?
    @State private var editing: Subscription?
    @State private var adding = false

    private var active: [Subscription] { subscriptions.filter(\.isActive) }
    private var overdue: [Subscription] {
        active.filter { SubscriptionSchedule.status(due: $0.nextDueDate, today: Date()) == .overdue }
    }
    private var upcoming: [Subscription] {
        let paidIDs = Set(paidThisMonth.map(\.id))
        return active.filter { SubscriptionSchedule.status(due: $0.nextDueDate, today: Date()) != .overdue && !paidIDs.contains($0.id) }
    }
    private var paidThisMonth: [Subscription] {
        let month = Period.containing(Date(), kind: .month)
        return active.filter { s in s.lastPaidDate.map { month.contains($0) } ?? false }
    }

    private var monthlyTotal: Int {
        let rates = AppSettings.shared.rates
        return active.reduce(0) { $0 + (rates.toAZN(minor: $1.amountMinor, currency: $1.currency) ?? 0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("subs.perMonth", L.number(monthlyTotal, fraction: 0)))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                    Label(L.t("subs.note"), systemImage: "lock")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                .card()

                group(L.t("subs.overdue"), overdue, canPay: true)
                group(L.t("subs.upcoming"), upcoming, canPay: true)
                group(L.t("subs.paidMonth"), paidThisMonth, canPay: false)

                Button { adding = true } label: {
                    Label(L.t("subs.add"), systemImage: "plus")
                }
                .buttonStyle(SecondaryButtonStyle(wide: true))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.subscriptions"))
        .sheet(item: $paying) { s in MarkPaidView(subscription: s, existing: nil) }
        .sheet(item: $editing) { s in NavigationStack { EditSubscriptionView(subscription: s) } }
        .sheet(isPresented: $adding) { NavigationStack { EditSubscriptionView(subscription: nil) } }
    }

    @ViewBuilder
    private func group(_ title: String, _ list: [Subscription], canPay: Bool) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(text: title)
                ForEach(list) { s in
                    SubscriptionRow(subscription: s, showPayButton: canPay) { paying = s }
                        .contentShape(Rectangle())
                        .onTapGesture { editing = s }
                        .accessibilityAction(named: L.t("common.edit")) { editing = s }
                    if s.id != list.last?.id { Divider() }
                }
            }
            .card()
        }
    }
}

/// Records the payment on the day it is tapped, from the chosen card, with the AZN the bank took.
struct MarkPaidView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var allWallets: [Wallet]

    let subscription: Subscription
    /// An Apple Pay entry that turned out to be this subscription.
    let existing: Entry?

    @State private var walletID: UUID?
    @State private var aznText = ""

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(L.money(subscription.amountMinor, currency: subscription.currency)) · \(L.shortDay(subscription.nextDueDate))")
                        .foregroundStyle(.secondary)
                    if existing == nil {
                        LabeledField(label: L.t("subs.payFrom")) {
                            FlowLayout {
                                ForEach(wallets) { w in
                                    ChipButton(title: w.displayName, selected: walletID == w.id) { walletID = w.id }
                                }
                            }
                        }
                        if subscription.currency != "AZN" {
                            LabeledField(label: L.t("add.aznCharged")) {
                                MoneyField(title: L.t("add.aznCharged"), text: $aznText)
                            }
                            Text(L.t("add.aznChargedHint")).font(.footnote).foregroundStyle(.secondary)
                        }
                    } else if let e = existing {
                        Text(L.t("subs.useExisting", e.title, L.money(e.amountMinor)))
                    }
                    Button(L.t("subs.markPaid")) { save() }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 8)
                }
                .padding(16)
            }
            .background(Color.screen)
            .navigationTitle(subscription.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            walletID = subscription.wallet?.id ?? wallets.first?.id
            let azn = subscription.currency == "AZN"
                ? subscription.amountMinor
                : (AppSettings.shared.rates.toAZN(minor: subscription.amountMinor, currency: subscription.currency) ?? subscription.amountMinor)
            aznText = MoneyFormat.plain(azn)
        }
    }

    private func save() {
        let oldDue = subscription.nextDueDate
        let oldPaid = subscription.lastPaidDate
        let wallet = wallets.first { $0.id == walletID }
        let azn: Int
        if subscription.currency == "AZN" {
            azn = subscription.amountMinor
        } else {
            azn = MoneyField.minor(aznText) ?? subscription.amountMinor
        }
        let entry = EntryService.markPaid(subscription, wallet: wallet, aznMinor: azn, existing: existing, context)
        let createdNew = existing == nil
        let sub = subscription
        let ctx = context
        undo.show(L.t("subs.markedPaid", subscription.name)) {
            sub.nextDueDate = oldDue
            sub.lastPaidDate = oldPaid
            if createdNew { ctx.delete(entry) } else { entry.suggestedSubscriptionID = sub.id }
            try? ctx.save()
            NotificationService.rescheduleSubscriptions(ctx)
        }
        dismiss()
    }
}

struct EditSubscriptionView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var allWallets: [Wallet]

    let subscription: Subscription?

    @State private var name = ""
    @State private var priceText = ""
    @State private var currency = "AZN"
    @State private var billingDay = Calendar.current.component(.day, from: Date())
    @State private var walletID: UUID?
    @State private var categoryID: UUID?
    @State private var loaded = false

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && MoneyField.minor(priceText, currency: currency) != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                LabeledField(label: L.t("subs.name")) { TextInput(title: L.t("subs.name"), text: $name, placeholder: "Spotify") }
                LabeledField(label: L.t("subs.price")) { MoneyField(title: L.t("subs.price"), text: $priceText) }
                LabeledField(label: L.t("add.currency")) {
                    FlowLayout {
                        ForEach(["AZN", "USD", "EUR"], id: \.self) { c in
                            ChipButton(title: c, selected: currency == c) { currency = c }
                        }
                        Menu {
                            ForEach(Currency.common.filter { !["AZN", "USD", "EUR"].contains($0) }, id: \.self) { c in
                                Button(c) { currency = c }
                            }
                        } label: {
                            ChipLabel(title: ["AZN", "USD", "EUR"].contains(currency) ? L.t("common.more") : currency,
                                      selected: !["AZN", "USD", "EUR"].contains(currency))
                        }
                    }
                }
                LabeledField(label: L.t("subs.billDay")) {
                    Picker(L.t("subs.billDay"), selection: $billingDay) {
                        ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                }
                LabeledField(label: L.t("subs.payFrom")) {
                    FlowLayout {
                        ForEach(wallets) { w in
                            ChipButton(title: w.displayName, selected: walletID == w.id) { walletID = w.id }
                        }
                    }
                }
                LabeledField(label: L.t("add.category")) {
                    CategoryPicker(kind: .expense, selection: $categoryID)
                }
                Text(L.t("subs.reminderHint")).font(.footnote).foregroundStyle(.secondary)

                Button(L.t("common.save")) { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSave)
                    .padding(.top, 8)

                if let s = subscription {
                    Button(L.t("subs.delete"), role: .destructive) { delete(s) }
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
            }
            .padding(16)
        }
        .background(Color.screen)
        .navigationTitle(subscription == nil ? L.t("subs.add") : L.t("subs.edit"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let s = subscription {
            name = s.name
            priceText = MoneyFormat.plain(s.amountMinor, currency: s.currency)
            currency = s.currency
            billingDay = s.billingDay
            walletID = s.wallet?.id
            categoryID = s.category?.id
        } else {
            walletID = wallets.first(where: { $0.kind == .card })?.id ?? wallets.first?.id
            categoryID = EntryService.category(key: "subscriptions", context)?.id
        }
    }

    private func save() {
        guard let price = MoneyField.minor(priceText, currency: currency) else { return }
        let wallet = wallets.first { $0.id == walletID }
        let category = EntryService.categories(context).first { $0.id == categoryID }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let s = subscription {
            let dayChanged = s.billingDay != billingDay
            s.name = trimmed
            s.amountMinor = price
            s.currency = currency
            s.billingDay = billingDay
            s.wallet = wallet
            s.category = category
            if dayChanged {
                s.nextDueDate = SubscriptionSchedule.dueDate(billingDay: billingDay, inMonthOf: s.nextDueDate)
            }
        } else {
            let due = SubscriptionSchedule.firstDue(billingDay: billingDay, onOrAfter: Date())
            context.insert(Subscription(name: trimmed, amountMinor: price, currency: currency, billingDay: billingDay,
                                        nextDueDate: due, wallet: wallet, category: category))
        }
        try? context.save()
        NotificationService.rescheduleSubscriptions(context)
        Task { _ = await NotificationService.requestPermission() }
        undo.show(L.t("toast.saved"))
        dismiss()
    }

    private func delete(_ s: Subscription) {
        // Kept but switched off, so it can be brought back.
        s.isActive = false
        try? context.save()
        NotificationService.rescheduleSubscriptions(context)
        let ctx = context
        undo.show(L.t("toast.deleted")) {
            s.isActive = true
            try? ctx.save()
            NotificationService.rescheduleSubscriptions(ctx)
        }
        dismiss()
    }
}
