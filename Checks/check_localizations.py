"""Check manually maintained translations, formatting and resource wiring."""
import json
import plistlib
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
app = root / "ShiftHoursTracker"
catalog = json.loads((app / "Localizable.xcstrings").read_text())
languages = {"es", "fr", "pt-BR", "de", "ru", "ar", "hi", "zh-Hans", "ja", "bn", "ne"}
assert catalog["sourceLanguage"] == "en"
strings = catalog["strings"]
required = {
    "Quick Duration", "Custom", "Custom duration", "Hours", "Minutes", "Apply",
    "Duration includes unpaid breaks.", "Choose at least one minute.",
    "Account & iCloud", "Email & password", "Create account", "iCloud sync",
    "Overview", "Shift name", "Quick Pay", "Log today’s shift", "Reset password",
    "Shift Name", "Hourly Rate (USD)", "Default %@/hr", "%@/hr · %@ est.",
    "%@ unpaid break", "%@ estimated before taxes", "Ends %@", "Subscribe annually",
}
# These messages are looked up dynamically in ProUpgradeView.
required.update(re.findall(r'message = "([^"]+)"', (app / "Store/ProStore.swift").read_text()))
assert required <= strings.keys(), sorted(required - strings.keys())
for key, entry in strings.items():
    assert set(entry["localizations"]) == languages, key
    for language, localization in entry["localizations"].items():
        unit = localization["stringUnit"]
        value = unit["value"]
        assert unit["state"] == "translated" and value.strip(), (key, language)
        assert value.count("%@") == key.count("%@"), (key, language, "format arguments")
        if "%@" in key:
            assert "%" not in value.replace("%@", "").replace("%%", ""), (key, language)

# Hindi and Nepali share a script and some short labels, but these instructions
# must be translated independently. Presence alone missed a copied locale.
for key in ("Reset password", "Account and iCloud", "Sync shifts with iCloud",
            "Choose a pay period", "Log today’s shift", "Sign out of your account?"):
    localized = strings[key]["localizations"]
    assert localized["hi"]["stringUnit"]["value"] != localized["ne"]["stringUnit"]["value"], key

project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
assert "Localizable.xcstrings in Resources" in project
for language in languages:
    assert f'"{language}",' in project, language
print(f"Validated {len(strings)} entries across {len(languages) + 1} languages.")

# An optional built bundle catches resources missing from the target and
# translations that compile differently from their catalog values.
if len(sys.argv) > 1:
    bundle = Path(sys.argv[1])
    for language in sorted(languages | {catalog["sourceLanguage"]}):
        path = bundle / f"{language}.lproj" / "Localizable.strings"
        compiled = plistlib.loads(path.read_bytes())
        for key, entry in strings.items():
            expected = (key if language == catalog["sourceLanguage"]
                        else entry["localizations"][language]["stringUnit"]["value"])
            assert compiled.get(key) == expected, (language, key)
    print(f"Verified compiled translations in {bundle.name}.")
