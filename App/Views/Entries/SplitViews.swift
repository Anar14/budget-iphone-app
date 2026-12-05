import SwiftUI
import SwiftData
import BudgetKit

/// One friend while the split is being typed or changed.
struct SplitRow: Identifiable, Equatable {
    let id = UUID()
    var name = ""
    var amountText = ""
    var status: SplitBill.Status = .owed
    /// Set when "Got paid back" was picked on this screen: the wallet the money came into.
    var paidInto: UUID?
    /// True when the status was changed on this screen (so it can be put back before saving).
    var changedHere = false

    var amountMinor: Int { MoneyField.minor(amountText) ?? 0 }

    static func rows(from s: SplitBill) -> [SplitRow] {
        s.friends.map { SplitRow(name: $0.name, amountText: MoneyFormat.plain($0.amountMinor), status: $0.status) }
    }

    /// The split to save, or nil while something is missing or adds up to more than was paid.
    static func bill(_ rows: [SplitRow], totalMinor: Int?) -> SplitBill? {
        guard let total = totalMinor, total > 0 else { return nil }
        let s = SplitBill(paidMinor: total, friends: rows.map {
            SplitBill.Friend(name: $0.name.trimmingCharacters(in: .whitespaces), amountMinor: $0.amountMinor, status: $0.status)
        })
        return s.isValid ? s : nil
    }
}

/// "Who owes you, and how much": the friends under the Split with friends switch,
/// on Add (new expense) and Edit (also Got paid back and Forgive).
struct SplitEditor: View {
    let totalMinor: Int?
    @Binding var rows: [SplitRow]
    /// Wallets to choose from for "Got paid back". Nil on Add, where nobody has paid yet.
    var wallets: [Wallet]? = nil

    private var friendsMinor: Int { rows.reduce(0) { $0 + $1.amountMinor } }
    private var myShare: Int { (totalMinor ?? 0) - friendsMinor }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("split.who")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            ForEach($rows) { $row in
                if row.status == .owed && !row.changedHere {
                    owedRow($row)
                } else {
                    settledRow($row)
                }
            }
            HStack {
                Button { rows.append(SplitRow()) } label: { Label(L.t("split.addFriend"), systemImage: "plus") }
                Spacer()
                Button(L.t("split.even", "\(rows.count + 1)"), action: splitEvenly)
                    .disabled((totalMinor ?? 0) <= 0)
            }
            .font(.body.weight(.semibold))
            .frame(minHeight: 44)
            Divider()
            HStack(alignment: .firstTextBaseline) {
                Text(L.t("split.myShare")).foregroundStyle(.secondary)
                Spacer()
                Text(L.money(myShare)).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            if myShare < 0 {
                Text(L.t("split.tooMuch")).font(.footnote.weight(.semibold)).foregroundStyle(Color.negative)
            } else if let total = totalMinor, total > 0, friendsMinor > 0 {
                Text(L.t("split.addHint", L.money(total), L.money(friendsMinor))).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func owedRow(_ row: Binding<SplitRow>) -> some View {
        let index = rows.firstIndex { $0.id == row.wrappedValue.id } ?? 0
        return HStack(spacing: 8) {
            TextField(L.t("split.friendName"), text: row.name)
                .textInputAutocapitalization(.words)
                .padding(.horizontal, 12)
                .frame(minHeight: 48)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1.5))
                .accessibilityLabel(L.t("split.friendN", "\(index + 1)"))
            TextField("0", text: row.amountText)
                .keyboardType(.decimalPad)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, 12)
                .frame(width: 104)
                .frame(minHeight: 48)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1.5))
                .accessibilityLabel(L.t("split.owes") + ", " + L.t("split.friendN", "\(index + 1)"))
            if let wallets {
                Menu {
                    Section(L.t("split.gotPaid")) {
                        ForEach(wallets) { w in
                            Button(L.t("split.paidInto", w.displayName)) {
                                row.wrappedValue.status = .paid
                                row.wrappedValue.paidInto = w.id
                                row.wrappedValue.changedHere = true
                            }
                        }
                    }
                    Button(L.t("split.forgive")) {
                        row.wrappedValue.status = .forgiven
                        row.wrappedValue.changedHere = true
                    }
                    if rows.count > 1 {
                        Button(L.t("split.removeFriend"), role: .destructive) { rows.removeAll { $0.id == row.wrappedValue.id } }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3).frame(width: 44, height: 44)
                }
                .accessibilityLabel(L.t("split.actions"))
            } else if rows.count > 1 {
                Button { rows.removeAll { $0.id == row.wrappedValue.id } } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary).frame(width: 44, height: 44)
                }
                .accessibilityLabel(L.t("split.removeFriend"))
            }
        }
    }

    private func settledRow(_ row: Binding<SplitRow>) -> some View {
        let r = row.wrappedValue
        let index = rows.firstIndex { $0.id == r.id } ?? 0
        let name = r.name.trimmingCharacters(in: .whitespaces).isEmpty ? L.t("split.friendN", "\(index + 1)") : r.name
        return HStack(spacing: 8) {
            Text(name).font(.body.weight(.semibold)).lineLimit(1)
            StatusPill(status: r.status)
            Spacer(minLength: 4)
            Text(L.money(r.amountMinor)).monospacedDigit()
            if r.changedHere {
                Button(L.t("split.markOwed")) {
                    row.wrappedValue.status = .owed
                    row.wrappedValue.paidInto = nil
                    row.wrappedValue.changedHere = false
                }
                .font(.footnote.weight(.semibold))
                .frame(minHeight: 44)
            }
        }
        .frame(minHeight: 48)
    }

    private func splitEvenly() {
        guard let total = totalMinor, total > 0 else { return }
        let each = SplitBill.evenShare(totalMinor: total, friends: rows.count)
        for i in rows.indices where rows[i].status == .owed && !rows[i].changedHere { rows[i].amountText = MoneyFormat.plain(each) }
    }
}

struct StatusPill: View {
    let status: SplitBill.Status
    var body: some View {
        switch status {
        case .owed: Pill(text: L.t("split.statusOwed"), color: .goldText, background: .goldTint)
        case .paid: Pill(text: L.t("split.statusPaid"), color: .positive, background: .positiveTint)
        case .forgiven: Pill(text: L.t("split.statusForgiven"), color: .secondary, background: .chip)
        }
    }
}

/// "Owed to me": every friend who still has to pay back, with Got paid back and Forgive.
struct OwedView: View {
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }

    var body: some View {
        let list = SplitService.owed(entries)
        let total = list.reduce(0) { $0 + $1.friend.amountMinor }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("owed.total")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Text(L.money(total)).font(.system(.largeTitle, design: .rounded).weight(.bold)).monospacedDigit()
                    Text(L.t("owed.hint")).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if list.isEmpty {
                    Text(L.t("owed.empty")).foregroundStyle(.secondary).padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .leading).card()
                } else {
                    VStack(spacing: 0) {
                        ForEach(list) { o in
                            row(o)
                            if o.id != list.last?.id { Divider() }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("owed.title"))
    }

    private func row(_ o: SplitService.Owed) -> some View {
        let name = SplitService.friendName(o.friend, index: o.index)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.body.weight(.semibold))
                    Text("\(o.entry.title) · \(L.dayTitle(o.entry.date))").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Text(L.money(o.friend.amountMinor)).font(.body.weight(.semibold)).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            HStack {
                if wallets.count > 1 {
                    Menu {
                        ForEach(wallets) { w in
                            Button(L.t("split.paidInto", w.displayName)) { paidBack(o, into: w) }
                        }
                    } label: {
                        Text(L.t("split.gotPaid"))
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .foregroundStyle(Color.white)
                            .background(Color.brandFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                } else {
                    Button(L.t("split.gotPaid")) { paidBack(o, into: o.entry.wallet) }
                        .buttonStyle(PrimaryButtonStyle(wide: false))
                }
                Button(L.t("split.forgive")) {
                    let action = SplitService.forgive(o.entry, friend: o.index, context)
                    undo.show(L.t("toast.forgiven", L.money(o.friend.amountMinor)), undo: action)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.vertical, 10)
    }

    private func paidBack(_ o: SplitService.Owed, into w: Wallet?) {
        let name = SplitService.friendName(o.friend, index: o.index)
        let action = SplitService.markPaidBack(o.entry, friend: o.index, into: w, context)
        undo.show(L.t("toast.paidBack", name, L.money(o.entry.amountMinor)), undo: action)
    }
}
