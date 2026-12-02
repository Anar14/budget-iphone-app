import SwiftUI
import SwiftData
import BudgetKit

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Wallet.sortOrder)]) private var wallets: [Wallet]

    var body: some View {
        @Bindable var settings = settings
        List {
            Section {
                NavigationLink { CaptureSetupView() } label: { automationCard }
            }

            if CloudConfig.isOn {
                CloudSyncSection()
            }

            Section(L.t("settings.language")) {
                Picker(L.t("settings.language"), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.nativeName).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Toggle(isOn: Binding(get: { settings.faceIDEnabled }, set: { on in toggleFaceID(on) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("settings.faceID"))
                        Text(L.t("settings.faceIDHint")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(minHeight: 52)
            }

            Section {
                NavigationLink { WalletsSettingsView() } label: {
                    row("creditcard", L.t("settings.wallets"), wallets.filter { !$0.isArchived }.map(\.displayName).joined(separator: ", "))
                }
                NavigationLink { CategoriesSettingsView() } label: {
                    row("square.grid.2x2", L.t("settings.categories"), nil)
                }
                NavigationLink { RatesView() } label: {
                    row("dollarsign.arrow.circlepath", L.t("settings.rates"), L.t("settings.ratesSub"))
                }
            }

            Section {
                NavigationLink { ImportSpendeeView() } label: { row("square.and.arrow.down", L.t("settings.import"), nil) }
                NavigationLink { ExportView() } label: { row("square.and.arrow.up", L.t("settings.export"), ".xlsx, .csv") }
            }

            Section(L.t("settings.notifications")) {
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
            }

            Section {
                Text(L.t("settings.textSizeHint")).font(.footnote).foregroundStyle(.secondary)
                Text("Qəpik-quruş \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screen)
        .navigationTitle(L.t("tab.settings"))
        .contentMargins(.bottom, 80, for: .scrollContent)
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
                    Label(L.t("capture.notSetUp"), systemImage: "exclamationmark.circle.fill")
                        .font(.footnote).foregroundStyle(Color.warning)
                }
                Text(L.t("settings.captureSub")).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 6)
    }

    private func row(_ icon: String, _ title: String, _ subtitle: String?) -> some View {
        HStack(spacing: 12) {
            PlainIcon(systemName: icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
        .frame(minHeight: 48)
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
