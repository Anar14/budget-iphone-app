import WidgetKit
import SwiftUI

@main
struct BudgetWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let data: WidgetData?
    /// True once the day the numbers are for has passed: the app has to open to update them.
    var isStale: Bool {
        guard let data else { return true }
        return !Calendar.current.isDate(data.day, inSameDayAs: date)
    }
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), data: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(TodayEntry(date: Date(), data: WidgetStore.load() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let data = WidgetStore.load()
        // One entry now, and one at midnight so yesterday's numbers are not shown as today's.
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
        let entries = [TodayEntry(date: now, data: data), TodayEntry(date: midnight, data: data)]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(3600))))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetColors.background }
        }
        .configurationDisplayName(String(localized: "widget.name"))
        .description(String(localized: "widget.desc"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

enum WidgetColors {
    static let background = Color(light: hex(0xFFFFFF), dark: hex(0x1E1A1A))
    static let brand = Color(light: hex(0x7E1E2B), dark: hex(0xE58A96))
    static let brandFill = Color(light: hex(0x7E1E2B), dark: hex(0xA3303F))
    static let goldText = Color(light: hex(0x8A5A0B), dark: hex(0xEDBE62))
    static let gold = hex(0xE5AE44)
    static let negative = Color(light: hex(0xB42318), dark: hex(0xFF7B72))
    static let warning = Color(light: hex(0xB45309), dark: hex(0xFFA94D))
    static let track = Color(light: hex(0xF2EDE7), dark: hex(0x2A2424))

    static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        if let data = entry.data {
            switch family {
            case .systemMedium: medium(data)
            default: small(data)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "arrow.clockwise.circle").font(.title2).foregroundStyle(WidgetColors.brand)
                Text(String(localized: "widget.open")).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func small(_ d: WidgetData) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.isStale ? d.todayLabel : d.spentTodayLabel)
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
            amount(entry.isStale ? "—" : d.spentTodayText, size: 30)
            Spacer(minLength: 4)
            safeBlock(d)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func medium(_ d: WidgetData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.spentTodayLabel).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                    amount(entry.isStale ? "—" : d.spentTodayText, size: 30)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    safeBlock(d)
                }
                Spacer()
                Link(destination: URL(string: "qepikqurus://add")!) {
                    Image(systemName: "plus")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(WidgetColors.brandFill, in: Circle())
                        .widgetAccentable()
                }
                .accessibilityLabel(d.addLabel)
            }
            Spacer(minLength: 0)
            if entry.isStale {
                Text(d.staleText).font(.caption).foregroundStyle(.secondary)
            } else if d.safeTodayMinor != nil {
                pacing(d)
                Text(d.paceText).font(.caption.weight(.semibold))
                    .foregroundStyle(d.isOverBudget ? WidgetColors.negative : .secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func safeBlock(_ d: WidgetData) -> some View {
        if entry.isStale {
            Text(d.staleText).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
        } else if let safe = d.safeTodayMinor {
            Text(d.safeLabel).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
            Text(d.safeText)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(d.isOverBudget || safe == 0 ? WidgetColors.negative : WidgetColors.goldText)
                .minimumScaleFactor(0.6).lineLimit(1)
                .widgetAccentable()
        }
    }

    private func amount(_ text: String, size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(text).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit()
                .minimumScaleFactor(0.5).lineLimit(1)
                .widgetAccentable()
            Text("AZN").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
    }

    /// Spent this month against the budget, with a gold tick for where we should be by today.
    private func pacing(_ d: WidgetData) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WidgetColors.track)
                Capsule().fill(d.isOverBudget ? WidgetColors.negative : WidgetColors.brandFill)
                    .frame(width: geo.size.width * min(1, max(0, d.spentRatio)))
                Rectangle().fill(WidgetColors.gold)
                    .frame(width: 2, height: 12)
                    .offset(x: geo.size.width * min(1, max(0, d.paceRatio)) - 1)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

extension WidgetData {
    static let sample = WidgetData(day: Calendar.current.startOfDay(for: Date()), spentTodayMinor: 1240, safeTodayMinor: 3486,
                                   isOverBudget: false, spentRatio: 0.45, paceRatio: 0.5,
                                   todayLabel: "Today", spentTodayLabel: "Spent today", safeLabel: "Safe today",
                                   spentTodayText: "12.40", safeText: "34.86", paceText: "On pace",
                                   staleText: "Open the app to update", addLabel: "Add")
}
