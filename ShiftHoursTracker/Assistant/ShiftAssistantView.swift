import SwiftUI

struct ShiftAssistantView: View {
    @Environment(\.dismiss) private var dismiss
    let selected: ShiftAssistantSnapshot?
    let week: ShiftAssistantSnapshot?
    let month: ShiftAssistantSnapshot?
    @State private var question = ""
    @State private var answer: String?
    @State private var askedQuestion: String?
    @State private var busy = false
    @State private var request: Task<Void, Never>?

    private let suggestions = [
        "How many hours did I work this week?",
        "How much did I earn this month?",
        "Summarize the selected period.",
        "How do I add an overnight shift?",
        "How do I export CSV?"
    ]

    var body: some View {
        NavigationStack {
            SheetPage(title: "Shift Assistant") {
                SummaryCard {
                    SummaryTitle(title: "Ask about your shifts", icon: "sparkles")
                    Text(ShiftAssistantModel.isAvailable ? "On-device AI and exact shift totals" : "Built-in help and exact shift totals")
                        .font(.subheadline)
                    Text("Your questions are not sent to an external AI service. Earnings come from your saved shift totals, not AI estimates.")
                        .font(.footnote)
                }

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button { ask(suggestion) } label: {
                            HStack(alignment: .top) {
                                Text(verbatim: suggestion)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.forward").accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                            .foregroundStyle(TrackerTheme.accent)
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                    }
                }
                .panel()

                VStack(alignment: .leading, spacing: 12) {
                    TextField("Ask a simple question", text: $question, axis: .vertical)
                        .lineLimit(1...4)
                        .textInputAutocapitalization(.sentences)
                        .disabled(busy)
                    Button { ask(question) } label: {
                        Label("Ask", systemImage: "arrow.up.circle.fill")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(TrackerTheme.cobalt)
                    .disabled(busy || question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || question.count > 500)
                }
                .panel()

                if busy { ProgressView("Preparing your answer…") }
                if let answer {
                    VStack(alignment: .leading, spacing: 10) {
                        if let askedQuestion {
                            Text(verbatim: askedQuestion).font(.subheadline.weight(.semibold))
                        }
                        Text(verbatim: answer)
                            .font(.body)
                            .textSelection(.enabled)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                    .panel()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onDisappear { request?.cancel() }
        }
    }

    @MainActor
    private func ask(_ input: String) {
        let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !busy, !clean.isEmpty, clean.count <= 500 else { return }
        askedQuestion = clean
        question = ""
        answer = nil
        if let exact = ShiftAssistantRules.reply(to: clean, selected: selected, week: week, month: month) {
            answer = exact
            return
        }
        busy = true
        request = Task { @MainActor in
            let result = await ShiftAssistantModel.appHelp(for: clean)
            if !Task.isCancelled { answer = result }
            busy = false
        }
    }
}
