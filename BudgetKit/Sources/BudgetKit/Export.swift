import Foundation

/// One transaction as it appears in an exported file.
public struct ExportRow: Sendable {
    public var date: Date
    public var type: String
    public var category: String
    public var wallet: String
    public var toWallet: String
    /// Signed AZN amount in qəpik: negative for spending, positive for income.
    public var amountMinor: Int
    public var originalAmountMinor: Int?
    public var originalCurrency: String?
    public var merchant: String
    public var note: String
    public var tags: String
    public var source: String

    public init(date: Date, type: String, category: String, wallet: String, toWallet: String, amountMinor: Int,
                originalAmountMinor: Int?, originalCurrency: String?, merchant: String, note: String, tags: String, source: String) {
        self.date = date
        self.type = type
        self.category = category
        self.wallet = wallet
        self.toWallet = toWallet
        self.amountMinor = amountMinor
        self.originalAmountMinor = originalAmountMinor
        self.originalCurrency = originalCurrency
        self.merchant = merchant
        self.note = note
        self.tags = tags
        self.source = source
    }
}

public enum Exporter {
    /// Column titles in the chosen language are passed in by the app.
    public struct Headers: Sendable {
        public var date, time, type, category, wallet, toWallet, amountAZN, originalAmount, currency, merchant, note, tags, source: String

        public init(date: String, time: String, type: String, category: String, wallet: String, toWallet: String, amountAZN: String,
                    originalAmount: String, currency: String, merchant: String, note: String, tags: String, source: String) {
            self.date = date; self.time = time; self.type = type; self.category = category; self.wallet = wallet
            self.toWallet = toWallet; self.amountAZN = amountAZN; self.originalAmount = originalAmount; self.currency = currency
            self.merchant = merchant; self.note = note; self.tags = tags; self.source = source
        }

        public static let english = Headers(date: "Date", time: "Time", type: "Type", category: "Category", wallet: "Wallet",
                                            toWallet: "To wallet", amountAZN: "Amount (AZN)", originalAmount: "Original amount",
                                            currency: "Currency", merchant: "Merchant", note: "Note", tags: "Tags", source: "Source")

        var list: [String] { [date, time, type, category, wallet, toWallet, amountAZN, originalAmount, currency, merchant, note, tags, source] }
    }

    static func dateTimeStrings(_ d: Date, timeZone: TimeZone) -> (String, String) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd"
        let date = f.string(from: d)
        f.dateFormat = "HH:mm"
        return (date, f.string(from: d))
    }

    public static func xlsx(_ rows: [ExportRow], headers: Headers = .english, sheetName: String = "Transactions", timeZone: TimeZone = .current) -> Data {
        let cells: [[XLSXCell]] = rows.map { r in
            let (d, t) = dateTimeStrings(r.date, timeZone: timeZone)
            return [
                .text(d), .text(t), .text(r.type), .text(r.category), .text(r.wallet), .text(r.toWallet),
                .number(MoneyFormat.double(r.amountMinor)),
                r.originalAmountMinor.map { XLSXCell.number(MoneyFormat.double($0, currency: r.originalCurrency ?? "AZN")) } ?? XLSXCell.empty,
                .text(r.originalCurrency ?? "AZN"),
                .text(r.merchant), .text(r.note), .text(r.tags), .text(r.source)
            ]
        }
        return XLSXWriter.make(sheetName: sheetName, header: headers.list, rows: cells)
    }

    public static func csv(_ rows: [ExportRow], headers: Headers = .english, timeZone: TimeZone = .current) -> Data {
        var table: [[String]] = [headers.list]
        for r in rows {
            let (d, t) = dateTimeStrings(r.date, timeZone: timeZone)
            table.append([
                d, t, r.type, r.category, r.wallet, r.toWallet,
                (r.amountMinor < 0 ? "-" : "") + MoneyFormat.plain(abs(r.amountMinor)),
                r.originalAmountMinor.map { MoneyFormat.plain($0, currency: r.originalCurrency ?? "AZN") } ?? "",
                r.originalCurrency ?? "AZN",
                r.merchant, r.note, r.tags, r.source
            ])
        }
        // A byte-order mark lets Excel open Azerbaijani and Russian letters correctly.
        return Data(("\u{FEFF}" + CSV.write(table)).utf8)
    }
}
