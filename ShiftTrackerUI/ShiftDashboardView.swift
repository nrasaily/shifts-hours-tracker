import SwiftUI

// Standalone dashboard. Connect ShiftDashboardStore to your existing data layer
// when integrating into the main app.
struct TrackerShift: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var start: Date
    var end: Date
    var breakMinutes: Int = 0
    var hourlyRate: Double

    var hours: Double {
        max(0, end.timeIntervalSince(start) / 3600 - Double(breakMinutes) / 60)
    }
    var earnings: Double { hours * hourlyRate }
}

@MainActor
final class ShiftDashboardStore: ObservableObject {
    @Published private(set) var shifts: [TrackerShift] = []
    private let key = "shiftDashboard.standalone.shifts.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([TrackerShift].self, from: data) {
            shifts = saved
        }
    }

    func save(_ shift: TrackerShift) {
        if let index = shifts.firstIndex(where: { $0.id == shift.id }) {
            shifts[index] = shift
        } else {
            shifts.append(shift)
        }
        persist()
    }

    func remove(_ shift: TrackerShift) {
        shifts.removeAll { $0.id == shift.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(shifts) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct ShiftDashboardView: View {
    @StateObject private var store = ShiftDashboardStore()
    @State private var selectedWeek = Date()
    @State private var editor: EditorItem?
    @State private var pendingDeletion: TrackerShift?
    private let calendar = Calendar.current

    private struct EditorItem: Identifiable {
        let id = UUID()
        var shift: TrackerShift?
    }

    private var week: DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: selectedWeek)
            ?? DateInterval(start: selectedWeek, duration: 604800)
    }
    private var weeklyShifts: [TrackerShift] {
        store.shifts.filter { $0.start >= week.start && $0.start < week.end }
            .sorted { $0.start > $1.start }
    }
    private var hours: Double { weeklyShifts.reduce(0) { $0 + $1.hours } }
    private var earnings: Double { weeklyShifts.reduce(0) { $0 + $1.earnings } }
    private var weekDays: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    summaryCard
                    weekSelector
                    history
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationBarHidden(true)
            .sheet(item: $editor) { item in
                ShiftEditorView(shift: item.shift) { store.save($0) }
            }
            .confirmationDialog("Delete this shift?", isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ), titleVisibility: .visible) {
                Button("Delete shift", role: .destructive) {
                    if let shift = pendingDeletion { store.remove(shift) }
                    pendingDeletion = nil
                }
                Button("Cancel", role: .cancel) { pendingDeletion = nil }
            } message: {
                Text("This removes the shift from your local history.")
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 5) {
                Text("WORK JOURNAL")
                    .font(.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Text("Shift Tracker")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            Button { editor = EditorItem(shift: nil) } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color.indigo, in: Circle())
            }
            .accessibilityLabel("Add shift")
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label("Weekly overview", systemImage: "chart.bar.xaxis")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(week.start.formatted(.dateTime.month(.abbreviated).day()))
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(.white.opacity(0.85))
            VStack(alignment: .leading, spacing: 3) {
                Text(earnings.formatted(.currency(code: "USD")))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.65)
                    .foregroundStyle(.white)
                Text("Estimated gross pay")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
            }
            Rectangle().fill(.white.opacity(0.22)).frame(height: 1)
            HStack(alignment: .center) {
                metric(hours.formatted(.number.precision(.fractionLength(1))), label: "Paid hours")
                Spacer()
                metric("\(weeklyShifts.count)", label: "Shifts")
                Spacer()
                metric(max(0, hours - 40).formatted(.number.precision(.fractionLength(1))), label: "Over 40h")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26)
                .fill(LinearGradient(colors: [Color(red: 0.12, green: 0.16, blue: 0.39),
                                               Color(red: 0.24, green: 0.29, blue: 0.65)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .clipShape(RoundedRectangle(cornerRadius: 26))
    }

    private func metric(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.title2.bold().monospacedDigit()).foregroundStyle(.white)
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.8))
        }
        .accessibilityElement(children: .combine)
    }

    private var weekSelector: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Week view").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { moveWeek(-1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }.accessibilityLabel("Previous week")
                Button { moveWeek(1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }.accessibilityLabel("Next week")
            }
            HStack(spacing: 4) {
                ForEach(weekDays, id: \.self) { day in
                    let total = weeklyShifts.filter { calendar.isDate($0.start, inSameDayAs: day) }
                        .reduce(0) { $0 + $1.hours }
                    let today = calendar.isDateInToday(day)
                    VStack(spacing: 8) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(day.formatted(.dateTime.day()))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(today ? Color.white : Color.primary)
                            .frame(width: 34, height: 34)
                            .background(today ? Color.indigo : Color.clear, in: Circle())
                        Capsule()
                            .fill(total > 0 ? Color.indigo : Color.secondary.opacity(0.18))
                            .frame(width: 18, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                    .accessibilityValue("\(total.formatted()) paid hours")
                }
            }
        }
        .padding(18)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Shift history").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            if weeklyShifts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.largeTitle).foregroundStyle(.indigo)
                    Text("No shifts this week").font(.headline)
                    Text("Add a shift to track your hours and earnings.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Add first shift") { editor = EditorItem(shift: nil) }
                        .buttonStyle(.borderedProminent).tint(.indigo)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
            } else {
                ForEach(weeklyShifts) { shift in
                    Button { editor = EditorItem(shift: shift) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock")
                                .font(.title3)
                                .foregroundStyle(.indigo)
                                .frame(width: 44, height: 44)
                                .background(Color.indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(shift.title).font(.headline).foregroundStyle(.primary)
                                Text(shift.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(shift.earnings.formatted(.currency(code: "USD")))
                                    .font(.subheadline.bold().monospacedDigit()).foregroundStyle(.primary)
                                Text("\(shift.hours.formatted(.number.precision(.fractionLength(1)))) h")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { editor = EditorItem(shift: shift) }
                        Button("Delete", systemImage: "trash", role: .destructive) { pendingDeletion = shift }
                    }
                }
            }
        }
    }

    private func moveWeek(_ offset: Int) {
        selectedWeek = calendar.date(byAdding: .weekOfYear, value: offset, to: selectedWeek) ?? selectedWeek
    }
}

private struct ShiftEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TrackerShift
    let onSave: (TrackerShift) -> Void
    private let editing: Bool

    init(shift: TrackerShift?, onSave: @escaping (TrackerShift) -> Void) {
        editing = shift != nil
        let start = Date()
        _draft = State(initialValue: shift ?? TrackerShift(
            title: "Regular shift", start: start,
            end: start.addingTimeInterval(8 * 3600), hourlyRate: 0))
        self.onSave = onSave
    }

    private var valid: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        draft.end > draft.start && draft.breakMinutes >= 0 &&
        Double(draft.breakMinutes) < draft.end.timeIntervalSince(draft.start) / 60 &&
        draft.hourlyRate.isFinite && draft.hourlyRate >= 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Details") {
                    TextField("Shift name", text: $draft.title)
                    DatePicker("Start", selection: $draft.start)
                    DatePicker("End", selection: $draft.end)
                }
                Section("Pay") {
                    TextField("Hourly rate (USD)", value: $draft.hourlyRate, format: .number)
                        .keyboardType(.decimalPad)
                    Stepper("Unpaid break: \(draft.breakMinutes) min", value: $draft.breakMinutes, in: 0...480, step: 5)
                    LabeledContent("Paid hours", value: draft.hours.formatted(.number.precision(.fractionLength(2))))
                }
                if !valid {
                    Text("Enter a shift name, valid times, and a nonnegative rate. Breaks must be shorter than the shift.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(editing ? "Edit shift" : "New shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(draft); dismiss() }.disabled(!valid)
                }
            }
        }
    }
}

#Preview {
    ShiftDashboardView()
}
