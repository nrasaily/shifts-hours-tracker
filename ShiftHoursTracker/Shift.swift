import Foundation
import SwiftData

@Model
final class Shift {
    var start: Date = Date.now
    var end: Date = Date.now
    var unpaidBreak: Int = 0
    // SHIFT_NAMES_V1
    var shiftName: String? = nil
    // Optional for existing records and CloudKit compatibility. Store cents to avoid floating-point rates.
    var hourlyRateCents: Int? = nil
    // A backdated entry can contain the newest rate for a name.
    var rateUpdatedAt: Date? = nil

    init(start: Date, end: Date, unpaidBreak: Int) {
        self.start = start
        self.end = end
        self.unpaidBreak = unpaidBreak
    }

    var paidMinutes: Int {
        (try? ShiftCalculator.paidMinutes(start: start, end: end, unpaidBreak: unpaidBreak)) ?? 0
    }
}
