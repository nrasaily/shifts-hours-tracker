"""Static account-isolation and non-destructive migration source checks (not a Swift build)."""
from pathlib import Path
import hashlib

root = Path(__file__).resolve().parents[1]
app = root / "ShiftHoursTracker"
ledger = (app / "Account/AccountLedger.swift").read_text()
entry = (app / "ShiftHoursTrackerApp.swift").read_text()
editor = (app / "ShiftEditor.swift").read_text()
overview = (app / "ContentView.swift").read_text()
account = (app / "Account/AccountSettingsView.swift").read_text()
model = (app / "Shift.swift").read_bytes()
# Snapshot the ORIGINAL model. No field was added to the legacy store schema.
assert hashlib.sha1(b"blob " + str(len(model)).encode() + b"\0" + model).hexdigest() == "c8b9e10e645882d8cdc67887d79837b856c884e1"
assert "SHA256.hash" in ledger and 'project + "\\u{0}" + uid' in ledger
assert "accounts" not in ledger.split("func scopeKey")[1].split("static func")[0]
assert 'appendingPathComponent("shifts.store")' in ledger and 'appendingPathComponent("guest.store")' in ledger
assert "session.uid == account.user?.uid, session.isCurrent" in entry
assert ".defaultAppStorage(session.defaults)" in entry
assert "session?.deactivate()" in ledger and "session = nil" in ledger
assert "allowsSave: false" in ledger and "origin" in ledger
assert "LegacyImportReceipt" in ledger and "target.insert(LegacyImportReceipt" in ledger
assert "writeClaim(LegacyImportClaim(owner: key, completed: false))" in ledger
assert "writeClaim(LegacyImportClaim(owner: key, completed: true))" in ledger
assert "target.rollback()" in ledger
assert "removeItem(" not in ledger and "delete(" not in ledger
assert "try ledger?.markChanged(record, in: context)" in editor
assert "try ledger?.markDeleted(shift, in: context)" in overview
assert "Copy original shifts to this account?" in account
assert "Guest shifts stay separate" in account
print("Account-scope routing, original schema identity and copy-only migration wiring passed.")
