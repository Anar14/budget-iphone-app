import SwiftUI
import SwiftData
import BudgetKit

/// Change an entry's amount, category, wallet or date; split it into two; or delete it.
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
    @State private var loaded = false
    @State private var splitting = false
    @State private var confirmDelete = false

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived || $0.id == entry.wallet?.id || $0.id == entry.toWallet?.id } }
    private var canSave: Bool { MoneyField.minor(amountText) != nil && walletID != nil && !(kind == .transfer && walletID == toWalletID) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(L.dayTitle(entry.date)), \(L.date(entry.date, "HHmm")) · \(L.t("source.\(entry.source.rawValue)"))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if entry.kind != .transfer {
                        Segmented(options: [(EntryKind.expense, L.t("kind.expense")), (.income, L.t("kind.income"))],
                                  selection: $kind, label: L.t("add.type"))
                    }

                    LabeledField(label: L.t("edit.amountAZN")) { MoneyField(title: L.t("edit.amountAZN"), text: $amountText) }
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
                    LabeledField(label: L.t("edit.merchant")) { TextInput(title: L.t("edit.merchant"), text: $merchant) }
                    LabeledField(label: L.t("edit.note")) { TextInput(title: L.t("edit.note"), text: $note) }
                    LabeledField(label: L.t("edit.tags")) { TextInput(title: L.t("edit.tags"), text: $tags, placeholder: L.t("edit.tagsHint")) }
                    DatePicker(L.t("add.date"), selection: $date, in: ...Date().addingTimeInterval(86400 * 365), displayedComponents: [.date, .hourAndMinute])
                        .frame(minHeight: 48)

                    Button(L.t("common.save"), action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)
                        .padding(.top, 8)

                    if entry.kind == .expense {
                        Button { splitting = true } label: {
                            Label(L.t("edit.split"), systemImage: "square.split.2x1")
                        }
                        .buttonStyle(SecondaryButtonStyle(wide: true))
                    }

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
            .confirmationDialog(L.t("edit.deleteQ"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L.t("common.delete"), role: .destructive) {
                    EntryService.delete([entry], context, undo: undo)
                    dismiss()
                }
            }
            .sheet(isPresented: $splitting) { SplitEntryView(entry: entry) { dismiss() } }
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
    }

    private func save() {
        guard let amount = MoneyField.minor(amountText) else { return }
        let before = EntryService.Snapshot(entry)
        let oldDate = entry.date
        let oldMerchant = entry.merchant
        let oldCategoryID = entry.category?.id
        let categories = EntryService.categories(context, includeArchived: true)
        let newCategory = categories.first { $0.id == categoryID }

        // Saving is the check: the person has seen the AZN amount, even when it stays the same.
        entry.needsAZNCheck = false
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
        let movedSubs = EntryService.paymentDateChanged(entry, from: oldDate, oldMerchant: oldMerchant, context)

        var message = L.t("toast.saved")
        if kind != .transfer, let c = newCategory, c.id != oldCategoryID, !entry.merchant.isEmpty, !entry.isSettleUp {
            EntryService.learn(merchant: entry.merchant, category: c, context)
            message = L.t("toast.learned", entry.merchant, c.displayName)
        }
        try? context.save()
        if entry.kind == .expense { EntryService.checkLimit(for: entry, context) }

        let e = entry
        let ctx = context
        undo.show(message) {
            before.apply(to: e, ctx)
            for s in movedSubs { s.lastPaidDate = oldDate }
            try? ctx.save()
        }
        dismiss()
    }
}

/// Takes part of an expense out into a second entry with its own category.
struct SplitEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo

    let entry: Entry
    let onDone: () -> Void

    @State private var partText = ""
    @State private var categoryID: UUID?

    private var part: Int? {
        guard let p = MoneyField.minor(partText), p < entry.amountMinor else { return nil }
        return p
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("split.intro", L.money(entry.amountMinor))).foregroundStyle(.secondary)
                    LabeledField(label: L.t("split.part")) { MoneyField(title: L.t("split.part"), text: $partText) }
                    if let p = part {
                        Text(L.t("split.remaining", L.money(entry.amountMinor - p), entry.category?.displayName ?? ""))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    LabeledField(label: L.t("add.category")) { CategoryPicker(kind: .expense, selection: $categoryID) }
                    Button(L.t("split.do"), action: split)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(part == nil || categoryID == nil)
                }
                .padding(16)
            }
            .background(Color.screen)
            .navigationTitle(L.t("edit.split"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } } }
        }
    }

    private func split() {
        guard let p = part else { return }
        let category = EntryService.categories(context).first { $0.id == categoryID }
        let originalAmount = entry.amountMinor
        let originalForeign = entry.originalAmountMinor
        let newEntry = Entry(date: entry.date, kind: .expense, amountMinor: p, wallet: entry.wallet, category: category, source: entry.source)
        newEntry.merchant = entry.merchant
        newEntry.note = entry.note
        entry.amountMinor = originalAmount - p
        if let o = originalForeign, originalAmount > 0 {
            // Share the foreign amount in the same proportion.
            let share = Int((Double(o) * Double(p) / Double(originalAmount)).rounded())
            newEntry.originalAmountMinor = share
            newEntry.originalCurrency = entry.originalCurrency
            entry.originalAmountMinor = o - share
        }
        context.insert(newEntry)
        try? context.save()
        let e = entry
        let ctx = context
        undo.show(L.t("toast.split")) {
            e.amountMinor = originalAmount
            e.originalAmountMinor = originalForeign
            ctx.delete(newEntry)
            try? ctx.save()
        }
        dismiss()
        onDone()
    }
}
