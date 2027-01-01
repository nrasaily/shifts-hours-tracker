"""Static sync client and rules wiring checks. Actual rules tests run separately."""
from pathlib import Path
import plistlib
import json
root = Path(__file__).resolve().parents[1]
app = root / "ShiftHoursTracker"
sync = (app / "Account/AccountSync.swift").read_text()
ledger = (app / "Account/AccountLedger.swift").read_text()
view = (app / "Account/AccountSyncView.swift").read_text()
service = (app / "Account/AccountService.swift").read_text()
project = (root / "ShiftHoursTracker.xcodeproj/project.pbxproj").read_text()
rules = (root / "firestore.rules").read_text()
assert "FirebaseFirestore in Frameworks" in project
for name in ("AccountSync.swift", "AccountSyncView.swift"):
    assert project.count(f"{name} in Sources") == 2
assert "MemoryCacheSettings" in sync
assert "getDocuments(source: .server)" in sync
assert "runTransaction(with: nil" in sync and "expected == revision" in sync
assert "wire.operationID == item.operationID" in sync
assert "remote[item.recordID] == nil" in sync and "throw AccountSyncFailure.remoteMissing" in sync
assert "item.remoteConflict = try JSONEncoder().encode(wire)" in sync
assert "LedgerConflictArchive" in ledger and "context.insert(LedgerConflictArchive" in sync
assert "context.rollback()" in sync and "Task.checkCancellation()" in sync
assert "try requireCurrent(context)" in sync
assert "syncEnabled = uid != nil && defaults.bool" in ledger
assert "accountSyncEnabled" in sync and "Sync now" in view
assert service.count("try await AccountCloud.purgeForDeletion(uid: user.uid)") == 3
assert "request.auth.uid == uid" in rules and "allow delete: if owner(uid) && retiring(uid)" in rules
assert "request.resource.data.revision == resource.data.revision + 1" in rules
assert "match /{document=**} { allow read, write: if false; }" in rules
assert json.loads((root / "firebase.json").read_text())["firestore"]["rules"] == "firestore.rules"
privacy = plistlib.loads((app / "PrivacyInfo.xcprivacy").read_bytes())
declared = {r["NSPrivacyCollectedDataType"] for r in privacy["NSPrivacyCollectedDataTypes"]}
assert {"NSPrivacyCollectedDataTypeOtherUserContent", "NSPrivacyCollectedDataTypeOtherFinancialInfo"} <= declared
print("Sync transaction, offline queue, conflict archive, owner access, deletion and manifest wiring passed.")
