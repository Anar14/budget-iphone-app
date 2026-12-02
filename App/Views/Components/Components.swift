import SwiftUI
import BudgetKit

// MARK: Colours
// From the kisə icon: burgundy for actions, golden ochre for money kept, warm alabaster and charcoal.
// Names match web/style.css and design-system/tokens.css. Spending amounts stay in plain text.

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    /// Burgundy for text, icons and links. A lifted rose in dark mode so it stays readable on charcoal.
    static let brand = Color("AccentColor")
    /// Burgundy behind white text: filled buttons, selected chips, the Add button.
    static let brandFill = Color(light: Color(hex: "7E1E2B"), dark: Color(hex: "A3303F"))
    static let brandPressed = Color(light: Color(hex: "64161F"), dark: Color(hex: "8A2635"))
    static let brandTint = Color(light: Color(hex: "F6E7E9"), dark: Color(hex: "3A1D22"))
    /// Golden ochre for progress and decoration. Use goldText when gold is the text colour.
    static let gold = Color(hex: "E5AE44")
    static let goldText = Color(light: Color(hex: "8A5A0B"), dark: Color(hex: "EDBE62"))
    static let goldTint = Color(light: Color(hex: "FBF1DC"), dark: Color(hex: "33280F"))
    static let heroTop = Color(light: Color(hex: "7E1E2B"), dark: Color(hex: "5C1621"))
    static let heroBottom = Color(light: Color(hex: "5E1420"), dark: Color(hex: "3A0E15"))
    static let onHero2 = Color(light: Color(hex: "F3D9A4"), dark: Color(hex: "EDBE62"))
    static let positive = Color(light: Color(hex: "1B7A45"), dark: Color(hex: "5CCF8C"))
    static let positiveTint = Color(light: Color(hex: "E3F3E9"), dark: Color(hex: "16301F"))
    static let negative = Color(light: Color(hex: "B42318"), dark: Color(hex: "FF7B72"))
    static let negativeTint = Color(light: Color(hex: "FCE8E6"), dark: Color(hex: "3D1A18"))
    static let warning = Color(light: Color(hex: "B45309"), dark: Color(hex: "FFA94D"))
    static let warningTint = Color(light: Color(hex: "FDF0DF"), dark: Color(hex: "3A2610"))
    static let chip = Color(light: Color(hex: "F2EDE7"), dark: Color(hex: "2A2424"))
    static let card = Color(light: Color(hex: "FFFFFF"), dark: Color(hex: "1E1A1A"))
    static let screen = Color(light: Color(hex: "FAF8F5"), dark: Color(hex: "121010"))
    static let line = Color(light: Color(hex: "E9E2DA"), dark: Color(hex: "352D2D"))
    /// Soft shadow under cards in light mode; dark mode separates cards by colour alone.
    static let cardShadow = Color(light: Color.black.opacity(0.06), dark: Color.clear)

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
            .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .cardShadow, radius: 8, y: 3)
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
        CategoryGlyph(name: icon, size: size * 0.55)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: colorHex), in: RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A category icon: the solid drawings ("ph-…", from the design's icon set) or, for older data, an SF Symbol.
struct CategoryGlyph: View {
    let name: String
    var size: CGFloat = 22

    var body: some View {
        if name.hasPrefix("ph-") {
            Image(name)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: name)
                .font(.system(size: size * 0.9, weight: .semibold))
                .frame(width: size, height: size)
        }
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
    /// A gold outline for the chip the app picked by itself (for example from the place name).
    var guessed = false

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
        .background(selected ? Color.brandFill : Color.card, in: Capsule())
        .overlay(Capsule().stroke(selected ? Color.brandFill : Color.line, lineWidth: 1.5))
        .overlay(Capsule().inset(by: -3).stroke(Color.gold, lineWidth: guessed ? 2 : 0))
    }
}

struct ChipButton: View {
    let title: String
    var colorHex: String? = nil
    let selected: Bool
    var guessed = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ChipLabel(title: title, colorHex: colorHex, selected: selected, guessed: guessed)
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
    var color: Color = .brandFill
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 44)
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .background(isEnabled ? (configuration.isPressed ? Color.brandPressed : color) : Color.chip,
                        in: RoundedRectangle(cornerRadius: wide ? 16 : 12, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Burgundy-tinted button for repeated actions such as Mark as paid or Put money aside.
struct SecondaryButtonStyle: ButtonStyle {
    var wide = false
    var tint: Color = .brand
    var background: Color = .brandTint
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 44)
            .foregroundStyle(tint)
            .background(background.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: wide ? 16 : 12, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A small coloured label: reminder, overdue, reached, change against last period.
struct Pill: View {
    let text: String
    var systemImage: String? = nil
    var color: Color
    var background: Color

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).font(.caption2.weight(.bold)) }
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .foregroundStyle(color)
        .background(background, in: Capsule())
    }
}

// MARK: Progress meter

struct Meter: View {
    let value: Double
    var color: Color = .brandFill
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.chip)
                Capsule().fill(color).frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Spending against a limit: burgundy, amber from 80%, red when over.
struct LimitMeter: View {
    let spentMinor: Int
    let limitMinor: Int

    var ratio: Double { limitMinor > 0 ? Double(spentMinor) / Double(limitMinor) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Meter(value: ratio, color: ratio >= 1 ? .negative : (ratio >= 0.8 ? .warning : .brandFill))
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
                .foregroundStyle(Color(light: .white, dark: Color(hex: "1E1517")))
                .frame(maxWidth: .infinity, alignment: .leading)
            if toast.undo != nil {
                Button(L.t("common.undo"), action: undo)
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color(light: Color.gold, dark: Color(hex: "7E1E2B")))
                    .frame(minWidth: 44, minHeight: 44)
                    .padding(.horizontal, 8)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(Color(light: Color(hex: "2B2224"), dark: Color(hex: "F1E9E6")), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: big ? 0 : 1.5))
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
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1.5))
            .accessibilityLabel(title)
    }
}
