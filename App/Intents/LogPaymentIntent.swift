import AppIntents
import Foundation

/// The action the Shortcuts "Transaction" automation runs after each Apple Pay tap.
/// In the automation, pass Shortcut Input › Amount and Merchant. Shortcuts won't put "Card or Pass"
/// straight into a text field, so Card is optional: empty means the first card wallet, or the person
/// passes the card's name through a Text action.
struct LogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Apple Pay payment"
    static var description = IntentDescription("Records a payment in Qəpik-quruş. Use it in a Transaction automation in the Shortcuts app.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Amount", description: "The payment amount, for example 12.50 AZN.")
    var amount: String

    @Parameter(title: "Merchant", default: "")
    var merchant: String

    @Parameter(title: "Card", description: "Optional. The card's name, e.g. from a Text action holding Shortcut Input › Card or Pass. Empty: your first card wallet.", default: "")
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
