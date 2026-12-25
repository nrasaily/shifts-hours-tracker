import Foundation

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "America/New_York")!
calendar.firstWeekday = 1

func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}
let start = date(10, 22)
let end = date(11, 6)

let overnightMinutes = try ShiftCalculator.paidMinutes(start: start, end: end, unpaidBreak: 30)
precondition(overnightMinutes == 450)
precondition(ShiftCalculator.hoursLabel(overnightMinutes) == "7 hours 30 minutes")
precondition(ShiftCalculator.estimatedPay(minutes: overnightMinutes, hourlyRate: 20) == 150)
precondition(ShiftCalculator.estimatedPay(minutes: 1, hourlyRate: 20) == Decimal(string: "0.33")!)
precondition(ShiftCalculator.hourlyRate(from: "20.50") == Decimal(string: "20.50")!)
precondition(ShiftCalculator.hourlyRate(from: "20,50") == Decimal(string: "20.50")!)
precondition(ShiftCalculator.hourlyRate(from: "-20") == nil)
precondition(ShiftCalculator.hourlyRate(from: "20 trailing") == nil)
for (badEnd, badBreak) in [(start, 0), (end, -1), (end, 481)] {
    do {
        _ = try ShiftCalculator.paidMinutes(start: start, end: badEnd, unpaidBreak: badBreak)
        preconditionFailure("Accepted an invalid shift")
    } catch is ShiftInputError {}
}

let custom = PayPeriod.custom(from: date(10, 9), through: date(11, 9), calendar: calendar)!
precondition(custom.contains(date(10)))
precondition(custom.contains(start))
precondition(custom.contains(date(11, 23, 59)))
precondition(!custom.contains(date(12)))
precondition(PayPeriod.custom(from: date(11), through: date(10), calendar: calendar) == nil)
let week = PayPeriod.currentWeek(containing: start, calendar: calendar)!
precondition(week.lowerBound == date(6))
precondition(week.upperBound == date(13))
precondition(!week.contains(date(13)))

let dstStart = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 1))!
let dstEnd = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 4))!
let dstMinutes = try ShiftCalculator.paidMinutes(start: dstStart, end: dstEnd, unpaidBreak: 0)
precondition(dstMinutes == 120)
print("PASS: overnight, currency, invalid inputs, inclusive dates, week boundaries and daylight saving.")

// Walk adjacent periods in both directions across both daylight-saving transitions.
let anchor = date(10)
for days in [7, 14] {
    for offset in -320...365 {
        let day = calendar.date(byAdding: .day, value: offset, to: anchor)!
        let period = PayPeriod.recurring(containing: day, anchor: anchor, days: days, calendar: calendar)!
        let index = Int(floor(Double(offset) / Double(days)))
        let expected = calendar.date(byAdding: .day, value: index * days, to: anchor)!
        precondition(period.lowerBound == expected)
        precondition(period.upperBound == calendar.date(byAdding: .day, value: days, to: expected)!)
        precondition(period.contains(day) && !period.contains(period.upperBound))
        precondition(period.contains(period.upperBound.addingTimeInterval(-1)))
    }
}
print("PASS: recurring weekly and two-week boundaries, before and after anchor, including DST.")

let weekActivity = DailyActivity(entries: [
    (date(5, 23), 60), (date(6, 8), 180), (date(6, 16), 90),
    (start, overnightMinutes), (date(13), 45)
], period: week, calendar: calendar)
precondition(weekActivity.minutes == [date(6): 270, date(10): 450])
precondition(weekActivity.days(page: 0) == (6...12).map { date($0) })
precondition(weekActivity.days(page: 1).isEmpty)
let longPeriod = PayPeriod.custom(from: date(1), through: date(15), calendar: calendar)!
let multi = DailyActivity(entries: [], period: longPeriod, calendar: calendar)
precondition(multi.days(page: 1) == (8...14).map { date($0) })
precondition(multi.days(page: 2) == [date(15)])
precondition(ShiftCalculator.compactTime(450) == "7h 30m")
precondition(ShiftCalculator.compactTime(0) == "0h")
let spring = PayPeriod.currentWeek(containing: dstStart, calendar: calendar)!
let springDays = DailyActivity(entries: [(dstStart, dstMinutes)], period: spring, calendar: calendar)
precondition(springDays.days(page: 0).count == 7)
precondition(springDays.minutes[spring.lowerBound] == 120)
precondition(springDays.days(page: 0).last!.timeIntervalSince(spring.lowerBound) == (6 * 24 - 1) * 3600)
print("PASS: chart totals, overnight attribution, partial weeks, paging and DST.")

precondition(QuickPayCalculator.estimate(hoursText: "7,5", rateText: "20.50") == Decimal(string: "153.75"))
precondition(QuickPayCalculator.estimate(hoursText: "-1", rateText: "20") == nil)
precondition(QuickPayCalculator.estimate(hoursText: "4", rateText: "20.222") == nil)
precondition(QuickPayCalculator.weeklyOvertime(hoursText: "169", rateText: "20") == nil)
let standard = QuickPayCalculator.weeklyOvertime(hoursText: "40", rateText: "20")!
precondition(standard.totalPay == 800 && standard.overtimeHours == 0)
let extra = QuickPayCalculator.weeklyOvertime(hoursText: "42.5", rateText: "20")!
precondition(extra.regularHours == 40 && extra.overtimeHours == Decimal(string: "2.5"))
precondition(extra.regularPay == 800 && extra.overtimePay == 75 && extra.totalPay == 875)
print("PASS: Quick Pay, weekly overtime, fractional hours and invalid amounts.")

precondition(ShiftRateRules.cents(from: "20.50") == 2050)
precondition(ShiftRateRules.cents(from: "25,25") == 2525)
precondition(ShiftRateRules.cents(from: "-1") == nil)
precondition(ShiftRateRules.cents(from: "20.123") == nil)
precondition(ShiftRateRules.text(from: 2050) == "20.50")
let longName = String(repeating: "a", count: 40)
let history = ShiftRateRules.History(presets: ["A", "B", "C"], entries: [
    ("Warehouse", 2100, date(12)), ("Clinic", 2500, date(10)), (" warehouse ", 2000, date(11)),
    ("Night", nil, date(9)), ("warehouse", nil, date(13)), ("  High   Street  ", 2200, date(12)),
    ("High street", 0, date(13)), (longName + "1", 3000, date(12)), (longName + "2", 3100, date(13)),
    ("__shift_name_custom__", 1500, date(10)), ("夜勤", 3250, date(11))
])
precondition(history.suggestedCents(for: " WAREHOUSE ", fallback: 2300) == 2100)
precondition(history.suggestedCents(for: "Clinic", fallback: 2300) == 2500)
precondition(history.suggestedCents(for: "Night", fallback: 2300) == 2300)
precondition(history.suggestedCents(for: "New name", fallback: nil) == nil)
precondition(history.suggestedCents(for: "High  STREET", fallback: 2300) == 0)
precondition(history.suggestedCents(for: nil, fallback: 2300) == 2300)
precondition(history.savedRate(for: longName + "1") == 3000)
precondition(history.savedRate(for: longName + "2") == 3100)
precondition(history.savedRate(for: "__shift_name_custom__") == 1500)
precondition(history.savedRate(for: "夜勤") == 3250)
precondition(history.names.filter { $0.lowercased() == "warehouse" }.count == 1)
precondition(ShiftRateRules.total([(0, nil), (60, 2200)], fallback: nil) == 22)
precondition(ShiftRateRules.total([(480, 2000), (480, 2500)], fallback: 2300) == 360)
precondition(ShiftRateRules.total([(480, 2000), (60, nil)], fallback: 2300) == 183)
precondition(ShiftRateRules.total([(60, nil)], fallback: nil) == nil)
precondition(ShiftRateRules.total([(1, 2000), (1, 2000)], fallback: nil) == Decimal(string: "0.66"))
print("PASS: custom shift rates, defaults, mixed totals and per-shift rounding.")

precondition(ShiftRateRules.cents(from: "٢٣٫٥٠") == 2350)
precondition(ShiftRateRules.cents(from: "२१.७५") == 2175)
precondition(ShiftRateRules.cents(from: "২৫,৫০") == 2550)
precondition(ShiftRateRules.cents(from: "١٬٢٣٤") == nil)
precondition(ShiftRateRules.cents(from: "٢٣٫٢٫٥") == nil)
precondition(ShiftRateRules.cents(from: "½") == nil)
precondition(Int(ShiftCalculator.numericInput("३०")) == 30)
precondition(QuickPayCalculator.weeklyOvertime(hoursText: "٤٢٫٥", rateText: "٢٠")?.totalPay == 875)
print("PASS: localized rate, break and overtime input and invalid separators.")

for identifier in ["en_US", "es_ES", "fr_FR", "pt_BR", "de_DE", "ru_RU", "ar_EG", "hi_IN", "zh_Hans_CN", "ja_JP", "bn_BD", "ne_NP"] {
    let locale = Locale(identifier: identifier)
    for cents in [0, 5, 2125, 1234567, 999999999] {
        let value = ShiftRateRules.inputText(from: cents, locale: locale)
        precondition(ShiftRateRules.cents(from: value) == cents, identifier)
    }
}
print("PASS: hourly rate round trips in all 12 supported locales.")

// Quick durations include the entire elapsed interval, not just paid time.
precondition(QuickDuration.presetHours == [4, 6, 8, 10, 12])
for hours in QuickDuration.presetHours {
    let duration = QuickDuration(hours: hours, minutes: 0)!
    let finish = duration.end(from: start)
    precondition(finish == date(11, hours - 2))
    precondition(QuickDuration(start: start, end: finish) == duration)
    let paid = try ShiftCalculator.paidMinutes(start: start, end: finish, unpaidBreak: 30)
    precondition(paid == hours * 60 - 30)
    precondition(ShiftRateRules.pay(minutes: paid, cents: 2000) == Decimal(hours * 20 - 10))
}
let customDuration = QuickDuration(hours: 7, minutes: 45)!
let customEnd = customDuration.end(from: start)
precondition(customEnd == date(11, 5, 45))
let paidCustom = try ShiftCalculator.paidMinutes(start: start, end: customEnd, unpaidBreak: 30)
precondition(paidCustom == 435)
precondition(ShiftRateRules.pay(minutes: paidCustom, cents: 2000) == 145)
for (hours, minutes) in [(0, 0), (-1, 10), (1, -1), (0, 60), (100, 1), (Int.max, Int.max)] {
    precondition(QuickDuration(hours: hours, minutes: minutes) == nil)
}
precondition(QuickDuration(hours: 0, minutes: 1)?.end(from: start) == date(10, 22, 1))
precondition(QuickDuration(hours: 99, minutes: 59)?.minutes == 5999)
precondition(QuickDuration(start: start, end: start) == nil)
precondition(QuickDuration(start: end, end: start) == nil)
precondition(QuickDuration(start: start, end: start.addingTimeInterval(61)) == nil)
precondition(QuickDuration(start: start, end: date(11, 3, 15))?.minutes == 315)

func localTime(month: Int, day: Int, hour: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: 30))!
}
let fourHours = QuickDuration(hours: 4, minutes: 0)!
for (month, day, expectedHour) in [(3, 8, 5), (11, 1, 3)] {
    let before = localTime(month: month, day: day, hour: 0)
    let after = fourHours.end(from: before)
    precondition(after == localTime(month: month, day: day, hour: expectedHour))
    let minutes = try ShiftCalculator.paidMinutes(start: before, end: after, unpaidBreak: 15)
    precondition(minutes == 225)
}
print("PASS: all five durations, custom minutes, overnight, breaks, earnings, invalid values and both DST transitions.")
