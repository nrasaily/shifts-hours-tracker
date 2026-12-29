import Foundation

let selected = ShiftAssistantSnapshot(label: "Selected period", minutes: 480, shiftCount: 1, estimatedPay: 160)
let week = ShiftAssistantSnapshot(label: "This week", minutes: 960, shiftCount: 2, estimatedPay: 320)
let month = ShiftAssistantSnapshot(label: "This month", minutes: 2400, shiftCount: 5, estimatedPay: 800)
func reply(_ question: String) -> String? {
    ShiftAssistantRules.reply(to: question, selected: selected, week: week, month: month)
}
precondition(reply("How many hours did I work this week?") == week.summary)
precondition(reply("How much did I earn this month?") == month.summary)
precondition(reply("Summarize the selected period.") == selected.summary)
precondition(reply("How much did I earn last month?") != month.summary)
precondition(reply("Compare this week and this month total") != month.summary)
precondition(reply("How do I add an overnight shift?")?.contains("following date") == true)
precondition(reply("How do I export CSV?")?.contains("Pro") == true)
precondition(reply("How do I set a reminder?")?.contains("bell") == true)
precondition(reply("Tell me a story") == nil)
let missing = ShiftAssistantSnapshot(label: "This week", minutes: 60, shiftCount: 1, estimatedPay: nil)
precondition(missing.summary.contains("missing an hourly rate"))
precondition(ShiftAssistantRules.reply(to: "How much did I earn this week?", selected: nil, week: nil, month: nil)?.contains("unavailable") == true)
print("Shift Assistant exact-period and FAQ checks passed.")
