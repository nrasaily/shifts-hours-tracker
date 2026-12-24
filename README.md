# Shift Hours Tracker

A standalone SwiftUI dashboard for tracking shifts, paid hours and estimated earnings.

## Integrating into Xcode

Add `ShiftTrackerUI/ShiftDashboardView.swift` to your iOS app target and present `ShiftDashboardView()` from your app's root view.

The dashboard uses its own local UserDefaults storage. Connect it to the existing app's SwiftData model before using it with an existing shift database. Earnings are estimates at the entered hourly rate. The over-40-hours indicator does not calculate overtime premiums.

The source has not been compiled in Xcode in this workspace.
