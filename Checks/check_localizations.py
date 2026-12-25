"""Validate the manually maintained string catalog and Xcode resource wiring."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
catalog = json.loads((root / "ShiftHoursTracker/Localizable.xcstrings").read_text())
languages = {"es", "fr", "pt-BR", "de", "ru", "ar", "hi", "zh-Hans", "ja", "bn", "ne"}
assert catalog["sourceLanguage"] == "en"
strings = catalog["strings"]
assert {"Account & iCloud", "Email & password", "Create account", "iCloud sync",
        "Overview", "Shift name", "Quick Pay", "Log today’s shift"} <= strings.keys()
for key, entry in strings.items():
    assert set(entry["localizations"]) == languages, key
    for language, localization in entry["localizations"].items():
        unit = localization["stringUnit"]
        assert unit["state"] == "translated" and unit["value"].strip(), (key, language)
project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
assert "Localizable.xcstrings in Resources" in project
for language in languages:
    assert f'"{language}",' in project, language
print(f"Validated {len(strings)} entries across {len(languages) + 1} languages.")
