import SwiftUI
import SwiftData
import BudgetKit

/// Change an entry's amount, category, wallet or date or delete it.
struct EditEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]

    let entry: Entry

    @State private var kind: EntryKind = .expense
    @State private var amountText = ""
    @State private var originalText = ""
    @State private var categoryID: UUID?
    @State private var walletID: UUID?
    @State private var toWalletID: UUID?
    @State private var merchant = ""
    @State private var note = ""
    @State private var tags = ""
    @State private var date = Date()
    @State private var friendName = ""
    @State private var splitOn = false
    @State private var splitRows = [SplitRow()]
    @State private var loaded = false
    @State private var confirmDelete = false
    /// After changing the category: other payments from the same shop that could move too.
    @State private var moveOffer: MoveOffer?

    struct MoveOffer {
        let entries: [Entry]
        let category: Category
    }

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived || $0.id == entry.wallet?.id || $0.id == entry.toWallet?.id } }
    private var canSave: Bool {
        MoneyField.minor(amountText) != nil && walletID != nil && !(kind == .transfer && walletID == toWalletID)
            && !(splitting && SplitRow.bill(splitRows, totalMinor: MoneyField.minor(amountText)) == nil)
    }
    private var splitting: Bool { kind == .expense && splitOn }
    /// Once a friend has paid back or was forgiven, the split can't be switched off (only changed).
    private var splitLocked: Bool { entry.split?.friends.contains { $0.status != .owed } ?? false }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(L.dayTitle(entry.date)), \(L.date(entry.date, "HHmm")) · \(L.t("source.\(entry.source.rawValue)"))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if entry.kind != .transfer && !splitting {
                        Segmented(options: [(EntryKind.expense, L.t("kind.expense")), (.income, L.t("kind.income"))],
                                  selection: $kind, label: L.t("add.type"))
                    }

                    let amountLabel = L.t(splitting ? "split.totalPaid" : "edit.amountAZN")
                    LabeledField(label: amountLabel) { MoneyField(title: amountLabel, text: $amountText) }
                    if entry.isForeign, let cur = entry.originalCurrency {
                        LabeledField(label: L.t("edit.original", cur)) { MoneyField(title: L.t("edit.original", cur), text: $originalText) }
                        if entry.needsAZNCheck {
                            Text(L.t("edit.checkHint")).font(.footnote).foregroundStyle(Color.warning)
                        }
                    }

                    if kind == .transfer {
                        LabeledField(label: L.t("add.from")) { WalletChips(wallets: wallets, selection: $walletID) }
                        LabeledField(label: L.t("add.to")) { WalletChips(wallets: wallets, selection: $toWalletID) }
                    } else {
                        LabeledField(label: L.t("add.category")) {
                            CategoryPicker(kind: kind == .income ? .income : .expense, selection: $categoryID)
                        }
                        LabeledField(label: L.t("add.wallet")) { WalletChips(wallets: wallets, selection: $walletID) }
                    }

                    if entry.isSettleUp {
                        LabeledField(label: L.t("add.friend")) { TextInput(title: L.t("add.friend"), text: $friendName) }
                    }
                    if kind == .expense && !entry.isSettleUp {
                        Toggle(isOn: $splitOn) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L.t("split.toggle")).font(.body.weight(.semibold))
                                Text(L.t("split.toggleHint")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(splitLocked)
                        .frame(minHeight: 56)
                        if splitOn {
                            SplitEditor(totalMinor: MoneyField.minor(amountText), rows: $splitRows, wallets: wallets.filter { !$0.isArchived })
                                .padding(.vertical, 6)
                        }
                    }
                    LabeledField(label: L.t("edit.merchant")) { TextInput(title: L.t("edit.merchant"), text: $merchant) }
                    LabeledField(label: L.t("edit.note")) { TextInput(title: L.t("edit.note"), text: $note) }
                    LabeledField(label: L.t("edit.tags")) { TextInput(title: L.t("edit.tags"), text: $tags, placeholder: L.t("edit.tagsHint")) }
                    DatePicker(L.t("add.date"), selection: $date, in: ...Date().addingTimeInterval(86400 * 365), displayedComponents: [.date, .hourAndMinute])
                        .frame(minHeight: 48)

                    Button(L.t("common.save"), action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)
                        .padding(.top, 8)

                    Button(role: .destructive) { confirmDelete = true } label: {
                        Text(L.t("common.delete"))
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.negative, lineWidth: 1.5))
                            .foregroundStyle(Color.negative)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(Color.screen)
            .navigationTitle(L.t("edit.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L.t("common.save"), action: save).disabled(!canSave) }
            }
            .confirmationDialog(moveOffer.map { L.t("move.title", "\($0.entries.count)", entry.merchant, $0.category.displayName) } ?? "",
                                isPresented: Binding(get: { moveOffer != nil }, set: { shown in
                                    // Closed without a choice: same as "Only this one". Runs after a button's own action.
                                    if !shown { DispatchQueue.main.async { if moveOffer != nil { moveOffer = nil; dismiss() } } }
                                }),
                                titleVisibility: .visible) {
                Button(L.t("move.all")) { moveOthers() }
                Button(L.t("move.one"), role: .cancel) { moveOffer = nil; dismiss() }
            }
            .confirmationDialog(L.t("edit.deleteQ"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L.t("common.delete"), role: .destructive) {
                    EntryService.delete([entry], context, undo: undo)
                    dismiss()
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        kind = entry.kind
        amountText = MoneyFormat.plain(entry.amountMinor)
        if let o = entry.originalAmountMinor, let c = entry.originalCurrency { originalText = MoneyFormat.plain(o, currency: c) }
        categoryID = entry.category?.id
        walletID = entry.wallet?.id
        toWalletID = entry.toWallet?.id
        merchant = entry.merchant
        note = entry.note
        tags = entry.tagsText
        date = entry.date
        friendName = entry.friendName
        if let s = entry.split {
            splitOn = true
            splitRows = SplitRow.rows(from: s)
            amountText = MoneyFormat.plain(s.paidMinor)
        }
    }

    private func save() {
        guard let amount = MoneyField.minor(amountText) else { return }
        let before = EntryService.Snapshot(entry)
        let oldDate = entry.date
        let oldMerchant = entry.merchant
        let oldCategoryID = entry.category?.id
        let wasAIGuess = entry.categoryAIGuessed
        let categories = EntryService.categories(context, includeArchived: true)
        let newCategory = categories.first { $0.id == categoryID }

        // Saving is the check: the person has seen the AZN amount and the category, even when they stay the same.
        entry.needsAZNCheck = false
        entry.categoryGuessed = false
        entry.categoryAIGuessed = false
        entry.kind = kind
        entry.amountMinor = amount
        if entry.isForeign, let c = entry.originalCurrency, let o = MoneyField.minor(originalText, currency: c) {
            entry.originalAmountMinor = o
        }
        entry.wallet = allWallets.first { $0.id == walletID }
        if kind == .transfer {
            entry.toWallet = allWallets.first { $0.id == toWalletID }
        } else {
            entry.category = newCategory
        }
        entry.merchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.tagsText = tags
        entry.date = date
        entry.friendName = friendName
        var paybacks: [Entry] = []
        if splitting, let bill = SplitRow.bill(splitRows, totalMinor: amount) {
            entry.split = bill
            // Paid back on this screen into another wallet: the money moved from the expense's wallet.
            for (i, r) in splitRows.enumerated() where r.changedHere && r.status == .paid {
                guard let to = allWallets.first(where: { $0.id == r.paidInto }), let from = entry.wallet, to.id != from.id else { continue }
                let t = Entry(date: Date(), kind: .transfer, amountMinor: bill.friends[i].amountMinor, wallet: nil, category: nil)
                t.merchant = L.t("split.paybackTransfer", SplitService.friendName(bill.friends[i], index: i))
                context.insert(t)
                t.wallet = from
                t.toWallet = to
                paybacks.append(t)
            }
        } else {
            entry.splitText = ""
        }
        let movedSubs = EntryService.paymentDateChanged(entry, from: oldDate, oldMerchant: oldMerchant, context)

        var message = L.t("toast.saved")
        var others: [Entry] = []
        // A new category teaches the app the shop; so does saving an Apple Intelligence guess as it is.
        if kind != .transfer, let c = newCategory, c.id != oldCategoryID || wasAIGuess, !entry.merchant.isEmpty, !entry.isSettleUp {
            if !EntryService.isAlwaysAsk(merchant: entry.merchant, context) {
                EntryService.learn(merchant: entry.merchant, category: c, context)
                message = L.t("toast.learned", entry.merchant, c.displayName)
            }
            others = EntryService.samePlaceEntries(as: entry, otherThan: c, context)
        }
        try? context.save()
        if entry.kind == .expense { EntryService.checkLimit(for: entry, context) }

        let e = entry
        let ctx = context
        undo.show(message) {
            before.apply(to: e, ctx)
            for t in paybacks { ctx.delete(t) }
            for s in movedSubs { s.lastPaidDate = oldDate }
            try? ctx.save()
        }
        if let c = newCategory, !others.isEmpty {
            moveOffer = MoveOffer(entries: others, category: c)
        } else {
            dismiss()
        }
    }

    /// "Move all": the other payments from this shop go to the new category too, with Undo.
    private func moveOthers() {
        guard let offer = moveOffer else { return }
        let before = offer.entries.map { ($0, $0.category, $0.categoryGuessed) }
        for e in offer.entries {
            e.category = offer.category
            e.categoryGuessed = false
        }
        try? context.save()
        let ctx = context
        undo.show(L.t("move.done", "\(offer.entries.count)", offer.category.displayName)) {
            for (e, c, g) in before { e.category = c; e.categoryGuessed = g }
            try? ctx.save()
        }
        moveOffer = nil
        dismiss()
    }
}
