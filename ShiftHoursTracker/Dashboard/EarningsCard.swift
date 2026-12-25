import SwiftUI

struct EarningsCard: View {
    let minutes: Int
    let count: Int
    let rate: Decimal?
    let editRate: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        SummaryCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("ESTIMATED EARNINGS")
                    .font(.caption.weight(.semibold)).tracking(1.3)
                    .foregroundStyle(TrackerTheme.muted)
                if let rate {
                    Money(amount: ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate))
                } else {
                    Text("Set your hourly rate").font(.title2.bold())
                }
            }
            .accessibilityElement(children: .combine)

            Button(action: editRate) {
                HStack(spacing: 7) {
                    Image(systemName: "pencil")
                    if let rate {
                        Text("\(rate, format: .currency(code: "USD")) / hour")
                    } else {
                        Text("Enter rate in USD")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .padding(.vertical, 8).padding(.horizontal, 13)
                .foregroundStyle(TrackerTheme.accent)
                .background(TrackerTheme.wash, in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityHint("Edit hourly rate for all shifts")

            Rectangle().fill(TrackerTheme.muted.opacity(0.18)).frame(height: 1)
                .padding(.vertical, 2)
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            layout {
                metric("Paid hours", icon: "clock", value: ShiftCalculator.compactTime(minutes),
                       spoken: ShiftCalculator.hoursLabel(minutes))
                metric("Shifts", icon: "calendar", value: String(count), spoken: String(count))
            }
        }
    }

    private func metric(_ title: String, icon: String, value: String, spoken: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
            Text(title).font(.subheadline).foregroundStyle(TrackerTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spoken)
    }
}
