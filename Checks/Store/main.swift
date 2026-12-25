import Foundation
import SwiftData

// The original local schema, before shifts gained a rate.
enum Legacy {
    @Model final class Shift {
        var start: Date
        var end: Date
        var unpaidBreak: Int
        var shiftName: String?

        init(start: Date) {
            self.start = start
            end = start.addingTimeInterval(9 * 3600)
            unpaidBreak = 60
            shiftName = "Legacy"
        }
    }
}

// The first version with per-shift rates, before the rate update timestamp.
enum Rated {
    @Model final class Shift {
        var start: Date = Date.now
        var end: Date = Date.now
        var unpaidBreak: Int = 0
        var shiftName: String? = nil
        var hourlyRateCents: Int? = nil

        init(start: Date) {
            self.start = start
            end = start.addingTimeInterval(30 * 60)
            shiftName = "Evening"
            hourlyRateCents = 2375
        }
    }
}

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: folder) }
let file = folder.appendingPathComponent("sample.store")
let start = Date(timeIntervalSince1970: 1_730_000_000)

func container<T: PersistentModel>(_ model: T.Type, at file: URL = file) throws -> ModelContainer {
    let config = ModelConfiguration(url: file, cloudKitDatabase: .none)
    return try ModelContainer(for: model, configurations: config)
}

try autoreleasepool {
    let store = try container(Legacy.Shift.self)
    let context = ModelContext(store)
    context.insert(Legacy.Shift(start: start))
    try context.save()
}

try autoreleasepool {
    let store = try container(Shift.self)
    let context = ModelContext(store)
    let rows = try context.fetch(FetchDescriptor<Shift>())
    precondition(rows.count == 1)
    let old = rows[0]
    precondition(old.start == start && old.shiftName == "Legacy" && old.paidMinutes == 480)
    precondition(old.hourlyRateCents == nil && old.rateUpdatedAt == nil)
    for (i, cents) in [2000, 2500, 2100].enumerated() {
        let shift = Shift(start: start, end: start.addingTimeInterval(8 * 3600), unpaidBreak: 0)
        shift.shiftName = i == 1 ? "Clinic, \"North\"" : "Warehouse"
        shift.hourlyRateCents = cents
        shift.rateUpdatedAt = start.addingTimeInterval(Double(i))
        context.insert(shift)
    }
    try context.save()
}

try autoreleasepool {
    let store = try container(Shift.self)
    let context = ModelContext(store)
    let rows = try context.fetch(FetchDescriptor<Shift>())
    precondition(rows.count == 4)
    let named = rows.filter { $0.shiftName == "Warehouse" }
    precondition(named.compactMap(\.hourlyRateCents).sorted() == [2000, 2100])
    let history = ShiftRateRules.History(entries: rows.map { ($0.shiftName, $0.hourlyRateCents, $0.rateUpdatedAt ?? $0.start) })
    precondition(history.savedRate(for: "WAREHOUSE") == 2100)
    let entries = rows.map { ($0.paidMinutes, $0.hourlyRateCents) }
    precondition(ShiftRateRules.total(entries, fallback: 2300) == 712)
    precondition(ShiftRateRules.total(entries, fallback: nil) == nil)
    func report(_ fallback: Int?) -> String {
        String(decoding: PeriodCSV(shifts: rows, timeZone: .gmt, defaultCents: fallback).data, as: UTF8.self)
    }
    let csv = report(2300)
    precondition(csv.contains("\"Clinic, \"\"North\"\"\""))
    precondition(csv.contains(",480,25.00,200.00\r\n"))
    precondition(csv.contains(",480,20.00,160.00\r\n"))
    precondition(csv.contains(",480,21.00,168.00\r\n"))
    precondition(csv.hasSuffix("Period total,,,,,1920,,712.00\r\n"))
    precondition(report(nil).hasSuffix("Period total,,,,,1920,,\r\n"))
    let edited = named.first { $0.hourlyRateCents == 2100 }!
    edited.hourlyRateCents = 2250
    try context.save()
    precondition(report(2300).hasSuffix("Period total,,,,,1920,,724.00\r\n"))
    precondition(report(2300).contains(",480,20.00,160.00\r\n"))
}
let ratedFile = folder.appendingPathComponent("rated.store")
try autoreleasepool {
    let store = try container(Rated.Shift.self, at: ratedFile)
    let context = ModelContext(store)
    context.insert(Rated.Shift(start: start))
    try context.save()
}
try autoreleasepool {
    let store = try container(Shift.self, at: ratedFile)
    let rows = try ModelContext(store).fetch(FetchDescriptor<Shift>())
    precondition(rows.count == 1 && rows[0].shiftName == "Evening")
    precondition(rows[0].hourlyRateCents == 2375 && rows[0].rateUpdatedAt == nil)
    let csv = PeriodCSV(shifts: rows, timeZone: .gmt, defaultCents: 2300)
    precondition(String(decoding: csv.data, as: UTF8.self).hasSuffix(",30,23.75,11.88\r\nPeriod total,,,,,30,,11.88\r\n"))
}
print("PASS: legacy store migration, saved rates after reopening, independent edits and CSV totals.")

// Applying a new duration must not touch earlier shifts or their saved rates.
try autoreleasepool {
    let store = try container(Shift.self, at: ratedFile)
    let context = ModelContext(store)
    let duration = QuickDuration(hours: 7, minutes: 45)!
    let later = start.addingTimeInterval(86400)
    let newShift = Shift(start: later, end: duration.end(from: later), unpaidBreak: 30)
    newShift.shiftName = "Evening"
    newShift.hourlyRateCents = 2000
    context.insert(newShift)
    try context.save()
}
try autoreleasepool {
    let store = try container(Shift.self, at: ratedFile)
    let rows = try ModelContext(store).fetch(FetchDescriptor<Shift>(sortBy: [SortDescriptor(\.start)]))
    precondition(rows.count == 2)
    precondition(rows[0].start == start && rows[0].end == start.addingTimeInterval(1800))
    precondition(rows[0].hourlyRateCents == 2375 && rows[0].paidMinutes == 30 && rows[0].unpaidBreak == 0)
    precondition(rows[1].hourlyRateCents == 2000 && rows[1].paidMinutes == 435 && rows[1].unpaidBreak == 30)
    let csv = PeriodCSV(shifts: rows, timeZone: .gmt, defaultCents: 2500)
    precondition(String(decoding: csv.data, as: UTF8.self).hasSuffix(",435,20.00,145.00\r\nPeriod total,,,,,465,,156.88\r\n"))
}
print("PASS: custom duration, historical shift preservation and mixed-rate CSV after reopening.")
