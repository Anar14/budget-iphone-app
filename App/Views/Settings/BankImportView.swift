import SwiftUI
import SwiftData
import BudgetKit

/// Shows the payments read from a Birbank screenshot. The person ticks the ones to add (new ones are ticked,
/// ones already in the app are not), can correct a shop name or amount, and adds them with one tap.
struct BankImportView: View {
    let request: BankImportInbox.Request

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder), SortDescriptor(\Wallet.createdAt)]) private var allWallets: [Wallet]

    struct Row: Identifiable {
        let id = UUID()
        var payment: BankPayment
        var match: BankImportMatcher.Match
        var include: Bool
        var merchant: String
        var amountMinor: Int
    }

    enum Phase { case reading, ready, failed }

    @State private var phase: Phase = .reading
    @State private var pieces: [BankNotificationParser.TextPiece] = []
    @State private var takenAt = Date()
    @State private var result: BankNotificationParser.Result?
    @State private var rows: [Row] = []
    @State private var walletID: UUID?
    @State private var editing: Row?

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }
    private var wallet: Wallet? { wallets.first { $0.id == walletID } }
    private var chosen: [Row] { rows.filter(\.include) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch phase {
                    case .reading:
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(L.t("bank.reading")).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 120)
                    case .failed:
                        Text(L.t("bank.unreadable")).foregroundStyle(Color.negative).fontWeight(.semibold)
                    case .ready:
                        content
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
            .background(Color.screen)
            .navigationTitle(L.t("bank.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.cancel")) { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                if phase == .ready && !rows.isEmpty {
                    Button(L.t("bank.add", "\(chosen.count)")) { save() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(chosen.isEmpty || wallet == nil)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.screen)
                }
            }
            .sheet(item: $editing) { row in
                BankRowEditor(row: row) { updated in
                    if let i = rows.firstIndex(where: { $0.id == updated.id }) { rows[i] = updated }
                }
                .presentationDetents([.medium])
            }
        }
        .task { await read() }
    }

    @ViewBuilder
    private var content: some View {
        if let r = result {
            if rows.isEmpty {
                Text(L.t("bank.none")).font(.headline)
                Text(L.t("bank.noneHint")).foregroundStyle(.secondary)
            } else {
                Text(L.t("bank.found", "\(rows.count)")).font(.headline)
                let already = rows.filter { $0.match != .new }.count
                if already > 0 {
                    Text(L.t("bank.alreadyCount", "\(already)")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if r.hidden > 0 {
                Label(L.t("bank.hidden", "\(r.hidden)"), systemImage: "rectangle.stack")
                    .font(.footnote).foregroundStyle(Color.warning)
            }
            if r.skippedBonuses > 0 {
                Text(L.t("bank.bonuses", "\(r.skippedBonuses)")).font(.footnote).foregroundStyle(.secondary)
            }
        }

        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    rowView(row)
                    if row.id != rows.last?.id { Divider() }
                }
            }
            .card()

            LabeledField(label: L.t("bank.wallet")) {
                WalletChips(wallets: wallets, selection: $walletID)
            }

            DatePicker(L.t("bank.takenAt"), selection: $takenAt)
                .font(.subheadline)
                .frame(minHeight: 44)
                .onChange(of: takenAt) { _, _ in parse() }
            Text(L.t("bank.takenAtHint")).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func rowView(_ row: Row) -> some View {
        let p = row.payment
        let plan = BankImportService.plan(p, merchant: row.merchant, wallet: wallet, context)
        let incoming = plan.kind == .income || (plan.kind == .transfer && p.kind == .transferIn)
        return HStack(spacing: 12) {
            Button {
                if let i = rows.firstIndex(where: { $0.id == row.id }) { rows[i].include.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: row.include ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(row.include ? Color.brand : Color.secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(plan.merchant.isEmpty ? p.title : plan.merchant)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                        Text(details(row, plan))
                            .font(.footnote).foregroundStyle(.secondary)
                            .lineLimit(2)
                        if let status = status(row) {
                            Text(status.text).font(.footnote.weight(.semibold)).foregroundStyle(status.color)
                        }
                    }
                    Spacer(minLength: 4)
                    Text((incoming ? "+" : plan.kind == .transfer ? "" : "−") + L.money(row.amountMinor, currency: p.currency))
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(incoming ? Color.positive : Color.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(row.include ? [.isSelected] : [])

            Button { editing = row } label: {
                Image(systemName: "pencil").font(.body).frame(width: 36, height: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.brand)
            .accessibilityLabel(L.t("common.edit"))
        }
        .frame(minHeight: 64)
        .padding(.vertical, 4)
    }

    private func details(_ row: Row, _ plan: BankImportService.Plan) -> String {
        let p = row.payment
        var parts = [L.dayTitle(p.date) + ", " + L.date(p.date, "HHmm")]
        switch plan.kind {
        case .transfer:
            if let other = plan.otherWallet {
                parts.append(p.kind == .transferIn ? L.t("bank.transferFrom", other.displayName) : L.t("bank.transferTo", other.displayName))
            }
        default:
            if let c = plan.category { parts.append(c.displayName) }
        }
        return parts.joined(separator: " · ")
    }

    private func status(_ row: Row) -> (text: String, color: Color)? {
        switch row.match {
        case .imported: return (L.t("bank.importedBefore"), .secondary)
        case .recorded(let id):
            let list = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.id == id }))) ?? []
            let source = list.first.map { L.t("source.\($0.source.rawValue)") } ?? ""
            return (L.t("bank.alreadyIn", source), .secondary)
        case .new:
            return row.payment.timeKnown ? nil : (L.t("bank.noTime"), Color.warning)
        }
    }

    // MARK: Reading

    private func read() async {
        do {
            pieces = try await ScreenshotReader.pieces(from: request.imageData)
            takenAt = ScreenshotReader.takenDate(request.imageData) ?? Date()
            parse()
            phase = .ready
        } catch {
            phase = .failed
        }
    }

    private func parse() {
        let r = BankNotificationParser.parse(pieces: pieces, reference: takenAt)
        result = r
        if walletID == nil {
            walletID = BankImportService.defaultWallet(card: r.payments.compactMap(\.cardLast4).first, context)?.id
        }
        let matches = BankImportService.matches(r.payments, context)
        rows = zip(r.payments, matches).map { p, m in
            Row(payment: p, match: m, include: m == .new, merchant: p.merchant, amountMinor: p.amountMinor)
        }
    }

    // MARK: Saving

    private func save() {
        guard let wallet else { return }
        var added: [Entry] = []
        for row in rows {
            var p = row.payment
            if row.include {
                p.amountMinor = row.amountMinor
                added.append(BankImportService.save(p, merchant: row.merchant, amountMinor: row.amountMinor, wallet: wallet, context, settings: settings))
            } else if let id = row.match.existingID, case .recorded = row.match {
                BankImportService.link(p, to: id, merchant: row.merchant, context)
            }
        }
        BankImportService.remember(card: rows.compactMap(\.payment.cardLast4).first, on: wallet)
        try? context.save()
        for e in added where e.kind == .expense { EntryService.checkLimit(for: e, context, settings: settings) }
        let ids = Set(added.map(\.id))
        let ctx = context
        undo.show(L.t("bank.added", "\(added.count)")) {
            let all = (try? ctx.fetch(FetchDescriptor<Entry>())) ?? []
            for e in all where ids.contains(e.id) { ctx.delete(e) }
            try? ctx.save()
        }
        dismiss()
    }
}

/// Fixes a shop name or amount that the screenshot reading got wrong.
private struct BankRowEditor: View {
    @State var row: BankImportView.Row
    let onSave: (BankImportView.Row) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                LabeledField(label: L.t("edit.merchant")) { TextInput(title: L.t("edit.merchant"), text: $row.merchant) }
                LabeledField(label: L.t("add.amount") + " (" + row.payment.currency + ")") {
                    MoneyField(title: L.t("add.amount"), text: $amountText)
                }
                Spacer()
            }
            .padding(16)
            .background(Color.screen)
            .navigationTitle(L.t("common.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("common.cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("common.save")) {
                        if let m = MoneyField.minor(amountText, currency: row.payment.currency) { row.amountMinor = m }
                        row.include = true
                        onSave(row)
                        dismiss()
                    }
                }
            }
            .onAppear { amountText = MoneyFormat.plain(row.amountMinor, currency: row.payment.currency) }
        }
    }
}
