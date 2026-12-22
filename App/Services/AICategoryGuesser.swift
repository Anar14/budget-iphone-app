import Foundation
import SwiftData
import BudgetKit

/// Guesses a category with Google Gemini for shops that neither the person's shop rules nor the
/// built-in shop list know. Only the shop name, the category names and the person's shop rules are sent
/// (see `AICategoryPrompt`). Needs a Gemini API key, pasted once under Settings › Shop rules; without one,
/// or when switched off, every function here quietly gives nothing and the app works as before.
@MainActor
enum AICategoryGuesser {
    /// The key is kept in the iPhone's keychain, never in the app's code.
    static var apiKey: String? {
        get { Keychain.get("geminiKey").flatMap { $0.isEmpty ? nil : $0 } }
        set {
            let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines)
            Keychain.set(trimmed?.isEmpty == false ? trimmed : nil, for: "geminiKey")
        }
    }

    static func isOn(_ settings: AppSettings = .shared) -> Bool {
        settings.aiCategories && apiKey != nil && !DemoData.isOn
    }

    /// The categories Gemini may pick from, for this kind of entry: one per name.
    static func choices(kind: CategoryKind, _ context: ModelContext) -> [(choice: AICategoryPrompt.Choice, category: Category)] {
        let list = EntryService.categories(context, kind: kind)
        let all = list.map { (AICategoryPrompt.Choice(id: $0.id.uuidString, name: $0.displayName, systemKey: $0.systemKey), $0) }
        let kept = Set(AICategoryPrompt.unique(all.map(\.0)).map(\.id))
        return all.filter { kept.contains($0.0.id) }
    }

    /// The person's own shop rules as examples ("bravo → Groceries"), newest first.
    static func examples(kind: CategoryKind, _ context: ModelContext) -> [AICategoryPrompt.Example] {
        let rules = (try? context.fetch(FetchDescriptor<MerchantRule>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))) ?? []
        return rules.compactMap { r in
            guard !r.alwaysAsk, let c = r.category, !c.isArchived, c.kind == kind else { return nil }
            return AICategoryPrompt.Example(shop: r.merchantKey, category: c.displayName)
        }
    }

    /// Answers already given while the app runs, so the same shop is asked once.
    private static var remembered: [String: String] = [:]

    /// A category for a shop the app doesn't know, or nil when AI is off, Gemini isn't sure, there is
    /// no internet, it takes longer than `timeout` seconds, or the shop is set to "Always ask me".
    static func guess(merchant: String, kind: CategoryKind, _ context: ModelContext,
                      settings: AppSettings = .shared, timeout: Double = 8) async -> Category? {
        let name = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let shopKey = MerchantNormalizer.key(name)
        guard isOn(settings), let key = apiKey, !shopKey.isEmpty,
              !EntryService.isAlwaysAsk(merchant: name, context) else { return nil }
        let options = choices(kind: kind, context)
        guard options.count > 1 else { return nil }
        let memo = kind.rawValue + "|" + shopKey
        if let id = remembered[memo] { return options.first { $0.choice.id == id }?.category }
        let prompt = AICategoryPrompt.prompt(merchant: name, choices: options.map(\.choice), examples: examples(kind: kind, context))
        let labels = options.map { $0.choice.name.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let answer = try? await ask(key: key, prompt: prompt, labels: labels, timeout: timeout),
              let picked = AICategoryPrompt.choice(forAnswer: answer.category, sure: answer.sure, in: options.map(\.choice))
        else { return nil }
        remembered[memo] = picked.id
        return options.first { $0.choice.id == picked.id }?.category
    }

    /// Puts an AI guess on an Apple Pay payment that went to Other ("Needs a category").
    /// The payment is then listed under Shop rules › Check guessed payments, like a shop-list guess.
    @discardableResult
    static func place(_ entry: Entry, _ context: ModelContext, settings: AppSettings = .shared, timeout: Double = 8) async -> Bool {
        guard entry.needsCategory, !entry.merchant.isEmpty,
              let c = await guess(merchant: entry.merchant, kind: .expense, context, settings: settings, timeout: timeout),
              entry.needsCategory else { return false }
        entry.category = c
        entry.categoryGuessed = true
        entry.categoryAIGuessed = true
        try? context.save()
        EntryService.checkLimit(for: entry, context, settings: settings)
        return true
    }

    private static var sweeping = false

    /// Looks at recent Apple Pay payments still waiting for a category (for example ones that came in
    /// offline) and guesses them, asking once per shop. Runs when the app opens.
    static func placeWaiting(_ context: ModelContext, settings: AppSettings = .shared) async {
        guard isOn(settings), !sweeping else { return }
        sweeping = true
        defer { sweeping = false }
        let since = Calendar.budget().date(byAdding: .day, value: -60, to: Date())!
        let applePay = EntrySource.applePay.rawValue
        let recent = (try? context.fetch(FetchDescriptor<Entry>(
            predicate: #Predicate<Entry> { $0.date >= since && $0.sourceRaw == applePay },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        var byShop: [String: [Entry]] = [:]
        var order: [String] = []
        for e in recent where e.needsCategory && !e.merchant.isEmpty {
            let key = MerchantNormalizer.key(e.merchant)
            guard !key.isEmpty else { continue }
            if byShop[key] == nil { order.append(key) }
            byShop[key, default: []].append(e)
        }
        for key in order.prefix(15) {
            guard let list = byShop[key], let first = list.first,
                  let c = await guess(merchant: first.merchant, kind: .expense, context, settings: settings, timeout: 15) else { continue }
            for e in list where e.needsCategory {
                e.category = c
                e.categoryGuessed = true
                e.categoryAIGuessed = true
            }
            try? context.save()
        }
    }

    /// Checks a key with a tiny question, for the "Check key" button. Nil when it works, else the reason.
    static func test(key: String) async -> String? {
        let labels = ["Groceries", "Transport"]
        let prompt = AICategoryPrompt.prompt(merchant: "Bravo Supermarket",
                                             choices: labels.map { AICategoryPrompt.Choice(id: $0, name: $0) }, examples: [])
        do {
            _ = try await ask(key: key.trimmingCharacters(in: .whitespacesAndNewlines), prompt: prompt, labels: labels, timeout: 20)
            return nil
        } catch CloudError.http(_, let text) {
            return text
        } catch CloudError.offline {
            return L.t("ai.offline")
        } catch {
            return L.t("ai.noAnswer")
        }
    }

    // MARK: Gemini

    struct NoAnswer: Error {}

    private static func ask(key: String, prompt: String, labels: [String], timeout: Double) async throws -> (category: String, sure: Bool) {
        guard let url = AICategoryPrompt.geminiURL(key: key) else { throw NoAnswer() }
        let body = AICategoryPrompt.geminiBody(prompt: prompt, labels: labels)
        let work = Task { try await Net.post(url, json: body) }
        let timer = Task {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            work.cancel()
        }
        defer { timer.cancel() }
        let response = try await work.value
        guard let answer = AICategoryPrompt.geminiAnswer(response) else { throw NoAnswer() }
        return answer
    }
}
