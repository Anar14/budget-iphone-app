import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import BudgetKit

/// Guided steps for the Shortcuts "Transaction" automation, plus a test.
struct CaptureSetupView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    @State private var testAmount = "12.50 AZN"
    @State private var testMerchant = "Bravo"
    @State private var testCard = ""
    @State private var testResult: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Label(L.t("capture.applePay"), systemImage: "wave.3.right").font(.headline)
                    Text(L.t("capture.intro")).foregroundStyle(.secondary)
                    ForEach(1...7, id: \.self) { i in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(i)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(Color.brandFill, in: Circle())
                                .accessibilityHidden(true)
                            Text(L.t("capture.step\(i)"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Button {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    } label: {
                        Label(L.t("capture.openShortcuts"), systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(SecondaryButtonStyle(wide: true))
                    if let last = settings.lastAutoCapture {
                        Text(L.t("capture.last", L.dayTitle(last) + ", " + L.date(last, "HHmm")))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 12)
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("capture.testTitle")).font(.headline)
                    Text(L.t("capture.testHint")).font(.footnote).foregroundStyle(.secondary)
                    LabeledField(label: L.t("add.amount")) { TextInput(title: L.t("add.amount"), text: $testAmount) }
                    LabeledField(label: L.t("edit.merchant")) { TextInput(title: L.t("edit.merchant"), text: $testMerchant) }
                    LabeledField(label: L.t("capture.card")) { TextInput(title: L.t("capture.card"), text: $testCard, placeholder: "Kapital Bank Visa") }
                    Button(action: runTest) { Label(L.t("capture.testButton"), systemImage: "play.fill") }
                        .buttonStyle(PrimaryButtonStyle())
                    if let testResult {
                        Text(testResult)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.positiveTint, in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                .padding(.vertical, 12)
                .card()

                BirbankCaptureCard()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("settings.capture"))
    }

    /// Shows what would be recorded, without saving anything.
    private func runTest() {
        guard let parsed = AmountParser.parse(testAmount), parsed.minor > 0 else {
            testResult = L.t("capture.badAmount", testAmount)
            return
        }
        let currency = parsed.currency ?? "AZN"
        let wallet = EntryService.wallet(forCard: testCard, context)
        let fallback = EntryService.wallets(context).first { $0.kind == .card }
        let category = EntryService.suggestCategory(merchant: testMerchant, kind: .expense, context)
            ?? EntryService.otherCategory(for: .expense, context)
        var lines = [L.t("capture.testAmount", L.money(parsed.minor, currency: currency))]
        if currency != "AZN", let azn = settings.rates.toAZN(minor: parsed.minor, currency: currency) {
            lines.append(L.t("capture.testAZN", L.money(azn)))
        }
        lines.append(L.t("capture.testCategory", category?.displayName ?? "—"))
        if let w = wallet {
            lines.append(L.t("capture.testWallet", w.displayName))
        } else {
            lines.append(L.t("capture.testNoWallet", fallback?.displayName ?? "—"))
        }
        testResult = lines.joined(separator: "\n")
    }
}

struct ImportSpendeeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var allWallets: [Wallet]

    @State private var picking = false
    @State private var result: SpendeeImporter.Result?
    @State private var errorText: String?
    @State private var walletID: UUID?
    @State private var mapping: [String: UUID] = [:]
    /// Spendee account or card name → wallet, for rows that name one.
    @State private var walletMapping: [String: UUID] = [:]
    @State private var importedCount: Int?

    private var wallets: [Wallet] { allWallets.filter { !$0.isArchived } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.t("import.intro")).foregroundStyle(.secondary)
                Button { picking = true } label: { Label(L.t("import.choose"), systemImage: "doc") }
                    .buttonStyle(PrimaryButtonStyle())
                if let errorText {
                    Text(errorText).foregroundStyle(Color.negative).fontWeight(.semibold)
                }
                if let r = result { preview(r) }
                if let n = importedCount {
                    Text(L.t("import.done", "\(n)"))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.positiveTint, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("settings.import"))
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText, .text, .data]) { res in
            load(res)
        }
    }

    @ViewBuilder
    private func preview(_ r: SpendeeImporter.Result) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("import.rows", "\(r.rows.count)")).font(.headline)
            if let range = r.dateRange {
                Text("\(L.shortDay(range.lowerBound)) \(Calendar.current.component(.year, from: range.lowerBound)) – \(L.shortDay(range.upperBound)) \(Calendar.current.component(.year, from: range.upperBound))")
                    .foregroundStyle(.secondary)
            }
            ForEach(r.total(.expense).sorted(by: { $0.key < $1.key }), id: \.key) { cur, total in
                Text(L.t("import.totalExpense", L.money(total, currency: cur)))
            }
            ForEach(r.total(.income).sorted(by: { $0.key < $1.key }), id: \.key) { cur, total in
                Text(L.t("import.totalIncome", L.money(total, currency: cur)))
            }
            if !r.problems.isEmpty {
                Text(L.t("import.skipped", "\(r.problems.count)")).font(.footnote).foregroundStyle(Color.warning)
            }
        }
        .padding(.vertical, 12)
        .card()

        LabeledField(label: r.wallets.contains(where: { !$0.isEmpty }) ? L.t("import.intoOther") : L.t("import.into")) {
            WalletChips(wallets: wallets, selection: $walletID)
        }

        let named = r.wallets.filter { !$0.isEmpty }
        if !named.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(text: L.t("import.accounts"))
                ForEach(named, id: \.self) { account in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(account).font(.body.weight(.semibold))
                            Text(L.t("import.rows", "\(r.rows.filter { $0.wallet == account }.count)"))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker(account, selection: Binding(get: { walletMapping[account] ?? walletID }, set: { walletMapping[account] = $0 })) {
                            ForEach(wallets) { w in Text(w.displayName).tag(Optional(w.id)) }
                        }
                        .pickerStyle(.menu)
                    }
                    .frame(minHeight: 56)
                    Divider()
                }
            }
            .card()
        }

        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L.t("import.match"))
            ForEach(r.categories, id: \.name) { item in
                let key = item.kind.rawValue + "|" + item.name
                let kind: CategoryKind = item.kind == .income ? .income : .expense
                let options = EntryService.categories(context, kind: kind)
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.name).font(.body.weight(.semibold))
                        Text("\(item.count) · \(L.t(item.kind == .income ? "kind.income" : "kind.expense"))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker(item.name, selection: Binding(get: { mapping[key] }, set: { mapping[key] = $0 })) {
                        ForEach(options) { c in Text(c.displayName).tag(Optional(c.id)) }
                    }
                    .pickerStyle(.menu)
                }
                .frame(minHeight: 56)
                Divider()
            }
        }
        .card()

        Button(L.t("import.go", "\(r.rows.count)")) { doImport(r) }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(walletID == nil || r.rows.isEmpty)
    }

    private func load(_ res: Result<URL, Error>) {
        errorText = nil
        importedCount = nil
        switch res {
        case .failure(let e):
            errorText = e.localizedDescription
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let r = try SpendeeImporter.parse(data: data)
                result = r
                walletID = walletID ?? wallets.first?.id
                var wm: [String: UUID] = [:]
                for account in r.wallets where !account.isEmpty {
                    if let w = EntryService.wallet(forCard: account, context) { wm[account] = w.id }
                }
                walletMapping = wm
                var m: [String: UUID] = [:]
                for item in r.categories {
                    let key = item.kind.rawValue + "|" + item.name
                    let kind: CategoryKind = item.kind == .income ? .income : .expense
                    let existing = EntryService.categories(context, kind: kind).first {
                        $0.displayName.caseInsensitiveCompare(item.name) == .orderedSame
                    }
                    let suggested = EntryService.category(key: SpendeeCategoryMatcher.suggest(item.name, kind: item.kind), context)
                    m[key] = (existing ?? suggested ?? EntryService.otherCategory(for: kind, context))?.id
                }
                mapping = m
            } catch SpendeeImporter.ImportError.missingColumns(let cols) {
                errorText = L.t("import.missing", cols.joined(separator: ", "))
            } catch {
                errorText = L.t("import.failed")
            }
        }
    }

    private func doImport(_ r: SpendeeImporter.Result) {
        guard let wallet = wallets.first(where: { $0.id == walletID }) else { return }
        let cats = EntryService.categories(context, includeArchived: true)
        var map: [String: Category] = [:]
        for (k, id) in mapping { if let c = cats.first(where: { $0.id == id }) { map[k] = c } }
        let before = Set(((try? context.fetch(FetchDescriptor<Entry>())) ?? []).map(\.id))
        var wmap: [String: Wallet] = [:]
        for (account, id) in walletMapping { if let w = wallets.first(where: { $0.id == id }) { wmap[account] = w } }
        let n = ImportService.importSpendee(r, into: wallet, walletMapping: wmap, mapping: map, rates: settings.rates, context)
        importedCount = n
        result = nil
        let ctx = context
        undo.show(L.t("import.done", "\(n)")) {
            let all = (try? ctx.fetch(FetchDescriptor<Entry>())) ?? []
            for e in all where !before.contains(e.id) && e.source == .spendee { ctx.delete(e) }
            try? ctx.save()
        }
    }
}

struct ExportView: View {
    @Environment(\.modelContext) private var context

    enum Range: String, CaseIterable, Identifiable {
        case thisMonth, lastMonth, all, custom
        var id: String { rawValue }
    }

    @State private var range: Range = .thisMonth
    @State private var format: ExportService.Format = .xlsx
    @State private var from = Calendar.budget().date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var to = Date()
    @State private var fileURL: URL?
    @State private var errorText: String?

    private var bounds: (Date?, Date?) {
        let cal = Calendar.budget()
        let month = Period.containing(Date(), kind: .month, calendar: cal)
        switch range {
        case .thisMonth: return (month.start, month.end)
        case .lastMonth:
            let last = month.shifted(by: -1, calendar: cal)
            return (last.start, last.end)
        case .all: return (nil, nil)
        case .custom:
            return (cal.startOfDay(for: from), cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: to)))
        }
    }

    private var rows: [ExportRow] { ExportService.rows(from: bounds.0, to: bounds.1, context) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                LabeledField(label: L.t("export.range")) {
                    FlowLayout {
                        ForEach(Range.allCases) { r in
                            ChipButton(title: L.t("export.\(r.rawValue)"), selected: range == r) { range = r; fileURL = nil }
                        }
                    }
                }
                if range == .custom {
                    DatePicker(L.t("export.from"), selection: $from, displayedComponents: .date).frame(minHeight: 48)
                    DatePicker(L.t("export.to"), selection: $to, in: from..., displayedComponents: .date).frame(minHeight: 48)
                }
                Segmented(options: [(ExportService.Format.xlsx, "Excel (.xlsx)"), (.csv, "CSV")], selection: $format, label: L.t("export.format"))
                    .onChange(of: format) { _, _ in fileURL = nil }

                let list = rows
                Text(L.t("export.rows", "\(list.count)")).foregroundStyle(.secondary)
                previewTable(Array(list.suffix(5).reversed()))

                Button(L.t("export.make")) { make(list) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(list.isEmpty)

                if let url = fileURL {
                    ShareLink(item: url) {
                        Label(L.t("export.share", url.lastPathComponent), systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryButtonStyle(wide: true))
                }
                if let errorText { Text(errorText).foregroundStyle(Color.negative) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(Color.screen)
        .navigationTitle(L.t("settings.export"))
    }

    private func previewTable(_ list: [ExportRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(list.enumerated()), id: \.offset) { i, r in
                HStack {
                    Text(L.shortDay(r.date)).frame(width: 64, alignment: .leading)
                    Text(r.category.isEmpty ? r.type : r.category).lineLimit(1)
                    Spacer()
                    Text((r.amountMinor < 0 ? "−" : "") + L.number(abs(r.amountMinor))).monospacedDigit()
                }
                .font(.footnote)
                .frame(minHeight: 36)
                if i < list.count - 1 { Divider() }
            }
        }
        .card()
    }

    private func make(_ list: [ExportRow]) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM"
        let name: String
        switch range {
        case .thisMonth, .lastMonth: name = "budget-" + f.string(from: bounds.0 ?? Date())
        case .all: name = "budget-all"
        case .custom:
            f.dateFormat = "yyyy-MM-dd"
            name = "budget-\(f.string(from: from))-\(f.string(from: to))"
        }
        do {
            fileURL = try ExportService.makeFile(rows: list, format: format, name: name)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

/// Birbank notifications: a screenshot of them, read on the phone. Set up once as a Back Tap shortcut.
struct BirbankCaptureCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L.t("bank.cardTitle"), systemImage: "text.viewfinder").font(.headline)
            Text(L.t("bank.cardIntro")).foregroundStyle(.secondary)
            Button { BankImportInbox.shared.pickingScreenshot = true } label: {
                Label(L.t("bank.choose"), systemImage: "photo")
            }
            .buttonStyle(PrimaryButtonStyle())
            Text(L.t("bank.shortcutTitle")).font(.subheadline.weight(.semibold)).padding(.top, 4)
            ForEach(1...6, id: \.self) { i in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color.brandFill, in: Circle())
                        .accessibilityHidden(true)
                    Text(L.t("bank.step\(i)"))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
            Button {
                if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
            } label: {
                Label(L.t("capture.openShortcuts"), systemImage: "arrow.up.forward.app")
            }
            .buttonStyle(SecondaryButtonStyle(wide: true))
            Text(L.t("bank.private")).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
        .card()
    }
}
