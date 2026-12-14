import SwiftUI
import SwiftData
import BudgetKit

/// Category chips: the most used first, with "More" to show them all.
struct CategoryPicker: View {
    @Environment(\.modelContext) private var context
    let kind: CategoryKind
    @Binding var selection: UUID?
    var compact = false
    var guessed: UUID? = nil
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
                    ChipButton(title: c.displayName, colorHex: c.colorHex, selected: selection == c.id, guessed: guessed == c.id && selection == c.id) {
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

    @State private var kind: EntryKind
    @State private var amountText = ""
    @State private var currency = "AZN"
    @State private var aznText = ""
    @State private var categoryID: UUID?
    @State private var userPickedCategory = false
    /// The place name the category was guessed from, shown as "Guessed from Bravo".
    @State private var guessedFrom: String?
    /// True when `guessedFrom` came from Gemini rather than the shop rules or the shop list.
    @State private var guessedByAI = false
    /// The Gemini question for the place being typed, started after a short pause.
    @State private var aiGuess: Task<Void, Never>?
    @State private var walletID: UUID?
    @State private var toWalletID: UUID?
    @State private var feeText = ""
    @State private var merchant = ""
    /// The day (and time) of the entry. Today and Yesterday set it; the date field below changes it directly.
    @State private var entryDay = Date()
    /// True once the date field was used, so its time is kept; otherwise the time of saving is used.
    @State private var pickedInField = false
    @State private var settleUp = false
    @State private var friendName = ""
    @State private var splitOn = false
    @State private var splitRows = [SplitRow()]
    @State private var loaded = false
    @State private var savedCount = 0
    /// True while the system keyboard is up (note, friend, fee…). The number pad hides then,
    /// so the two keyboards never sit on top of each other.
    @State private var keyboardUp = false

    init(initialKind: EntryKind = .expense) {
        _kind = State(initialValue: initialKind)
    }

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }
    private var amountMinor: Int? { MoneyField.minor(amountText, currency: kind == .expense ? currency : "AZN") }
    private var sameWallets: Bool { kind == .transfer && walletID != nil && walletID == toWalletID }
    private var canSave: Bool {
        amountMinor != nil && walletID != nil && !sameWallets && (kind != .transfer || toWalletID != nil)
            && !(kind == .expense && splitOn && SplitRow.bill(splitRows, totalMinor: aznMinor) == nil)
    }
    /// The AZN amount of an expense: as typed, or the AZN the bank took (or its estimate) for another currency.
    private var aznMinor: Int? {
        guard let amount = amountMinor else { return nil }
        guard isForeign else { return amount }
        return MoneyField.minor(aznText) ?? settings.rates.toAZN(minor: amount, currency: currency)
    }
    private var isForeign: Bool { kind == .expense && currency != "AZN" }
    private static let quickCurrencies = ["AZN", "USD", "EUR"]

    /// "Save 12.50 AZN" on the big button, so the amount is checked once more before saving.
    private var saveTitle: String {
        guard !amountText.isEmpty else { return L.t("common.save") }
        return L.t("add.saveAmount", AmountKeypad.display(amountText) + " " + (isForeign ? currency : "AZN"))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Segmented(options: [(EntryKind.expense, L.t("kind.expense")), (.income, L.t("kind.income")), (.transfer, L.t("kind.transfer"))],
                              selection: $kind, label: L.t("add.type"))

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Spacer(minLength: 0)
                        Text(AmountKeypad.display(amountText))
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(amountText.isEmpty ? Color.secondary : Color.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .contentTransition(.numericText())
                        Text(isForeign ? currency : "AZN")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .contentShape(Rectangle())
                    // Tapping the amount closes the keyboard and brings the number pad back.
                    .onTapGesture { if keyboardUp { hideKeyboard() } }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(L.t("add.amount"))
                    .accessibilityValue(AmountKeypad.display(amountText) + " " + (isForeign ? currency : "AZN"))

                    if kind == .expense { currencyRow }

                    if kind == .transfer { transferFields } else { entryFields }

                    LabeledField(label: L.t("add.date")) {
                        let cal = Calendar.budget()
                        FlowLayout {
                            ChipButton(title: L.t("common.today"), selected: cal.isDateInToday(entryDay)) {
                                entryDay = Date(); pickedInField = false
                            }
                            ChipButton(title: L.t("common.yesterday"), selected: cal.isDateInYesterday(entryDay)) {
                                entryDay = cal.date(byAdding: .day, value: -1, to: Date()) ?? Date(); pickedInField = false
                            }
                        }
                        // Always shown, like on the website: one tap opens the calendar or the time.
                        DatePicker(L.t("add.date"),
                                   selection: Binding(get: { entryDay }, set: { entryDay = $0; pickedInField = true }),
                                   in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.screen)
            // The save button and the keypad stay at the bottom, under the thumb.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    Button(saveTitle, action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)
                    if !keyboardUp {
                        AmountKeypad(text: $amountText)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)
                .background(Color.screen.shadow(.drop(color: .black.opacity(0.06), radius: 8, y: -4)))
            }
            .navigationTitle(L.t("add.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("common.save"), action: save).disabled(!canSave).fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L.t("common.done")) { hideKeyboard() }.fontWeight(.semibold)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { keyboardUp = false }
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .onAppear(perform: load)
        .onChange(of: kind) { _, newKind in
            aiGuess?.cancel()
            userPickedCategory = false
            guessedFrom = nil
            guessedByAI = false
            settleUp = false
            splitOn = false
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
            aiGuess?.cancel()
            guard !userPickedCategory, kind != .transfer else { return }
            let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let catKind: CategoryKind = kind == .income ? .income : .expense
            if let c = EntryService.suggestCategory(merchant: name, kind: catKind, context) {
                categoryID = c.id
                guessedFrom = name.isEmpty ? nil : name
                guessedByAI = false
            } else {
                guessedFrom = nil
                guessedByAI = false
                // A place the app doesn't know: ask Gemini once typing stops for a moment.
                guard name.count >= 3, AICategoryGuesser.isOn(settings) else { return }
                aiGuess = Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    guard !Task.isCancelled,
                          let c = await AICategoryGuesser.guess(merchant: name, kind: catKind, context, settings: settings),
                          !Task.isCancelled, !userPickedCategory,
                          merchant.trimmingCharacters(in: .whitespacesAndNewlines) == name else { return }
                    categoryID = c.id
                    guessedFrom = name
                    guessedByAI = true
                }
            }
        }
    }

    // MARK: Fields

    /// AZN, USD, EUR and "…" right under the amount, then the AZN the bank took for foreign payments.
    @ViewBuilder private var currencyRow: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            ForEach(Self.quickCurrencies, id: \.self) { c in
                ChipButton(title: c, selected: currency == c) { currency = c; aznText = "" }
            }
            Menu {
                ForEach(Currency.common.filter { !Self.quickCurrencies.contains($0) }, id: \.self) { c in
                    Button(c) { currency = c; aznText = "" }
                }
            } label: {
                ChipLabel(title: Self.quickCurrencies.contains(currency) ? "…" : currency,
                          selected: !Self.quickCurrencies.contains(currency))
            }
            .accessibilityLabel(L.t("add.otherCurrency"))
            Spacer(minLength: 0)
        }
        if isForeign {
            LabeledField(label: L.t("add.aznCharged")) {
                HStack(spacing: 8) {
                    TextField(estimateText, text: $aznText)
                        .keyboardType(.decimalPad)
                        .monospacedDigit()
                        .accessibilityLabel(L.t("add.aznCharged"))
                    if aznText.isEmpty {
                        Pill(text: L.t("add.estimate"), color: .goldText, background: .goldTint)
                    }
                    Text("AZN").foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 48)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1.5))
                Text(aznText.isEmpty ? L.t("add.aznEstimate", estimateText) : L.t("add.aznChargedHint"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var entryFields: some View {
        LabeledField(label: L.t("add.note")) {
            TextInput(title: L.t("add.note"), text: $merchant)
        }

        LabeledField(label: L.t("add.category")) {
            if let guessedFrom, !userPickedCategory {
                Label(L.t(guessedByAI ? "add.aiGuessed" : "add.guessed", guessedFrom), systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.goldText)
            }
            CategoryPicker(kind: kind == .income ? .income : .expense, selection: $categoryID, compact: true,
                           guessed: userPickedCategory || guessedFrom == nil ? nil : categoryID) {
                userPickedCategory = true
            }
        }
        LabeledField(label: L.t("add.wallet")) { WalletChips(wallets: wallets, selection: $walletID) }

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
            Toggle(isOn: $splitOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("split.toggle")).font(.body.weight(.semibold))
                    Text(L.t("split.toggleHint")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 56)
            .onChange(of: splitOn) { _, on in if on { settleUp = false } }
            .onChange(of: settleUp) { _, on in if on { splitOn = false } }
            if splitOn {
                SplitEditor(totalMinor: aznMinor, rows: $splitRows)
                    .padding(.vertical, 6)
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

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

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
        if pickedInField { return entryDay }
        // Today or Yesterday from the chips: that day, at the time of saving.
        let cal = Calendar.budget()
        if cal.isDateInToday(entryDay) { return Date() }
        let now = cal.dateComponents([.hour, .minute, .second], from: Date())
        return cal.date(bySettingHour: now.hour ?? 12, minute: now.minute ?? 0, second: now.second ?? 0, of: entryDay) ?? entryDay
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
                    if let converted = settings.rates.toAZN(minor: amount, currency: currency) {
                        azn = converted
                    } else {
                        needsCheck = true
                    }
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
            if kind == .expense && splitOn, let bill = SplitRow.bill(splitRows, totalMinor: azn) {
                e.split = bill
            }
            context.insert(e)
            created.append(e)
            // A category picked by hand, or a Gemini guess saved as it is, teaches the app this place.
            if userPickedCategory || (guessedByAI && guessedFrom != nil), !note.isEmpty, !settleUp, let category {
                EntryService.learn(merchant: note, category: category, context)
            }
        }
        try? context.save()
        settings.lastWalletID = walletID?.uuidString
        for e in created where e.kind == .expense { EntryService.checkLimit(for: e, context, settings: settings) }
        savedCount += 1
        WidgetSnapshot.refresh(context, settings: settings)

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
