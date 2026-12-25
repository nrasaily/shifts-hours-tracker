import Foundation

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "America/New_York")!
func march(_ day: Int, _ hour: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
}
func schedule(_ language: String = "en", enabled: Bool = true, mask: Int = 127,
              minute: Int = 1200, now: Date = march(1, 12)) -> [String: Date] {
    let snapshot = ShiftReminderSnapshot(active: true, enabled: enabled, weekdayMask: mask,
                                         minuteOfDay: minute, shiftStarts: [march(2, 10)],
                                         timeZone: calendar.timeZone, calendar: calendar)
    return LocalShiftReminder.schedule(snapshot, now: now, language: language)
}

let english = schedule()
let arabic = schedule("ar")
precondition(english.count == 27 && english.values.contains(march(1, 20)))
precondition(!english.values.contains(march(2, 20)))
precondition(english.values.allSatisfy { calendar.component(.hour, from: $0) == 20 })
precondition(Set(english.keys).isDisjoint(with: arabic.keys))
precondition(Set(english.values) == Set(arabic.values))
precondition(schedule(enabled: false).isEmpty && schedule(mask: 0).isEmpty)
precondition(schedule(mask: ShiftReminderDefaults.weekdays).count == 19)
precondition(schedule(now: march(1, 21)).count == 26)
// The local clock skips from 1:59 to 3:00 on March 8.
precondition(schedule(minute: 150).values.contains(march(8, 3)))
print("PASS: reminder weekdays, logged shifts, missed times, DST and localization. No alerts scheduled.")
