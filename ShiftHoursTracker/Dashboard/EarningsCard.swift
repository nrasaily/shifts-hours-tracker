import SwiftUI

struct EarningsCard: View {
    let minutes: Int
    let breakMinutes: Int
    let count: Int
    let earnings: Decimal?
    let defaultCents: Int?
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
                VStack(alignment: .leading, spacing: 4) { title; rateButton.fixedSize(horizontal: false, vertical: true) }
            }
            if let earnings {
                Money(amount: earnings)
            } else {
                Text(TrackerDuration.compact(minutes))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .accessibilityLabel(TrackerDuration.spoken(minutes))
                if minutes > 0 {
                    Text("Set a default rate to include shifts missing a rate.")
                        .font(.subheadline)
                }
            }
            Divider().overlay(.white.opacity(0.32))
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            layout {
                if earnings != nil {
                    metric("Paid hours", icon: "clock", value: TrackerDuration.compact(minutes),
                           spoken: TrackerDuration.spoken(minutes))
                } else {
                    metric("Unpaid breaks", icon: "cup.and.saucer", value: TrackerDuration.compact(breakMinutes),
                           spoken: TrackerDuration.spoken(breakMinutes))
                }
                metric("Shifts", icon: "calendar", value: String(count), spoken: String(count))
            }
        }
    }

    private var title: some View {
        Text(LocalizedStringKey(earnings == nil ? "Paid hours" : "Estimated earnings"))
            .font(.subheadline.weight(.semibold))
    }

    private var rateButton: some View {
        Button(action: editRate) {
            HStack(spacing: 5) {
                Image(systemName: "pencil").accessibilityHidden(true)
                if let defaultCents {
                    let rate = (Decimal(defaultCents) / 100).formatted(.currency(code: "USD"))
                    Text("Default \(rate)/hr")
                } else {
                    Text("Default rate")
                }
            }
            .font(.footnote.weight(.semibold))
            .padding(.vertical, 8).padding(.horizontal, 12)
            .foregroundStyle(TrackerTheme.accent)
            .background(TrackerTheme.surface, in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("defaultRateButton")
        .accessibilityHint("Default hourly rate (USD)")
    }

    private func metric(_ title: String, icon: String, value: String, spoken: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(LocalizedStringKey(title))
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
