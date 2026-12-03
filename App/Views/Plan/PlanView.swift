import SwiftUI
import SwiftData
import BudgetKit

/// Optional extras: a monthly budget ("Safe to spend today"), category limits and savings goals.
struct PlanView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \SavingsGoal.createdAt) private var goals: [SavingsGoal]
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]

    enum SheetKind: Identifiable {
        case budget, limit, goal, putAside(SavingsGoal), goalDone(SavingsGoal)
        var id: String {
            switch self {
            case .budget: return "budget"
            case .limit: return "limit"
            case .goal: return "goal"
            case .putAside(let g): return "aside-\(g.id)"
            case .goalDone(let g): return "done-\(g.id)"
            }
        }
    }

    @State private var sheet: SheetKind?
    @State private var archivedOpen = false
    /// The goal waiting for "Remove?" to be confirmed.
    @State private var goalToRemove: SavingsGoal?

    private var month: Period { Period.containing(Date(), kind: .month) }
    private var limited: [Category] { categories.filter { ($0.monthlyLimitMinor ?? 0) > 0 && !$0.isArchived } }

    private func spent(_ category: Category?) -> Int {
        entries.filter { $0.kind == .expense && month.contains($0.date) && (category == nil || $0.category?.id == category?.id) }
            .reduce(0) { $0 + $1.amountMinor }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.t("plan.intro")).font(.subheadline).foregroundStyle(.secondary)
                budgetCard
                limitsCard
                goalsCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("tab.plan"))
        .sheet(item: $sheet) { kind in
            NavigationStack { PlanSheet(kind: kind) }
                .presentationDetents([.medium, .large])
        }
    }

    private var daysLeft: Int {
        let cal = Calendar.budget()
        let today = cal.startOfDay(for: Date())
        return max(1, cal.dateComponents([.day], from: today, to: month.end).day ?? 1)
    }

    /// The month's budget with a thick bar, and what is left for the days that remain.
    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.budget")).font(.headline).accessibilityAddTraits(.isHeader)
            if settings.monthlyBudgetMinor > 0 {
                let used = spent(nil), budget = settings.monthlyBudgetMinor
                let ratio = Double(used) / Double(budget)
                HStack(alignment: .firstTextBaseline) {
                    Text(L.number(used, fraction: 0)).font(.title.weight(.bold)).monospacedDigit()
                    Text("/ " + L.money(budget, fraction: 0)).font(.headline).foregroundStyle(.secondary).monospacedDigit()
                    Spacer()
                    Text("\(Int((ratio * 100).rounded()))%").font(.headline).monospacedDigit()
                        .foregroundStyle(ratio >= 1 ? Color.negative : (ratio >= 0.8 ? Color.warning : Color.secondary))
                }
                .accessibilityElement(children: .combine)
                Meter(value: ratio, color: ratio >= 1 ? .negative : (ratio >= 0.8 ? .warning : .brandFill), height: 14)
                if used > budget {
                    Text(L.t("plan.overBudget", L.number(used - budget))).font(.subheadline.weight(.semibold)).foregroundStyle(Color.negative)
                } else {
                    Text(L.t("plan.leftDays", L.number(budget - used), "\(daysLeft)")).font(.subheadline.weight(.semibold))
                }
                HStack {
                    Text(L.t("plan.budgetHint")).font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    Button(L.t("common.change")) { sheet = .budget }.frame(minHeight: 44)
                    Button(L.t("common.remove")) {
                        let old = settings.monthlyBudgetMinor
                        settings.monthlyBudgetMinor = 0
                        undo.show(L.t("toast.deleted")) { settings.monthlyBudgetMinor = old }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                }
            } else {
                Text(L.t("plan.budgetHint")).font(.footnote).foregroundStyle(.secondary)
                Button { sheet = .budget } label: { Label(L.t("plan.setBudget"), systemImage: "plus") }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.vertical, 10)
        .card()
    }

    /// One row per limit: icon, name, a status pill, the bar, and "spent of limit" with the percent.
    private var limitsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.limits")).font(.headline).accessibilityAddTraits(.isHeader)
            Text(L.t("plan.limitHint")).font(.footnote).foregroundStyle(.secondary)
            ForEach(limited) { c in
                let used = spent(c), limit = c.monthlyLimitMinor ?? 0
                let ratio = limit > 0 ? Double(used) / Double(limit) : 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        CategoryIcon(c)
                        Text(c.displayName).font(.body.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        if ratio >= 1 {
                            Pill(text: L.t("plan.overLimit", L.number(used - limit)), systemImage: "exclamationmark.triangle.fill", color: .negative, background: .negativeTint)
                        } else if ratio >= 0.8 {
                            Pill(text: L.t("plan.near"), systemImage: "bell.fill", color: .warning, background: .warningTint)
                        }
                    }
                    Meter(value: ratio, color: ratio >= 1 ? .negative : (ratio >= 0.8 ? .warning : .brandFill), height: 8)
                    HStack {
                        Text(L.t("plan.spentOf", L.number(used), L.number(limit))).monospacedDigit()
                        Text("· \(Int((ratio * 100).rounded()))%").monospacedDigit()
                        Spacer()
                        Button(L.t("common.remove")) {
                            let old = c.monthlyLimitMinor
                            c.monthlyLimitMinor = nil
                            try? context.save()
                            let ctx = context
                            undo.show(L.t("toast.deleted")) { c.monthlyLimitMinor = old; try? ctx.save() }
                        }
                        .font(.footnote)
                        .frame(minHeight: 44)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .contain)
            }
            Button { sheet = .limit } label: { Label(L.t("plan.addLimit"), systemImage: "plus") }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.vertical, 10)
        .card()
    }

    private var activeGoals: [SavingsGoal] { goals.filter { !$0.isArchived } }
    private var archivedGoals: [SavingsGoal] { goals.filter(\.isArchived) }

    /// "…" next to each goal: remove it (asks first, and can be undone).
    private func goalMenu(_ g: SavingsGoal) -> some View {
        Menu {
            Button(role: .destructive) { goalToRemove = g } label: { Label(L.t("plan.removeGoal"), systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis.circle").font(.title3).foregroundStyle(.secondary)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(L.t("plan.goalOptions", g.name))
    }

    private func removeGoal(_ g: SavingsGoal) {
        let name = g.name, target = g.targetMinor, saved = g.savedMinor, archived = g.isArchived
        context.delete(g)
        try? context.save()
        let ctx = context
        undo.show(L.t("toast.deleted")) {
            let restored = SavingsGoal(name: name, targetMinor: target)
            restored.savedMinor = saved
            restored.isArchived = archived
            ctx.insert(restored)
            try? ctx.save()
        }
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.goals")).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(activeGoals) { g in
                let ratio = g.targetMinor > 0 ? Double(g.savedMinor) / Double(g.targetMinor) : 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(g.name).font(.body.weight(.semibold))
                        Spacer()
                        if ratio >= 1 {
                            Pill(text: L.t("plan.reached"), systemImage: "checkmark", color: .goldText, background: .goldTint)
                        } else {
                            Text("\(Int((ratio * 100).rounded()))%").foregroundStyle(.secondary).monospacedDigit()
                        }
                        goalMenu(g)
                    }
                    Meter(value: ratio, color: .gold, height: 10)
                    Text("\(L.number(g.savedMinor, fraction: 0)) / \(L.money(g.targetMinor, fraction: 0))")
                        .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    if ratio >= 1 {
                        Button { sheet = .goalDone(g) } label: { Label(L.t("plan.useArchive"), systemImage: "archivebox") }
                            .buttonStyle(SecondaryButtonStyle(tint: .goldText, background: .goldTint))
                    } else {
                        Button { sheet = .putAside(g) } label: { Label(L.t("plan.putAside"), systemImage: "plus") }
                            .buttonStyle(SecondaryButtonStyle(tint: .goldText, background: .goldTint))
                    }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .contain)
            }
            Button { sheet = .goal } label: { Label(L.t("plan.addGoal"), systemImage: "plus") }
                .buttonStyle(SecondaryButtonStyle())
            if !archivedGoals.isEmpty {
                DisclosureGroup(isExpanded: $archivedOpen) {
                    ForEach(archivedGoals) { g in
                        HStack {
                            Text(g.name)
                            Spacer()
                            Text(L.money(g.savedMinor, fraction: 0)).monospacedDigit().foregroundStyle(.secondary)
                            goalMenu(g)
                        }
                        .frame(minHeight: 44)
                    }
                } label: {
                    Text("\(L.t("plan.archived")) · \(archivedGoals.count)").font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary)
                }
                .tint(.secondary)
                .frame(minHeight: 44)
            }
        }
        .padding(.vertical, 10)
        .confirmationDialog(L.t("plan.removeGoalConfirm", goalToRemove?.name ?? ""),
                            isPresented: Binding(get: { goalToRemove != nil }, set: { if !$0 { goalToRemove = nil } }),
                            titleVisibility: .visible) {
            Button(L.t("plan.removeGoal"), role: .destructive) {
                if let g = goalToRemove { removeGoal(g) }
                goalToRemove = nil
            }
            Button(L.t("common.cancel"), role: .cancel) { goalToRemove = nil }
        } message: {
            Text(L.t("plan.removeGoalHint"))
        }
        .card()
    }
}

private struct PlanSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo

    let kind: PlanView.SheetKind

    @State private var amountText = ""
    @State private var name = ""
    @State private var categoryID: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                switch kind {
                case .budget:
                    LabeledField(label: L.t("plan.budget") + ", AZN") { MoneyField(title: L.t("plan.budget"), text: $amountText) }
                    Text(L.t("plan.budgetHint")).font(.footnote).foregroundStyle(.secondary)
                case .limit:
                    LabeledField(label: L.t("add.category")) { CategoryPicker(kind: .expense, selection: $categoryID) }
                    LabeledField(label: L.t("plan.limitPerMonth")) { MoneyField(title: L.t("plan.limitPerMonth"), text: $amountText) }
                    Text(L.t("plan.limitHint")).font(.footnote).foregroundStyle(.secondary)
                case .goal:
                    LabeledField(label: L.t("plan.goalName")) { TextInput(title: L.t("plan.goalName"), text: $name, placeholder: L.t("plan.goalExample")) }
                    LabeledField(label: L.t("plan.target")) { MoneyField(title: L.t("plan.target"), text: $amountText) }
                case .putAside(let g):
                    Text(g.name).font(.headline)
                    LabeledField(label: L.t("plan.amountAside")) { MoneyField(title: L.t("plan.amountAside"), text: $amountText) }
                case .goalDone(let g):
                    Label(L.t("plan.reached"), systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Color.goldText)
                    Text(L.t("plan.archiveHint", g.name)).foregroundStyle(.secondary)
                }
                if case .goalDone(let g) = kind {
                    Button { archive(g) } label: { Label(L.t("plan.archiveGoal"), systemImage: "archivebox") }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 8)
                } else {
                    Button(L.t("common.save"), action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)
                        .padding(.top, 8)
                }
                if let g = goal {
                    Button(L.t("common.remove"), role: .destructive) { remove(g) }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(16)
        }
        .background(Color.screen)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L.t("common.close")) { dismiss() } } }
        .onAppear {
            switch kind {
            case .budget: if settings.monthlyBudgetMinor > 0 { amountText = MoneyFormat.plain(settings.monthlyBudgetMinor) }
            case .putAside: amountText = "50"
            default: break
            }
        }
    }

    private var title: String {
        switch kind {
        case .budget: return L.t("plan.budget")
        case .limit: return L.t("plan.addLimit")
        case .goal: return L.t("plan.addGoal")
        case .putAside: return L.t("plan.putAside")
        case .goalDone(let g): return g.name
        }
    }

    private var goal: SavingsGoal? {
        switch kind {
        case .putAside(let g), .goalDone(let g): return g
        default: return nil
        }
    }

    private func archive(_ g: SavingsGoal) {
        g.isArchived = true
        try? context.save()
        let ctx = context
        undo.show(L.t("plan.archived")) { g.isArchived = false; try? ctx.save() }
        dismiss()
    }

    private func remove(_ g: SavingsGoal) {
        let name = g.name, target = g.targetMinor, saved = g.savedMinor
        context.delete(g)
        try? context.save()
        let ctx = context
        undo.show(L.t("toast.deleted")) {
            let restored = SavingsGoal(name: name, targetMinor: target)
            restored.savedMinor = saved
            ctx.insert(restored)
            try? ctx.save()
        }
        dismiss()
    }

    private var canSave: Bool {
        guard MoneyField.minor(amountText) != nil else { return false }
        switch kind {
        case .limit: return categoryID != nil
        case .goal: return !name.trimmingCharacters(in: .whitespaces).isEmpty
        default: return true
        }
    }

    private func save() {
        guard let amount = MoneyField.minor(amountText) else { return }
        switch kind {
        case .budget:
            settings.monthlyBudgetMinor = amount
        case .limit:
            if let c = EntryService.categories(context).first(where: { $0.id == categoryID }) {
                c.monthlyLimitMinor = amount
            }
        case .goal:
            context.insert(SavingsGoal(name: name.trimmingCharacters(in: .whitespaces), targetMinor: amount))
        case .goalDone:
            return
        case .putAside(let g):
            g.savedMinor += amount
            let ctx = context
            undo.show(L.t("toast.saved")) { g.savedMinor -= amount; try? ctx.save() }
            try? context.save()
            dismiss()
            return
        }
        try? context.save()
        undo.show(L.t("toast.saved"))
        dismiss()
    }
}
