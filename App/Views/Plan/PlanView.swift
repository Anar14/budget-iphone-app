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
        case budget, limit, goal, putAside(SavingsGoal)
        var id: String {
            switch self {
            case .budget: return "budget"
            case .limit: return "limit"
            case .goal: return "goal"
            case .putAside(let g): return "aside-\(g.id)"
            }
        }
    }

    @State private var sheet: SheetKind?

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

    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.budget")).font(.headline).accessibilityAddTraits(.isHeader)
            if settings.monthlyBudgetMinor > 0 {
                Text(L.money(settings.monthlyBudgetMinor, fraction: 0)).font(.title.weight(.bold)).monospacedDigit()
                LimitMeter(spentMinor: spent(nil), limitMinor: settings.monthlyBudgetMinor)
                HStack {
                    Text(L.t("plan.budgetHint")).font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    Button(L.t("common.change")) { sheet = .budget }.frame(minHeight: 44)
                    Button(L.t("common.remove")) {
                        let old = settings.monthlyBudgetMinor
                        settings.monthlyBudgetMinor = 0
                        undo.show(L.t("toast.deleted")) { settings.monthlyBudgetMinor = old }
                    }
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

    private var limitsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.limits")).font(.headline).accessibilityAddTraits(.isHeader)
            Text(L.t("plan.limitHint")).font(.footnote).foregroundStyle(.secondary)
            ForEach(limited) { c in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(c.displayName).font(.body.weight(.semibold))
                        Spacer()
                        Button(L.t("common.remove")) {
                            let old = c.monthlyLimitMinor
                            c.monthlyLimitMinor = nil
                            try? context.save()
                            let ctx = context
                            undo.show(L.t("toast.deleted")) { c.monthlyLimitMinor = old; try? ctx.save() }
                        }
                        .frame(minHeight: 44)
                    }
                    LimitMeter(spentMinor: spent(c), limitMinor: c.monthlyLimitMinor ?? 0)
                }
                .padding(.vertical, 4)
            }
            Button { sheet = .limit } label: { Label(L.t("plan.addLimit"), systemImage: "plus") }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.vertical, 10)
        .card()
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("plan.goals")).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(goals) { g in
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
                    }
                    Meter(value: ratio, color: .gold, height: 10)
                    Text("\(L.number(g.savedMinor, fraction: 0)) / \(L.money(g.targetMinor, fraction: 0))")
                        .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    HStack {
                        Button { sheet = .putAside(g) } label: { Label(L.t("plan.putAside"), systemImage: "plus") }
                            .buttonStyle(SecondaryButtonStyle(tint: .goldText, background: .goldTint))
                        Spacer()
                        Button(L.t("common.remove")) {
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
                        }
                        .frame(minHeight: 44)
                    }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .contain)
            }
            Button { sheet = .goal } label: { Label(L.t("plan.addGoal"), systemImage: "plus") }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.vertical, 10)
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
                }
                Button(L.t("common.save"), action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSave)
                    .padding(.top, 8)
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
        }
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
