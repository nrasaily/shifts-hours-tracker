import SwiftUI
import UniformTypeIdentifiers

struct PeriodCSV: FileDocument {
    static let readableContentTypes: [UTType] = [.commaSeparatedText]
    let data: Data

    init(shifts: [Shift], timeZone: TimeZone, defaultCents: Int?) {
        let timestamp = ISO8601DateFormatter()
        timestamp.timeZone = timeZone
        var rows = [["Record", "Shift name", "Shift start", "Shift end", "Unpaid break minutes",
                     "Paid minutes", "Hourly rate (USD)", "Straight-time gross estimate (USD)"]]
        var total = 0
        for shift in shifts {
            let minutes = shift.paidMinutes
            total += minutes
            let cents = ShiftRateRules.effectiveCents(stored: shift.hourlyRateCents, fallback: defaultCents)
            rows.append(["Shift", Self.spreadsheetText(shift.shiftName ?? ""), timestamp.string(from: shift.start),
                         timestamp.string(from: shift.end), String(shift.unpaidBreak), String(minutes),
                         cents.map(ShiftRateRules.text(from:)) ?? "",
                         cents.map { Self.money(ShiftRateRules.pay(minutes: minutes, cents: $0)) } ?? ""])
        }
        let gross = ShiftRateRules.total(shifts.map { (minutes: $0.paidMinutes, cents: $0.hourlyRateCents) },
                                         fallback: defaultCents)
        rows.append(["Period total", "", "", "", "", String(total), "", gross.map(Self.money) ?? ""])
        let csv = rows.map { $0.map(Self.escape).joined(separator: ",") }.joined(separator: "\r\n")
        data = Data(("\u{FEFF}" + csv + "\r\n").utf8)
    }

    private static func money(_ amount: Decimal) -> String {
        amount.formatted(.number.locale(Locale(identifier: "en_US_POSIX"))
            .grouping(.never).precision(.fractionLength(2)))
    }

    // Prevent names from being interpreted as spreadsheet formulas.
    private static func spreadsheetText(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = trimmed.first, "=+-@".contains(first) { return "'" + text }
        return text
    }

    private static func escape(_ text: String) -> String {
        guard text.contains(",") || text.contains("\"") || text.contains("\n") || text.contains("\r") else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = bytes
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
