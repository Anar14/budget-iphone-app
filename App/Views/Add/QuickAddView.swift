import SwiftUI
import SwiftData
import BudgetKit

/// Category chips: the most used first, with "More" to show them all.
struct CategoryPicker: View {
    @Environment(\.modelContext) private var context
    let kind: CategoryKind
    @Binding var selection: UUID?
    var compact = false
    var onPick: (() -> Void)? = nil

    @State private var showAll = false

    var body: some View {
        let ordered = EntryService.categoriesByUse(kind: kind, context)
        var shown = compact && !showAll ? Array(ordered.prefix(5)) : ordered
        if compact && !showAll, let sel = selection, !shown.contains(where: { $0.id == sel }),
           let selected = ordered.first(where: { $0.id == sel }) {
            shown.append(selected)
        }
        return VStack(alignment: .leading, spacing: 4) {
            FlowLayout {
                ForEach(shown) { c in
                    ChipButton(title: c.displayName, colorHex: c.colorHex, selected: selection == c.id) {
                        selection = c.id
                        onPick?()
                    }
                }
            }
            if compact && ordered.count > 5 {
                Button(showAll ? L.t("common.fewer") : L.t("common.moreCount", "\(ordered.count)")) { showAll.toggle() }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
    }
}

struct WalletChips: View {
    let wallets: [Wallet]
    @Binding var selection: UUID?

    var body: some View {
        FlowLayout {
            ForEach(wallets) { w in
                ChipButton(title: w.displayName, selected: selection == w.id) { selection = w.id }
            }
        }
    }
}

struct QuickAddView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]

    @State private var kind: EntryKind = .expense
    @State private var amountText = ""
    @State private var currency = "AZN"
    @State private var aznText = ""
    @State private var categoryID: UUID?
    @State private var userPickedCategory = false
    @State private var walletID: UUID?
    @State private var toWalletID: UUID?
    @State private var feeText = ""
    @State private var merchant = ""
    @State private var dayChoice = 0 // 0 today, 1 yesterday, 2 other
    @State private var otherDate = Date()
    @State private var settleUp = false
    @State private var friendName = ""
    @State private var loaded = false

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }
    private var amountMinor: Int? { MoneyField.minor(amountText, currency: kind == .expense ? currency : "AZN") }
    private var sameWallets: Bool { kind == .transfer && walletID != nil && walletID == toWalletID }
    private var canSave: Bool {
        amountMinor != nil && walletID != nil && !sameWallets && (kind != .transfer || toWalletID != nil)
    }
    private var isForeign: Bool { kind == .expense && currency != "AZN" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Segmented(options: [(EntryKind.expense, L.t("kind.expense")), (.income, L.t("kind.income")), (.transfer, L.t("kind.transfer"))],
                              selection: $kind, label: L.t("add.type"))

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Spacer(minLength: 0)
                        Text(AmountKeypad.display(amountText))
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(amountText.isEmpty ? Color.secondary : Color.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text(isForeign ? currency : "AZN")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(L.t("add.amount"))
                    .accessibilityValue(AmountKeypad.display(amountText) + " " + (isForeign ? currency : "AZN"))

                    AmountKeypad(text: $amountText)

                    if kind == .transfer { transferFields } else { entryFields }

                    LabeledField(label: L.t("add.date")) {
                        FlowLayout {
                            ChipButton(title: L.t("common.today"), selected: dayChoice == 0) { dayChoice = 0 }
                            ChipButton(title: L.t("common.yesterday"), selected: dayChoice == 1) { dayChoice = 1 }
                            ChipButton(title: dayChoice == 2 ? L.shortDay(otherDate) : L.t("add.otherDate"), selected: dayChoice == 2) { dayChoice = 2 }
                        }
                        if dayChoice == 2 {
                            DatePicker(L.t("add.date"), selection: $otherDate, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                                .datePickerStyle(.compact)
                        }
                    }

                    Button(L.t("common.save"), action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.screen)
            .navigationTitle(L.t("add.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("common.save"), action: save).disabled(!canSave).fontWeight(.semibold)
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: kind) { _, newKind in
            userPickedCategory = false
            settleUp = false
            if newKind == .transfer {
                if toWalletID == nil || toWalletID == walletID {
                    let current = wallets.first { $0.id == walletID }
                    toWalletID = current?.isCash == true ? wallets.first { !$0.isCash }?.id : wallets.first { $0.isCash }?.id
                }
            } else {
                categoryID = defaultCategory(for: newKind)?.id
            }
        }
        .onChange(of: merchant) { _, text in
            guard !userPickedCategory, kind != .transfer else { return }
            if let c = EntryService.suggestCategory(merchant: text, kind: kind == .income ? .income : .expense, context) {
                categoryID = c.id
            }
        }
    }

    // MARK: Fields

    @ViewBuilder private var entryFields: some View {
        LabeledField(label: L.t("add.category")) {
            CategoryPicker(kind: kind == .income ? .income : .expense, selection: $categoryID, compact: true) {
                userPickedCategory = true
            }
        }
        LabeledField(label: L.t("add.wallet")) { WalletChips(wallets: wallets, selection: $walletID) }

        if kind == .expense {
            LabeledField(label: L.t("add.currency")) {
                FlowLayout {
                    ForEach(["AZN", "USD", "EUR"], id: \.self) { c in
                        ChipButton(title: c, selected: currency == c) { currency = c; aznText = "" }
                    }
                    Menu {
                        ForEach(Currency.common.filter { !["AZN", "USD", "EUR"].contains($0) }, id: \.self) { c in
                            Button(c) { currency = c; aznText = "" }
                        }
                    } label: {
                        ChipLabel(title: ["AZN", "USD", "EUR"].contains(currency) ? L.t("common.more") : currency,
                                  selected: !["AZN", "USD", "EUR"].contains(currency))
                    }
                    .accessibilityLabel(L.t("add.otherCurrency"))
                }
                if isForeign {
                    Text(L.t("add.aznCharged")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 6)
                    MoneyField(title: L.t("add.aznCharged"), text: $aznText)
                    Text(aznText.isEmpty ? L.t("add.aznEstimate", estimateText) : L.t("add.aznChargedHint"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }

        LabeledField(label: L.t("add.note")) {
            TextInput(title: L.t("add.note"), text: $merchant)
        }

        if kind == .expense {
            Toggle(isOn: $settleUp) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("add.settle")).font(.body.weight(.semibold))
                    Text(L.t("add.settleHint")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 56)
            if settleUp {
                LabeledField(label: L.t("add.friend")) { TextInput(title: L.t("add.friend"), text: $friendName) }
            }
        }
    }

    @ViewBuilder private var transferFields: some View {
        LabeledField(label: L.t("add.from")) { WalletChips(wallets: wallets, selection: $walletID) }
        LabeledField(label: L.t("add.to")) { WalletChips(wallets: wallets, selection: $toWalletID) }
        if sameWallets {
            Text(L.t("add.sameWallet")).font(.footnote.weight(.semibold)).foregroundStyle(Color.negative)
        }
        LabeledField(label: L.t("add.fee")) {
            MoneyField(title: L.t("add.fee"), text: $feeText)
            Text(L.t("add.feeHint")).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var estimateText: String {
        guard let m = amountMinor, let azn = settings.rates.toAZN(minor: m, currency: currency) else { return "—" }
        return L.money(azn)
    }

    // MARK: Logic

    private func defaultCategory(for kind: EntryKind) -> Category? {
        EntryService.categoriesByUse(kind: kind == .income ? .income : .expense, context).first
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        walletID = EntryService.lastUsedWallet(context, settings: settings)?.id
        categoryID = defaultCategory(for: .expense)?.id
    }

    private var entryDate: Date {
        let cal = Calendar.budget()
        switch dayChoice {
        case 0: return Date()
        case 1:
            return cal.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        default: return otherDate
        }
    }

    private func save() {
        guard canSave, let amount = amountMinor else { return }
        let wallet = wallets.first { $0.id == walletID }
        var created: [Entry] = []
        let date = entryDate
        let note = merchant.trimmingCharacters(in: .whitespacesAndNewlines)

        if kind == .transfer {
            let t = Entry(date: date, kind: .transfer, amountMinor: amount, wallet: wallet, category: nil)
            t.toWallet = wallets.first { $0.id == toWalletID }
            context.insert(t)
            created.append(t)
            if let fee = MoneyField.minor(feeText) {
                let f = Entry(date: date, kind: .expense, amountMinor: fee, wallet: wallet, category: EntryService.category(key: "bankFees", context))
                f.note = L.t("cat.bankFees")
                context.insert(f)
                created.append(f)
            }
        } else {
            let category = EntryService.categories(context).first { $0.id == categoryID }
                ?? EntryService.otherCategory(for: kind == .income ? .income : .expense, context)
            var azn = amount
            var needsCheck = false
            if isForeign {
                if let typed = MoneyField.minor(aznText) {
                    azn = typed
                } else {
                    azn = settings.rates.toAZN(minor: amount, currency: currency) ?? amount
                    needsCheck = true
                }
            }
            let e = Entry(date: date, kind: kind, amountMinor: azn, wallet: wallet, category: category)
            e.merchant = note
            if isForeign {
                e.originalAmountMinor = amount
                e.originalCurrency = currency
                e.needsAZNCheck = needsCheck
            }
            if kind == .expense && settleUp {
                e.isSettleUp = true
                e.friendName = friendName.trimmingCharacters(in: .whitespaces)
            }
            context.insert(e)
            created.append(e)
            if userPickedCategory, !note.isEmpty, !settleUp, let category {
                EntryService.learn(merchant: note, category: category, context)
            }
        }
        try? context.save()
        settings.lastWalletID = walletID?.uuidString
        for e in created where e.kind == .expense { EntryService.checkLimit(for: e, context, settings: settings) }

        let ctx = context
        undo.show(L.t("toast.saved")) {
            for e in created { ctx.delete(e) }
            try? ctx.save()
        }
        dismiss()
    }
}

/// The amount keypad on the Quick Add sheet, so no system keyboard is needed for the number.
/// The text always uses "." inside; the screen shows "," for Azerbaijani and Russian.
struct AmountKeypad: View {
    @Binding var text: String

    private static let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]

    static func display(_ text: String) -> String {
        guard !text.isEmpty else { return "0" }
        return text.replacingOccurrences(of: ".", with: separator)
    }

    static var separator: String { L.locale.decimalSeparator ?? "." }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(Self.keys, id: \.self) { key in
                Button { tap(key) } label: {
                    Group {
                        if key == "⌫" {
                            Image(systemName: "delete.left").font(.title3)
                        } else {
                            Text(key == "." ? Self.separator : key)
                                .font(.system(.title2, design: .rounded).weight(.medium))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Color.primary)
                    .background(key == "⌫" ? Color.clear : Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(KeyButtonStyle())
                .accessibilityLabel(key == "⌫" ? L.t("common.delete") : (key == "." ? Self.separator : key))
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                    if key == "⌫" { text = "" }
                })
            }
        }
        .padding(6)
        .background(Color.chip, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sensoryFeedback(.selection, trigger: text)
    }

    private func tap(_ key: String) {
        switch key {
        case "⌫":
            if !text.isEmpty { text.removeLast() }
        case ".":
            if !text.contains(".") { text = (text.isEmpty ? "0" : text) + "." }
        default:
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count == 2, parts[1].count >= 2 { return }
            if parts.count == 1, parts[0].count >= 7 { return }
            text = text == "0" ? key : text + key
        }
    }
}

private struct KeyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
