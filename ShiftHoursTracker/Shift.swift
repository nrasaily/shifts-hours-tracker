import Foundation
import SwiftData

@Model
final class Shift {
    var start: Date = .now
    var end: Date = .now
    var unpaidBreak: Int = 0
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
