import SwiftData
import SwiftUI

struct ShiftEditor: View {
    // SHIFT_NAMES_V1
    private static let namePresets = ["A", "B", "C", "D", "Weekday", "Weekend", "Morning", "Evening", "Night"]
    @State private var showNameWheel = false
    @State private var focusCustomNameAfterWheel = false
    @State private var name: String
    @State private var shiftRateText: String
    private let history: ShiftRateRules.History
    private let defaultCents: Int?

    private var savedShiftName: String? { ShiftRateRules.cleanName(name) }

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
    private let lastShift: Shift?

    init(shift: Shift?, rateText: String, lastShift: Shift? = nil, previousShifts: [Shift] = []) {
        self.shift = shift
        _name = State(initialValue: shift?.shiftName ?? "")
        self.lastShift = lastShift
        defaultCents = ShiftRateRules.cents(from: rateText)
        history = ShiftRateRules.History(presets: Self.namePresets, entries: previousShifts.map {
            (name: $0.shiftName, cents: $0.hourlyRateCents, date: $0.rateUpdatedAt ?? $0.start)
        })
        let initialRate = shift?.hourlyRateCents ?? defaultCents
        _shiftRateText = State(initialValue: initialRate.map { ShiftRateRules.inputText(from: $0) } ?? "")
        let now = Date.now
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        _start = State(initialValue: shift?.start ?? minute)
        _end = State(initialValue: shift?.end ?? minute)
        _breakText = State(initialValue: shift.map { $0.unpaidBreak.formatted(.number.grouping(.never)) } ?? 0.formatted())
    }

    private var unpaidBreak: Int? {
        Int(ShiftCalculator.numericInput(breakText))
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
        guard rateIsValid else { return nil }
        return ShiftRateRules.effectiveCents(stored: ShiftRateRules.cents(from: shiftRateText),
                                             fallback: defaultCents)
    }

    private func changeName(_ value: String) {
        let key = ShiftRateRules.normalizedName(value)
        let previousKey = ShiftRateRules.normalizedName(name)
        name = value
        guard key != previousKey else { return }
        // Returning to an existing record's name must recover its own historical
        // rate, even if a later shift with that name now pays more.
        let cents: Int?
        if let shift, key == ShiftRateRules.normalizedName(shift.shiftName) {
            cents = shift.hourlyRateCents ?? defaultCents
        } else {
            cents = history.suggestedCents(for: value, fallback: defaultCents)
        }
        shiftRateText = cents.map { ShiftRateRules.inputText(from: $0) } ?? ""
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
                    nameAndRate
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
                            choice(minutes == 0 ? "None" : minutes.formatted(), selected: unpaidBreak == minutes) {
                                enteringBreak = false
                                breakText = minutes.formatted()
                            }
                            .accessibilityLabel(TrackerDuration.spoken(minutes))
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
                ShiftNameWheel(options: history.names, name: savedShiftName) { choice in
                    switch choice {
                    case .unnamed: changeName("")
                    case .named(let value): changeName(value)
                    case .custom:
                        changeName("")
                        focusCustomNameAfterWheel = true
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    if enteringRate {
                        Button("Clear") { shiftRateText = "" }
                            .accessibilityLabel("Clear shift rate")
                            .disabled(shiftRateText.isEmpty)
                    }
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

    private var nameAndRate: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Shift Name").font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    TextField("Enter a name or choose one", text: Binding(get: { name }, set: changeName))
                        .accessibilityLabel("Shift Name")
                        .accessibilityIdentifier("shiftName")
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($enteringName)
                        .submitLabel(.next)
                        .onSubmit { enteringRate = true }
                    Button {
                        enteringName = false
                        enteringRate = false
                        enteringBreak = false
                        showNameWheel = true
                    } label: {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(TrackerTheme.accent)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Choose shift name")
                    .accessibilityValue(savedShiftName.map(ShiftNameLabels.text) ?? Text("None"))
                    .accessibilityHint("Opens a scrolling wheel")
                }
                .inputSurface(focused: enteringName)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Hourly Rate (USD)").font(.subheadline.weight(.semibold))
                HStack(spacing: 8) {
                    Text("$").foregroundStyle(TrackerTheme.muted).accessibilityHidden(true)
                    TextField("", text: $shiftRateText, prompt: Text(LocalizedStringKey(defaultCents == nil ? "Enter rate" : "Use default")))
                        .keyboardType(.decimalPad)
                        .focused($enteringRate)
                        .font(.headline.monospacedDigit())
                        .accessibilityLabel("Hourly Rate (USD)")
                        .accessibilityIdentifier("shiftRate")
                    Text("/ hr").font(.subheadline).foregroundStyle(TrackerTheme.muted).accessibilityHidden(true)
                }
                .inputSurface(focused: enteringRate)
                if !rateIsValid {
                    Text("Enter a rate with up to two decimal places.")
                        .font(.footnote).foregroundStyle(.red)
                } else {
                    Note(text: rateHint)
                }
            }
        }
    }

    private var rateHint: String {
        guard let cents = effectiveRate else { return "No rate set. You can still save hours." }
        if shiftRateText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return String(format: NSLocalizedString("Uses the dashboard default of $%@/hr.", comment: "Default hourly rate"), ShiftRateRules.inputText(from: cents))
        }
        if let shift, savedShiftName == shift.shiftName, shift.hourlyRateCents == cents {
            return "Saved with this shift. Other shifts won’t change."
        }
        if history.savedRate(for: name) == cents { return "Last rate for this name. Edit it for this shift." }
        if defaultCents == cents { return "Dashboard default. Edit it for this shift." }
        return "This rate applies only to this shift."
    }

    private var previewCard: some View {
        SummaryCard {
            SummaryTitle(title: "Shift preview", icon: "clock")
            switch preview {
            case .success(let minutes):
                Text(verbatim: TrackerDuration.paid(minutes))
                    .font(.system(.title, design: .rounded).bold()).monospacedDigit()
                    .accessibilityLabel(TrackerDuration.paid(minutes, spoken: true))
                if rateIsValid, let cents = effectiveRate {
                    let pay = ShiftRateRules.pay(minutes: minutes, cents: cents)
                    let amount = pay.formatted(.currency(code: "USD"))
                    Text("\(amount) estimated before taxes")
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
            Text(LocalizedStringKey(title)).font(.subheadline.bold()).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? .white : TrackerTheme.accent)
                .background(selected ? TrackerTheme.cobalt : TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dateTimePicker(_ title: String, selection: Binding<Date>) -> some View {
        let label = Text(LocalizedStringKey(title)).font(.subheadline.weight(.semibold)).accessibilityHidden(true)
        let date = DatePicker(LocalizedStringKey(title == "Start" ? "Start date" : "End date"), selection: selection, displayedComponents: .date).labelsHidden()
        let time = DatePicker(LocalizedStringKey(title == "Start" ? "Start time" : "End time"), selection: selection, displayedComponents: .hourAndMinute).labelsHidden()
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
        breakText = source.unpaidBreak.formatted(.number.grouping(.never))
        name = source.shiftName ?? ""
        shiftRateText = (source.hourlyRateCents ?? defaultCents).map { ShiftRateRules.inputText(from: $0) } ?? ""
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
        let record = shift ?? Shift(start: start, end: end, unpaidBreak: unpaidBreak)
        if record.hourlyRateCents != effectiveRate ||
            ShiftRateRules.normalizedName(record.shiftName) != ShiftRateRules.normalizedName(savedShiftName) {
            record.rateUpdatedAt = .now
        }
        record.start = start
        record.end = end
        record.unpaidBreak = unpaidBreak
        record.shiftName = savedShiftName
        record.hourlyRateCents = effectiveRate
        if shift == nil { context.insert(record) }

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
        breakText = 30.formatted()
    }
    #endif
}

private struct ShiftNameWheel: View {
    let options: [String]
    enum Choice: Hashable {
        case unnamed, named(String), custom
    }
    let onSelect: (Choice) -> Void
    @State private var selection: Choice
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var wheelHeight: CGFloat = 216

    init(options: [String], name: String?, onSelect: @escaping (Choice) -> Void) {
        let match = options.first { ShiftRateRules.normalizedName($0) == ShiftRateRules.normalizedName(name) }
        var choices = options
        if match == nil, let name { choices.append(name) }
        self.options = choices
        self.onSelect = onSelect
        _selection = State(initialValue: (match ?? name).map(Choice.named) ?? .unnamed)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Note(text: "Scroll to choose a shift name.")
                Picker("Shift name", selection: $selection) {
                    Text("None").tag(Choice.unnamed)
                    ForEach(options, id: \.self) { name in ShiftNameLabels.text(name).tag(Choice.named(name)) }
                    Text("Custom name…").tag(Choice.custom)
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

// Display translated presets without changing stored names or rate matching.
enum ShiftNameLabels {
    private static let presets = ["A", "B", "C", "D", "Weekday", "Weekend", "Morning", "Evening", "Night"]
    static func text(_ name: String) -> Text {
        presets.contains(name) ? Text(LocalizedStringKey(name)) : Text(verbatim: name)
    }
}
