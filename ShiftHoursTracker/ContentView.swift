import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.calendar) private var calendar
    @Query(sort: \Shift.start, order: .reverse) private var shifts: [Shift]
    @AppStorage("hourlyRateUSD") private var rateText = ""
    @State private var mode: PeriodMode = .week
    @State private var firstDay = Date.now
    @State private var lastDay = Date.now
    @State private var editor: EditorRoute?
    @State private var pendingDeletion: Shift?
    @State private var confirmingDeletion = false
    @State private var showDeleteError = false
    @FocusState private var editingRate: Bool

    private enum PeriodMode: String, CaseIterable, Identifiable {
        case week = "This week"
        case custom = "Custom dates"
        var id: Self { self }
    }

    private struct EditorRoute: Identifiable {
        let id = UUID()
        var shift: Shift?
    }

    private var selectedPeriod: Range<Date>? {
        switch mode {
        case .week: PayPeriod.currentWeek(containing: .now, calendar: calendar)
        case .custom: PayPeriod.custom(from: firstDay, through: lastDay, calendar: calendar)
        }
    }

    private var shiftsInPeriod: [Shift] {
        guard let selectedPeriod else { return [] }
        return shifts.filter { selectedPeriod.contains($0.start) }
    }

    var body: some View {
        NavigationStack {
            List {
                periodSection
                totalsSection
                shiftsSection
            }
            .navigationTitle("Shift & Hours")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editingRate = false
                        editor = EditorRoute(shift: nil)
                    } label: {
                        Label("Add Shift", systemImage: "plus")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editingRate = false }
                }
            }
            .sheet(item: $editor) { route in
                ShiftEditor(shift: route.shift, rateText: rateText)
            }
            .confirmationDialog("Delete this shift?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
                Button("Delete Shift", role: .destructive, action: deleteShift)
                Button("Cancel", role: .cancel) { pendingDeletion = nil }
            }
            .alert("Couldn’t delete the shift", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The shift was kept. Please try again.")
            }
        }
    }

    private var periodSection: some View {
        Section {
            Picker("Pay period", selection: $mode) {
                ForEach(PeriodMode.allCases) { choice in Text(choice.rawValue).tag(choice) }
            }
            .pickerStyle(.segmented)

            if mode == .custom {
                DatePicker("From", selection: $firstDay, displayedComponents: .date)
                DatePicker("Through", selection: $lastDay, displayedComponents: .date)
            } else if let period = selectedPeriod,
                      let last = calendar.date(byAdding: .day, value: -1, to: period.upperBound) {
                LabeledContent("Dates") {
                    Text("\(period.lowerBound.formatted(.dateTime.month(.abbreviated).day())) to \(last.formatted(.dateTime.month(.abbreviated).day()))")
                }
            }
        } header: {
            Text("Pay period")
        } footer: {
            Text("Shifts count on the date they started, including shifts that end after midnight.")
        }
    }

    private var totalsSection: some View {
        Section {
            TextField("Hourly rate (USD)", text: $rateText)
                .keyboardType(.decimalPad)
                .focused($editingRate)
                .accessibilityLabel("Hourly rate in U.S. dollars")

            if selectedPeriod != nil {
                let minutes = shiftsInPeriod.reduce(0) { $0 + $1.paidMinutes }
                LabeledContent("Paid time", value: ShiftCalculator.hoursLabel(minutes))
                if let rate = ShiftCalculator.hourlyRate(from: rateText) {
                    LabeledContent {
                        Text(ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate), format: .currency(code: "USD"))
                            .monospacedDigit()
                    } label: {
                        Text("Straight-time pay before taxes")
                    }
                } else {
                    Text("Enter an hourly rate such as 20.50 to see estimated pay.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Choose a Through date on or after the From date.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Totals")
        } footer: {
            Text("One hourly rate applies to the selected hours. This estimate does not include overtime, taxes, or deductions.")
        }
    }

    private var shiftsSection: some View {
        Section("Shifts in this period") {
            if !shiftsInPeriod.isEmpty {
                ForEach(shiftsInPeriod) { shift in
                    Button {
                        editingRate = false
                        editor = EditorRoute(shift: shift)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(shift.start, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                                .font(.headline)
                            Text("\(shift.start.formatted(.dateTime.hour().minute())) to \(shift.end.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                            Text("\(ShiftCalculator.hoursLabel(shift.paidMinutes)) paid · \(shift.unpaidBreak) min unpaid")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(.primary)
                        .padding(.vertical, 3)
                    }
                    .swipeActions(allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDeletion = shift
                            confirmingDeletion = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            } else if selectedPeriod != nil {
                Text("No shifts in these dates. Tap + to add one.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func deleteShift() {
        guard let shift = pendingDeletion else { return }
        pendingDeletion = nil
        context.delete(shift)
        do {
            try context.save()
        } catch {
            context.rollback()
            showDeleteError = true
        }
    }
}
