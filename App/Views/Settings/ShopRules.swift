import SwiftUI
import SwiftData
import BudgetKit

/// Settings › Shop rules: what the app learned ("Bravo → Groceries"), to change or delete,
/// plus the Apple Pay payments it sorted by itself from its shop list, to check when there's time.
struct ShopRulesView: View {
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo
    @Query(sort: \MerchantRule.merchantKey) private var rules: [MerchantRule]
    @Query(filter: #Predicate<Entry> { $0.categoryGuessed == true }) private var guessed: [Entry]
    @State private var search = ""
    @State private var editing: MerchantRule?

    private var shown: [MerchantRule] {
        let q = MerchantNormalizer.key(search)
        return rules.filter { r in
            (r.alwaysAsk || r.category != nil) && (q.isEmpty || r.merchantKey.contains(q))
        }
    }

    var body: some View {
        List {
            if !guessed.isEmpty {
                Section {
                    NavigationLink { GuessedPaymentsView() } label: {
                        HStack(spacing: 12) {
                            PlainIcon(systemName: "checklist")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L.t("rules.checkGuesses")).font(.body.weight(.semibold))
                                Text(L.t("rules.checkGuessesSub", "\(guessed.count)")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .frame(minHeight: 48)
                    }
                }
            }
            Section {
                if shown.isEmpty {
                    Text(L.t(search.isEmpty ? "rules.empty" : "rules.noMatch")).foregroundStyle(.secondary).frame(minHeight: 48)
                }
                ForEach(shown) { r in
                    Button { editing = r } label: { ruleRow(r) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button(role: .destructive) { delete(r) } label: { Label(L.t("common.delete"), systemImage: "trash") }
                        }
                }
            } footer: {
                Text(L.t("rules.hint"))
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("rules.title"))
        .searchable(text: $search, prompt: L.t("rules.search"))
        .sheet(item: $editing) { r in NavigationStack { EditShopRuleView(rule: r) } }
    }

    private func ruleRow(_ r: MerchantRule) -> some View {
        HStack(spacing: 12) {
            if r.alwaysAsk {
                PlainIcon(systemName: "questionmark")
            } else {
                CategoryIcon(r.category)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.shopName(r.merchantKey)).font(.body.weight(.semibold))
                Text(r.alwaysAsk ? L.t("rules.alwaysAsk") : (r.category?.displayName ?? "")).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    static func shopName(_ key: String) -> String { key.capitalized }

    private func delete(_ r: MerchantRule) {
        let key = r.merchantKey, category = r.category, ask = r.alwaysAsk
        context.delete(r)
        try? context.save()
        let ctx = context
        undo.show(L.t("rules.deleted")) {
            ctx.insert(MerchantRule(merchantKey: key, category: ask ? nil : category, alwaysAsk: ask))
            try? ctx.save()
        }
    }
}

/// Change one shop rule: another category, or "Always ask me" for shops that sell everything.
struct EditShopRuleView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let rule: MerchantRule
    @State private var categoryID: UUID?
    @State private var alwaysAsk = false
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $alwaysAsk) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("rules.alwaysAsk")).font(.body.weight(.semibold))
                        Text(L.t("rules.alwaysAskHint")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(minHeight: 56)
                if !alwaysAsk {
                    LabeledField(label: L.t("add.category")) {
                        CategoryPicker(kind: rule.category?.kind ?? .expense, selection: $categoryID)
                    }
                }
            }
            .padding(16)
        }
        .background(Color.screen)
        .navigationTitle(ShopRulesView.shopName(rule.merchantKey))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button(L.t("common.save"), action: save).disabled(!alwaysAsk && categoryID == nil)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            categoryID = rule.category?.id
            alwaysAsk = rule.alwaysAsk
        }
    }

    private func save() {
        let category = alwaysAsk ? nil : EntryService.categories(context, includeArchived: true).first { $0.id == categoryID }
        EntryService.setRule(rule, category: category)
        try? context.save()
        dismiss()
    }
}

/// Apple Pay payments the app placed by itself from its shop list. Tap ✓ when the category is right,
/// or open the payment to change it. Nothing here is shown on Home.
struct GuessedPaymentsView: View {
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo
    @Query(filter: #Predicate<Entry> { $0.categoryGuessed == true }, sort: \Entry.date, order: .reverse) private var guessed: [Entry]
    @State private var editing: Entry?

    var body: some View {
        List {
            Section {
                if guessed.isEmpty {
                    Text(L.t("guess.none")).foregroundStyle(.secondary).frame(minHeight: 48)
                }
                ForEach(guessed) { e in
                    HStack(spacing: 8) {
                        Button { editing = e } label: { EntryRow(entry: e) }
                            .buttonStyle(.plain)
                        Button { confirm([e]) } label: {
                            Image(systemName: "checkmark.circle")
                                .font(.title2)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel(L.t("guess.ok"))
                    }
                }
            } footer: {
                Text(L.t("guess.hint"))
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("guess.title"))
        .toolbar {
            if guessed.count > 1 {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("guess.allOk")) { confirm(guessed) } }
            }
        }
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
    }

    private func confirm(_ list: [Entry]) {
        let items = Array(list)
        for e in items { e.categoryGuessed = false }
        try? context.save()
        let ctx = context
        undo.show(L.t("guess.confirmed")) {
            for e in items { e.categoryGuessed = true }
            try? ctx.save()
        }
    }
}
