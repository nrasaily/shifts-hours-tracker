import Foundation
import SwiftData

@Model
final class Shift {
    var start: Date
    var end: Date
    var unpaidBreak: Int
    // SHIFT_NAMES_V1
    var shiftName: String? = nil

    init(start: Date, end: Date, unpaidBreak: Int) {
        self.start = start
        self.end = end
        self.unpaidBreak = unpaidBreak
    }

    var paidMinutes: Int {
        (try? ShiftCalculator.paidMinutes(start: start, end: end, unpaidBreak: unpaidBreak)) ?? 0
    }
}
