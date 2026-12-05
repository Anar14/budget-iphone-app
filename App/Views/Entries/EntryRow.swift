import SwiftUI

struct EntryRow: View {
    let entry: Entry

    var sourceLabel: String { L.t("source.\(entry.source.rawValue)") }

    /// Transfers and ATM withdrawals move money between your own wallets, so they are labelled as not spending.
    var badgeLabel: String { entry.kind == .transfer ? L.t("entry.notSpending") : sourceLabel }

    private var sign: String {
        switch entry.kind {
        case .expense: return "−"
        case .income: return "+"
        case .transfer: return ""
        }
    }

    /// Paid in another currency: the original amount leads ("−20.00 USD") and the exact AZN taken sits under it.
    var foreignText: String? {
        guard entry.isForeign, let orig = entry.originalAmountMinor, let cur = entry.originalCurrency else { return nil }
        return sign + L.money(orig, currency: cur)
    }

    var subtitle: String {
        if entry.kind == .transfer {
            return "\(entry.wallet?.displayName ?? "?") → \(entry.toWallet?.displayName ?? "?")"
        }
        return [entry.category?.displayName, entry.wallet?.displayName].compactMap { $0 }.joined(separator: " · ")
    }

    var amountText: String { sign + L.number(entry.amountMinor) }

    /// Split with friends: "paid 30.00 · 20.00 owed", then "paid 30.00 · 20.00 back" once friends pay.
    var splitText: String? {
        guard let s = entry.split else { return nil }
        if s.owedMinor > 0 { return L.t("entry.splitOwed", L.number(s.paidMinor), L.number(s.owedMinor)) }
        if s.paidBackMinor > 0 { return L.t("entry.splitBack", L.number(s.paidMinor), L.number(s.paidBackMinor)) }
        return nil
    }

    var body: some View {
        HStack(spacing: 12) {
            if entry.kind == .transfer {
                PlainIcon(systemName: "arrow.left.arrow.right")
            } else {
                CategoryIcon(entry.category)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                if let detail = entry.detailLine {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                HStack(spacing: 4) {
                    Text(subtitle).lineLimit(1)
                    Text("·")
                    Text(badgeLabel)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                        .background(Color.chip, in: RoundedRectangle(cornerRadius: 6))
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(foreignText ?? amountText)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(entry.kind == .income ? Color.positive : (entry.kind == .transfer ? Color.secondary : Color.primary))
                if foreignText != nil {
                    Text((entry.needsAZNCheck ? "≈ " : "") + amountText + " AZN")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if foreignText != nil && !entry.needsAZNCheck {
                    Text(L.t("entry.converted"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let splitText {
                    Text(splitText)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle((entry.split?.owedMinor ?? 0) > 0 ? Color.goldText : Color.secondary)
                }
                if entry.needsAZNCheck {
                    Text(L.t("entry.checkAZN"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.warning)
                }
                if entry.needsCategory {
                    Text(L.t("entry.needsCategory"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.warning)
                }
            }
        }
        .padding(.vertical, 9)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(L.t("a11y.tapToEdit"))
        .accessibilityAddTraits(.isButton)
    }

    var accessibilityText: String {
        var parts = [entry.title]
        if let detail = entry.detailLine { parts.append(detail) }
        parts.append(subtitle)
        parts.append(L.spokenMoney(entry.signedMinor == 0 ? entry.amountMinor : entry.signedMinor, signed: entry.kind != .transfer))
        if entry.isForeign, let orig = entry.originalAmountMinor, let cur = entry.originalCurrency {
            parts.append(L.spokenMoney(orig, currency: cur))
        }
        parts.append(badgeLabel)
        if let splitText { parts.append(splitText) }
        if entry.needsCategory { parts.append(L.t("entry.needsCategory")) }
        return parts.joined(separator: ", ")
    }
}
