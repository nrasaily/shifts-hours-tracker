# Shift & Hours Tracker v1

A local iPhone app for recording shifts and comparing paid time with a pay stub. No login, cloud sync, ads, or purchases.

## Run it on your Mac

1. Unzip the download, then double-click **ShiftHoursTracker.xcodeproj**.
2. Select the **ShiftHoursTracker** scheme and an **iPhone simulator** running iOS 17 or later in the toolbar.
3. Press **Command-R**. Simulator builds do not require configuring a signing team. Running on a physical iPhone may require selecting your Apple developer team in Signing & Capabilities and using a bundle identifier unique to you.

## Test it in the simulator

- **Overnight:** Enter an hourly rate of **20**. Tap **+** and **Load overnight example**. Expect **7 hours 30 minutes** and **$150.00**. The Debug example uses Dec. 10 at 10 p.m. through Dec. 11 at 6 a.m. in the simulator's local time zone; it does not save anything until you tap Save.
- **Save and reopen:** Tap **Save**. Use **Custom dates** and select Dec. 10–11, 2026 if the sample isn't in This week. Close and relaunch the app; the shift should still appear when you open the same date range.
- **Edit:** Tap the saved shift and change unpaid break to **60**. Expect **7 hours** and **$140.00** after saving.
- **Reject bad inputs:** In the editor, set End before Start or make the break longer than the shift. Save should be disabled. In Custom dates, set Through before From; the totals should be replaced by a date error.
- **Delete:** Swipe left on the shift, tap Delete, and confirm. Reopen the app and confirm the shift is gone.

## How it works

- **ContentView.swift:** Weekly or custom pay-period totals, hourly rate, shift list, and deletion confirmation.
- **ShiftEditor.swift:** Add and edit shifts, validate inputs, and preview paid time.
- **Shift.swift:** SwiftData record for one shift. The app explicitly uses local storage rather than CloudKit.
- **ShiftCalculator.swift:** Plain Swift/Foundation for minute math, pay estimates, and date boundaries.
- **ShiftHoursTrackerApp.swift:** Opens the local database and shows a recovery message if the store cannot open.

Date ranges include the entire final day. A shift counts in the period containing its start date; it isn't split at midnight or a pay-period boundary. Hours use elapsed time so a clock change affects the result. The app applies one current rate to the full displayed period. The estimate is straight-time gross pay, not an overtime or paycheck calculation.

Optional command-line checks on a Mac, from this folder:

    swiftc ShiftHoursTracker/ShiftCalculator.swift Checks/main.swift -o /tmp/shift-hours-checks
    /tmp/shift-hours-checks

Source and project files were packaged and checked structurally. The Xcode build, Swift executable checks, and simulator acceptance checks still need to be run on a Mac.
