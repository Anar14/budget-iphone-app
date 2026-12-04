import SwiftUI
import SwiftData
import BudgetKit

struct WalletsSettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var wallets: [Wallet]
    @State private var editing: Wallet?
    @State private var adding = false

    private var active: [Wallet] { wallets.filter { !$0.isArchived } }
    private var hidden: [Wallet] { wallets.filter(\.isArchived) }

    var body: some View {
        List {
            Section {
                ForEach(active) { w in
                    Button { editing = w } label: {
                        HStack(spacing: 12) {
                            PlainIcon(systemName: w.isCash ? "banknote" : "creditcard")
                            Text(w.displayName).font(.body.weight(.semibold))
                            Spacer()
                            Text(L.money(w.balanceMinor)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 48)
                    }
                    .buttonStyle(.plain)
                }
                .onMove { from, to in
                    var list = active
                    list.move(fromOffsets: from, toOffset: to)
                    for (i, w) in list.enumerated() { w.sortOrder = i }
                    try? context.save()
                }
                Button { adding = true } label: { Label(L.t("wallets.add"), systemImage: "plus") }
                    .frame(minHeight: 48)
            } footer: {
                Text(L.t("wallets.hint"))
            }
            if !hidden.isEmpty {
                Section(L.t("wallets.hidden")) {
                    ForEach(hidden) { w in
                        HStack {
                            Text(w.displayName)
                            Spacer()
                            Button(L.t("common.restore")) { w.isArchived = false; try? context.save() }
                        }
                        .frame(minHeight: 48)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("settings.wallets"))
        .toolbar { EditButton() }
        .sheet(item: $editing) { w in NavigationStack { EditWalletView(wallet: w) } }
        .sheet(isPresented: $adding) { NavigationStack { EditWalletView(wallet: nil) } }
    }
}

struct EditWalletView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo

    let wallet: Wallet?

    @State private var name = ""
    @State private var kind: WalletKind = .card
    @State private var balanceText = ""
    @State private var cardMatch = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Segmented(options: [(WalletKind.card, L.t("wallets.card")), (.cash, L.t("wallet.cash"))], selection: $kind, label: L.t("wallets.kind"))
                LabeledField(label: L.t("wallets.name")) {
                    TextInput(title: L.t("wallets.name"), text: $name, placeholder: kind == .cash ? L.t("wallet.cash") : "Kapital Bank")
                }
                LabeledField(label: wallet == nil ? L.t("wallets.startBalance") : L.t("wallets.currentBalance")) {
                    MoneyField(title: L.t("wallets.startBalance"), text: $balanceText)
                }
                if kind == .card {
                    LabeledField(label: L.t("wallets.cardMatch")) {
                        TextInput(title: L.t("wallets.cardMatch"), text: $cardMatch, placeholder: "Kapital, 4821")
                        Text(L.t("wallets.cardMatchHint")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Button(L.t("common.save"), action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(kind == .card && name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .padding(.top, 8)
                if let w = wallet {
                    Button(L.t("wallets.hide"), role: .destructive) {
                        w.isArchived = true
                        try? context.save()
                        let ctx = context
                        undo.show(L.t("wallets.hidden")) { w.isArchived = false; try? ctx.save() }
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    Text(L.t("wallets.hideHint")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .background(Color.screen)
        .navigationTitle(wallet == nil ? L.t("wallets.add") : (wallet?.displayName ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } } }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let w = wallet {
                name = w.name
                kind = w.kind
                balanceText = MoneyFormat.plain(w.balanceMinor)
                cardMatch = w.cardMatch
            }
        }
    }

    private func save() {
        let typed = parseSigned(balanceText)
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let w = wallet {
            w.name = trimmed.isEmpty && kind == .cash ? "Cash" : trimmed
            w.kind = kind
            w.cardMatch = cardMatch
            // The person typed today's balance: move the starting balance so the total matches.
            if let typed, typed != w.balanceMinor {
                w.startingBalanceMinor += typed - w.balanceMinor
            }
        } else {
            let count = (try? context.fetchCount(FetchDescriptor<Wallet>())) ?? 0
            let w = Wallet(name: trimmed.isEmpty && kind == .cash ? "Cash" : trimmed, kind: kind,
                           startingBalanceMinor: typed ?? 0, sortOrder: count, cardMatch: cardMatch)
            context.insert(w)
        }
        try? context.save()
        undo.show(L.t("toast.saved"))
        dismiss()
    }

    private func parseSigned(_ text: String) -> Int? {
        guard let r = AmountParser.parse(text) else { return nil }
        return r.isNegative ? -r.minor : r.minor
    }
}

struct CategoriesSettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @State private var editing: Category?
    @State private var adding: CategoryKind?

    var body: some View {
        List {
            section(.expense, title: L.t("kind.expense"))
            section(.income, title: L.t("kind.income"))
            let hidden = categories.filter(\.isArchived)
            if !hidden.isEmpty {
                Section(L.t("wallets.hidden")) {
                    ForEach(hidden) { c in
                        HStack {
                            CategoryIcon(c)
                            Text(c.displayName)
                            Spacer()
                            Button(L.t("common.restore")) { c.isArchived = false; try? context.save() }
                        }
                        .frame(minHeight: 48)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("settings.categories"))
        .toolbar { EditButton() }
        .sheet(item: $editing) { c in NavigationStack { EditCategoryView(category: c, kind: c.kind) } }
        .sheet(item: Binding(get: { adding.map(KindBox.init) }, set: { adding = $0?.kind })) { box in
            NavigationStack { EditCategoryView(category: nil, kind: box.kind) }
        }
    }

    struct KindBox: Identifiable {
        let kind: CategoryKind
        var id: String { kind.rawValue }
    }

    private func section(_ kind: CategoryKind, title: String) -> some View {
        let list = categories.filter { $0.kind == kind && !$0.isArchived }
        return Section(title) {
            ForEach(list) { c in
                Button { editing = c } label: {
                    HStack(spacing: 12) {
                        CategoryIcon(c)
                        Text(c.displayName).font(.body.weight(.semibold))
                        Spacer()
                        if let limit = c.monthlyLimitMinor, limit > 0 {
                            Text(L.money(limit, fraction: 0)).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .frame(minHeight: 48)
                }
                .buttonStyle(.plain)
            }
            .onMove { from, to in
                var l = list
                l.move(fromOffsets: from, toOffset: to)
                // Keep expense and income orders apart by giving income a higher range.
                let base = kind == .income ? 1000 : 0
                for (i, c) in l.enumerated() { c.sortOrder = base + i }
                try? context.save()
            }
            Button { adding = kind } label: { Label(L.t("cats.add"), systemImage: "plus") }
                .frame(minHeight: 48)
        }
    }
}

struct EditCategoryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(UndoCenter.self) private var undo

    let category: Category?
    let kind: CategoryKind

    @State private var name = ""
    @State private var icon = "ph-tag"
    @State private var iconSearch = ""
    @State private var color = "5C636E"
    @State private var loaded = false

    private let columns = [GridItem(.adaptive(minimum: 52), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Spacer()
                    CategoryIcon(icon: icon, colorHex: color).scaleEffect(1.4).padding(12)
                    Spacer()
                }
                LabeledField(label: L.t("cats.name")) { TextInput(title: L.t("cats.name"), text: $name) }
                LabeledField(label: L.t("cats.icon")) {
                    TextInput(title: L.t("cats.iconSearch"), text: $iconSearch, placeholder: L.t("cats.iconSearch"))
                    let groups = filteredIconGroups
                    if groups.isEmpty {
                        Text(L.t("cats.iconNone")).font(.footnote).foregroundStyle(.secondary).padding(.vertical, 8)
                    }
                    ForEach(groups, id: \.title) { g in
                        Text(g.title).font(.footnote.weight(.bold)).foregroundStyle(.secondary).padding(.top, 8)
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(g.icons, id: \.self) { i in
                                Button { icon = i } label: {
                                    CategoryGlyph(name: i, size: 24)
                                        .foregroundStyle(icon == i ? Color.white : Color.primary)
                                        .frame(width: 52, height: 52)
                                        .background(icon == i ? Color.brandFill : Color.card, in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(icon == i ? Color.brandFill : Color.line, lineWidth: 1.5))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(String(i.dropFirst(3)).replacingOccurrences(of: "-", with: " "))
                                .accessibilityAddTraits(icon == i ? .isSelected : [])
                            }
                        }
                    }
                }
                LabeledField(label: L.t("cats.color")) {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(Seed.colorChoices, id: \.self) { c in
                            Button { color = c } label: {
                                Circle().fill(Color(hex: c))
                                    .frame(width: 40, height: 40)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: color == c ? 3 : 0).padding(-4))
                                    .frame(width: 52, height: 52)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L.t("cats.colorN", "\((Seed.colorChoices.firstIndex(of: c) ?? 0) + 1)"))
                            .accessibilityAddTraits(color == c ? .isSelected : [])
                        }
                    }
                }
                Button(L.t("common.save"), action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(category == nil && name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .padding(.top, 8)
                if let c = category {
                    Button(L.t("cats.hide"), role: .destructive) {
                        c.isArchived = true
                        try? context.save()
                        let ctx = context
                        undo.show(L.t("toast.deleted")) { c.isArchived = false; try? ctx.save() }
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    Text(L.t("cats.hideHint")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .background(Color.screen)
        .navigationTitle(category == nil ? L.t("cats.add") : (category?.displayName ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } } }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let c = category {
                name = c.displayName
                icon = c.icon.hasPrefix("ph-") ? c.icon : (CategoryIcons.fromSymbol[c.icon] ?? "ph-tag")
                color = c.colorHex
            } else {
                // A new category starts on a colour no other category uses, so charts can tell them apart.
                let taken = ((try? context.fetch(FetchDescriptor<Category>())) ?? []).map(\.colorHex)
                color = ChartColors.unused(Seed.colorChoices, taken: taken) ?? color
            }
        }
    }

    private struct IconGroup {
        let title: String
        let icons: [String]
    }

    /// The icon groups, narrowed by the search box. Matches the English name and the Azerbaijani and Russian words.
    private var filteredIconGroups: [IconGroup] {
        let words = iconSearch.lowercased().split(whereSeparator: { $0 == " " }).map(String.init)
        return CategoryIcons.groups.compactMap { g in
            let title: String
            switch L.language {
            case .az: title = g.names.az
            case .ru: title = g.names.ru
            case .en: title = g.names.en
            }
            let icons = g.icons.filter { name in
                guard !words.isEmpty else { return true }
                let hay = (name.dropFirst(3).replacingOccurrences(of: "-", with: " ") + " " + (CategoryIcons.words[name] ?? "")).lowercased()
                return words.allSatisfy { hay.contains($0) }
            }
            return icons.isEmpty ? nil : IconGroup(title: title, icons: icons)
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let c = category {
            // Keep the built-in name (which follows the language) unless it was really changed.
            if trimmed.isEmpty || (c.systemKey != nil && trimmed == L.t("cat.\(c.systemKey!)")) {
                c.customName = nil
            } else {
                c.customName = trimmed
            }
            c.icon = icon
            c.colorHex = color
        } else {
            let count = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
            context.insert(Category(systemKey: nil, customName: trimmed, kind: kind, icon: icon, colorHex: color,
                                    sortOrder: (kind == .income ? 1000 : 0) + count))
        }
        try? context.save()
        undo.show(L.t("toast.saved"))
        dismiss()
    }
}
