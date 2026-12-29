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
assert "understandsSharedLog" in account and account.count("!understandsSharedLog") >= 3
assert "Signing out does not hide or delete the shift log on this device." in account
assert "Shift records are shared by app sign-ins on this device." in account
assert "shift-data isolation or access-control boundary" in readme
assert "$10.99" in readme and "$6.99" not in readme
assert "product.displayPrice" in paywall
assert info["ShiftPrivacyPolicyURL"] == "$(SHIFT_PRIVACY_POLICY_URL)"
assert project.count('SHIFT_PRIVACY_POLICY_URL = "";') == 2
assert "ReleaseLinks.privacyPolicy" in account and "ReleaseLinks.privacyPolicy" in paywall
assert 'url.scheme?.lowercased() == "https"' in paywall
for key in ("Display name", "Display name (optional)", "Edit name", "Use a name with 1–80 characters.",
            "Welcome, %@", "Privacy Policy",
            "I understand that signing in does not switch shift logs.",
            "Signing out does not hide or delete the shift log on this device."):
    assert key in catalog, key
assert (root / "PRIVACY_POLICY.md").is_file()
assert (root / "RELEASE_READINESS.md").is_file()
print("Profile, shared-log warning, release configuration and privacy link source checks passed.")
