"""Check subscription wiring and disclosures. Real purchases require StoreKit testing."""
from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
store = (root / "ShiftHoursTracker/Store/ProStore.swift").read_text()
paywall = (root / "ShiftHoursTracker/Store/ProUpgradeView.swift").read_text()
catalog = json.loads((root / "ShiftHoursTracker/Localizable.xcstrings").read_text())
assert 'static let productID = "com.shiftandhours.tracker.pro.annual"' in store
assert 'static let lifetimeProductID = "com.shiftandhours.tracker.pro"' in store
assert "candidate.type == .autoRenewable" in store
assert "period.unit == .year, period.value == 1" in store
assert "transaction.productType == .nonConsumable" in store
assert "Transaction.currentEntitlements" in store and "Transaction.updates" in store
assert "transaction.revocationDate == nil" in store
assert "product.displayPrice" in paywall
assert "Renews automatically each year" in paywall
assert "Restore Purchases" in paywall and "Manage subscription" in paywall
for key in ("Annual subscription", "Subscribe annually", "Manage subscription",
            "Renews automatically each year until canceled in Apple Account settings."):
    assert key in catalog["strings"], key
print("Annual subscription wiring, legacy access and paywall checks passed.")
