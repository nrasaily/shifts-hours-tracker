import Foundation

enum ShiftInputError: LocalizedError {
    case invalidTime, invalidBreak

    var errorDescription: String? {
        switch self {
        case .invalidTime:
            return "Choose an end at least one minute after the start. For overnight shifts, select the next date."
        case .invalidBreak:
            return "Enter a whole number of unpaid minutes between zero and the length of the shift."
        }
    }
}

enum ShiftCalculator {
    static func paidMinutes(start: Date, end: Date, unpaidBreak: Int) throws -> Int {
        let elapsed = end.timeIntervalSince(start)
        guard elapsed >= 60 else { throw ShiftInputError.invalidTime }
        let duration = Int(elapsed / 60)
        guard (0...duration).contains(unpaidBreak) else { throw ShiftInputError.invalidBreak }
        return duration - unpaidBreak
    }

    static func hourlyRate(from text: String) -> Decimal? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let pattern = #"\A[0-9]{1,7}(\.[0-9]{1,2})?\z"#
        guard normalized.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func estimatedPay(minutes: Int, hourlyRate: Decimal) -> Decimal {
        var value = Decimal(minutes) * hourlyRate / Decimal(60)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        return rounded
    }

    static func hoursLabel(_ minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        return "\(hours) \(hours == 1 ? "hour" : "hours") \(remainder) \(remainder == 1 ? "minute" : "minutes")"
    }
}

enum PayPeriod {
    static func currentWeek(containing date: Date, calendar: Calendar) -> Range<Date>? {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return nil }
        return week.start..<week.end
    }

    static func custom(from first: Date, through last: Date, calendar: Calendar) -> Range<Date>? {
        let firstDay = calendar.startOfDay(for: first)
        let lastDay = calendar.startOfDay(for: last)
        guard firstDay <= lastDay,
              let nextDay = calendar.date(byAdding: .day, value: 1, to: lastDay) else { return nil }
        return firstDay..<nextDay
    }
}
