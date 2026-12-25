import SwiftUI

struct ActivityChart: View {
    let activity: DailyActivity
    @State private var page = 0
    @State private var selected: Date?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let days = activity.days(page: page)
        let hasNext = !activity.days(page: page + 1).isEmpty
        let peak = max(1, activity.minutes.values.max() ?? 0)
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { heading.fixedSize(); Spacer(); detail.fixedSize() }
                VStack(alignment: .leading, spacing: 6) { heading; detail }
            }
            if page > 0 || hasNext, let first = days.first, let last = days.last {
                HStack {
                    pageButton(-1).disabled(page == 0)
                    Spacer()
                    Text(first..<last.addingTimeInterval(1), format: .interval.month(.abbreviated).day().year())
                        .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                    Spacer()
                    pageButton(1).disabled(!hasNext)
                }
            }
            if typeSize >= .xxLarge || days.count < 4 {
                ForEach(days, id: \.self) { day in
                    let minutes = activity.minutes[day, default: 0]
                    VStack(alignment: .leading, spacing: 5) {
                        Text(day, format: .dateTime.weekday().month().day())
                        Text(TrackerDuration.spoken(minutes)).font(.subheadline)
                        ProgressView(value: Double(minutes), total: Double(peak)).accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        dayButton(day, peak: peak)
                    }
                }
            }
        }
        .panel()
    }

    private var heading: some View {
        Text("Daily activity").font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var detail: some View {
        if let selected, typeSize < .xxLarge {
            Text("\(selected, format: .dateTime.month().day()) · \(TrackerDuration.compact(activity.minutes[selected, default: 0]))")
                .font(.subheadline.bold()).foregroundStyle(TrackerTheme.accent)
        } else {
            Text("Paid hours").font(.footnote.weight(.medium)).foregroundStyle(TrackerTheme.muted)
        }
    }

    private func pageButton(_ delta: Int) -> some View {
        Button {
            selected = nil
            page += delta
        } label: {
            Image(systemName: delta < 0 ? "chevron.backward" : "chevron.forward")
                .frame(width: 44, height: 44).foregroundStyle(TrackerTheme.accent)
                .background(TrackerTheme.wash, in: Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(LocalizedStringKey(delta < 0 ? "Previous seven days" : "Next seven days")))
    }

    private func dayButton(_ day: Date, peak: Int) -> some View {
        let minutes = activity.minutes[day, default: 0]
        let active = day == selected
        let today = activity.calendar.isDateInToday(day)
        return Button {
            selected = active ? nil : day
        } label: {
            VStack(spacing: 5) {
                ZStack(alignment: .bottom) {
                    let bar = RoundedRectangle(cornerRadius: 7, style: .continuous)
                    bar.fill(active ? TrackerTheme.wash : TrackerTheme.muted.opacity(0.08))
                    if minutes > 0 {
                        bar.fill(TrackerTheme.accent.gradient)
                            .frame(height: max(4, 72 * CGFloat(minutes) / CGFloat(peak)))
                    }
                }
                .frame(width: 22, height: 72)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(TrackerTheme.accent, lineWidth: active ? 2 : 0).padding(-3))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: minutes)
                Text(day, format: .dateTime.weekday(.abbreviated))
                    .font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(active || today ? TrackerTheme.accent : TrackerTheme.muted)
                Text(day, format: .dateTime.day())
                    .font(.caption.bold()).frame(minWidth: 25, minHeight: 25)
                    .foregroundStyle(active ? .white : today ? TrackerTheme.accent : TrackerTheme.ink)
                    .background(active ? TrackerTheme.cobalt : today ? TrackerTheme.wash : .clear, in: Circle())
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityValue(TrackerDuration.spoken(minutes))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
