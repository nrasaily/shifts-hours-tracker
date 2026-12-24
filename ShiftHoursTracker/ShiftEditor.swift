import SwiftData
import SwiftUI

struct ShiftEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @FocusState private var enteringBreak: Bool
    @State private var start: Date
    @State private var end: Date
    @State private var breakText: String
    @State private var showSaveError = false

    private let shift: Shift?
    private let rateText: String

    init(shift: Shift?, rateText: String) {
        self.shift = shift
        self.rateText = rateText
        let now = Date.now
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        _start = State(initialValue: shift?.start ?? minute)
        _end = State(initialValue: shift?.end ?? minute.addingTimeInterval(8 * 3600))
        _breakText = State(initialValue: shift.map { String($0.unpaidBreak) } ?? "0")
    }

    private var unpaidBreak: Int? {
        Int(breakText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var preview: Result<Int, Error> {
        Result {
            guard let unpaidBreak else { throw ShiftInputError.invalidBreak }
            return try ShiftCalculator.paidMinutes(start: start, end: end, unpaidBreak: unpaidBreak)
        }
    }

    private var canSave: Bool {
        if case .success = preview { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Start", selection: $start, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("End", selection: $end, displayedComponents: [.date, .hourAndMinute])
                    LabeledContent("Unpaid break (minutes)") {
                        TextField("Minutes", text: $breakText)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                            .focused($enteringBreak)
                            .accessibilityLabel("Unpaid break in minutes")
                    }
                } header: {
                    Text("Shift details")
                } footer: {
                    Text("For an overnight shift, select the next calendar date for End.")
                }

                Section("Preview") {
                    switch preview {
                    case .success(let minutes):
                        LabeledContent("Paid time", value: ShiftCalculator.hoursLabel(minutes))
                        if let rate = ShiftCalculator.hourlyRate(from: rateText) {
                            LabeledContent {
                                Text(ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate), format: .currency(code: "USD"))
                            } label: {
                                Text("Straight-time pay before taxes")
                            }
                        }
                    case .failure(let error):
                        Text(error.localizedDescription)
                            .foregroundStyle(.red)
                    }
                }

                #if DEBUG
                if shift == nil {
                    Section("Try an example") {
                        Button("Load overnight example", action: loadExample)
                    }
                }
                #endif
            }
            .navigationTitle(shift == nil ? "Add Shift" : "Edit Shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { enteringBreak = false }
                }
            }
            .alert("Couldn’t save the shift", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your entries are still here. Please try saving again.")
            }
        }
    }

    private func save() {
        guard canSave, let unpaidBreak else { return }
        if let shift {
            shift.start = start
            shift.end = end
            shift.unpaidBreak = unpaidBreak
        } else {
            context.insert(Shift(start: start, end: end, unpaidBreak: unpaidBreak))
        }

        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            showSaveError = true
        }
    }

    #if DEBUG
    private func loadExample() {
        let local = Calendar(identifier: .gregorian)
        guard let first = local.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 22)),
              let last = local.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 6)) else { return }
        enteringBreak = false
        start = first
        end = last
        breakText = "30"
    }
    #endif
}
