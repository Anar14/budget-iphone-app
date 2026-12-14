import Foundation
import SwiftUI
import Observation
import BudgetKit

/// Small settings kept in UserDefaults (everything else lives in the database).
@Observable
final class AppSettings {
    static let shared = AppSettings(defaults: DemoData.isOn ? (UserDefaults(suiteName: "demo") ?? .standard) : .standard)

    private let defaults: UserDefaults

    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: "language")
            L.setLanguage(language)
        }
    }
    /// Automatic follows the iPhone; Light and Dark override it for this app only.
    var appearance: AppAppearance { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    var faceIDEnabled: Bool { didSet { defaults.set(faceIDEnabled, forKey: "faceID") } }
    var onboardingDone: Bool { didSet { defaults.set(onboardingDone, forKey: "onboardingDone") } }
    var lastWalletID: String? { didSet { defaults.set(lastWalletID, forKey: "lastWallet") } }
    /// Monthly budget for "Safe to spend today", in qəpik. Zero means off.
    var monthlyBudgetMinor: Int { didSet { defaults.set(monthlyBudgetMinor, forKey: "monthlyBudget") } }
    var notifySubscriptions: Bool { didSet { defaults.set(notifySubscriptions, forKey: "notifySubs") } }
    var notifyMonthly: Bool { didSet { defaults.set(notifyMonthly, forKey: "notifyMonthly") } }
    var notifyLimits: Bool { didSet { defaults.set(notifyLimits, forKey: "notifyLimits") } }
    var rates: ExchangeRates {
        didSet {
            if let data = try? JSONEncoder().encode(rates) { defaults.set(data, forKey: "rates") }
        }
    }
    /// When the last Apple Pay payment came in, shown in the capture setup screen.
    var lastAutoCapture: Date? { didSet { defaults.set(lastAutoCapture, forKey: "lastAutoCapture") } }
    /// Let Apple Intelligence on the phone guess the category of shops the shop list doesn't know.
    var aiCategories: Bool { didSet { defaults.set(aiCategories, forKey: "aiCategories") } }
    /// The start of the last month whose summary was shown, so it opens by itself only once.
    var lastSummaryShown: Date? { didSet { defaults.set(lastSummaryShown, forKey: "lastSummaryShown") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let lang = defaults.string(forKey: "language").flatMap(AppLanguage.init(rawValue:)) ?? AppLanguage.fromDevice
        self.language = lang
        self.appearance = defaults.string(forKey: "appearance").flatMap(AppAppearance.init(rawValue:)) ?? .automatic
        self.faceIDEnabled = defaults.bool(forKey: "faceID")
        self.onboardingDone = defaults.bool(forKey: "onboardingDone")
        self.lastWalletID = defaults.string(forKey: "lastWallet")
        self.monthlyBudgetMinor = defaults.integer(forKey: "monthlyBudget")
        self.notifySubscriptions = defaults.object(forKey: "notifySubs") as? Bool ?? true
        self.notifyMonthly = defaults.object(forKey: "notifyMonthly") as? Bool ?? true
        self.notifyLimits = defaults.object(forKey: "notifyLimits") as? Bool ?? true
        if let data = defaults.data(forKey: "rates"), let r = try? JSONDecoder().decode(ExchangeRates.self, from: data) {
            self.rates = r
        } else {
            self.rates = .defaults
        }
        self.lastAutoCapture = defaults.object(forKey: "lastAutoCapture") as? Date
        self.lastSummaryShown = defaults.object(forKey: "lastSummaryShown") as? Date
        self.aiCategories = defaults.object(forKey: "aiCategories") as? Bool ?? true
        L.setLanguage(lang)
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case automatic, light, dark
    var id: String { rawValue }

    /// nil means "follow the iPhone".
    var colorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var title: String { L.t("settings.appearance.\(rawValue)") }
}
