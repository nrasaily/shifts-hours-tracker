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
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    previewCard
                    detailsCard
                    #if DEBUG
                    if shift == nil {
                        Button("Load overnight example", action: loadExample)
                            .font(.footnote.weight(.semibold))
                    }
                    #endif
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(TrackerTheme.background)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(shift == nil ? "Add shift" : "Edit shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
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
        .tint(TrackerTheme.accent)
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Shift preview", systemImage: "clock")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.mint)
            switch preview {
            case .success(let minutes):
                Text("\(minutes / 60)h \(minutes % 60)m")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text("Paid time")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                if let rate = ShiftCalculator.hourlyRate(from: rateText) {
                    Divider().overlay(.white.opacity(0.2))
                    Text(ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate), format: .currency(code: "USD"))
                        .font(.title2.bold().monospacedDigit())
                        .foregroundStyle(.white)
                    Text("Estimated straight-time pay")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
            case .failure(let error):
                Text(error.localizedDescription)
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(TrackerTheme.card, in: RoundedRectangle(cornerRadius: 26))
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Shift details", systemImage: "calendar")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 16) {
                DatePicker("Start", selection: $start, displayedComponents: [.date, .hourAndMinute])
                Divider()
                DatePicker("End", selection: $end, displayedComponents: [.date, .hourAndMinute])
                Divider()
                HStack {
                    Text("Unpaid break")
                    Spacer()
                    TextField("Minutes", text: $breakText)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                        .focused($enteringBreak)
                        .frame(maxWidth: 65)
                        .accessibilityLabel("Unpaid break in minutes")
                    Text("min").foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            .padding(18)
            .background(TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 22))
            Text("For overnight shifts, select the next calendar date for End.")
                .font(.footnote)
                .foregroundStyle(.secondary)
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
