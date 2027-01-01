"""Source/configuration checks only. These do not build Swift or perform live auth."""
from pathlib import Path
import json
import plistlib

root = Path(__file__).resolve().parents[1]
app = root / "ShiftHoursTracker"
service = (app / "Account/AccountService.swift").read_text()
account = (app / "Account/AccountSettingsView.swift").read_text()
overview = (app / "ContentView.swift").read_text()
paywall = (app / "Store/ProUpgradeView.swift").read_text()
project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
info = plistlib.loads((app / "Account/AccountInfo.plist").read_bytes())
catalog = json.loads((app / "Localizable.xcstrings").read_text())["strings"]
readme = (root / "README.md").read_text()

assert "user.displayName" in service and "user.providerData.map" in service
assert "createProfileChangeRequest()" in service and "try await change.commitChanges()" in service
assert "createdNeedsAttention" in service and "createdNeedsAttention" in account
assert "user = nil" in service
assert "account.user?.uid" in account and "newAccountName = " in account
assert "account.displayName" in account and "account.displayName" in overview
assert 'Text("Welcome, \\(name)")' in overview
assert ".foregroundStyle(.red)" in account
assert "PhoneAuthProvider" not in service
assert "Each signed-in account has its own shift log and settings." in account
assert "Your account shifts are kept and will not appear in the signed-out guest log." in account
assert "Separate local account stores" in readme
assert "$10.99" in readme and "$6.99" not in readme
assert "product.displayPrice" in paywall
assert info["ShiftPrivacyPolicyURL"] == "$(SHIFT_PRIVACY_POLICY_URL)"
assert project.count('SHIFT_PRIVACY_POLICY_URL = "";') == 2
assert "ReleaseLinks.privacyPolicy" in account and "ReleaseLinks.privacyPolicy" in paywall
assert 'url.scheme?.lowercased() == "https"' in paywall
for key in ("Display name", "Display name (optional)", "Edit name", "Use a name with 1–80 characters.",
            "Welcome, %@", "Privacy Policy",
            "Each signed-in account has its own shift log and settings. Guest shifts stay separate.",
            "Your account shifts are kept and will not appear in the signed-out guest log."):
    assert key in catalog, key
assert (root / "PRIVACY_POLICY.md").is_file()
assert (root / "RELEASE_READINESS.md").is_file()
print("Profile, account storage messaging, release configuration and privacy link source checks passed.")
