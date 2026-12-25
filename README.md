# Shift & Hours Tracker

An iPhone shift log with a pay-period dashboard, daily activity and CSV export. Shifts live in a local SwiftData store. The app uses no account, cloud sync, ads or analytics.

## Run in Xcode

Open **ShiftHoursTracker.xcodeproj**, choose the **ShiftHoursTracker** scheme and select an iPhone simulator with iOS 17 or later. Press **Command-R**. To run on a physical device, select your development team in Signing & Capabilities. Keep the existing bundle identifier when testing an upgrade with saved shifts.

## Using the app

- Tap the date below **Shift & Hours** to select this week, custom dates or a recurring schedule. For weekly or two-week schedules, set a known period start, then use the arrows to move between periods.
- The overview shows paid hours, unpaid breaks and shift count until you tap **Set hourly rate**. With a rate set, the card shows estimated earnings, paid hours and shift count. Tap the rate to edit it or clear it. One USD rate applies to all displayed hours, including past shifts. Estimates use straight time before taxes and deductions.
- **Add Shift** supports presets, custom names, yesterday, copying the last shift and optional break shortcuts. For overnight shifts, set End to the following date. Only Save writes the draft.
- Tap a chart bar for the day's paid hours. Longer ranges show up to seven days at a time. The chart uses the same scale throughout a period. Short ranges and large text use labeled rows.
- Tap a shift to edit it. Swipe left or long-press to delete with confirmation. **Export CSV** saves the selected period's timestamps, breaks, paid minutes and totals. Estimates are included when a valid rate is set.
- **Pro** is a one-time purchase for recurring pay periods, Quick Pay and CSV export. Shift logging, this week, custom dates, basic totals and reminders remain free. Use **Pro & purchases** to restore a previous purchase.
- **Quick Pay** calculates a separate estimate without changing saved shifts or the dashboard rate. Optional weekly overtime applies 1.5× after 40 hours for one workweek.
- The bell opens local reminders. Only selected days without a saved shift starting that day receive a reminder. Reopen the app at least every four weeks and after changing time zones to refresh scheduling.

The final date of a period is inclusive. Each shift counts on its start day, including overnight shifts. Elapsed time accounts for daylight saving transitions.

## Verification

Run the Foundation checks from the project folder on a Mac.

```sh
swiftc ShiftHoursTracker/ShiftCalculator.swift Checks/main.swift -o /tmp/shift-hours-checks
/tmp/shift-hours-checks
```

These checks cover duration and rate validation, rounding, daylight saving, recurring boundaries, daily activity and Quick Pay. The shared scheme has no XCTest target.

### Simulator checks with sample data

1. Set a rate of $20. Open **Add Shift** and choose **Load overnight example** in Debug. Expect 7h 30m and $150 before taxes. Save and select Dec 10–11, 2026 under Custom dates.
2. Reopen the same range after relaunch. Edit the break to 60 minutes. Expect 7h and $140 after saving. Export and confirm 420 paid minutes in the total row.
3. Try an end before the start and a break longer than the shift. Save should stay disabled. Set Through before From and check the dashboard hides invalid totals.
4. In Quick Pay enter 42.5 hours at $20 with weekly overtime. Expect $875. The dashboard should be unchanged.
5. Swipe to delete the sample, cancel once, then confirm deletion. Verify it stays deleted after relaunch.

## Source map

- **ContentView.swift** coordinates the query, selected period, sheets and shift actions.
- **Design/** provides adaptive colors, typography, panels and button styles.
- **Dashboard/** contains the earnings card, activity chart and history cards.
- **ShiftEditor.swift** handles new and existing shift drafts.
- **Pay/** contains period settings, rate editing and Quick Pay.
- **Reminders/** handles notification settings and scheduling. **Export/** creates CSV documents.
- **Shift.swift**, **ShiftCalculator.swift** and **ShiftHoursTrackerApp.swift** define persistence, calculations and startup recovery.


## Configure Shift & Hours Pro

The app uses StoreKit 2 for the non-consumable product `com.shiftandhours.tracker.pro`. The price shown in the app comes from StoreKit. The suggested US price is $6.99, subject to the price points available in App Store Connect.

1. In App Store Connect, create the app with the same bundle identifier as the signed Xcode target. If you change the bundle identifier, use the identifier registered for your app.
2. In **Monetization > In-App Purchases**, create a **Non-Consumable** with product ID `com.shiftandhours.tracker.pro`. Add its display name, description, price and review screenshot.
3. Accept the Paid Apps Agreement and complete the required tax and banking information in App Store Connect.
4. Test on an iPhone with a sandbox Apple Account or a TestFlight build. Confirm the localized price loads, purchase unlocks all three Pro tools, relaunch retains access, and Restore Purchases restores access. Test cancellation and an unavailable product as well.
5. Submit the in-app purchase with the app version for review. Product availability and approval are managed in App Store Connect.

The StoreKit code verifies transactions and listens for updates. No purchase is simulated or unlocked when the product is unavailable. Existing shift records remain accessible without Pro.
