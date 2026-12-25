import SwiftUI
import UniformTypeIdentifiers

struct PeriodCSV: FileDocument {
    static let readableContentTypes: [UTType] = [.commaSeparatedText]
    let data: Data

    init(shifts: [Shift], timeZone: TimeZone, rate: Decimal?) {
        let timestamp = ISO8601DateFormatter()
        timestamp.timeZone = timeZone
        var rows = [["Record", "Shift start", "Shift end", "Unpaid break minutes", "Paid minutes",
                     "Current hourly rate (USD)", "Straight-time gross estimate (USD)"]]
        var total = 0
        for shift in shifts {
            let minutes = shift.paidMinutes
            total += minutes
            rows.append(["Shift", timestamp.string(from: shift.start), timestamp.string(from: shift.end),
                         String(shift.unpaidBreak), String(minutes), "", ""])
        }
        let gross = rate.map { ShiftCalculator.estimatedPay(minutes: total, hourlyRate: $0) }
        rows.append(["Period total", "", "", "", String(total),
                     rate.map { NSDecimalNumber(decimal: $0).stringValue } ?? "",
                     gross.map { NSDecimalNumber(decimal: $0).stringValue } ?? ""])
        let csv = rows.map { $0.joined(separator: ",") }.joined(separator: "\r\n")
        data = Data(("\u{FEFF}" + csv + "\r\n").utf8)
    }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = bytes
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
