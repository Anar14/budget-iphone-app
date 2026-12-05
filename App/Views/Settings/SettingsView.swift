import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import BudgetKit

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var wallets: [Wallet]

    @State private var exporting = false
    @State private var backupDoc: BackupDocument?
    @State private var importing = false
    @State private var pendingRestore: BackupService.File?
    @State private var fileError: String?
    @State private var previewSize: Double = 2

    private static let sizes: [DynamicTypeSize] = [.small, .medium, .large, .xLarge, .xxLarge, .xxxLarge, .accessibility1]

    var body: some View {
        @Bindable var settings = settings
        List {
            Section {
                NavigationLink { CaptureSetupView() } label: { automationCard }
            }

            if CloudConfig.isOn {
                CloudSyncSection()
            }

            Section(L.t("settings.data")) {
                NavigationLink { ImportSpendeeView() } label: {
                    row("square.and.arrow.down", L.t("settings.import"), L.t("settings.importSub"), color: "2F6FD0")
                }
                NavigationLink { ExportView() } label: {
                    row("square.and.arrow.up", L.t("settings.export"), ".xlsx, .csv", color: "1B7A45")
                }
                Button { makeBackup() } label: {
                    row("externaldrive", L.t("settings.backup"), L.t("settings.backupSub"), color: "7E1E2B")
                }
                .buttonStyle(.plain)
                Button { importing = true } label: {
                    row("arrow.counterclockwise", L.t("settings.restore"), nil, color: "B45309")
                }
                .buttonStyle(.plain)
                if let f = pendingRestore {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L.t("settings.restoreAsk")).font(.subheadline)
                        Text(L.t("export.rows", "\(f.entries.count)")).font(.footnote).foregroundStyle(.secondary)
                        HStack {
                            Button(L.t("common.cancel")) { pendingRestore = nil }
                                .buttonStyle(SecondaryButtonStyle(wide: true))
                            Button(L.t("settings.restoreYes")) {
                                BackupService.restore(f, context, settings: settings)
                                // Joined with the account on the next sync, rather than deleting from it.
                                CloudSync.shared.relink()
                                pendingRestore = nil
                                undo.show(L.t("settings.restored"))
                            }
                            .buttonStyle(PrimaryButtonStyle(color: .negative))
                        }
                    }
                    .padding(.vertical, 6)
                }
                if let fileError {
                    Text(fileError).font(.footnote).foregroundStyle(Color.negative)
                }
            }

            Section(L.t("settings.security")) {
                Toggle(isOn: Binding(get: { settings.faceIDEnabled }, set: { on in toggleFaceID(on) })) {
                    HStack(spacing: 12) {
                        tile("faceid", color: "2B7A78")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("settings.faceID")).font(.body.weight(.semibold))
                            Text(L.t("settings.faceIDHint")).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(minHeight: 52)
            }

            Section(L.t("settings.display")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("settings.language")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Picker(L.t("settings.language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.rawValue.uppercased()).tag(lang).accessibilityLabel(lang.nativeName)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(settings.language.nativeName).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("settings.appearance")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Picker(L.t("settings.appearance"), selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { a in Text(a.title).tag(a) }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("settings.textSize")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    HStack {
                        Image(systemName: "textformat.size.smaller").accessibilityHidden(true)
                        Slider(value: $previewSize, in: 0...Double(Self.sizes.count - 1), step: 1)
                            .accessibilityLabel(L.t("settings.textSize"))
                        Image(systemName: "textformat.size.larger").accessibilityHidden(true)
                    }
                    Text("Bravo · 12,40 AZN")
                        .font(.body)
                        .dynamicTypeSize(Self.sizes[Int(previewSize)])
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color.chip, in: RoundedRectangle(cornerRadius: 10))
                    Text(L.t("settings.textSizeSub")).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section(L.t("settings.more")) {
                NavigationLink { WalletsSettingsView() } label: {
                    row("creditcard", L.t("settings.wallets"), wallets.filter { !$0.isArchived }.map(\.displayName).joined(separator: ", "), color: "7E1E2B")
                }
                NavigationLink { CategoriesSettingsView() } label: {
                    row("square.grid.2x2", L.t("settings.categories"), nil, color: "8A5A0B")
                }
                NavigationLink { ShopRulesView() } label: {
                    row("storefront", L.t("settings.shopRules"), L.t("settings.shopRulesSub"), color: "2F6FD0")
                }
                NavigationLink { RatesView() } label: {
                    row("dollarsign.arrow.circlepath", L.t("settings.rates"), L.t("settings.ratesSub"), color: "1B7A45")
                }
                NavigationLink { NotificationSettingsView() } label: {
                    row("bell", L.t("settings.notifications"), nil, color: "B42318")
                }
            }

            Section {
                Text("Qəpik-quruş \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("tab.settings"))
        .contentMargins(.bottom, 80, for: .scrollContent)
        .fileExporter(isPresented: $exporting, document: backupDoc, contentType: .json, defaultFilename: backupDoc?.name ?? "backup") { _ in
            backupDoc = nil
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .data]) { res in
            fileError = nil
            guard case .success(let url) = res else { return }
            do { pendingRestore = try BackupService.read(url) } catch { fileError = L.t("settings.badFile") }
        }
    }

    private func makeBackup() {
        fileError = nil
        do {
            let url = try BackupService.makeFile(context, settings: settings)
            backupDoc = BackupDocument(data: try Data(contentsOf: url), name: url.deletingPathExtension().lastPathComponent)
            exporting = true
        } catch {
            fileError = L.t("settings.badFile")
        }
    }

    /// First thing in Settings: the Apple Pay automation that records payments by itself.
    private var automationCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(LinearGradient(colors: [.gold, .brandFill], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L.t("settings.capture")).font(.body.weight(.semibold))
                if let last = settings.lastAutoCapture {
                    Label(L.t("capture.working", L.dayTitle(last) + ", " + L.date(last, "HHmm")), systemImage: "checkmark.circle.fill")
                        .font(.footnote).foregroundStyle(Color.positive)
                } else {
                    Label(L.t("capture.notSetUp"), systemImage: "clock")
                        .font(.footnote).foregroundStyle(Color.warning)
                }
                Text(L.t("settings.captureSub")).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 6)
    }

    private func tile(_ icon: String, color: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(Color(hex: color), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }

    private func row(_ icon: String, _ title: String, _ subtitle: String?, color: String) -> some View {
        HStack(spacing: 12) {
            tile(icon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func toggleFaceID(_ on: Bool) {
        if on {
            Task {
                if await AppLock.confirm() { settings.faceIDEnabled = true }
            }
        } else {
            settings.faceIDEnabled = false
        }
    }
}

/// Which reminders the app sends.
struct NotificationSettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context

    var body: some View {
        List {
            Section {
                Toggle(L.t("settings.nSubs"), isOn: Binding(get: { settings.notifySubscriptions }, set: {
                    settings.notifySubscriptions = $0
                    NotificationService.rescheduleSubscriptions(context)
                    if $0 { Task { _ = await NotificationService.requestPermission() } }
                }))
                .frame(minHeight: 48)
                Toggle(L.t("settings.nLimits"), isOn: Binding(get: { settings.notifyLimits }, set: {
                    settings.notifyLimits = $0
                    if $0 { Task { _ = await NotificationService.requestPermission() } }
                }))
                .frame(minHeight: 48)
                Toggle(L.t("settings.nMonthly"), isOn: Binding(get: { settings.notifyMonthly }, set: {
                    settings.notifyMonthly = $0
                    NotificationService.scheduleMonthlySummary(settings)
                    if $0 { Task { _ = await NotificationService.requestPermission() } }
                }))
                .frame(minHeight: 48)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("settings.notifications"))
    }
}

/// The backup handed to the system "Save to Files" screen.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    var name: String

    init(data: Data, name: String) {
        self.data = data
        self.name = name
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        name = "backup"
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Exchange rates used to estimate AZN for foreign payments until the real amount is known.
struct RatesView: View {
    @Environment(AppSettings.self) private var settings
    @State private var texts: [String: String] = [:]

    private var codes: [String] { Currency.common.filter { $0 != "AZN" } }

    var body: some View {
        List {
            Section {
                Text(L.t("rates.hint")).font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                ForEach(codes, id: \.self) { code in
                    HStack {
                        Text("1 \(code) =").frame(minWidth: 80, alignment: .leading)
                        TextField("0", text: Binding(get: { texts[code] ?? "" }, set: { texts[code] = $0; store(code, $0) }))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel(L.t("rates.label", code))
                        Text("AZN").foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 48)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("settings.rates"))
        .onAppear {
            for c in codes {
                if let r = settings.rates.rate(c) { texts[c] = String(format: "%.4g", r) }
            }
        }
    }

    private func store(_ code: String, _ text: String) {
        let normalized = text.replacingOccurrences(of: ",", with: ".")
        guard let v = Double(normalized), v > 0 else { return }
        settings.rates.aznPerUnit[code] = v
    }
}
