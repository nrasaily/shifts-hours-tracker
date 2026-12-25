import SwiftUI

struct QuickPayView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Input?
    @State private var hoursText = ""
    // SHIFT_WEEKLY_OVERTIME_V1
    @State private var includeWeeklyOvertime = false
    @State private var rateText: String

    private enum Input: Hashable { case hours, rate }

    init(defaultRate: String) {
        _rateText = State(initialValue: defaultRate)
    }

    private var overtime: WeeklyOvertimeEstimate? {
        guard includeWeeklyOvertime else { return nil }
        return QuickPayCalculator.weeklyOvertime(hoursText: hoursText, rateText: rateText)
    }

    private var pay: Decimal? {
        includeWeeklyOvertime ? overtime?.totalPay : QuickPayCalculator.estimate(hoursText: hoursText, rateText: rateText)
    }

    var body: some View {
        NavigationStack {
            SheetPage(title: "Quick Pay") {
                SummaryCard {
                    SummaryTitle(title: "Estimated gross pay", icon: "bolt.fill")
                    if let pay {
                        Money(amount: pay)
                        Text(LocalizedStringKey(includeWeeklyOvertime ? "With weekly overtime" : "Straight time"))
                            .font(.subheadline)
                    } else {
                        Text(LocalizedStringKey(includeWeeklyOvertime ? weeklyOvertimeHint : hint))
                    }
                }
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Pay details", icon: "dollarsign")
                    field("Paid hours", example: "e.g. 37.5", text: $hoursText, input: .hours)
                    field("Hourly rate (USD)", example: "e.g. 23.50", text: $rateText, input: .rate)
                    Divider()
                    Toggle("Weekly overtime", isOn: $includeWeeklyOvertime).font(.headline).tint(TrackerTheme.cobalt)
                    Note(text: includeWeeklyOvertime
                         ? "Use one employer workweek. Hours over 40 are estimated at 1.5× your rate."
                         : "Enter hours after unpaid breaks. This calculation won’t save shifts or change your usual rate.")
                }
                .panel()
                if let overtime {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionTitle(title: "Pay breakdown", icon: "list.bullet.rectangle")
                        breakdown("Regular", hours: overtime.regularHours, amount: overtime.regularPay)
                        Divider()
                        breakdown("Overtime (1.5×)", hours: overtime.overtimeHours, amount: overtime.overtimePay)
                    }
                    .panel()
                }
                Note(text: includeWeeklyOvertime
                     ? "Use paid hours after breaks. This estimate excludes daily overtime, other premiums, taxes and deductions. Your saved shifts and rate stay the same."
                     : "This estimate excludes overtime, taxes and deductions.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
        }
    }

    private func field(_ title: String, example: String, text: Binding<String>, input: Input) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(title)).font(.subheadline.bold()).accessibilityHidden(true)
            TextField("", text: text, prompt: Text(LocalizedStringKey(example)))
                .font(.title3.weight(.semibold).monospacedDigit())
                .keyboardType(.decimalPad).focused($focusedField, equals: input)
                .accessibilityLabel(Text(LocalizedStringKey(title))).inputSurface(focused: focusedField == input)
        }
    }

    private func breakdown(_ name: String, hours: Decimal, amount: Decimal) -> some View {
        LabeledContent {
            Text(amount, format: .currency(code: "USD")).monospacedDigit().fontWeight(.semibold)
                .foregroundStyle(TrackerTheme.accent)
        } label: {
            Text(LocalizedStringKey(name))
            let duration = Measurement(value: NSDecimalNumber(decimal: hours).doubleValue, unit: UnitDuration.hours)
            Text(duration.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...4)))))
        }
    }

    private var weeklyOvertimeHint: String {
        if let hours = QuickPayCalculator.paidHours(from: hoursText), hours > 168 {
            return "Enter no more than 168 hours from one workweek."
        }
        return hint
    }

    private var hint: String {
        if hoursText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter your paid hours to see an estimate."
        }
        if QuickPayCalculator.paidHours(from: hoursText) == nil {
            return "Enter paid hours as a number such as 33 or 7.5."
        }
        return "Enter an hourly rate such as 23 or 23.50."
    }
}
