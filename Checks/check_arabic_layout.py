"""Check Arabic catalog encoding and RTL-sensitive layout conventions."""
import json
import unicodedata
from pathlib import Path

root = Path(__file__).resolve().parents[1]
catalog = json.loads((root / "ShiftHoursTracker/Localizable.xcstrings").read_text())
for key, entry in catalog["strings"].items():
    value = entry["localizations"]["ar"]["stringUnit"]["value"]
    assert not any(
        unicodedata.category(c) == "Cf"
        or 0xFB50 <= ord(c) <= 0xFDFF
        or 0xFE70 <= ord(c) <= 0xFEFF
        for c in value
    ), f"Unexpected direction control or presentation form in {key}"
heading = (root / "ShiftHoursTracker/ContentView.swift").read_text()
assert '.tracking(layoutDirection == .rightToLeft ? 0 : 1.5)' in heading
for name in ("ContentView.swift", "Dashboard/ActivityChart.swift"):
    source = (root / "ShiftHoursTracker" / name).read_text()
    assert '"chevron.backward"' in source and '"chevron.forward"' in source, name
print("Arabic encoding, tracking and directional navigation checks passed.")
