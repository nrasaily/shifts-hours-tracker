import Foundation
import UserNotifications

enum ShiftReminderDefaults {
    static let enabled = "shiftReminder.enabled"
    static let weekdayMask = "shiftReminder.weekdayMask"
    static let minuteOfDay = "shiftReminder.minuteOfDay"
    static let weekdays = 62 // Monday through Friday; Sunday is bit zero.
    static let eightPM = 20 * 60
}

struct ShiftReminderSnapshot: Equatable {
    let active: Bool
    let enabled: Bool
    let weekdayMask: Int
    let minuteOfDay: Int
    let shiftStarts: Set<Date>
    let timeZone: TimeZone
    let calendar: Calendar
}

enum LocalShiftReminder {
    private static let prefix = "com.shiftandhours.log-shift."
    static let daysAhead = 28

    // Keep scheduling deterministic for time-zone, language and DST checks.
    static func schedule(_ plan: ShiftReminderSnapshot, now: Date, language: String) -> [String: Date] {
        guard plan.enabled else { return [:] }
        var calendar = plan.calendar
        calendar.timeZone = plan.timeZone
        let startOfToday = calendar.startOfDay(for: now)
        let logged = Set(plan.shiftStarts.map { calendar.startOfDay(for: $0) })
        let minuteOfDay = min(max(plan.minuteOfDay, 0), 1439)
        let clock = DateComponents(hour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0)

        var wanted: [String: Date] = [:]
        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            guard (plan.weekdayMask & (1 << (weekday - 1))) != 0, !logged.contains(day) else { continue }
            guard let fireAt = calendar.nextDate(
                after: day.addingTimeInterval(-1), matching: clock, matchingPolicy: .nextTime,
                repeatedTimePolicy: .first, direction: .forward
            ), calendar.isDate(fireAt, inSameDayAs: day), fireAt > now else { continue }
            let id = prefix + String(Int(fireAt.timeIntervalSince1970)) + "." + language
            wanted[id] = fireAt
        }
        return wanted
    }

    @MainActor
    static func sync(_ plan: ShiftReminderSnapshot) async {
        guard plan.active, !Task.isCancelled else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        let pending = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }

        let existing = Set(pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        let authorized = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
        guard plan.enabled, authorized else {
            center.removePendingNotificationRequests(withIdentifiers: Array(existing))
            return
        }

        let wanted = schedule(plan, now: .now, language: Bundle.main.preferredLocalizations.first ?? "en")
        var calendar = plan.calendar
        calendar.timeZone = plan.timeZone
        center.removePendingNotificationRequests(withIdentifiers: Array(existing.subtracting(wanted.keys)))
        for (id, fireAt) in wanted.sorted(by: { $0.value < $1.value }) where !existing.contains(id) {
            guard !Task.isCancelled else { return }
            var date = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireAt)
            date.calendar = calendar
            date.timeZone = plan.timeZone
            let content = UNMutableNotificationContent()
            content.title = NSLocalizedString("Log today’s shift", comment: "Local reminder title")
            content.body = NSLocalizedString("If you worked today, take a moment to record your hours.", comment: "Local reminder body")
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            } catch {
                #if DEBUG
                print("Could not schedule a shift reminder: \(error.localizedDescription)")
                #endif
            }
        }
    }
}
