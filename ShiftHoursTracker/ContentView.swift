import SwiftData
import SwiftUI

// Shared visual styles for the dashboard and shift editor.
enum TrackerTheme {
    static let accent = Color(red: 0.02, green: 0.43, blue: 0.41)
    static let mint = Color(red: 0.55, green: 0.94, blue: 0.82)
    static let navy = Color(red: 0.06, green: 0.15, blue: 0.23)
    static let background = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let card = LinearGradient(
        colors: [navy, Color(red: 0.05, green: 0.29, blue: 0.32)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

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

    private var periodLabel: String {
        guard let period = selectedPeriod,
              let last = calendar.date(byAdding: .day, value: -1, to: period.upperBound)
        else { return "Choose a date range" }
        return "\(period.lowerBound.formatted(.dateTime.month(.abbreviated).day())) – \(last.formatted(.dateTime.month(.abbreviated).day().year()))"
    }

    private func addShift() {
        editingRate = false
        editor = EditorRoute(shift: nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    heading
                    payCard
                    periodControls
                    shiftHistory
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 36)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(TrackerTheme.background)
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editor) { route in
                ShiftEditor(shift: route.shift, rateText: rateText)
                    .tint(TrackerTheme.accent)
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
        .tint(TrackerTheme.accent)
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("WORK JOURNAL")
                    .font(.caption2.weight(.bold))
                    .tracking(2)
                    .foregroundStyle(TrackerTheme.accent)
                Text("Shift & Hours")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            Button(action: addShift) {
                Label("Add shift", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .foregroundStyle(.white)
                    .background(TrackerTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var payCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label("Pay overview", systemImage: "chart.bar.xaxis")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(mode.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.13), in: Capsule())
            }
            .foregroundStyle(TrackerTheme.mint)

            VStack(alignment: .leading, spacing: 4) {
                if selectedPeriod != nil, let rate = ShiftCalculator.hourlyRate(from: rateText) {
                    Text(ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate), format: .currency(code: "USD"))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.65)
                        .foregroundStyle(.white)
                    Text("Estimated straight-time pay")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    Text("Set your rate")
                        .font(.title.bold())
                        .foregroundStyle(.white)
                    Text("Enter an hourly rate in Pay settings to estimate earnings.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
            HStack(alignment: .top, spacing: 16) {
                payMetric("Paid time", value: compactHours(minutes), icon: "clock")
                Spacer(minLength: 4)
                payMetric("Shifts", value: String(visibleShifts.count), icon: "calendar")
                Spacer(minLength: 0)
            }
            if mode == .week, let period = selectedPeriod {
                weeklyActivity(start: period.lowerBound)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 28).fill(TrackerTheme.card)
                .overlay(alignment: .topTrailing) {
                    // Subtle rings give the card depth without competing with the figures.
                    ZStack {
                        Circle().stroke(.white.opacity(0.06), lineWidth: 1)
                        Circle().stroke(.white.opacity(0.06), lineWidth: 1).padding(22)
                        Circle().stroke(.white.opacity(0.06), lineWidth: 1).padding(44)
                    }
                    .frame(width: 180, height: 180)
                    .offset(x: 70, y: -65)
                    .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28))
        }
    }

    private func weeklyActivity(start: Date) -> some View {
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let totals = days.map { day in
            visibleShifts.filter { calendar.isDate($0.start, inSameDayAs: day) }
                .reduce(0) { $0 + $1.paidMinutes }
        }
        let maximum = max(totals.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Daily activity")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(.white.opacity(0.12))
                            Capsule()
                                .fill(TrackerTheme.mint)
                                .frame(height: totals[index] == 0 ? 0 : max(4, 30 * CGFloat(totals[index]) / CGFloat(maximum)))
                        }
                        .frame(height: 30)
                        Text(day.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                    .accessibilityValue(ShiftCalculator.hoursLabel(totals[index]))
                }
            }
        }
    }

    private func compactHours(_ value: Int) -> String {
        "\(value / 60)h \(value % 60)m"
    }

    private func payMetric(_ title: String, value: String, icon: String) -> some View {
        HStack(alignment: .center, spacing: 9) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.mint)
            VStack(alignment: .leading, spacing: 2) {
                Text(value).font(.headline.monospacedDigit()).foregroundStyle(.white)
                Text(title).font(.caption).foregroundStyle(.white.opacity(0.8))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var periodControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Pay settings", icon: "slider.horizontal.3")
            VStack(alignment: .leading, spacing: 15) {
                Picker("Pay period", selection: $mode) {
                    ForEach(PeriodMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if mode == .custom {
                    DatePicker("From", selection: $firstDay, displayedComponents: .date)
                    DatePicker("Through", selection: $lastDay, displayedComponents: .date)
                } else {
                    Label(periodLabel, systemImage: "calendar")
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
                    Text("USD").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    TextField("0.00", text: $rateText)
                        .keyboardType(.decimalPad)
                        .focused($editingRate)
                        .multilineTextAlignment(.trailing)
                        .font(.body.weight(.semibold).monospacedDigit())
                        .frame(maxWidth: 85)
                        .padding(10)
                        .background(TrackerTheme.background, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("Hourly rate in U.S. dollars")
                    if editingRate {
                        Button("Done") { editingRate = false }.font(.subheadline.weight(.semibold))
                    }
                }
                if !rateText.isEmpty && ShiftCalculator.hourlyRate(from: rateText) == nil {
                    Text("Enter a valid rate with up to two decimal places.")
                        .font(.footnote).foregroundStyle(.red)
                }
            }
            .padding(18)
            .background(TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 22))
        }
    }

    private func sectionHeading(_ title: String, icon: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(TrackerTheme.accent)
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
        }
    }

    private var shiftHistory: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeading("Shift history", icon: "list.bullet.rectangle")
                Spacer()
                Text("\(visibleShifts.count) shifts")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if visibleShifts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.title2)
                        .foregroundStyle(TrackerTheme.accent)
                        .frame(width: 58, height: 58)
                        .background(TrackerTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
                    Text("No shifts yet")
                        .font(.headline)
                    Text("Add a shift to track paid hours in this period.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Add shift", action: addShift)
                        .buttonStyle(.borderedProminent)
                        .tint(TrackerTheme.accent)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 22))
            } else {
                ForEach(visibleShifts) { shift in
                    shiftRow(shift)
                }
            }
            Text("Shifts count on their start date. Pay excludes overtime premiums, taxes and deductions.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func shiftRow(_ shift: Shift) -> some View {
        Button {
            editingRate = false
            editor = EditorRoute(shift: shift)
        } label: {
            HStack(spacing: 14) {
                VStack(spacing: 2) {
                    Text(shift.start.formatted(.dateTime.month(.abbreviated)))
                        .font(.caption.weight(.semibold))
                    Text(shift.start.formatted(.dateTime.day()))
                        .font(.title2.bold().monospacedDigit())
                }
                .foregroundStyle(TrackerTheme.accent)
                .frame(width: 54, height: 60)
                .background(TrackerTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 4) {
                    Text(compactHours(shift.paidMinutes))
                        .font(.headline.monospacedDigit()).foregroundStyle(.primary)
                    Text("\(shift.start.formatted(.dateTime.hour().minute())) – \(shift.end.formatted(.dateTime.hour().minute()))")
                        .font(.subheadline).foregroundStyle(.secondary)
                    if !calendar.isDate(shift.start, inSameDayAs: shift.end) {
                        Text("Ends \(shift.end.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Text("\(shift.unpaidBreak) min unpaid break")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 20))
            .contentShape(Rectangle())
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
