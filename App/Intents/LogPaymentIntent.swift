import AppIntents
import Foundation
import UniformTypeIdentifiers

/// The action the Shortcuts "Transaction" automation runs after each Apple Pay tap.
/// In the automation, pass Shortcut Input › Amount, Merchant and Card or Pass. Shortcuts first offers
/// the input as Text; tapping it and changing Type to Transaction shows those three. Card is optional:
/// empty means the first card wallet.
struct LogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Apple Pay payment"
    static var description = IntentDescription("Records a payment in Qəpik-quruş. Use it in a Transaction automation in the Shortcuts app.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Amount", description: "The payment amount, for example 12.50 AZN.")
    var amount: String

    @Parameter(title: "Merchant", default: "")
    var merchant: String

    @Parameter(title: "Card", description: "Optional. Shortcut Input › Card or Pass (set the input's Type to Transaction). Empty: your first card wallet.", default: "")
    var card: String

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) at \(\.$merchant) with \(\.$card)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppDatabase.shared.context
        let result = try EntryService.capturePayment(amountText: amount, merchant: merchant, card: card, context)
        switch result {
        case .recorded(let e):
            let category = e.category?.displayName ?? ""
            let message = L.t("capture.saved", L.money(e.amountMinor), category, e.wallet?.displayName ?? "")
            return .result(dialog: IntentDialog(stringLiteral: message))
        case .duplicate:
            return .result(dialog: IntentDialog(stringLiteral: L.t("capture.duplicate")))
        }
    }
}

/// The Back Tap shortcut: "Take Screenshot", then this action. The app opens with the Birbank payments
/// read from the picture, ready to check and add. The screenshot is not saved to Photos.
struct ImportBankScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "Import Birbank screenshot"
    static var description = IntentDescription("Reads Birbank payment notifications from a screenshot and shows them in Qəpik-quruş to add. Use it after Take Screenshot.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Screenshot", supportedContentTypes: [.image])
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Import Birbank payments from \(\.$screenshot)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        BankImportInbox.shared.pending = BankImportInbox.Request(imageData: screenshot.data)
        return .result()
    }
}

struct BudgetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogPaymentIntent(),
            phrases: ["Log a payment in \(.applicationName)"],
            shortTitle: "Log payment",
            systemImageName: "creditcard"
        )
    }
}
