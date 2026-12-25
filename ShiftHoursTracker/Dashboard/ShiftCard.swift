import SwiftUI

struct ShiftCard: View {
    let shift: Shift
    let defaultCents: Int?
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let layout = size >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(spacing: 1) {
                Text(shift.start, format: .dateTime.month(.abbreviated))
                    .font(.caption.bold()).textCase(.uppercase)
                Text(shift.start, format: .dateTime.day())
                    .font(.system(.title2, design: .rounded).bold())
            }
            .padding(.horizontal, 8).frame(minWidth: 54, minHeight: 60)
            .foregroundStyle(TrackerTheme.accent)
            .background(TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 15))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(shift.start.formatted(date: .complete, time: .omitted))

            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        title.fixedSize()
                        Spacer(minLength: 4)
                        duration.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) { title; duration }
                }
                Text("\(shift.start, style: .time) – \(shift.end, style: .time)")
                    .font(.subheadline).monospacedDigit().foregroundStyle(TrackerTheme.muted)
                if !calendar.isDate(shift.start, inSameDayAs: shift.end) {
                    let end = shift.end.formatted(.dateTime.month(.abbreviated).day().year())
                    Label("Ends \(end)",
                          systemImage: "moon.stars")
                        .font(.footnote).foregroundStyle(TrackerTheme.accent)
                }
                if let cents = ShiftRateRules.effectiveCents(stored: shift.hourlyRateCents, fallback: defaultCents) {
                    let amount = ShiftRateRules.pay(minutes: shift.paidMinutes, cents: cents)
                    let rate = (Decimal(cents) / 100).formatted(.currency(code: "USD"))
                    let estimate = amount.formatted(.currency(code: "USD"))
                    Text("\(rate)/hr · \(estimate) est.")
                        .font(.footnote.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(TrackerTheme.accent)
                } else if shift.paidMinutes > 0 {
                    Text("Rate not set").font(.footnote).foregroundStyle(TrackerTheme.muted)
                }
                HStack(spacing: 6) {
                    Image(systemName: "cup.and.saucer").accessibilityHidden(true)
                    if shift.unpaidBreak == 0 {
                        Text("No unpaid break")
                    } else {
                        Text("\(TrackerDuration.compact(shift.unpaidBreak)) unpaid break")
                    }
                }
                .font(.footnote).foregroundStyle(TrackerTheme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .panel(padding: 16)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit Shift")
    }

    private var title: some View {
        (shift.shiftName.map { ShiftNameLabels.text($0) } ?? Text(verbatim: shift.start.formatted(.dateTime.weekday(.wide))))
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(shift.shiftName == nil)
    }

    private var duration: some View {
        Text(TrackerDuration.compact(shift.paidMinutes))
            .font(.system(.headline, design: .rounded)).monospacedDigit()
            .foregroundStyle(TrackerTheme.accent)
            .accessibilityLabel(TrackerDuration.paid(shift.paidMinutes, spoken: true))
    }
}
