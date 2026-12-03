import SwiftUI
import SwiftData
import BudgetKit

/// First-time setup: language, Face ID, wallets, automatic capture. Every step but the language can be skipped.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    struct DraftWallet: Identifiable {
        let id = UUID()
        var name: String
        var kind: WalletKind
        var on: Bool
        var balance: String = ""
    }

    @State private var step = 0
    @State private var drafts: [DraftWallet] = [
        DraftWallet(name: "Kapital Bank", kind: .card, on: true),
        DraftWallet(name: "ABB", kind: .card, on: true),
        DraftWallet(name: "Cash", kind: .cash, on: true)
    ]
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L.t("onb.step", "\(step + 1)", "4"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    switch step {
                    case 0: languageStep
                    case 1: faceIDStep
                    case 2: walletsStep
                    default: captureStep
                    }
                }
                .padding(16)
            }
            .background(Color.screen)
            .toolbar {
                if step > 0 {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L.t("common.back")) { step -= 1 }
                    }
                }
            }
        }
        .interactiveDismissDisabled()
    }

    // MARK: Steps

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("onb.welcome")).font(.largeTitle.bold())
            Text(L.t("onb.chooseLanguage")).font(.title3)
            ForEach(AppLanguage.allCases) { lang in
                Button {
                    settings.language = lang
                } label: {
                    HStack {
                        Text(lang.nativeName).font(.title3.weight(.semibold))
                        Spacer()
                        if settings.language == lang { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.brand) }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(settings.language == lang ? Color.brand : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(settings.language == lang ? .isSelected : [])
            }
            Button(L.t("common.continue")) { step = 1 }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
            CloudSignInOnboardingButton()
        }
    }

    private var faceIDStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "faceid").font(.system(size: 56)).foregroundStyle(Color.brand).accessibilityHidden(true)
            Text(L.t("onb.faceIDTitle")).font(.title.bold())
            Text(L.t("onb.faceIDText")).foregroundStyle(.secondary)
            Button(L.t("onb.turnOn")) {
                Task {
                    if await AppLock.confirm() { settings.faceIDEnabled = true }
                    step = 2
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            Button(L.t("onb.notNow")) { step = 2 }
                .buttonStyle(SecondaryButtonStyle(wide: true))
        }
    }

    private var walletsStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("onb.walletsTitle")).font(.title.bold())
            Text(L.t("onb.walletsText")).foregroundStyle(.secondary)
            ForEach($drafts) { $d in
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $d.on) {
                        Label(d.kind == .cash ? L.t("wallet.cash") : d.name, systemImage: d.kind == .cash ? "banknote" : "creditcard")
                            .font(.body.weight(.semibold))
                    }
                    .frame(minHeight: 48)
                    if d.on {
                        MoneyField(title: L.t("onb.balanceFor", d.kind == .cash ? L.t("wallet.cash") : d.name), text: $d.balance)
                    }
                }
                .padding(.vertical, 8)
                .card()
            }
            HStack {
                TextInput(title: L.t("onb.otherCard"), text: $newName, placeholder: L.t("onb.otherCard"))
                Button(L.t("common.add")) {
                    let n = newName.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty else { return }
                    drafts.insert(DraftWallet(name: n, kind: .card, on: true), at: max(0, drafts.count - 1))
                    newName = ""
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Button(L.t("common.continue")) { saveWallets(); step = 3 }
                .buttonStyle(PrimaryButtonStyle())
            Button(L.t("onb.later")) { step = 3 }
                .buttonStyle(SecondaryButtonStyle(wide: true))
        }
    }

    private var captureStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "wave.3.right.circle.fill").font(.system(size: 56)).foregroundStyle(Color.brand).accessibilityHidden(true)
            Text(L.t("onb.captureTitle")).font(.title.bold())
            Text(L.t("onb.captureText")).foregroundStyle(.secondary)
            ForEach(1...7, id: \.self) { i in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i).").font(.body.weight(.bold)).frame(width: 24, alignment: .leading)
                    Text(L.t("capture.step\(i)"))
                }
                .accessibilityElement(children: .combine)
            }
            Button(L.t("capture.openShortcuts")) {
                finish()
                if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
            }
            .buttonStyle(PrimaryButtonStyle())
            Button(L.t("onb.doLater")) { finish() }
                .buttonStyle(SecondaryButtonStyle(wide: true))
        }
    }

    // MARK: Saving

    private func saveWallets() {
        let existing = (try? context.fetch(FetchDescriptor<Wallet>())) ?? []
        guard existing.isEmpty else { return }
        for (i, d) in drafts.enumerated() where d.on {
            let minor: Int
            if let r = AmountParser.parse(d.balance) { minor = r.isNegative ? -r.minor : r.minor } else { minor = 0 }
            let match = d.kind == .card ? (d.name.split(separator: " ").first.map(String.init) ?? d.name) : ""
            context.insert(Wallet(name: d.name, kind: d.kind, startingBalanceMinor: minor, sortOrder: i, cardMatch: match))
        }
        try? context.save()
    }

    private func finish() {
        settings.onboardingDone = true
        Task { _ = await NotificationService.requestPermission() }
    }
}
