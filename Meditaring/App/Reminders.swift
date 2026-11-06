import Foundation
import os
import UserNotifications

/// Schedules the daily reminder as local notifications, one per day, so a day already sat can be
/// left out. Rescheduled whenever the app comes to the front, a sit is kept or undone, or the
/// reminder's settings change.
@MainActor
enum Reminders {
    private static let idPrefix = "reminder-"
    private static let log = Logger(subsystem: "com.sglavoie.meditaring", category: "reminders")
    /// The start of the latest sit kept, from the home screen's query, so today can be skipped.
    static var lastSitAt: Date?
    /// The latest rescheduling, so each one starts after the one before has finished.
    private static var scheduling: Task<Void, Never>?

    /// Asks once; after that, only the Settings app can change the answer. True when allowed.
    static func requestAccess() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            log.error("Couldn't ask to send reminders: \(error)")
            return false
        }
    }

    /// Whether the meditator was asked and said no, so the switch should point to the Settings app.
    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Replaces every pending reminder with the ones the current settings call for.
    static func reschedule(defaults: UserDefaults = .standard, now: Date = .now) {
        let enabled = defaults.bool(forKey: DailyReminder.enabledKey)
        let reminder = current(defaults: defaults)
        let lastSitAt = lastSitAt
        let previous = scheduling
        scheduling = Task {
            await previous?.value
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            guard enabled else { return }
            let status = await center.notificationSettings().authorizationStatus
            guard status == .authorized || status == .provisional else { return }
            let calendar = Calendar.current
            for date in reminder.upcoming(from: now, lastSitAt: lastSitAt, calendar: calendar) {
                let content = UNMutableNotificationContent()
                content.title = DailyReminder.title
                content.body = reminder.body(on: date, lastSitAt: lastSitAt, calendar: calendar)
                content.sound = .default
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let id = idPrefix + String(Int(date.timeIntervalSince1970))
                do {
                    try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                } catch {
                    log.error("Couldn't schedule a reminder: \(error)")
                }
            }
        }
    }

    static func current(defaults: UserDefaults = .standard) -> DailyReminder {
        DailyReminder(
            minutes: defaults.object(forKey: DailyReminder.minutesKey) as? Int ?? DailyReminder.defaultMinutes,
            anchor: defaults.string(forKey: DailyReminder.anchorKey).flatMap(ReminderAnchor.init(rawValue:)) ?? .none,
            customRoutine: defaults.string(forKey: DailyReminder.customRoutineKey) ?? "",
            week: defaults.string(forKey: ReminderWeek.storageKey).flatMap(ReminderWeek.init(rawValue:)) ?? ReminderWeek())
    }
}
