import Foundation

enum ShiftInputError: LocalizedError {
    case invalidTime, invalidBreak

    var errorDescription: String? {
        switch self {
        case .invalidTime:
            return NSLocalizedString("Choose an end at least one minute after the start. For overnight shifts, select the next date.", comment: "Invalid shift duration")
        case .invalidBreak:
            return NSLocalizedString("Enter a whole number of unpaid minutes between zero and the length of the shift.", comment: "Invalid break")
        }
    }
}

/// A quick duration is elapsed time, before any unpaid break. Manual date
/// entry is independent of the range offered by the two wheels.
struct QuickDuration: Equatable {
    static let presetHours = [4, 6, 8, 10, 12]
    static let hoursRange = 0...99
    let minutes: Int

    init?(hours: Int, minutes: Int) {
        guard Self.hoursRange.contains(hours), (0..<60).contains(minutes),
              hours > 0 || minutes > 0 else { return nil }
        self.minutes = hours * 60 + minutes
    }

    init?(start: Date, end: Date) {
        let seconds = end.timeIntervalSince(start)
        guard seconds >= 60, seconds < Double(Self.hoursRange.upperBound + 1) * 3600,
              seconds.truncatingRemainder(dividingBy: 60) == 0 else { return nil }
        let total = Int(seconds / 60)
        self.init(hours: total / 60, minutes: total % 60)
    }

    func end(from start: Date) -> Date {
        // A local clock may skip or repeat an hour at a DST transition.
        start.addingTimeInterval(TimeInterval(minutes) * 60)
    }
}

enum ShiftCalculator {
    // Accept decimal digits from local keyboards without accepting grouping,
    // scientific notation or currency symbols in an amount.
    static func numericInput(_ text: String) -> String {
        var result = ""
        for scalar in text.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars {
            if scalar == "," || scalar == "٫" {
                result.append(".")
            } else if scalar.properties.numericType == .decimal, let digit = scalar.properties.numericValue {
                result += String(Int(digit))
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    static func paidMinutes(start: Date, end: Date, unpaidBreak: Int) throws -> Int {
        let elapsed = end.timeIntervalSince(start)
        guard elapsed >= 60 else { throw ShiftInputError.invalidTime }
        let duration = Int(elapsed / 60)
        guard (0...duration).contains(unpaidBreak) else { throw ShiftInputError.invalidBreak }
        return duration - unpaidBreak
    }

    static func hourlyRate(from text: String) -> Decimal? {
        let normalized = ShiftCalculator.numericInput(text)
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
    static func recurring(containing date: Date, anchor: Date, days: Int, calendar: Calendar) -> Range<Date>? {
        let first = calendar.startOfDay(for: anchor)
        let day = calendar.startOfDay(for: date)
        guard [7, 14].contains(days),
              let distance = calendar.dateComponents([.day], from: first, to: day).day else { return nil }
        // Normalize the remainder so dates before the anchor round down to a period start.
        let elapsed = ((distance % days) + days) % days
        guard let start = calendar.date(byAdding: .day, value: -elapsed, to: day),
              let next = calendar.date(byAdding: .day, value: days, to: start) else { return nil }
        return calendar.startOfDay(for: start)..<calendar.startOfDay(for: next)
    }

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

// SHIFT_QUICK_PAY_V1
enum QuickPayCalculator {
    static func paidHours(from text: String) -> Decimal? {
        let clean = ShiftCalculator.numericInput(text)
        let pattern = #"\A[0-9]{1,5}(\.[0-9]{1,4})?\z"#
        guard clean.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return Decimal(string: clean, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func estimate(hoursText: String, rateText: String) -> Decimal? {
        guard let hours = paidHours(from: hoursText),
              let rate = ShiftCalculator.hourlyRate(from: rateText) else { return nil }
        var gross = hours * rate
        var cents = Decimal()
        NSDecimalRound(&cents, &gross, 2, .plain)
        return cents
    }
}

// SHIFT_WEEKLY_OVERTIME_V1
struct WeeklyOvertimeEstimate {
    let regularHours: Decimal
    let overtimeHours: Decimal
    let regularPay: Decimal
    let overtimePay: Decimal

    var totalPay: Decimal { regularPay + overtimePay }
}

extension QuickPayCalculator {
    static func weeklyOvertime(hoursText: String, rateText: String) -> WeeklyOvertimeEstimate? {
        guard let hours = paidHours(from: hoursText), hours <= 168,
              let rate = ShiftCalculator.hourlyRate(from: rateText) else { return nil }
        let regular = min(hours, Decimal(40))
        let overtime = hours - regular
        return WeeklyOvertimeEstimate(
            regularHours: regular,
            overtimeHours: overtime,
            regularPay: roundedCents(regular * rate),
            overtimePay: roundedCents(overtime * rate * Decimal(15) / Decimal(10))
        )
    }

    private static func roundedCents(_ amount: Decimal) -> Decimal {
        var raw = amount
        var cents = Decimal()
        NSDecimalRound(&cents, &raw, 2, .plain)
        return cents
    }
}

extension ShiftCalculator {
    static func compactTime(_ minutes: Int) -> String {
        minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// Group by local start day, using the same inclusion rule as totals and export.
struct DailyActivity {
    let minutes: [Date: Int]
    let period: Range<Date>
    let calendar: Calendar

    init(entries: [(start: Date, paid: Int)], period: Range<Date>, calendar: Calendar) {
        self.calendar = calendar
        self.period = period
        var totals: [Date: Int] = [:]
        for entry in entries where period.contains(entry.start) {
            totals[calendar.startOfDay(for: entry.start), default: 0] += entry.paid
        }
        minutes = totals
    }

    // Generate only the visible week, even for a multi-year custom range.
    func days(page: Int) -> [Date] {
        (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: page * 7 + offset, to: period.lowerBound),
                  period.contains(day) else { return nil }
            return calendar.startOfDay(for: day)
        }
    }
}

// Rates are stored in cents on each shift. Legacy shifts use the dashboard default.
enum ShiftRateRules {
    static func cents(from text: String) -> Int? {
        guard let rate = ShiftCalculator.hourlyRate(from: text) else { return nil }
        return NSDecimalNumber(decimal: rate * 100).intValue
    }

    static func inputText(from cents: Int, locale: Locale = .current) -> String {
        (Decimal(cents) / 100).formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(2)))
    }

    // CSV always uses ASCII digits and a period, independent of UI language.
    static func text(from cents: Int) -> String {
        let whole = cents / 100
        let fraction = cents % 100
        return String(format: "%d.%02d", whole, fraction)
    }

    static func cleanName(_ name: String?) -> String? {
        guard let name else { return nil }
        let clean = name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return clean.isEmpty ? nil : clean
    }

    static func normalizedName(_ name: String?) -> String? {
        cleanName(name)?.lowercased()
    }

    // Index once per editor, not once per keystroke. Legacy rows without a saved
    // rate cannot replace a known rate. Older saved rates use the shift start.
    struct History {
        private var latest: [String: (cents: Int, date: Date)] = [:]
        private(set) var names: [String] = []

        init(presets: [String] = [], entries: [(name: String?, cents: Int?, date: Date)]) {
            var seen = Set<String>()
            for name in presets {
                if let key = normalizedName(name), seen.insert(key).inserted { names.append(name) }
            }
            for entry in entries {
                guard let name = cleanName(entry.name) else { continue }
                let key = name.lowercased()
                if seen.insert(key).inserted { names.append(name) }
                guard let cents = entry.cents else { continue }
                if let current = latest[key], current.date >= entry.date { continue }
                latest[key] = (cents, entry.date)
            }
        }

        func savedRate(for name: String?) -> Int? {
            normalizedName(name).flatMap { latest[$0]?.cents }
        }

        func suggestedCents(for name: String?, fallback: Int?) -> Int? {
            savedRate(for: name) ?? fallback
        }
    }

    static func effectiveCents(stored: Int?, fallback: Int?) -> Int? {
        stored ?? fallback
    }

    static func pay(minutes: Int, cents: Int) -> Decimal {
        ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: Decimal(cents) / 100)
    }

    // Return nil when paid time lacks a rate. Sum rounded shift amounts to match the CSV.
    static func total(_ entries: [(minutes: Int, cents: Int?)], fallback: Int?) -> Decimal? {
        var total: Decimal = 0
        for entry in entries where entry.minutes > 0 {
            guard let cents = effectiveCents(stored: entry.cents, fallback: fallback) else { return nil }
            total += pay(minutes: entry.minutes, cents: cents)
        }
        return entries.isEmpty && fallback == nil ? nil : total
    }
}
