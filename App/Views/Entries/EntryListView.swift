import SwiftUI
import SwiftData
import BudgetKit

/// All entries grouped by day, with search and filters for wallet, category and type.
struct EntryListView: View {
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]

    @State private var walletID: UUID?
    @State private var kindFilter: String = "all"
    @State private var categoryID: UUID?
    @State private var search = ""
    @State private var editing: Entry?
    /// Select mode: tick rows, then delete them together.
    @State private var selecting = false
    @State private var selected: Set<UUID> = []
    @State private var confirmDelete = false
    /// Set when opened from a report: only this stretch of days, shown as a pill that clears it.
    @State private var period: Period?
    private let periodTitle: String

    init(walletFilter: Wallet?) {
        _walletID = State(initialValue: walletFilter?.id)
        periodTitle = ""
    }

    /// From Reports: one category's spending in the period being looked at.
    init(categoryID: UUID?, period: Period, periodTitle: String) {
        _categoryID = State(initialValue: categoryID)
        _kindFilter = State(initialValue: "expense")
        _period = State(initialValue: period)
        self.periodTitle = periodTitle
    }

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }

    private var filtered: [Entry] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return entries.filter { e in
            if let w = walletID, e.wallet?.id != w && e.toWallet?.id != w { return false }
            if kindFilter != "all" && e.kindRaw != kindFilter { return false }
            if let c = categoryID, e.category?.id != c { return false }
            if let p = period, !p.contains(e.date) { return false }
            if !q.isEmpty {
                let hay = [e.merchant, e.note, e.friendName, e.tagsText, e.category?.displayName ?? "",
                           e.wallet?.displayName ?? "", e.toWallet?.displayName ?? ""].joined(separator: " ").lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    /// Selected rows that the current filters still show: only these are deleted.
    private var selectedEntries: [Entry] { filtered.filter { selected.contains($0.id) } }
    private var allSelected: Bool { !filtered.isEmpty && filtered.allSatisfy { selected.contains($0.id) } }

    private func setSelecting(_ on: Bool, with first: Entry? = nil) {
        selecting = on
        selected = first.map { [$0.id] } ?? []
        undo.hidesAddButton = on
    }

    private func toggle(_ e: Entry) {
        if selected.contains(e.id) { selected.remove(e.id) } else { selected.insert(e.id) }
    }

    struct DayGroup: Identifiable {
        let day: Date
        var items: [Entry]
        var id: Date { day }
    }

    private var groups: [DayGroup] {
        let cal = Calendar.budget()
        var out: [DayGroup] = []
        for e in filtered {
            let d = cal.startOfDay(for: e.date)
            if let last = out.last, last.day == d {
                out[out.count - 1].items.append(e)
            } else {
                out.append(DayGroup(day: d, items: [e]))
            }
        }
        return out
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8, pinnedViews: []) {
                filters
                if groups.isEmpty {
                    Text(L.t("list.empty"))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 80)
                }
                ForEach(groups) { group in
                    let spent = group.items.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountMinor }
                    HStack {
                        Text(L.dayTitle(group.day))
                        Spacer()
                        if spent > 0 { Text("−" + L.number(spent)).monospacedDigit() }
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.top, 10)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)

                    VStack(spacing: 0) {
                        ForEach(group.items) { e in
                            Button { if selecting { toggle(e) } else { editing = e } } label: {
                                HStack(spacing: 12) {
                                    if selecting {
                                        Image(systemName: selected.contains(e.id) ? "checkmark.circle.fill" : "circle")
                                            .font(.title2)
                                            .foregroundStyle(selected.contains(e.id) ? Color.brand : Color.secondary)
                                            .accessibilityHidden(true)
                                    }
                                    EntryRow(entry: e)
                                }
                            }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selecting && selected.contains(e.id) ? .isSelected : [])
                                .contextMenu {
                                    Button(L.t("common.edit")) { editing = e }
                                    Button(L.t("list.select")) { setSelecting(true, with: e) }
                                    Button(L.t("common.delete"), role: .destructive) {
                                        EntryService.delete([e], context, undo: undo)
                                    }
                                }
                                .accessibilityAction(named: L.t("common.delete")) {
                                    EntryService.delete([e], context, undo: undo)
                                }
                            if e.id != group.items.last?.id { Divider() }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(selecting ? (selected.isEmpty ? L.t("list.selectItems") : L.t("list.selected", String(selectedEntries.count))) : walletTitle)
        .searchable(text: $search, prompt: L.t("list.search"))
        .sheet(item: $editing) { e in EditEntryView(entry: e) }
        .navigationBarBackButtonHidden(selecting)
        .toolbar {
            if selecting {
                ToolbarItem(placement: .topBarLeading) {
                    Button(allSelected ? L.t("list.deselectAll") : L.t("list.selectAll")) {
                        selected = allSelected ? [] : Set(filtered.map(\.id))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L.t("common.done")) { setSelecting(false) }.fontWeight(.semibold)
                }
            } else if !filtered.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L.t("list.select")) { setSelecting(true) }
                }
            }
        }
        .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            if selecting { selectionBar }
        }
        .confirmationDialog(L.t("list.deleteConfirm", String(selectedEntries.count)), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L.t("list.deleteN", String(selectedEntries.count)), role: .destructive) {
                EntryService.delete(selectedEntries, context, undo: undo)
                setSelecting(false)
            }
            Button(L.t("common.cancel"), role: .cancel) {}
        }
        .onDisappear { if selecting { setSelecting(false) } }
    }

    private var selectionBar: some View {
        let items = selectedEntries
        let spent = items.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountMinor }
        return HStack(spacing: 12) {
            Text(items.isEmpty ? L.t("list.tapToSelect") : L.t("list.selectedSum", String(items.count), L.money(spent)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button(role: .destructive) { confirmDelete = true } label: {
                Label(items.isEmpty ? L.t("common.delete") : L.t("list.deleteN", String(items.count)), systemImage: "trash")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .foregroundStyle(.white)
                    .background(items.isEmpty ? Color.secondary.opacity(0.4) : Color.negative, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(items.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var walletTitle: String {
        if let w = wallets.first(where: { $0.id == walletID }) { return w.displayName }
        return L.t("list.title")
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            if period != nil {
                Button { period = nil; categoryID = nil; kindFilter = "all" } label: {
                    HStack(spacing: 6) {
                        Text(L.t("reports.allIn", categoryID.flatMap { id in EntryService.categories(context).first { $0.id == id }?.displayName } ?? L.t("cat.other"), periodTitle))
                            .lineLimit(1)
                        Image(systemName: "xmark").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 40)
                    .foregroundStyle(Color.brand)
                    .background(Color.brandTint, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint(L.t("list.clearFilter"))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ChipButton(title: L.t("common.all"), selected: walletID == nil) { walletID = nil }
                    ForEach(wallets) { w in
                        ChipButton(title: w.displayName, selected: walletID == w.id) { walletID = w.id }
                    }
                }
                .padding(.vertical, 2)
            }
            Segmented(options: [("all", L.t("common.all")), ("expense", L.t("kind.expense")), ("income", L.t("kind.income")), ("transfer", L.t("kind.transfer"))],
                      selection: $kindFilter, label: L.t("add.type"))
            Menu {
                Button(L.t("list.allCategories")) { categoryID = nil }
                ForEach(EntryService.categories(context)) { c in
                    Button(c.displayName) { categoryID = c.id }
                }
            } label: {
                Label(categoryID.flatMap { id in EntryService.categories(context).first { $0.id == id }?.displayName } ?? L.t("list.allCategories"),
                      systemImage: "line.3.horizontal.decrease.circle")
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
    }
}
