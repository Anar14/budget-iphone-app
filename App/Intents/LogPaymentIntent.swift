import AppIntents
import Foundation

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
            // A shop the app doesn't know: let Gemini try, briefly. If it can't, the payment waits in
            // "Needs a category" and is tried again when the app opens.
            await AICategoryGuesser.place(e, context, timeout: 6)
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
