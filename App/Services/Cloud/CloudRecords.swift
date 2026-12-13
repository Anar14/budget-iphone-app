import Foundation
import SwiftData
import CryptoKit
import BudgetKit

/// One shared record as it is kept in the cloud: a kind ("entry", "wallet" …) and its fields.
/// The website uses exactly the same records (web/sync.js), so both can read each other's data.
/// Money is in qəpik for AZN amounts, and in hundredths for amounts in other currencies.
struct CloudRecord {
    let kind: String
    var d: [String: Any]

    /// A short fingerprint, used to notice what changed since the last sync.
    var fingerprint: String { kind + ":" + CloudRecords.hash(d) }
}

/// Turns the app's database into shared records and back.
@MainActor
enum CloudRecords {
    static let kindOrder = ["settings": 0, "wallet": 1, "category": 2, "rules": 3, "goal": 4, "subscription": 5, "entry": 6]

    // MARK: Small helpers

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .current
        f.dateFormat = format
        return f
    }
    static let dayF = formatter("yyyy-MM-dd")
    static let timeF = formatter("HH:mm")
    static let dayTimeF = formatter("yyyy-MM-dd HH:mm")
    static let monthF = formatter("yyyy-MM")

    nonisolated static func hash(_ d: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys, .fragmentsAllowed])) ?? Data()
        return SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }
    static func str(_ v: Any?) -> String { v as? String ?? "" }
    static func optStr(_ v: Any?) -> String? { let s = v as? String; return (s?.isEmpty ?? true) ? nil : s }
    static func int(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? 0 }
    static func optInt(_ v: Any?) -> Int? { (v as? NSNumber)?.intValue }
    static func bool(_ v: Any?) -> Bool { (v as? NSNumber)?.boolValue ?? false }
    static func null(_ v: Any?) -> Any { v ?? NSNull() }
    /// "Split with friends" travels as an object: {"paid": 3000, "f": [{"n": "Rashad", "a": 1000, "s": "o"}]}.
    static func splitObject(_ text: String) -> Any? {
        guard let s = SplitBill(text: text), let data = s.text.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }
    static func splitText(_ v: Any?) -> String {
        guard let v, !(v is NSNull), JSONSerialization.isValidJSONObject(v),
              let data = try? JSONSerialization.data(withJSONObject: v),
              let s = SplitBill(text: String(decoding: data, as: UTF8.self)) else { return "" }
        return s.text
    }
    /// Rates read back from JSON can differ in the last binary digit; six decimals keep them comparable.
    static func roundRate(_ v: Double) -> Double { (v * 1_000_000).rounded() / 1_000_000 }

    /// Amounts in other currencies travel as hundredths, whatever the currency's own decimals are.
    static func toHundredths(_ minor: Int, _ currency: String) -> Int {
        let scale = Currency.scale(currency)
        return scale == 100 ? minor : Int((Double(minor) * 100 / Double(scale)).rounded())
    }
    static func fromHundredths(_ h: Int, _ currency: String) -> Int {
        let scale = Currency.scale(currency)
        return scale == 100 ? h : Int((Double(h) * Double(scale) / 100).rounded())
    }
    static func monthBefore(_ day: String) -> String? {
        guard let d = dayF.date(from: day), let p = Calendar.current.date(byAdding: .month, value: -1, to: d) else { return nil }
        return monthF.string(from: p)
    }

    // MARK: Cloud ids

    /// Gives a cloud id to anything that does not have one yet. Built-in categories share theirs across devices.
    struct Ids {
        var added = false
        mutating func of(_ w: Wallet) -> String { if let c = w.cloudID { return c }; let c = "w-" + w.id.uuidString.lowercased(); w.cloudID = c; added = true; return c }
        mutating func of(_ c: Category) -> String {
            if let x = c.cloudID { return x }
            let x = c.systemKey.map { "c-" + $0 } ?? "c-" + c.id.uuidString.lowercased()
            c.cloudID = x; added = true; return x
        }
        mutating func of(_ e: Entry) -> String { if let c = e.cloudID { return c }; let c = "e-" + e.id.uuidString.lowercased(); e.cloudID = c; added = true; return c }
        mutating func of(_ s: Subscription) -> String { if let c = s.cloudID { return c }; let c = "s-" + s.id.uuidString.lowercased(); s.cloudID = c; added = true; return c }
        mutating func of(_ g: SavingsGoal) -> String { if let c = g.cloudID { return c }; let c = "g-" + g.id.uuidString.lowercased(); g.cloudID = c; added = true; return c }
    }

    // MARK: Database → records

    static func all(_ ctx: ModelContext, settings: AppSettings) -> (records: [String: CloudRecord], added: Bool) {
        var ids = Ids()
        var out: [String: CloudRecord] = [:]
        let wallets = (try? ctx.fetch(FetchDescriptor<Wallet>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let cats = (try? ctx.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let entries = (try? ctx.fetch(FetchDescriptor<Entry>())) ?? []
        let subs = (try? ctx.fetch(FetchDescriptor<Subscription>())) ?? []
        let goals = (try? ctx.fetch(FetchDescriptor<SavingsGoal>())) ?? []
        let rules = (try? ctx.fetch(FetchDescriptor<MerchantRule>())) ?? []

        for w in wallets {
            out[ids.of(w)] = CloudRecord(kind: "wallet", d: [
                "name": w.name, "kind": w.kindRaw, "open": w.startingBalanceMinor, "hidden": w.isArchived,
                "order": w.sortOrder, "match": w.cardMatch
            ])
        }
        for c in cats {
            out[ids.of(c)] = CloudRecord(kind: "category", d: [
                "key": null(c.systemKey), "name": c.customName ?? "", "inc": c.kind == .income, "icon": c.icon,
                "color": c.colorHex.uppercased().replacingOccurrences(of: "#", with: ""), "hidden": c.isArchived,
                "order": c.sortOrder, "limit": null(c.monthlyLimitMinor)
            ])
        }
        for e in entries {
            let transfer = e.kind == .transfer
            let cur = e.isForeign ? (e.originalCurrency ?? "AZN") : "AZN"
            var d: [String: Any] = [
                "date": dayF.string(from: e.date), "time": timeF.string(from: e.date), "type": e.kindRaw,
                "amount": e.amountMinor,
                "wallet": null(e.wallet.map { ids.of($0) }),
                "to": transfer ? null(e.toWallet.map { ids.of($0) }) : NSNull(),
                "category": transfer ? NSNull() : null(e.category.map { ids.of($0) }),
                "cur": cur,
                "orig": e.isForeign ? toHundredths(e.originalAmountMinor ?? 0, cur) as Any : NSNull(),
                "merchant": e.merchant, "note": e.note, "check": e.needsAZNCheck,
                "settle": e.isSettleUp, "friend": e.isSettleUp ? e.friendName : "",
                "source": e.sourceRaw, "tags": e.tagsText
            ]
            // Only split entries carry the key, so older records keep their fingerprint.
            if e.kind == .expense, let split = splitObject(e.splitText) { d["split"] = split }
            // Only guessed entries carry the key, for the same reason.
            if e.categoryGuessed { d["guessed"] = true }
            // Payments read from a bank notification, so another device doesn't add them again.
            if !e.bankRef.isEmpty { d["bank"] = e.bankRef }
            out[ids.of(e)] = CloudRecord(kind: "entry", d: d)
        }
        for s in subs {
            let next = dayF.string(from: s.nextDueDate)
            var paid: [String: Any] = [:]
            if let last = s.lastPaidDate, let m = monthBefore(next) { paid[m] = dayF.string(from: last) }
            out[ids.of(s)] = CloudRecord(kind: "subscription", d: [
                "name": s.name, "amount": toHundredths(s.amountMinor, s.currency), "cur": s.currency, "day": s.billingDay,
                "wallet": null(s.wallet.map { ids.of($0) }), "category": null(s.category.map { ids.of($0) }),
                "active": s.isActive, "next": next, "last": null(s.lastPaidDate.map { dayF.string(from: $0) }), "paid": paid
            ])
        }
        for g in goals {
            out[ids.of(g)] = CloudRecord(kind: "goal", d: ["name": g.name, "target": g.targetMinor, "saved": g.savedMinor, "archived": g.isArchived])
        }
        var map: [String: Any] = [:]
        var ask: [String] = []
        for r in rules {
            if r.alwaysAsk { ask.append(r.merchantKey) } else if let c = r.category { map[r.merchantKey] = ids.of(c) }
        }
        // "Always ask me" shops; the key is left out when there are none, so older records keep their fingerprint.
        var rd: [String: Any] = ["map": map]
        if !ask.isEmpty { rd["ask"] = ask.sorted() }
        out["rules"] = CloudRecord(kind: "rules", d: rd)
        var rates: [String: Any] = [:]
        for (k, v) in settings.rates.aznPerUnit where k != "AZN" { rates[k] = roundRate(v) }
        out["settings"] = CloudRecord(kind: "settings", d: ["budget": settings.monthlyBudgetMinor, "rates": rates])
        return (out, ids.added)
    }

    // MARK: Records → database

    /// Everything that a record can point at, by cloud id.
    struct Lookup {
        var wallets: [String: Wallet] = [:]
        var cats: [String: Category] = [:]
        var entries: [String: Entry] = [:]
        var subs: [String: Subscription] = [:]
        var goals: [String: SavingsGoal] = [:]
        var touchedSubscriptions = false

        @MainActor init(_ ctx: ModelContext) {
            var ids = Ids()
            for w in (try? ctx.fetch(FetchDescriptor<Wallet>())) ?? [] { wallets[ids.of(w)] = w }
            for c in (try? ctx.fetch(FetchDescriptor<Category>())) ?? [] { cats[ids.of(c)] = c }
            for e in (try? ctx.fetch(FetchDescriptor<Entry>())) ?? [] { entries[ids.of(e)] = e }
            for s in (try? ctx.fetch(FetchDescriptor<Subscription>())) ?? [] { subs[ids.of(s)] = s }
            for g in (try? ctx.fetch(FetchDescriptor<SavingsGoal>())) ?? [] { goals[ids.of(g)] = g }
        }
        func wallet(_ v: Any?) -> Wallet? { (v as? String).flatMap { wallets[$0] } }
        func category(_ v: Any?) -> Category? { (v as? String).flatMap { cats[$0] } }
    }

    /// Puts one record (or, with `d == nil`, its deletion) into the database.
    static func apply(cid: String, kind: String, d: [String: Any]?, _ ctx: ModelContext, settings: AppSettings, lookup lk: inout Lookup) {
        switch kind {
        case "wallet":
            guard let d else {
                if let w = lk.wallets[cid] {
                    // Still used on this iPhone: keep it, hidden.
                    if (w.entries ?? []).isEmpty && (w.incomingTransfers ?? []).isEmpty && (w.subscriptions ?? []).isEmpty {
                        ctx.delete(w); lk.wallets[cid] = nil
                    } else { w.isArchived = true }
                }
                return
            }
            let w: Wallet
            if let found = lk.wallets[cid] { w = found } else {
                w = Wallet(name: "", kind: .card); w.cloudID = cid; ctx.insert(w); lk.wallets[cid] = w
            }
            w.name = str(d["name"])
            w.kindRaw = str(d["kind"]) == "cash" ? WalletKind.cash.rawValue : WalletKind.card.rawValue
            w.startingBalanceMinor = int(d["open"])
            w.isArchived = bool(d["hidden"])
            w.sortOrder = int(d["order"])
            if let m = d["match"] as? String { w.cardMatch = m }

        case "category":
            let key = optStr(d?["key"])
            var c = lk.cats[cid]
            if c == nil, let key { c = lk.cats.values.first { $0.systemKey == key } }
            guard let d else {
                if let c, c.systemKey == nil {
                    if (c.entries ?? []).isEmpty { ctx.delete(c); lk.cats[cid] = nil } else { c.isArchived = true }
                }
                return
            }
            let cat: Category
            if let c { cat = c } else {
                cat = Category(systemKey: key, kind: .expense, icon: "ph-tag", colorHex: "7A7274", sortOrder: int(d["order"]))
                ctx.insert(cat)
            }
            cat.cloudID = cid; lk.cats[cid] = cat
            let name = str(d["name"]).trimmingCharacters(in: .whitespaces)
            cat.customName = name.isEmpty ? nil : name
            cat.kindRaw = bool(d["inc"]) ? CategoryKind.income.rawValue : CategoryKind.expense.rawValue
            if let icon = optStr(d["icon"]), icon.hasPrefix("ph-") { cat.icon = icon }
            if let color = optStr(d["color"]) { cat.colorHex = color.replacingOccurrences(of: "#", with: "").uppercased() }
            cat.isArchived = bool(d["hidden"])
            cat.sortOrder = int(d["order"])
            let limit = optInt(d["limit"])
            cat.monthlyLimitMinor = (limit ?? 0) > 0 ? limit : nil

        case "entry":
            guard let d else {
                if let e = lk.entries[cid] { ctx.delete(e); lk.entries[cid] = nil }
                return
            }
            let kind = EntryKind(rawValue: str(d["type"])) ?? .expense
            let e: Entry
            if let found = lk.entries[cid] { e = found } else {
                e = Entry(date: Date(), kind: kind, amountMinor: 0, wallet: nil, category: nil)
                e.cloudID = cid; ctx.insert(e); lk.entries[cid] = e
            }
            let day = str(d["date"]), time = optStr(d["time"]) ?? "12:00"
            if dayF.string(from: e.date) != day || timeF.string(from: e.date) != time, let date = dayTimeF.date(from: day + " " + time) {
                e.date = date
            }
            e.kindRaw = kind.rawValue
            e.amountMinor = int(d["amount"])
            e.wallet = lk.wallet(d["wallet"])
            e.toWallet = kind == .transfer ? lk.wallet(d["to"]) : nil
            e.category = kind == .transfer ? nil : lk.category(d["category"])
            let cur = optStr(d["cur"]) ?? "AZN"
            if cur != "AZN", let orig = optInt(d["orig"]) {
                e.originalCurrency = cur; e.originalAmountMinor = fromHundredths(orig, cur)
            } else {
                e.originalCurrency = nil; e.originalAmountMinor = nil
            }
            e.merchant = str(d["merchant"])
            e.note = str(d["note"])
            e.needsAZNCheck = bool(d["check"])
            e.isSettleUp = bool(d["settle"])
            e.friendName = str(d["friend"])
            e.sourceRaw = EntrySource(rawValue: str(d["source"]))?.rawValue ?? EntrySource.manual.rawValue
            e.tagsText = str(d["tags"])
            e.splitText = kind == .expense ? splitText(d["split"]) : ""
            e.categoryGuessed = bool(d["guessed"])
            e.bankRef = str(d["bank"])

        case "subscription":
            lk.touchedSubscriptions = true
            guard let d else {
                if let s = lk.subs[cid] { ctx.delete(s); lk.subs[cid] = nil }
                return
            }
            let cur = optStr(d["cur"]) ?? "AZN"
            let day = max(1, min(31, int(d["day"])))
            var next = optStr(d["next"]).flatMap { dayF.date(from: $0) }
            if next == nil {
                // Only the paid months are known (an older website record): due this month unless it's paid.
                let thisMonth = monthF.string(from: Date())
                let paidThisMonth = (d["paid"] as? [String: Any])?[thisMonth] != nil
                let base = paidThisMonth ? (Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()) : Date()
                next = SubscriptionSchedule.dueDate(billingDay: day, inMonthOf: base)
            }
            let s: Subscription
            if let found = lk.subs[cid] { s = found } else {
                s = Subscription(name: "", amountMinor: 0, currency: cur, billingDay: day, nextDueDate: next ?? Date(), wallet: nil, category: nil)
                s.cloudID = cid; ctx.insert(s); lk.subs[cid] = s
            }
            s.name = str(d["name"])
            s.currency = cur
            s.amountMinor = fromHundredths(int(d["amount"]), cur)
            s.billingDay = day
            if let next { s.nextDueDate = next }
            s.lastPaidDate = optStr(d["last"]).flatMap { dayF.date(from: $0) }
            s.isActive = d["active"].map { bool($0) } ?? true
            s.wallet = lk.wallet(d["wallet"])
            s.category = lk.category(d["category"])

        case "goal":
            guard let d else {
                if let g = lk.goals[cid] { ctx.delete(g); lk.goals[cid] = nil }
                return
            }
            let g: SavingsGoal
            if let found = lk.goals[cid] { g = found } else {
                g = SavingsGoal(name: "", targetMinor: 0); g.cloudID = cid; ctx.insert(g); lk.goals[cid] = g
            }
            g.name = str(d["name"])
            g.targetMinor = int(d["target"])
            g.savedMinor = int(d["saved"])
            g.isArchived = bool(d["archived"])

        case "rules":
            guard let map = d?["map"] as? [String: Any] else { return }
            for r in (try? ctx.fetch(FetchDescriptor<MerchantRule>())) ?? [] { ctx.delete(r) }
            for (key, v) in map { if let c = lk.category(v) { ctx.insert(MerchantRule(merchantKey: key, category: c)) } }
            for key in (d?["ask"] as? [String]) ?? [] where map[key] == nil {
                ctx.insert(MerchantRule(merchantKey: key, category: nil, alwaysAsk: true))
            }

        case "settings":
            guard let d else { return }
            settings.monthlyBudgetMinor = int(d["budget"])
            if let r = d["rates"] as? [String: Any] {
                var rates = settings.rates
                for (k, v) in r { if let n = (v as? NSNumber)?.doubleValue, n > 0 { rates.aznPerUnit[k.uppercased()] = roundRate(n) } }
                settings.rates = rates
            }

        default:
            break
        }
    }

    // MARK: Joining this iPhone's own data with the account's

    /// Wallets, categories, subscriptions and goals made separately on two devices are matched by name;
    /// the same payment on both (same day, minute, amount, type and wallet) is kept once.
    static func matchLocal(_ ctx: ModelContext, settings: AppSettings, live: [String: CloudRecord]) {
        var ids = Ids()
        let wallets = (try? ctx.fetch(FetchDescriptor<Wallet>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let cats = (try? ctx.fetch(FetchDescriptor<Category>())) ?? []
        let subs = (try? ctx.fetch(FetchDescriptor<Subscription>())) ?? []
        let goals = (try? ctx.fetch(FetchDescriptor<SavingsGoal>())) ?? []
        let entries = (try? ctx.fetch(FetchDescriptor<Entry>())) ?? []
        var claimed = Set<String>()
        for c in wallets.map({ ids.of($0) }) + cats.map({ ids.of($0) }) + subs.map({ ids.of($0) }) + goals.map({ ids.of($0) }) + entries.map({ ids.of($0) }) where live[c] != nil {
            claimed.insert(c)
        }
        let norm = { (s: String) in s.trimmingCharacters(in: .whitespaces).lowercased() }
        func pick(_ kind: String, _ test: ([String: Any]) -> Bool) -> String? {
            for (cid, r) in live.sorted(by: { $0.key < $1.key }) where r.kind == kind && !claimed.contains(cid) && test(r.d) {
                claimed.insert(cid); return cid
            }
            return nil
        }
        for w in wallets where live[ids.of(w)] == nil {
            if let c = pick("wallet", { str($0["kind"]) == w.kindRaw && (w.isCash || norm(str($0["name"])) == norm(w.name)) }) { w.cloudID = c }
        }
        for c in cats where c.systemKey == nil && live[ids.of(c)] == nil {
            if let m = pick("category", { optStr($0["key"]) == nil && bool($0["inc"]) == (c.kind == .income) && norm(str($0["name"])) == norm(c.customName ?? "") }) { c.cloudID = m }
        }
        for s in subs where live[ids.of(s)] == nil {
            if let m = pick("subscription", { norm(str($0["name"])) == norm(s.name) }) { s.cloudID = m }
        }
        for g in goals where live[ids.of(g)] == nil {
            if let m = pick("goal", { norm(str($0["name"])) == norm(g.name) }) { g.cloudID = m }
        }
        func sig(_ d: [String: Any]) -> String {
            [str(d["date"]), str(d["time"]), str(d["type"]), String(int(d["amount"])), str(d["wallet"])].joined(separator: "|")
        }
        var pool: [String: [String]] = [:]
        for (cid, r) in live.sorted(by: { $0.key < $1.key }) where r.kind == "entry" && !claimed.contains(cid) { pool[sig(r.d), default: []].append(cid) }
        let mine = all(ctx, settings: settings).records
        for e in entries where live[ids.of(e)] == nil {
            guard let r = mine[ids.of(e)] else { continue }
            let s = sig(r.d)
            if var l = pool[s], !l.isEmpty { e.cloudID = l.removeFirst(); pool[s] = l }
        }
    }
}
