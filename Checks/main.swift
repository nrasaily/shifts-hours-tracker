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
