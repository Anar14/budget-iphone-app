import Foundation
import SwiftData
import BudgetKit

@MainActor
enum ExportService {
    enum Format: String, CaseIterable, Identifiable {
        case xlsx, csv
        var id: String { rawValue }
    }

    static func rows(from start: Date?, to end: Date?, _ context: ModelContext) -> [ExportRow] {
        let all = (try? context.fetch(FetchDescriptor<Entry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        return all.filter { e in
            (start == nil || e.date >= start!) && (end == nil || e.date < end!)
        }.map { e in
            ExportRow(
                date: e.date,
                type: L.t("kind.\(e.kind.rawValue)"),
                category: e.kind == .transfer ? "" : (e.category?.displayName ?? ""),
                wallet: e.wallet?.displayName ?? "",
                toWallet: e.toWallet?.displayName ?? "",
                amountMinor: e.kind == .expense ? -e.amountMinor : e.amountMinor,
                originalAmountMinor: e.isForeign ? e.originalAmountMinor : nil,
                originalCurrency: e.isForeign ? e.originalCurrency : nil,
                merchant: e.isSettleUp ? e.friendName : e.merchant,
                note: e.note,
                tags: e.tagsText,
                source: L.t("source.\(e.source.rawValue)")
            )
        }
    }

    static var headers: Exporter.Headers {
        Exporter.Headers(date: L.t("export.col.date"), time: L.t("export.col.time"), type: L.t("export.col.type"),
                         category: L.t("export.col.category"), wallet: L.t("export.col.wallet"), toWallet: L.t("export.col.toWallet"),
                         amountAZN: L.t("export.col.amount"), originalAmount: L.t("export.col.original"),
                         currency: L.t("export.col.currency"), merchant: L.t("export.col.merchant"), note: L.t("export.col.note"),
                         tags: L.t("export.col.tags"), source: L.t("export.col.source"))
    }

    /// Writes the file to a temporary folder and returns its address for the share sheet.
    static func makeFile(rows: [ExportRow], format: Format, name: String) throws -> URL {
        let data: Data
        switch format {
        case .xlsx: data = Exporter.xlsx(rows, headers: headers, sheetName: L.t("export.sheet"))
        case .csv: data = Exporter.csv(rows, headers: headers)
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(name).\(format.rawValue)")
        try data.write(to: url, options: .atomic)
        return url
    }
}

@MainActor
enum ImportService {
    /// Saves the Spendee rows into one wallet, with the category choices made in the preview.
    /// Returns how many entries were added.
    @discardableResult
    static func importSpendee(_ result: SpendeeImporter.Result, into wallet: Wallet, walletMapping: [String: Wallet] = [:],
                              mapping: [String: Category], rates: ExchangeRates, _ context: ModelContext) -> Int {
        var count = 0
        // Notes that appear at least twice with the same category teach auto-categorisation.
        var noteCategories: [String: [UUID: Int]] = [:]
        for row in result.rows {
            let key = row.kind.rawValue + "|" + row.category
            let category = mapping[key]
            let kind: EntryKind = row.kind == .income ? .income : .expense
            var azn = row.amountMinor
            var original: Int?
            if row.currency != "AZN" {
                azn = rates.toAZN(minor: row.amountMinor, currency: row.currency) ?? row.amountMinor
                original = row.amountMinor
            }
            let target = walletMapping[row.wallet] ?? wallet
            let e = Entry(date: row.date, kind: kind, amountMinor: azn, wallet: target, category: category, source: .spendee)
            e.note = row.note
            e.tagsText = row.labels.joined(separator: ", ")
            if let original {
                e.originalAmountMinor = original
                e.originalCurrency = row.currency
            }
            context.insert(e)
            count += 1
            if let c = category, !row.note.isEmpty, row.note.count <= 40 {
                let k = MerchantNormalizer.key(row.note)
                if !k.isEmpty { noteCategories[k, default: [:]][c.id, default: 0] += 1 }
            }
        }
        let cats = EntryService.categories(context, includeArchived: true)
        let existingRules = Set(((try? context.fetch(FetchDescriptor<MerchantRule>())) ?? []).map(\.merchantKey))
        for (key, counts) in noteCategories where !existingRules.contains(key) {
            if let best = counts.max(by: { $0.value < $1.value }), best.value >= 2,
               let cat = cats.first(where: { $0.id == best.key }) {
                context.insert(MerchantRule(merchantKey: key, category: cat))
            }
        }
        try? context.save()
        return count
    }
}
