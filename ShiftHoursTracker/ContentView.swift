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

    private var visibleShifts: [Shift] {
        guard let selectedPeriod else { return [] }
        return shifts.filter { selectedPeriod.contains($0.start) }
    }

    private var minutes: Int { visibleShifts.reduce(0) { $0 + $1.paidMinutes } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    heading
                    summary
                    periodControls
                    shiftHistory
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editor) { route in
                ShiftEditor(shift: route.shift, rateText: rateText)
                    .tint(.teal)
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

    private var heading: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("WORK JOURNAL")
                    .font(.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Text("Shift & Hours")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 4)
            Button {
                editingRate = false
                editor = EditorRoute(shift: nil)
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color(red: 0.02, green: 0.43, blue: 0.43), in: Circle())
            }
            .accessibilityLabel("Add shift")
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Pay overview", systemImage: "chart.bar.xaxis")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(mode.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.15), in: Capsule())
            }
            .foregroundStyle(.white.opacity(0.9))

            VStack(alignment: .leading, spacing: 4) {
                if selectedPeriod != nil, let rate = ShiftCalculator.hourlyRate(from: rateText) {
                    Text(ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate), format: .currency(code: "USD"))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                    Text("Estimated straight-time pay")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    Text("—")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("Enter your hourly rate below")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .foregroundStyle(.white)

            Rectangle().fill(.white.opacity(0.22)).frame(height: 1)
            HStack(alignment: .top, spacing: 18) {
                summaryMetric(ShiftCalculator.hoursLabel(minutes), label: "Paid time")
                Spacer(minLength: 0)
                summaryMetric(String(visibleShifts.count), label: "Shifts")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26)
                .fill(LinearGradient(
                    colors: [Color(red: 0.06, green: 0.20, blue: 0.27),
                             Color(red: 0.02, green: 0.39, blue: 0.39)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
        }
    }

    private func summaryMetric(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
        }
        .accessibilityElement(children: .combine)
    }

    private var periodControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Pay settings")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                Picker("Pay period", selection: $mode) {
                    ForEach(PeriodMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if mode == .custom {
                    DatePicker("From", selection: $firstDay, displayedComponents: .date)
                    DatePicker("Through", selection: $lastDay, displayedComponents: .date)
                } else if let period = selectedPeriod,
                          let last = calendar.date(byAdding: .day, value: -1, to: period.upperBound) {
                    Label {
                        Text("\(period.lowerBound.formatted(.dateTime.month(.abbreviated).day())) – \(last.formatted(.dateTime.month(.abbreviated).day()))")
                    } icon: {
                        Image(systemName: "calendar")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                if selectedPeriod == nil {
                    Text("Through must be on or after From.")
                        .font(.footnote).foregroundStyle(.red)
                }
                Divider()
                HStack {
                    Text("Hourly rate")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("$").foregroundStyle(.secondary)
                    TextField("0.00", text: $rateText)
                        .keyboardType(.decimalPad)
                        .focused($editingRate)
                        .multilineTextAlignment(.trailing)
                        .font(.body.monospacedDigit())
                        .frame(maxWidth: 90)
                        .accessibilityLabel("Hourly rate in U.S. dollars")
                    if editingRate {
                        Button("Done") { editingRate = false }
                            .font(.subheadline.weight(.semibold))
                    }
                }
                if !rateText.isEmpty && ShiftCalculator.hourlyRate(from: rateText) == nil {
                    Text("Enter a valid rate with up to two decimal places.")
                        .font(.footnote).foregroundStyle(.red)
                }
            }
            .tint(.teal)
            .padding(18)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
        }
    }

    private var shiftHistory: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Shift history")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(visibleShifts.count) shifts")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            if visibleShifts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.title)
                        .foregroundStyle(.teal)
                        .frame(width: 60, height: 60)
                        .background(Color.teal.opacity(0.12), in: Circle())
                    Text("No shifts in this period")
                        .font(.headline)
                    Text("Add a shift to start tracking your paid hours.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Add shift") {
                        editingRate = false
                        editor = EditorRoute(shift: nil)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
            } else {
                ForEach(visibleShifts) { shift in
                    Button {
                        editingRate = false
                        editor = EditorRoute(shift: shift)
                    } label: {
                        HStack(spacing: 14) {
                            VStack(spacing: 2) {
                                Text(shift.start.formatted(.dateTime.month(.abbreviated)))
                                    .font(.caption.weight(.semibold))
                                Text(shift.start.formatted(.dateTime.day()))
                                    .font(.title2.bold())
                            }
                            .foregroundStyle(.teal)
                            .frame(width: 52, height: 58)
                            .background(Color.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(ShiftCalculator.hoursLabel(shift.paidMinutes))
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("\(shift.start.formatted(.dateTime.hour().minute())) – \(shift.end.formatted(.dateTime.hour().minute()))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if !calendar.isDate(shift.start, inSameDayAs: shift.end) {
                                    Text("Ends \(shift.end.formatted(.dateTime.month(.abbreviated).day()))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text("\(shift.unpaidBreak) min unpaid break")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { editor = EditorRoute(shift: shift) }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            pendingDeletion = shift
                            confirmingDeletion = true
                        }
                    }
                }
            }
            Text("Shifts count on their start date. Pay excludes overtime premiums, taxes and deductions.")
                .font(.footnote)
                .foregroundStyle(.secondary)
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
