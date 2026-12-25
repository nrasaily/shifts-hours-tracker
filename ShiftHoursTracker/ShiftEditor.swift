import SwiftData
import SwiftUI

struct ShiftEditor: View {
    // SHIFT_NAMES_V1
    private static let namePresets = ["A", "B", "C", "D", "Weekday", "Weekend", "Morning", "Evening", "Night"]
    private static let customChoice = "__shift_name_custom__"
    @State private var selectedName = ""
    @State private var customName = ""
    @State private var shiftRateText: String
    @State private var rateEdited = false
    @State private var showNameWheel = false
    @State private var focusCustomNameAfterWheel = false

    private var savedShiftName: String? {
        let raw = selectedName == Self.customChoice ? customName : selectedName
        let cleaned = String(raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").prefix(40))
        return cleaned.isEmpty ? nil : cleaned
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @FocusState private var enteringBreak: Bool
    @FocusState private var enteringRate: Bool
    @FocusState private var enteringName: Bool
    @State private var start: Date
    @State private var end: Date
    @State private var breakText: String
    @State private var showSaveError = false

    private let shift: Shift?
    private let defaultRateText: String
    private let lastShift: Shift?
    private let previousShifts: [Shift]

    init(shift: Shift?, rateText: String, lastShift: Shift? = nil, previousShifts: [Shift] = []) {
        self.shift = shift
        let previousName = shift?.shiftName ?? ""
        if Self.names(from: previousShifts).contains(previousName) {
            _selectedName = State(initialValue: previousName)
        } else if !previousName.isEmpty {
            _selectedName = State(initialValue: Self.customChoice)
            _customName = State(initialValue: previousName)
        }
        self.defaultRateText = rateText
        self.lastShift = lastShift
        self.previousShifts = previousShifts
        let storedRate = shift.flatMap { $0.hourlyRateCents }
        _shiftRateText = State(initialValue: storedRate.map { ShiftRateRules.text(from: $0) } ?? rateText)
        let now = Date.now
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        _start = State(initialValue: shift?.start ?? minute)
        _end = State(initialValue: shift?.end ?? minute)
        _breakText = State(initialValue: shift.map { String($0.unpaidBreak) } ?? "0")
    }

    private var unpaidBreak: Int? {
        Int(breakText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var preview: Result<Int, Error> {
        Result {
            guard let unpaidBreak else { throw ShiftInputError.invalidBreak }
            return try ShiftCalculator.paidMinutes(start: start, end: end, unpaidBreak: unpaidBreak)
        }
    }

    private var rateIsValid: Bool {
        shiftRateText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ShiftRateRules.cents(from: shiftRateText) != nil
    }

    private var effectiveRate: Int? {
        ShiftRateRules.effectiveCents(stored: ShiftRateRules.cents(from: shiftRateText),
                                      fallback: ShiftRateRules.cents(from: defaultRateText))
    }

    private var availableNames: [String] { Self.names(from: previousShifts) }

    private static func names(from shifts: [Shift]) -> [String] {
        var names = Self.namePresets
        var seen = Set(names.compactMap { ShiftRateRules.normalizedName($0) })
        for shift in shifts {
            if let name = shift.shiftName, name != Self.customChoice,
               let key = ShiftRateRules.normalizedName(name), seen.insert(key).inserted {
                names.append(name)
            }
        }
        return names
    }

    private func applySuggestedRate() {
        let previous = previousShifts.filter { candidate in
            if let shift { return candidate !== shift }
            return true
        }.map { (name: $0.shiftName, cents: $0.hourlyRateCents) }
        let cents = ShiftRateRules.suggestedCents(name: savedShiftName, previous: previous,
                                                 fallback: ShiftRateRules.cents(from: defaultRateText))
        shiftRateText = cents.map(ShiftRateRules.text(from:)) ?? ""
    }

    private var canSave: Bool {
        guard rateIsValid else { return false }
        if case .success = preview { return true }
        return false
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var adaptiveLayout: AnyLayout {
        typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
    }

    var body: some View {
        NavigationStack {
            SheetPage(title: shift == nil ? "Add Shift" : "Edit Shift") {
                previewCard
                VStack(alignment: .leading, spacing: 12) {
                    adaptiveLayout {
                        SectionTitle(title: "Shift details", icon: "calendar")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if shift == nil, let lastShift {
                            Button { copyTimes(from: lastShift) } label: {
                                Label("Use last shift", systemImage: "arrow.uturn.backward")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(minHeight: 44)
                            }
                            .buttonStyle(PressStyle())
                            .foregroundStyle(TrackerTheme.accent)
                            .accessibilityHint("Copy the previous name, rate, times and break to the selected day")
                        }
                    }
                    if shift == nil {
                        adaptiveLayout {
                            dayShortcut("Today", day: .now)
                            dayShortcut("Yesterday", day: calendar.date(byAdding: .day, value: -1, to: .now) ?? .now)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Shift name").font(.subheadline.weight(.semibold))
                        Button { showNameWheel = true } label: {
                            HStack {
                                Text(savedShiftName ?? "None")
                                    .foregroundStyle(TrackerTheme.ink)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(TrackerTheme.accent)
                                    .accessibilityHidden(true)
                            }
                            .inputSurface()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Choose shift name")
                        .accessibilityValue(savedShiftName ?? "None")
                        .accessibilityHint("Opens a scrolling wheel")
                    }
                    if selectedName == Self.customChoice {
                        TextField("Custom shift name", text: $customName)
                            .textInputAutocapitalization(.words)
                            .focused($enteringName)
                            .submitLabel(.done)
                            .inputSurface()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Hourly rate (USD)").font(.subheadline.weight(.semibold))
                        TextField("Use dashboard default", text: Binding(
                            get: { shiftRateText },
                            set: { shiftRateText = $0; rateEdited = true }
                        ))
                        .keyboardType(.decimalPad)
                        .focused($enteringRate)
                        .monospacedDigit()
                        .inputSurface(focused: enteringRate)
                        .accessibilityLabel("Hourly rate in US dollars for this shift")
                        if !rateIsValid {
                            Text("Enter a valid rate with up to two decimal places.")
                                .font(.footnote).foregroundStyle(.red)
                        } else {
                            Note(text: "This rate is saved with the shift. New shifts with the same name use the most recent shift’s rate. Leave blank to use the dashboard default.")
                        }
                    }
                    Divider()
                    dateTimePicker("Start", selection: $start)
                    dateTimePicker("End", selection: $end)
                    if shift == nil {
                        Button {
                            end = start.addingTimeInterval(8 * 3600)
                        } label: {
                            Label("Set an 8-hour shift", systemImage: "clock.arrow.circlepath")
                                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                        }
                    }
                    Note(text: "For overnight shifts, set End to the following date.")
                }
                .panel()

                VStack(alignment: .leading, spacing: 12) {
                    adaptiveLayout {
                        SectionTitle(title: "Unpaid break", icon: "cup.and.saucer")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 6) {
                            TextField("0", text: $breakText)
                                .keyboardType(.numberPad).focused($enteringBreak)
                                .monospacedDigit().multilineTextAlignment(.trailing)
                                .accessibilityLabel("Unpaid break in minutes")
                                .frame(minWidth: 50)
                            Text("min").foregroundStyle(TrackerTheme.muted).accessibilityHidden(true)
                        }
                        .inputSurface(focused: enteringBreak).frame(maxWidth: typeSize >= .xxLarge ? .infinity : 120)
                    }
                    adaptiveLayout {
                        ForEach([0, 15, 30, 60], id: \.self) { minutes in
                            choice(minutes == 0 ? "None" : "\(minutes)", selected: unpaidBreak == minutes) {
                                enteringBreak = false
                                breakText = String(minutes)
                            }
                            .accessibilityLabel("\(minutes) minutes")
                        }
                    }
                }
                .panel()
                #if DEBUG
                if shift == nil {
                    Button("Load overnight example", action: loadExample)
                        .font(.footnote.weight(.semibold)).frame(minHeight: 44)
                }
                #endif
            }
            .sheet(isPresented: $showNameWheel, onDismiss: {
                if focusCustomNameAfterWheel {
                    focusCustomNameAfterWheel = false
                    enteringName = true
                }
            }) {
                ShiftNameWheel(options: availableNames, customChoice: Self.customChoice, selection: selectedName) { choice in
                    if choice != selectedName { rateEdited = false }
                    selectedName = choice
                    focusCustomNameAfterWheel = choice == Self.customChoice
                }
            }
            .onChange(of: savedShiftName) {
                if !rateEdited { applySuggestedRate() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { enteringBreak = false; enteringRate = false; enteringName = false }
                }
            }
            .alert("Couldn’t save the shift", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your entries are still here. Please try saving again.")
            }
        }
    }

    private var previewCard: some View {
        SummaryCard {
            SummaryTitle(title: "Shift preview", icon: "clock")
            switch preview {
            case .success(let minutes):
                Text("\(ShiftCalculator.compactTime(minutes)) paid")
                    .font(.system(.title, design: .rounded).bold()).monospacedDigit()
                    .accessibilityLabel("\(ShiftCalculator.hoursLabel(minutes)) paid")
                if rateIsValid, let cents = effectiveRate {
                    let pay = ShiftRateRules.pay(minutes: minutes, cents: cents)
                    Text("\(pay, format: .currency(code: "USD")) estimated before taxes")
                        .font(.subheadline.weight(.medium))
                }
            case .failure(let error):
                if shift == nil && start == end {
                    Text("Choose an end time to preview your paid hours.")
                } else {
                    Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func dayShortcut(_ title: String, day: Date) -> some View {
        choice(title, selected: calendar.isDate(start, inSameDayAs: day)) { moveDraft(to: day) }
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.bold()).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? .white : TrackerTheme.accent)
                .background(selected ? TrackerTheme.cobalt : TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dateTimePicker(_ title: String, selection: Binding<Date>) -> some View {
        let label = Text(title).font(.subheadline.weight(.semibold)).accessibilityHidden(true)
        let date = DatePicker("\(title) date", selection: selection, displayedComponents: .date).labelsHidden()
        let time = DatePicker("\(title) time", selection: selection, displayedComponents: .hourAndMinute).labelsHidden()
        return ViewThatFits(in: .horizontal) {
            HStack { label.fixedSize(); Spacer(); date.fixedSize(); time.fixedSize() }
            VStack(alignment: .leading, spacing: 8) {
                label
                adaptiveLayout { date; time }
            }
        }
    }

    private func moveDraft(to day: Date) {
        enteringBreak = false
        _ = setDates(from: start, to: end, on: day)
    }

    private func copyTimes(from source: Shift) {
        enteringBreak = false
        guard setDates(from: source.start, to: source.end, on: start) else { return }
        breakText = String(source.unpaidBreak)
        rateEdited = true
        shiftRateText = source.hourlyRateCents.map(ShiftRateRules.text(from:)) ?? defaultRateText
        let previousName = source.shiftName ?? ""
        if previousName.isEmpty || availableNames.contains(previousName) {
            selectedName = previousName
            customName = ""
        } else {
            selectedName = Self.customChoice
            customName = previousName
        }
    }

    @discardableResult
    private func setDates(from originalStart: Date, to originalEnd: Date, on target: Date) -> Bool {
        let oldStartDay = calendar.startOfDay(for: originalStart)
        let oldEndDay = calendar.startOfDay(for: originalEnd)
        guard let offset = calendar.dateComponents([.day], from: oldStartDay, to: oldEndDay).day else {
            return false
        }

        let newStartDay = calendar.startOfDay(for: target)
        guard let newEndDay = calendar.date(byAdding: .day, value: offset, to: newStartDay),
              let newStart = clockTime(originalStart, on: newStartDay),
              let newEnd = clockTime(originalEnd, on: newEndDay) else { return false }

        start = newStart
        end = newEnd
        return true
    }

    private func clockTime(_ source: Date, on day: Date) -> Date? {
        let sourceTime = calendar.dateComponents([.hour, .minute], from: source)
        var targetTime = sourceTime
        targetTime.second = 0
        guard let match = calendar.nextDate(
            after: calendar.startOfDay(for: day).addingTimeInterval(-1),
            matching: targetTime, matchingPolicy: .nextTime,
            repeatedTimePolicy: .first, direction: .forward
        ), calendar.isDate(match, inSameDayAs: day) else { return nil }
        return match
    }

    private func save() {
        guard canSave, let unpaidBreak else { return }
        if let shift {
            shift.start = start
            shift.end = end
            shift.unpaidBreak = unpaidBreak
            shift.shiftName = savedShiftName
            shift.hourlyRateCents = ShiftRateRules.cents(from: shiftRateText)
        } else {
            let newShift = Shift(start: start, end: end, unpaidBreak: unpaidBreak)
            newShift.shiftName = savedShiftName
            newShift.hourlyRateCents = ShiftRateRules.cents(from: shiftRateText)
            context.insert(newShift)
        }

        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            showSaveError = true
        }
    }

    #if DEBUG
    private func loadExample() {
        let local = Calendar(identifier: .gregorian)
        guard let first = local.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 22)),
              let last = local.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 6)) else { return }
        enteringBreak = false
        start = first
        end = last
        breakText = "30"
    }
    #endif
}

private struct ShiftNameWheel: View {
    let options: [String]
    let customChoice: String
    let onSelect: (String) -> Void
    @State private var selection: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var wheelHeight: CGFloat = 216

    init(options: [String], customChoice: String, selection: String, onSelect: @escaping (String) -> Void) {
        self.options = options
        self.customChoice = customChoice
        self.onSelect = onSelect
        _selection = State(initialValue: selection)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Note(text: "Scroll to choose a shift name.")
                Picker("Shift name", selection: $selection) {
                    Text("None").tag("")
                    ForEach(options, id: \.self) { name in Text(name).tag(name) }
                    Text("Custom name…").tag(customChoice)
                }
                .pickerStyle(.wheel)
                .labelsHidden()
                .frame(height: wheelHeight)
                .clipped()
                .accessibilityLabel("Shift name")
                Spacer(minLength: 0)
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity)
            .background(TrackerTheme.background)
            .navigationTitle("Choose shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onSelect(selection); dismiss() }
                }
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
