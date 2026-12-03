import SwiftUI
import SwiftData
import BudgetKit

/// One subscription line with its due date and a "Mark as paid" button.
struct SubscriptionRow: View {
    let subscription: Subscription
    var showPayButton = true
    /// For a paid row: takes the payment back.
    var onUndo: (() -> Void)? = nil
    /// For a paid row: moves the payment to another day.
    var onChangeDate: (() -> Void)? = nil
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
        if !showPayButton, let onUndo {
            HStack(spacing: 12) {
                if let onChangeDate {
                    Button(L.t("subs.changeDate"), action: onChangeDate)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.brand)
                        .frame(minWidth: 44, minHeight: 44)
                        .buttonStyle(.plain)
                        .accessibilityLabel(L.t("subs.changeDate") + ", " + subscription.name)
                }
                Button(L.t("common.undo"), action: onUndo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .frame(minWidth: 44, minHeight: 44)
                    .buttonStyle(.plain)
                    .accessibilityLabel(L.t("common.undo") + ", " + subscription.name)
            }
        } else if showPayButton {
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
    @Environment(UndoCenter.self) private var undo
    @Query(sort: \Subscription.nextDueDate) private var subscriptions: [Subscription]
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var wallets: [Wallet]
    @State private var paying: Subscription?
    @State private var changingDate: Subscription?
    @State private var editing: Subscription?
    @State private var adding = false
    @State private var paidOpen = false
    @State private var paidCount = 0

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
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("subs.perMonth", L.number(monthlyTotal, fraction: 0)))
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .monospacedDigit()
                    Label(L.t("subs.note"), systemImage: "lock")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                .card()

                group(L.t("subs.overdue"), overdue, canPay: true, alert: true)
                group(L.t("subs.upcoming"), upcoming, canPay: true)

                if !paidThisMonth.isEmpty {
                    DisclosureGroup(isExpanded: $paidOpen) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(paidThisMonth) { s in
                                SubscriptionRow(subscription: s, showPayButton: false, onUndo: { unpay(s) }, onChangeDate: { changingDate = s }) {}
                                    .contentShape(Rectangle())
                                    .onTapGesture { editing = s }
                                if s.id != paidThisMonth.last?.id { Divider() }
                            }
                        }
                        .card()
                        .padding(.top, 6)
                    } label: {
                        Text("\(L.t("subs.paidMonth")) · \(paidThisMonth.count)")
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                            .frame(minHeight: 44)
                    }
                    .tint(.secondary)
                    .padding(.top, 8)
                }

                Button { adding = true } label: {
                    Label(L.t("subs.add"), systemImage: "plus")
                }
                .buttonStyle(SecondaryButtonStyle(wide: true))
                .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.subscriptions"))
        .sensoryFeedback(.success, trigger: paidCount)
        .sheet(item: $paying) { s in MarkPaidView(subscription: s, existing: nil) }
        .sheet(item: $changingDate) { s in ChangePaidDateView(subscription: s) }
        .sheet(item: $editing) { s in NavigationStack { EditSubscriptionView(subscription: s) } }
        .sheet(isPresented: $adding) { NavigationStack { EditSubscriptionView(subscription: nil) } }
    }

    /// The section name sits above the card; overdue is red so it is seen first.
    @ViewBuilder
    private func group(_ title: String, _ list: [Subscription], canPay: Bool, alert: Bool = false) -> some View {
        if !list.isEmpty {
            Label(title, systemImage: alert ? "exclamationmark.triangle.fill" : "calendar")
                .labelStyle(TitleOnlyIfNotAlert(alert: alert))
                .font(.headline)
                .foregroundStyle(alert ? Color.negative : Color.primary)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(list) { s in
                    SubscriptionRow(subscription: s, showPayButton: canPay) { pay(s) }
                        .contentShape(Rectangle())
                        .onTapGesture { editing = s }
                        .accessibilityAction(named: L.t("common.edit")) { editing = s }
                    if s.id != list.last?.id { Divider() }
                }
            }
            .card()
        }
    }

    /// AZN bills are paid with one tap from their card, with Undo. Other currencies ask what the bank took.
    private func pay(_ s: Subscription) {
        guard s.currency == "AZN" else { paying = s; return }
        let wallet = s.wallet ?? wallets.first { !$0.isArchived }
        let oldDue = s.nextDueDate, oldPaid = s.lastPaidDate
        let entry = EntryService.markPaid(s, wallet: wallet, aznMinor: s.amountMinor, date: EntryService.defaultPayDate(s), context)
        paidCount += 1
        let ctx = context
        undo.show(L.t("subs.markedPaid", s.name)) {
            s.nextDueDate = oldDue
            s.lastPaidDate = oldPaid
            ctx.delete(entry)
            try? ctx.save()
            NotificationService.rescheduleSubscriptions(ctx)
        }
    }

    /// Takes back this month's payment: removes the entry and moves the due date back one cycle.
    private func unpay(_ s: Subscription) {
        guard let paid = s.lastPaidDate else { return }
        let cal = Calendar.budget()
        let day = cal.startOfDay(for: paid)
        let entries = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        if let e = entries.first(where: { $0.source == .subscription && $0.merchant == s.name && cal.startOfDay(for: $0.date) == day }) {
            context.delete(e)
        }
        if let back = cal.date(byAdding: .month, value: -1, to: s.nextDueDate) {
            var comps = cal.dateComponents([.year, .month], from: back)
            let days = cal.range(of: .day, in: .month, for: back)?.count ?? 28
            comps.day = min(s.billingDay, days)
            s.nextDueDate = cal.date(from: comps).map { cal.startOfDay(for: $0) } ?? back
        }
        s.lastPaidDate = nil
        try? context.save()
        NotificationService.rescheduleSubscriptions(context)
        undo.show(L.t("subs.unpaid", s.name), undo: nil)
    }
}

private struct TitleOnlyIfNotAlert: LabelStyle {
    let alert: Bool
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            if alert { configuration.icon }
            configuration.title
        }
    }
}

/// Moves a payment to another day: the entry in the history and the subscription's paid date move together.
struct ChangePaidDateView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo

    let subscription: Subscription
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(L.money(subscription.amountMinor, currency: subscription.currency))")
                    .foregroundStyle(.secondary)
                DatePicker(L.t("subs.paidDate"), selection: $date, in: ...Date(), displayedComponents: .date)
                Button(L.t("common.save")) { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Color.screen)
            .navigationTitle(subscription.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
            }
        }
        .presentationDetents([.medium])
        .onAppear { date = subscription.lastPaidDate ?? Date() }
    }

    private func save() {
        let sub = subscription
        let entry = EntryService.paymentEntry(for: sub, context)
        let oldPaid = sub.lastPaidDate, oldEntryDate = entry?.date
        // Keep the time of day the payment was written, on the new day.
        let cal = Calendar.budget()
        var newDate = date
        if let old = oldEntryDate {
            let t = cal.dateComponents([.hour, .minute], from: old)
            newDate = cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: 0, of: date) ?? date
        }
        entry?.date = newDate
        sub.lastPaidDate = newDate
        try? context.save()
        let ctx = context
        undo.show(L.t("toast.saved")) {
            sub.lastPaidDate = oldPaid
            if let entry, let oldEntryDate { entry.date = oldEntryDate }
            try? ctx.save()
        }
        dismiss()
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
    @State private var payDate = Date()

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
                        DatePicker(L.t("subs.paidDate"), selection: $payDate, in: ...Date(), displayedComponents: .date)
                            .padding(.top, 4)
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
            payDate = existing?.date ?? EntryService.defaultPayDate(subscription)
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
        let entry = EntryService.markPaid(subscription, wallet: wallet, aznMinor: azn, date: existing?.date ?? payDate, existing: existing, context)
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
