import SwiftUI

enum PeriodMode: String, CaseIterable, Identifiable {
    case week = "This week"
    case recurring = "Recurring"
    case custom = "Custom dates"
    var id: Self { self }

    var icon: String {
        switch self {
        case .week: "calendar"
        case .recurring: "repeat"
        case .custom: "calendar.badge.clock"
        }
    }
}

struct PeriodSettings: View {
    @Binding var mode: PeriodMode
    @Binding var days: Int
    @Binding var anchor: Date
    @Binding var first: Date
    @Binding var last: Date
    let isPro: Bool
    let requestPro: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            SheetPage(title: "Pay period") {
                VStack(spacing: 4) {
                    ForEach(PeriodMode.allCases) { choice in
                        Button {
                            if choice == .recurring && !isPro {
                                requestPro()
                                dismiss()
                                return
                            }
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { mode = choice }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: choice.icon)
                                    .frame(width: 24).accessibilityHidden(true)
                                Text(choice.rawValue).font(.headline)
                                if choice == .recurring && !isPro {
                                    Text("Pro").font(.caption.weight(.semibold))
                                        .foregroundStyle(TrackerTheme.accent)
                                }
                                Spacer()
                                Image(systemName: mode == choice ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).accessibilityHidden(true)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .frame(minHeight: 56)
                            .foregroundStyle(mode == choice ? TrackerTheme.accent : TrackerTheme.ink)
                            .background(mode == choice ? TrackerTheme.wash : .clear, in: RoundedRectangle(cornerRadius: 14))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityAddTraits(mode == choice ? .isSelected : [])
                    }
                }
                .panel(padding: 8)
                if mode == .recurring {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: "Schedule", icon: "repeat")
                        LabeledContent("Frequency") {
                            Picker("Frequency", selection: $days) {
                                Text("Weekly").tag(7)
                                Text("Every two weeks").tag(14)
                            }
                            .labelsHidden().pickerStyle(.menu)
                        }
                        Divider()
                        DatePicker("Period start", selection: $anchor, displayedComponents: .date)
                        Note(text: "Choose the first day of any pay period. You can browse other periods on the dashboard.")
                    }
                    .panel()
                }
                if mode == .custom {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: "Date range", icon: "calendar")
                        DatePicker("From", selection: $first, displayedComponents: .date)
                        Divider()
                        DatePicker("Through", selection: $last, displayedComponents: .date)
                        if PayPeriod.custom(from: first, through: last, calendar: calendar) == nil {
                            Label("Through must be on or after From.", systemImage: "exclamationmark.circle")
                                .font(.subheadline).foregroundStyle(.red)
                        }
                    }
                    .panel()
                }
                Note(text: "Each shift counts on its start date, even if it ends after midnight.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct RateSettings: View {
    @Binding var rate: String
    @State private var draft: String
    @Environment(\.dismiss) private var dismiss
    @FocusState private var editing: Bool

    init(rate: Binding<String>) {
        _rate = rate
        _draft = State(initialValue: rate.wrappedValue)
    }

    private var invalid: Bool { !draft.isEmpty && ShiftCalculator.hourlyRate(from: draft) == nil }

    var body: some View {
        NavigationStack {
            SheetPage(title: "Default hourly rate") {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Default hourly rate (USD)", icon: "dollarsign")
                    TextField("e.g. 23.50", text: $draft)
                        .keyboardType(.decimalPad).focused($editing)
                        .font(.title2.weight(.semibold).monospacedDigit())
                        .accessibilityLabel("Hourly rate in US dollars")
                        .inputSurface(focused: editing)
                    if invalid {
                        Text("Enter a rate such as 23.50 with up to two decimal places.").foregroundStyle(.red)
                    }
                    Note(text: "This rate is used for shifts without their own rate. Saved shift rates stay unchanged. Estimates exclude overtime, taxes and deductions.")
                }
                .panel()
                if let value = ShiftCalculator.hourlyRate(from: draft) {
                    SummaryCard {
                        SummaryTitle(title: "Example earnings", icon: "clock")
                        Money(amount: ShiftCalculator.estimatedPay(minutes: 480, hourlyRate: value))
                        Text("For 8 paid hours at this rate").font(.subheadline)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .onAppear { editing = true }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { rate = draft; dismiss() }.disabled(invalid)
                }
            }
        }
    }
}
