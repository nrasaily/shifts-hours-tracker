"""Static checks only; compile and execute Swift tests in Xcode on a Mac."""
from pathlib import Path
root = Path(__file__).resolve().parents[1]
engine = (root / "ShiftHoursTracker/Assistant/ShiftAssistant.swift").read_text()
view = (root / "ShiftHoursTracker/Assistant/ShiftAssistantView.swift").read_text()
overview = (root / "ShiftHoursTracker/ContentView.swift").read_text()
project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
assert '#if canImport(FoundationModels)' in engine
assert '#available(iOS 26.0, macOS 26.0, *)' in engine
assert 'SystemLanguageModel.default.availability' in engine
assert 'session.respond(to: question)' in engine
assert 'URLSession' not in engine and 'Firebase' not in engine
assert 'ShiftRateRules.total(' in overview and 'assistantSnapshot' in overview
assert 'ShiftAssistantRules.reply(' in view and 'ShiftAssistantModel.appHelp(for: clean)' in view
assert 'request?.cancel()' in view
assert 'context.save' not in view and 'modelContext' not in view
for name in ("ShiftAssistant.swift", "ShiftAssistantView.swift"):
    assert project.count(f"{name} in Sources") == 2
assert "IPHONEOS_DEPLOYMENT_TARGET = 17.0;" in project
print("Assistant target wiring, local-only model, read-only data access and fallback configuration passed.")
