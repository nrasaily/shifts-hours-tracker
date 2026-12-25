"""Check project wiring without requiring Xcode. This does not compile Swift."""
from pathlib import Path
import plistlib
import re

root = Path(__file__).resolve().parents[1]
project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
definitions = re.findall(r"^\s*([A-F0-9]{24})(?: /\*.*?\*/)? = \{", project, re.M)
assert len(definitions) == len(set(definitions)), "Duplicate project object IDs"
objects = set(definitions)
references = set(re.findall(r"\b[A-F0-9]{24}\b", project))
assert references <= objects, f"Undefined project references: {references - objects}"

for name in ("AccountService.swift", "AccountSettingsView.swift", "CloudSyncSettings.swift"):
    assert (root / "ShiftHoursTracker/Account" / name).is_file()
    assert f"{name} in Sources" in project
for name in ("FirebaseCore", "FirebaseAuth", "GoogleSignIn", "GoogleSignInSwift"):
    assert f"{name} in Frameworks" in project
    assert re.search(rf"productName = {name};", project)

info = plistlib.loads((root / "ShiftHoursTracker/Account/AccountInfo.plist").read_bytes())
assert info["ShiftCloudKitContainer"] == "$(SHIFT_CLOUDKIT_CONTAINER)"
assert info["CFBundleURLTypes"][0]["CFBundleURLSchemes"] == ["$(GOOGLE_REVERSED_CLIENT_ID)"]
privacy = plistlib.loads((root / "ShiftHoursTracker/PrivacyInfo.xcprivacy").read_bytes())
assert privacy["NSPrivacyTracking"] is False
assert len(privacy["NSPrivacyCollectedDataTypes"]) >= 3
assert project.count("INFOPLIST_FILE = ShiftHoursTracker/Account/AccountInfo.plist;") == 2
print("Account project wiring, plist files and privacy declarations passed.")
