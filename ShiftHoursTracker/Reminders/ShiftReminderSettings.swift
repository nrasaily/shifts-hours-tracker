import SwiftUI
import UserNotifications

struct ShiftReminderSettings: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(ShiftReminderDefaults.enabled) private var enabled = false
    @AppStorage(ShiftReminderDefaults.weekdayMask) private var weekdays = ShiftReminderDefaults.weekdays
    @AppStorage(ShiftReminderDefaults.minuteOfDay) private var minuteOfDay = ShiftReminderDefaults.eightPM
    @State private var showingPermissionHelp = false
    @State private var requestingPermission = false

    var body: some View {
        NavigationStack {
            SheetPage(title: "Shift reminders") {
                SummaryCard {
                    SummaryTitle(title: enabled ? "Reminders on" : "Reminders off",
                                 icon: enabled ? "bell.badge.fill" : "bell")
                    Text(reminderTime.wrappedValue, style: .time)
                        .font(.system(.largeTitle, design: .rounded).bold())
                    Text("Only on selected days without a logged shift.").font(.subheadline)
                }
                VStack(spacing: 12) {
                    Toggle("Remind me to log shifts", isOn: Binding(get: { enabled }, set: setEnabled))
                        .tint(TrackerTheme.cobalt)
                        .disabled(requestingPermission)
                    Divider()
                    DatePicker("Reminder time", selection: reminderTime, displayedComponents: .hourAndMinute)
                }
                .panel()
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Repeat on", icon: "repeat")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) { dayButtons }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: dayWidth))], spacing: 8) {
                            dayButtons
                        }
                    }
                    if weekdays == 0 {
                        Label("Choose at least one day to receive reminders.", systemImage: "exclamationmark.circle")
                            .font(.footnote)
                    }
                }
                .panel(padding: 14)
                Note(text: "Open Shift & Hours at least once every four weeks to keep reminders scheduled. After traveling, reopen the app to refresh local times.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Notifications aren’t available", isPresented: $showingPermissionHelp) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow notifications for Shift & Hours in Settings, then turn the reminder on again.")
            }
        }
    }

    @ScaledMetric(relativeTo: .subheadline) private var dayWidth: CGFloat = 68

    private var dayButtons: some View {
        ForEach(orderedWeekdays, id: \.self) { day in
            let isOn = selection(for: day)
            Button { isOn.wrappedValue.toggle() } label: {
                Text(calendar.shortWeekdaySymbols[day - 1])
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 10)
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 46)
                    .foregroundStyle(isOn.wrappedValue ? .white : TrackerTheme.ink)
                    .background(isOn.wrappedValue ? TrackerTheme.cobalt : TrackerTheme.background,
                                in: RoundedRectangle(cornerRadius: 13))
                    .overlay(alignment: .bottom) {
                        if isOn.wrappedValue {
                            Circle().fill(.white).frame(width: 4, height: 4).padding(.bottom, 5)
                        }
                    }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(calendar.weekdaySymbols[day - 1])
            .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        }
    }

    private var orderedWeekdays: [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    private func selection(for day: Int) -> Binding<Bool> {
        let mask = 1 << (day - 1)
        return Binding(
            get: { weekdays & mask != 0 },
            set: { isOn in
                if isOn { weekdays |= mask } else { weekdays &= ~mask }
            }
        )
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                let minutes = min(max(minuteOfDay, 0), 1439)
                return calendar.date(
                    bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now
                ) ?? .now
            },
            set: { value in
                let time = calendar.dateComponents([.hour, .minute], from: value)
                minuteOfDay = (time.hour ?? 0) * 60 + (time.minute ?? 0)
            }
        )
    }

    @MainActor
    private func setEnabled(_ isOn: Bool) {
        guard isOn else {
            enabled = false
            return
        }
        requestingPermission = true
        Task { @MainActor in
            defer { requestingPermission = false }
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                enabled = true
            case .notDetermined:
                enabled = (try? await center.requestAuthorization(options: [.alert, .sound])) == true
                showingPermissionHelp = !enabled
            default:
                enabled = false
                showingPermissionHelp = true
            }
        }
    }
}
