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
                    Label(enabled ? "Reminders on" : "Reminders off", systemImage: enabled ? "bell.badge.fill" : "bell")
                        .font(.headline).foregroundStyle(TrackerTheme.mint)
                    Text(reminderTime.wrappedValue, style: .time)
                        .font(.system(.largeTitle, design: .rounded).bold())
                    Text("Only on selected days without a logged shift.").font(.subheadline)
                }
                VStack(spacing: 12) {
                    Toggle("Log today’s shift", isOn: Binding(get: { enabled }, set: setEnabled))
                        .disabled(requestingPermission)
                    Divider()
                    DatePicker("Reminder time", selection: reminderTime, displayedComponents: .hourAndMinute)
                }
                .panel()
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "Repeat on", icon: "repeat")
                    ForEach(orderedWeekdays, id: \.self) { day in
                        let isOn = selection(for: day)
                        Button { isOn.wrappedValue.toggle() } label: {
                            HStack {
                                Text(calendar.weekdaySymbols[day - 1]).foregroundStyle(TrackerTheme.ink)
                                Spacer()
                                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).foregroundStyle(TrackerTheme.accent)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
                    }
                    if weekdays == 0 {
                        Label("Choose at least one day to receive reminders.", systemImage: "exclamationmark.circle")
                            .font(.footnote)
                    }
                }
                .panel()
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
