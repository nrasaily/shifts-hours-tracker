import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @EnvironmentObject private var proStore: ProStore
    @EnvironmentObject private var account: AccountService
    @State private var showPro = false
    @State private var proAfterPeriod = false
    @State private var showQuickPay = false
    @Environment(\.scenePhase) private var reminderScenePhase
    @Environment(\.timeZone) private var reminderTimeZone
    @AppStorage(ShiftReminderDefaults.enabled) private var shiftRemindersEnabled = false
    @AppStorage(ShiftReminderDefaults.weekdayMask) private var shiftReminderWeekdays = ShiftReminderDefaults.weekdays
    @AppStorage(ShiftReminderDefaults.minuteOfDay) private var shiftReminderTime = ShiftReminderDefaults.eightPM
    @State private var showShiftReminderSettings = false
    @State private var showAccount = false
    @State private var showAssistant = false

    private var shiftReminderSnapshot: ShiftReminderSnapshot {
        ShiftReminderSnapshot(
            active: reminderScenePhase == .active,
            enabled: shiftRemindersEnabled,
            weekdayMask: shiftReminderWeekdays,
            minuteOfDay: shiftReminderTime,
            shiftStarts: Set(shifts.map(\.start)),
            timeZone: reminderTimeZone,
            calendar: calendar
        )
    }

    @Environment(\.modelContext) private var context
    @Environment(\.ledgerSession) private var ledger
    @Environment(\.calendar) private var calendar
    @Query(sort: \Shift.start, order: .reverse) private var shifts: [Shift]
    @AppStorage("hourlyRateUSD") private var rateText = ""
    @AppStorage("recurringDays") private var recurringDays = 7
    @AppStorage("recurringAnchorDay") private var anchorData = Data()
    @State private var browsingDate: Date?
    @AppStorage("payPeriodMode") private var mode: PeriodMode = .week
    @State private var firstDay = Date.now
    @State private var lastDay = Date.now
    @State private var editor: EditorRoute?
    @State private var pendingDeletion: Shift?
    @State private var confirmingDeletion = false
    @State private var showDeleteError = false
    @State private var csvDocument: PeriodCSV?
    @State private var exporting = false
    @State private var exportFailed = false
    @State private var showPeriod = false
    @State private var showRate = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct EditorRoute: Identifiable {
        let id = UUID()
        var shift: Shift?
    }

    private var anchorDay: Date {
        guard let components = try? JSONDecoder().decode(DateComponents.self, from: anchorData),
              let date = calendar.date(from: components) else { return calendar.startOfDay(for: .now) }
        return date
    }

    private func setAnchor(_ date: Date) {
        let components = calendar.dateComponents([.era, .year, .month, .day], from: date)
        if let data = try? JSONEncoder().encode(components) { anchorData = data }
        browsingDate = nil
    }

    private var selectedPeriod: Range<Date>? {
        switch mode {
        case .week: PayPeriod.currentWeek(containing: .now, calendar: calendar)
        case .recurring: PayPeriod.recurring(containing: browsingDate ?? .now, anchor: anchorDay,
                                             days: recurringDays, calendar: calendar)
        case .custom: PayPeriod.custom(from: firstDay, through: lastDay, calendar: calendar)
        }
    }

    var body: some View {
        let period = selectedPeriod
        let visible = period.map { range in shifts.filter { range.contains($0.start) } } ?? []
        let defaultCents = ShiftRateRules.cents(from: rateText)
        NavigationStack {
            List {
                heading.dashboardRow()
                if let period {
                    let entries = visible.map { (start: $0.start, paid: $0.paidMinutes) }
                    let earnings = ShiftRateRules.total(visible.map { (minutes: $0.paidMinutes, cents: $0.hourlyRateCents) },
                                                        fallback: defaultCents)
                    EarningsCard(minutes: entries.reduce(0) { $0 + $1.paid },
                                 breakMinutes: visible.reduce(0) { $0 + $1.unpaidBreak },
                                 count: visible.count, earnings: earnings,
                                 defaultCents: defaultCents) {
                        showRate = true
                    }
                    .dashboardRow()
                    actions.dashboardRow()
                    ActivityChart(activity: DailyActivity(entries: entries, period: period, calendar: calendar))
                        .id(period)
                        .dashboardRow()
                    history(visible, defaultCents: defaultCents)
                } else {
                    actions.dashboardRow()
                    Button { showPeriod = true } label: {
                        Label("Choose a Through date on or after From.", systemImage: "calendar.badge.exclamationmark")
                            .panel()
                    }
                    .buttonStyle(PressStyle())
                    .dashboardRow()
                }
                assistantLink.dashboardRow()
                purchasesLink.dashboardRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(TrackerTheme.background)
            .foregroundStyle(TrackerTheme.ink)
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: mode, initial: true) {
                if mode == .recurring && anchorData.isEmpty { setAnchor(.now) }
                browsingDate = nil
            }
            .onChange(of: recurringDays) { browsingDate = nil }
            .sheet(isPresented: $showPeriod, onDismiss: {
                if proAfterPeriod {
                    proAfterPeriod = false
                    showPro = true
                }
            }) {
                PeriodSettings(mode: $mode, days: $recurringDays, anchor: Binding(get: { anchorDay }, set: setAnchor),
                               first: $firstDay, last: $lastDay, isPro: proStore.isPro) {
                    proAfterPeriod = true
                }
            }
            .sheet(isPresented: $showPro) { ProUpgradeView().environmentObject(proStore) }
            .sheet(isPresented: $showRate) { RateSettings(rate: $rateText) }
            .fileExporter(isPresented: $exporting, document: csvDocument,
                          contentType: .commaSeparatedText, defaultFilename: "Shift Hours") { result in
                if case .failure(let error) = result,
                   (error as NSError).code != NSUserCancelledError { exportFailed = true }
            }
            .alert("Couldn’t export the CSV", isPresented: $exportFailed) {
                Button("OK", role: .cancel) {}
            }
            .sheet(isPresented: $showShiftReminderSettings) {
                ShiftReminderSettings()
            }
            .task(id: shiftReminderSnapshot) { [snapshot = shiftReminderSnapshot] in
                await LocalShiftReminder.sync(snapshot)
            }
            .sheet(isPresented: $showAccount) { AccountSettingsView() }
            .sheet(isPresented: $showAssistant) {
                ShiftAssistantView(
                    selected: assistantSnapshot(label: "Selected period", range: selectedPeriod),
                    week: assistantSnapshot(label: "This week", range: PayPeriod.currentWeek(containing: .now, calendar: calendar)),
                    month: assistantSnapshot(label: "This month", range: calendar.dateInterval(of: .month, for: .now).map { $0.start..<$0.end })
                )
            }
            .sheet(isPresented: $showQuickPay) {
                QuickPayView(defaultRate: rateText)
            }
            .sheet(item: $editor) { route in
                ShiftEditor(
                    shift: route.shift,
                    rateText: rateText,
                    lastShift: shifts.first(where: { $0.start <= Date.now }),
                    previousShifts: shifts
                )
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
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: "clock.fill").accessibilityHidden(true)
                        Text("SHIFT & HOURS").tracking(layoutDirection == .rightToLeft ? 0 : 1.5)
                    }
                    .font(.caption.bold())
                    .foregroundStyle(TrackerTheme.accent)
                    Text("Overview")
                        .font(.largeTitle.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 6)
                Button { showAccount = true } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.title3.weight(.medium))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(TrackerTheme.accent)
                        .frame(width: 46, height: 46)
                        .background(TrackerTheme.surface, in: Circle())
                        .overlay(Circle().strokeBorder(TrackerTheme.line))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Account and iCloud")
                Button { showShiftReminderSettings = true } label: {
                    Image(systemName: shiftRemindersEnabled ? "bell.badge.fill" : "bell")
                        .font(.title3.weight(.medium))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(TrackerTheme.accent)
                        .frame(width: 46, height: 46)
                        .background(TrackerTheme.surface, in: Circle())
                        .overlay(Circle().strokeBorder(TrackerTheme.line))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Shift reminders")
                .accessibilityValue(Text(LocalizedStringKey(shiftRemindersEnabled ? "Reminders on" : "Reminders off")))
            }
            if let name = account.displayName {
                Text("Welcome, \(name)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TrackerTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            Button { showPeriod = true } label: {
                HStack(spacing: 7) {
                    Image(systemName: "calendar")
                    Text(verbatim: periodLabel)
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityHint("Choose a pay period")
            if mode == .recurring, let period = selectedPeriod {
                HStack {
                    Button { browsingDate = period.lowerBound.addingTimeInterval(-1) } label: {
                        Image(systemName: "chevron.backward").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Previous period")
                    Spacer()
                    Button("Current period") { browsingDate = nil }
                        .disabled(period.contains(.now)).frame(minHeight: 44)
                    Spacer()
                    Button { browsingDate = period.upperBound } label: {
                        Image(systemName: "chevron.forward").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Next period")
                }
                .font(.subheadline.bold())
                .foregroundStyle(TrackerTheme.accent)
                .buttonStyle(PressStyle())
                .background(TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.top, 8)
    }

    private var periodLabel: String {
        guard let period = selectedPeriod else { return NSLocalizedString("Custom dates", comment: "Choose a period") }
        let last = period.upperBound.addingTimeInterval(-1)
        let title = mode == .recurring ? (recurringDays == 7 ? "Weekly" : "Two weeks") : mode.rawValue
        return NSLocalizedString(title, comment: "Pay period label") + " · " + (period.lowerBound..<last).formatted(.interval.month(.abbreviated).day().year())
    }

    private func assistantSnapshot(label: String, range: Range<Date>?) -> ShiftAssistantSnapshot? {
        guard let range else { return nil }
        let records = shifts.filter { range.contains($0.start) }
        return ShiftAssistantSnapshot(
            label: label,
            minutes: records.reduce(0) { $0 + $1.paidMinutes },
            shiftCount: records.count,
            estimatedPay: ShiftRateRules.total(
                records.map { (minutes: $0.paidMinutes, cents: $0.hourlyRateCents) },
                fallback: ShiftRateRules.cents(from: rateText)
            )
        )
    }

    private var assistantLink: some View {
        Button { showAssistant = true } label: {
            Label("Shift Assistant", systemImage: "bubble.left.and.bubble.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
                .frame(minHeight: 44)
        }
        .buttonStyle(PressStyle())
    }

    private var purchasesLink: some View {
        Button { showPro = true } label: {
            Label("Pro & purchases", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
                .frame(minHeight: 44)
        }
        .buttonStyle(PressStyle())
    }

    private var actions: some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Button { editor = EditorRoute(shift: nil) } label: {
                ActionLabel(title: "Add shift", icon: "plus", primary: true)
            }
            Button {
                if proStore.isPro { showQuickPay = true } else { showPro = true }
            } label: {
                ActionLabel(title: proStore.isPro ? "Quick Pay" : "Quick Pay · Pro", icon: "bolt.fill")
            }
        }
        .buttonStyle(PressStyle())
    }

    @ViewBuilder private func history(_ visible: [Shift], defaultCents: Int?) -> some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Text("Shift history").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !visible.isEmpty {
                Button {
                    guard proStore.isPro else { showPro = true; return }
                    csvDocument = PeriodCSV(shifts: visible, timeZone: calendar.timeZone, defaultCents: defaultCents)
                    exporting = true
                } label: {
                    Label { Text(LocalizedStringKey(proStore.isPro ? "Export CSV" : "Export CSV · Pro")) } icon: { Image(systemName: "square.and.arrow.up") }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(TrackerTheme.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Save shifts and totals for the selected period")
            }
        }
        .dashboardRow()

        if visible.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "No shifts this period", icon: "calendar.badge.plus")
                Note(text: "Add a shift or choose a different pay period to see your hours here.")
            }
            .panel(padding: 16)
            .dashboardRow()
        }
        ForEach(visible) { shift in
            Button { editor = EditorRoute(shift: shift) } label: {
                ShiftCard(shift: shift, defaultCents: defaultCents)
            }
            .buttonStyle(PressStyle())
            .contextMenu {
                Button("Edit", systemImage: "pencil") { editor = EditorRoute(shift: shift) }
                deleteButton(for: shift)
            }
            .swipeActions(allowsFullSwipe: false) { deleteButton(for: shift) }
            .dashboardRow()
        }
        Note(text: "Shifts count on their start date. Straight-time estimates exclude overtime, taxes and deductions.")
            .padding(.bottom, 12).dashboardRow()
    }

    private func deleteButton(for shift: Shift) -> some View {
        Button(role: .destructive) {
            pendingDeletion = shift
            confirmingDeletion = true
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    private func deleteShift() {
        guard let shift = pendingDeletion else { return }
        pendingDeletion = nil
        do {
            try ledger?.requireWritable(context)
            try ledger?.markDeleted(shift, in: context)
            context.delete(shift)
            try context.save()
            ledger?.refreshSyncCounts()
            ledger?.queueSync()
        } catch {
            context.rollback()
            showDeleteError = true
        }
    }
}
