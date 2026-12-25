import SwiftUI

struct EarningsCard: View {
    let minutes: Int
    let breakMinutes: Int
    let count: Int
    let rate: Decimal?
    let editRate: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        SummaryCard {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title.fixedSize()
                    Spacer(minLength: 6)
                    rateButton.fixedSize()
                }
                VStack(alignment: .leading, spacing: 4) { title; rateButton }
            }
            if let rate {
                Money(amount: ShiftCalculator.estimatedPay(minutes: minutes, hourlyRate: rate))
            } else {
                Text(ShiftCalculator.compactTime(minutes))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .accessibilityLabel(ShiftCalculator.hoursLabel(minutes))
            }
            Divider().overlay(.white.opacity(0.32))
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            layout {
                if rate != nil {
                    metric("Paid hours", icon: "clock", value: ShiftCalculator.compactTime(minutes),
                           spoken: ShiftCalculator.hoursLabel(minutes))
                } else {
                    metric("Unpaid breaks", icon: "cup.and.saucer", value: ShiftCalculator.compactTime(breakMinutes),
                           spoken: ShiftCalculator.hoursLabel(breakMinutes))
                }
                metric("Shifts", icon: "calendar", value: String(count), spoken: String(count))
            }
        }
    }

    private var title: some View {
        Text(rate == nil ? "Paid hours" : "Estimated earnings")
            .font(.subheadline.weight(.semibold))
    }

    private var rateButton: some View {
        Button(action: editRate) {
            HStack(spacing: 5) {
                Image(systemName: "pencil").accessibilityHidden(true)
                if let rate {
                    Text("\(rate, format: .currency(code: "USD")) / hr")
                } else {
                    Text("Set hourly rate")
                }
            }
            .font(.footnote.weight(.semibold))
            .padding(.vertical, 8).padding(.horizontal, 12)
            .foregroundStyle(TrackerTheme.accent)
            .background(TrackerTheme.surface, in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityHint("Edit hourly rate in US dollars for all shifts")
    }

    private func metric(_ title: String, icon: String, value: String, spoken: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.footnote.weight(.medium))
            Text(value).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spoken)
    }
}
