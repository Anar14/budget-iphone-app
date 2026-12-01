import Foundation
import SwiftData
import UserNotifications
import BudgetKit

/// Local notifications: subscription reminders the day before, and limit warnings.
@MainActor
enum NotificationService {
    static let center = UNUserNotificationCenter.current()

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Clears and re-creates the reminders for every active subscription.
    static func rescheduleSubscriptions(_ context: ModelContext, settings: AppSettings = .shared) {
        let subs = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix("sub-") }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
        guard settings.notifySubscriptions else { return }
        let cal = Calendar.budget()
        for s in subs where s.isActive {
            let fire = SubscriptionSchedule.reminderDate(due: s.nextDueDate, hour: 10, calendar: cal)
            guard fire > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = L.t("notif.subTitle", s.name)
            content.body = L.t("notif.subBody", L.money(s.amountMinor, currency: s.currency), s.wallet?.displayName ?? "")
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: "sub-\(s.id.uuidString)", content: content, trigger: trigger))
        }
    }

    static func sendLimitWarning(category: String, spentMinor: Int, limitMinor: Int) {
        let content = UNMutableNotificationContent()
        content.title = L.t("notif.limitTitle", category)
        content.body = L.t("notif.limitBody", L.money(spentMinor, fraction: 0), L.money(limitMinor, fraction: 0))
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "limit-\(UUID().uuidString)", content: content, trigger: nil))
    }
}
