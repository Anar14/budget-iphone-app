import Foundation

/// Reads the CSV file Spendee exports:
/// Date,Wallet,Type,Category,Amount,Currency,Note,Labels,Author
public enum SpendeeImporter {
    public enum Kind: String, Sendable {
        case expense, income
    }

    public struct Row: Equatable, Sendable {
        public var line: Int
        public var date: Date
        public var wallet: String
        public var kind: Kind
        public var category: String
        /// Always positive, in minor units of `currency`.
        public var amountMinor: Int
        public var currency: String
        public var note: String
        public var labels: [String]
    }

    public struct Problem: Equatable, Sendable {
        public var line: Int
        public var message: String
    }

    public struct Result: Sendable {
        public var rows: [Row]
        public var problems: [Problem]

        /// Spendee category names with the entry kind they were used for, most used first.
        public var categories: [(name: String, kind: Kind, count: Int)] {
            var counts: [String: (Kind, Int)] = [:]
            for r in rows {
                let key = r.kind.rawValue + "|" + r.category
                counts[key, default: (r.kind, 0)].1 += 1
            }
            var list: [(name: String, kind: Kind, count: Int)] = []
            for (key, v) in counts {
                let name = key.split(separator: "|", maxSplits: 1).last.map(String.init) ?? ""
                list.append((name: name, kind: v.0, count: v.1))
            }
            return list.sorted { a, b in a.count != b.count ? a.count > b.count : a.name < b.name }
        }

        public var wallets: [String] {
            Array(Set(rows.map(\.wallet))).sorted()
        }

        public var dateRange: ClosedRange<Date>? {
            guard let lo = rows.map(\.date).min(), let hi = rows.map(\.date).max() else { return nil }
            return lo...hi
        }

        /// Totals per currency for the preview, in minor units.
        public func total(_ kind: Kind) -> [String: Int] {
            var t: [String: Int] = [:]
            for r in rows where r.kind == kind { t[r.currency, default: 0] += r.amountMinor }
            return t
        }
    }

    public enum ImportError: Error, Equatable {
        case notText
        case missingColumns([String])
        case empty
    }

    public static func parse(data: Data, timeZone: TimeZone = .current) throws -> Result {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw ImportError.notText
        }
        return try parse(text: text, timeZone: timeZone)
    }

    public static func parse(text: String, timeZone: TimeZone = .current) throws -> Result {
        let table = CSV.parse(text)
        guard let header = table.first else { throw ImportError.empty }
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        func col(_ n: String) -> Int? { names.firstIndex(of: n) }

        // Spendee has used different layouts. Newer exports have "Amount (AZN)" and "Account/Label"
        // and no Wallet or Currency column.
        let iAmount = names.firstIndex(where: { $0 == "amount" || $0.hasPrefix("amount ") || $0.hasPrefix("amount(") })
        var missing: [String] = []
        if col("date") == nil { missing.append("Date") }
        if iAmount == nil { missing.append("Amount") }
        if !missing.isEmpty { throw ImportError.missingColumns(missing) }

        let iDate = col("date")!, iAmountCol = iAmount!
        let iType = col("type")
        let iWallet = col("wallet") ?? col("account/label") ?? col("account") ?? col("account / label")
        let iCategory = col("category"), iCurrency = col("currency")
        let iNote = col("note") ?? col("notes"), iLabels = col("labels") ?? col("label")
        // "Amount (AZN)" carries the currency in the header.
        var headerCurrency = Currency.main
        let amountName = names[iAmountCol]
        if let open = amountName.firstIndex(of: "("), let close = amountName.lastIndex(of: ")"), open < close {
            let inside = String(amountName[amountName.index(after: open)..<close])
            headerCurrency = Currency.code(forSymbolOrCode: inside) ?? headerCurrency
        }

        var rows: [Row] = []
        var problems: [Problem] = []
        for (offset, fields) in table.dropFirst().enumerated() {
            let line = offset + 2
            func get(_ i: Int?) -> String {
                guard let i, i < fields.count else { return "" }
                return fields[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let dateText = get(iDate)
            guard var date = parseDate(dateText, timeZone: timeZone) else {
                problems.append(Problem(line: line, message: "date"))
                continue
            }
            // A date without a time is placed at midday, so time zones never move it to another day.
            if dateText.count <= 10 { date = date.addingTimeInterval(12 * 3600) }
            let currencyRaw = get(iCurrency)
            let currency = currencyRaw.isEmpty ? headerCurrency : (Currency.code(forSymbolOrCode: currencyRaw) ?? currencyRaw.uppercased())
            guard let amount = AmountParser.parse(get(iAmountCol), defaultCurrency: currency), amount.minor > 0 else {
                problems.append(Problem(line: line, message: "amount"))
                continue
            }
            let typeRaw = get(iType).lowercased()
            let kind: Kind
            if typeRaw.hasPrefix("inc") || typeRaw == "доход" || typeRaw == "gəlir" {
                kind = .income
            } else if typeRaw.hasPrefix("exp") || typeRaw == "расход" || typeRaw == "xərc" {
                kind = .expense
            } else if typeRaw.isEmpty {
                kind = amount.isNegative ? .expense : .income
            } else {
                // Transfers and unknown types are skipped and listed in the preview.
                problems.append(Problem(line: line, message: "type:\(typeRaw)"))
                continue
            }
            let labels = get(iLabels)
                .split(whereSeparator: { $0 == "," || $0 == ";" || $0 == "|" })
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            rows.append(Row(
                line: line,
                date: date,
                wallet: get(iWallet),
                kind: kind,
                category: get(iCategory).isEmpty ? "Other" : get(iCategory),
                amountMinor: amount.minor,
                currency: currency,
                note: get(iNote),
                labels: labels
            ))
        }
        return Result(rows: rows, problems: problems)
    }

    static func parseDate(_ s: String, timeZone: TimeZone) -> Date? {
        if s.isEmpty { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: s) { return d }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: s) { return d }

        let formats = [
            "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd",
            "dd.MM.yyyy HH:mm:ss", "dd.MM.yyyy HH:mm", "dd.MM.yyyy",
            "MM/dd/yyyy HH:mm:ss", "MM/dd/yyyy HH:mm", "MM/dd/yyyy",
            "yyyy-MM-dd HH:mm:ssZZZZZ", "yyyy-MM-dd HH:mm:ss ZZZZ"
        ]
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        for format in formats {
            f.dateFormat = format
            if let d = f.date(from: s) { return d }
        }
        return nil
    }
}

/// Suggests one of the app's categories for a Spendee category name.
public enum SpendeeCategoryMatcher {
    /// Returns a system category key such as "restaurant" or "groceries".
    public static func suggest(_ spendeeName: String, kind: SpendeeImporter.Kind) -> String {
        let n = spendeeName.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { n.contains($0) } }
        switch kind {
        case .income:
            if has(["salary", "wage", "maaş", "зарплат"]) { return "salary" }
            if has(["gift", "hədiyyə", "подар"]) { return "giftsReceived" }
            if has(["refund", "return", "cashback", "возврат", "geri"]) { return "refunds" }
            return "otherIncome"
        case .expense:
            if has(["grocer", "supermarket", "ərzaq", "продукт", "market"]) { return "groceries" }
            if has(["food", "drink", "restaurant", "cafe", "café", "coffee", "restoran", "ресторан", "кафе", "dining"]) { return "restaurant" }
            if has(["health", "pharm", "doctor", "medic", "sağlam", "аптек", "здоров"]) { return "health" }
            if n == "car" || n.hasPrefix("car ") || has(["fuel", "petrol", "parking", "avtomobil", "машин", "бензин"]) { return "car" }
            if has(["transport", "taxi", "bus", "metro", "nəqliyyat", "транспорт", "такси"]) { return "publicTransport" }
            if has(["fee", "bank", "commission", "komissiya", "комисс"]) { return "bankFees" }
            if has(["bill", "utilit", "phone", "internet", "kommunal", "коммун", "связь"]) { return "bills" }
            if has(["subscription", "abunə", "подпис"]) { return "subscriptions" }
            if has(["shop", "cloth", "alış", "покуп", "одежд"]) { return "shopping" }
            if n == "ev" || has(["home", "house", "rent", "дом", "аренд"]) { return "home" }
            if has(["health", "pharm", "doctor", "beauty", "sağlam", "аптек", "здоров", "красот"]) { return "health" }
            if has(["entertain", "fun", "game", "cinema", "əyləncə", "развлеч", "кино"]) { return "entertainment" }
            if has(["travel", "trip", "hotel", "flight", "səyahət", "путеш", "отел"]) { return "travel" }
            if has(["educat", "course", "book", "təhsil", "образов", "курс"]) { return "education" }
            if has(["gift", "hədiyyə", "подар"]) { return "gifts" }
            return "other"
        }
    }
}
