import SwiftUI
import BudgetKit

// MARK: Colours (same as the design mock-up)

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    static let brand = Color("AccentColor")
    static let positive = Color(light: Color(hex: "0B7A3E"), dark: Color(hex: "4BD68A"))
    static let negative = Color(light: Color(hex: "C4262E"), dark: Color(hex: "FF6B6B"))
    static let warning = Color(light: Color(hex: "9A5200"), dark: Color(hex: "FFB547"))
    static let chip = Color(uiColor: .tertiarySystemFill)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let screen = Color(uiColor: .systemGroupedBackground)

    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }
}

// MARK: Cards

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, padding)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.headline)
            .padding(.top, 10)
            .padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Icons

struct CategoryIcon: View {
    let icon: String
    let colorHex: String
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 38

    init(_ category: Category?) {
        icon = category?.icon ?? "tag"
        colorHex = category?.colorHex ?? "5C636E"
    }

    init(icon: String, colorHex: String) {
        self.icon = icon
        self.colorHex = colorHex
    }

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: colorHex), in: RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct PlainIcon: View {
    let systemName: String
    var tinted: Bool = false
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 38

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(tinted ? Color.white : Color.primary)
            .frame(width: size, height: size)
            .background(tinted ? Color.white.opacity(0.18) : Color.chip, in: RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: Chips (big, easy to tap)

struct ChipLabel: View {
    let title: String
    var colorHex: String? = nil
    let selected: Bool

    var body: some View {
        HStack(spacing: 6) {
            if let colorHex {
                Circle().fill(selected ? Color.white : Color(hex: colorHex)).frame(width: 10, height: 10)
            }
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .foregroundStyle(selected ? Color.white : Color.primary)
        .background(selected ? Color.brand : Color.card, in: Capsule())
        .overlay(Capsule().stroke(selected ? Color.brand : Color(uiColor: .separator), lineWidth: 1.5))
    }
}

struct ChipButton: View {
    let title: String
    var colorHex: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ChipLabel(title: title, colorHex: colorHex, selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// Lays chips out in rows, wrapping to the next line when needed.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            let w = min(size.width, width)
            if x > 0 && x + w > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += w + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            let w = min(size.width, bounds.width)
            if x > bounds.minX && x + w > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: w, height: size.height))
            x += w + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct Segmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var label: String

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(options.indices, id: \.self) { i in
                Text(options[i].1).tag(options[i].0)
            }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }
}

// MARK: Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var wide = true
    var color: Color = .brand
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 44)
            .foregroundStyle(.white)
            .background(color.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 44)
            .foregroundStyle(Color.primary)
            .background(Color.chip.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: Progress meter

struct Meter: View {
    let value: Double
    var color: Color = .brand

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.chip)
                Capsule().fill(color).frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

/// Spending against a limit: blue, orange from 80%, red when over.
struct LimitMeter: View {
    let spentMinor: Int
    let limitMinor: Int

    var ratio: Double { limitMinor > 0 ? Double(spentMinor) / Double(limitMinor) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Meter(value: ratio, color: ratio >= 1 ? .negative : (ratio >= 0.8 ? .warning : .brand))
            HStack {
                Text(L.t("plan.spentOf", L.number(spentMinor, fraction: 0), L.number(limitMinor, fraction: 0)))
                    .monospacedDigit()
                Spacer()
                if ratio >= 1 {
                    Text(L.t("plan.over", L.number(spentMinor - limitMinor, fraction: 0))).foregroundStyle(Color.negative).fontWeight(.semibold)
                } else if ratio >= 0.8 {
                    Text(L.t("plan.near")).foregroundStyle(Color.warning).fontWeight(.semibold)
                } else {
                    Text(L.t("plan.left", L.number(limitMinor - spentMinor, fraction: 0)))
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Undo bar

struct ToastBar: View {
    let toast: UndoCenter.Toast
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(toast.message)
                .font(.subheadline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            if toast.undo != nil {
                Button(L.t("common.undo"), action: undo)
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color(hex: "A9BAFF"))
                    .frame(minWidth: 44, minHeight: 44)
                    .padding(.horizontal, 8)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(Color(hex: "16181F"), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
    }
}

// MARK: Amount field

/// A text field for money that accepts both "12.50" and "12,50".
struct MoneyField: View {
    let title: String
    @Binding var text: String
    var big = false

    var body: some View {
        TextField(title, text: $text)
            .keyboardType(.decimalPad)
            .font(big ? .system(.largeTitle, design: .rounded).weight(.bold) : .body)
            .monospacedDigit()
            .multilineTextAlignment(big ? .center : .leading)
            .padding(.horizontal, 12)
            .frame(minHeight: big ? 64 : 48)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(uiColor: .separator), lineWidth: big ? 0 : 1.5))
            .accessibilityLabel(title)
    }

    /// Minor units of AZN (or another currency) from what was typed.
    static func minor(_ text: String, currency: String = "AZN") -> Int? {
        guard let r = AmountParser.parse(text, defaultCurrency: currency), r.minor > 0 else { return nil }
        return r.minor
    }
}

struct LabeledField<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            content
        }
        .padding(.vertical, 6)
    }
}

struct TextInput: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""

    var body: some View {
        TextField(placeholder.isEmpty ? title : placeholder, text: $text)
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(uiColor: .separator), lineWidth: 1.5))
            .accessibilityLabel(title)
    }
}
