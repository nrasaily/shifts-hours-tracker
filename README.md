# Shift & Hours Tracker

An iPhone shift log with a pay-period dashboard, daily activity and CSV export. Shifts live in a SwiftData store. Optional Firebase sign-in and opt-in iCloud sync can be configured by the developer. The app does not include ads or Google Analytics.

## Run in Xcode

Open **ShiftHoursTracker.xcodeproj**, choose the **ShiftHoursTracker** scheme and select an iPhone simulator with iOS 17 or later. Press **Command-R**. To run on a physical device, select your development team in Signing & Capabilities. Keep the existing bundle identifier when testing an upgrade with saved shifts.

## Using the app

- Tap the date below **Shift & Hours** to select this week, custom dates or a recurring schedule. For weekly or two-week schedules, set a known period start, then use the arrows to move between periods.
- In **Add Shift** or **Edit Shift**, type any **Shift Name** or tap the arrows to open the scrolling wheel and choose a name. Tap **Done** to confirm or **Cancel** to keep the draft. **Hourly Rate (USD)** appears immediately below. New names start at the dashboard default. A familiar name recalls its most recently saved rate, even if the shift was backdated. Matching ignores case and extra spaces.
- Saving a shift stores its rate in cents. Leaving the field blank uses the current dashboard default, if available. Changing that default only affects shifts without a saved rate. Each shift’s straight-time estimate is rounded to cents before summing. The dashboard and CSV omit the earnings total if any paid time has no rate.
- **Add Shift** supports presets, custom names, yesterday, copying the last shift and optional break shortcuts. For overnight shifts, set End to the following date. Only Save writes the draft.
- Tap a chart bar for the day's paid hours. Longer ranges show up to seven days at a time. The chart uses the same scale throughout a period. Short ranges and large text use labeled rows.
- Tap a shift to edit it. Swipe left or long-press to delete with confirmation. **Export CSV** saves the selected period's timestamps, breaks, paid minutes and totals. Each row includes its effective rate and estimate. The total matches the dashboard when all shifts have a rate.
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

To check migration, persistence, independent edits and CSV export against a temporary SwiftData store, run the following on a Mac with Xcode.

```sh
swiftc ShiftHoursTracker/ShiftCalculator.swift ShiftHoursTracker/Shift.swift ShiftHoursTracker/Export/PeriodCSV.swift Checks/Store/main.swift -o /tmp/shift-store-checks
/tmp/shift-store-checks
```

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
- **ShiftEditor.swift** handles new and existing shift drafts, including the rate for each shift.
- **Pay/** contains period settings, rate editing and Quick Pay.
- **Reminders/** handles notification settings and scheduling. **Export/** creates CSV documents.
- **Shift.swift**, **ShiftCalculator.swift** and **ShiftHoursTrackerApp.swift** define persistence, calculations and startup recovery.


## Configure Shift & Hours Pro

The app uses StoreKit 2 for the non-consumable product `com.shiftandhours.tracker.pro`. The price shown in the app comes from StoreKit. The suggested US price is $10.99, subject to the price points available in App Store Connect.

1. In App Store Connect, create the app with the same bundle identifier as the signed Xcode target. If you change the bundle identifier, use the identifier registered for your app.
2. In **Monetization > In-App Purchases**, create a **Non-Consumable** with product ID `com.shiftandhours.tracker.pro`. Add its display name, description, price and review screenshot.
3. Accept the Paid Apps Agreement and complete the required tax and banking information in App Store Connect.
4. Test on an iPhone with a sandbox Apple Account or a TestFlight build. Confirm the localized price loads, purchase unlocks all three Pro tools, relaunch retains access, and Restore Purchases restores access. Test cancellation and an unavailable product as well.
5. Submit the in-app purchase with the app version for review. Product availability and approval are managed in App Store Connect.

The StoreKit code verifies transactions and listens for updates. No purchase is simulated or unlocked when the product is unavailable. Existing shift records remain accessible without Pro.

## Account and iCloud setup

The person button on the overview opens **Account & iCloud**. Email/password, Apple and Google sign-in use Firebase Authentication. Users can link providers, reset a password, verify email, sign out and request account deletion in the app. Account deletion removes the Firebase identity and revokes Apple tokens when applicable. Shift records remain separate on the device and in the user's private iCloud database.

Sign-in is optional. Firebase does not store or sync shifts. iCloud sync is an independent opt-in using the device's Apple Account. It syncs only the SwiftData Shift model, including the saved rate and its optional update time. The dashboard default, preferences, reminders and purchases retain their existing storage behavior. Signing out of the app does not remove local shifts. Turn sync off and reopen the app before changing iCloud accounts on a shared device.

### Configure Firebase and providers

1. Create or select a Firebase project and register an iOS app with the **exact** bundle identifier used by the signed Xcode target. The repository default is `com.shiftandhours.tracker`.
2. Download `GoogleService-Info.plist` from Firebase. Add it to the app target in Xcode with **Copy items if needed** and target membership enabled. It is ignored by Git. Never commit private keys, certificates or service account credentials.
3. In Firebase Authentication, enable **Email/Password**, **Apple** and **Google**. Configure Apple's Services ID and OAuth code flow for token revocation following the Firebase Apple guide. Configure Apple private email relay for Firebase verification and reset emails if using Hide My Email.
4. Add **Sign in with Apple** under the target's **Signing & Capabilities**. Select your own Apple developer team.
5. In target **Build Settings**, set `GOOGLE_REVERSED_CLIENT_ID` to the `REVERSED_CLIENT_ID` value from the downloaded plist for each configuration. The app's Info.plist uses this setting for the Google callback URL scheme. Confirm the plist also contains `CLIENT_ID`.
6. Rebuild. Without a matching Firebase plist, sign-in remains unavailable and local tracking continues to work. Review Firebase's data disclosures and your privacy policy before release.

### Configure private iCloud sync

1. In **Signing & Capabilities**, add **iCloud**, enable **CloudKit**, and create or select a container belonging to your Apple developer team. Add **Background Modes > Remote notifications** for CloudKit updates.
2. Set the target build setting `SHIFT_CLOUDKIT_CONTAINER` to the exact container identifier, such as `iCloud.com.example.shifts`, in each configuration. Leave it empty to keep the app local-only. Verify the signed app has the matching iCloud entitlements.
3. Build on a device signed into iCloud. Open **Account & iCloud**, enable sync, then close and reopen the app. SwiftData uses the existing local store with the private CloudKit database. Sync is asynchronous.
4. Test with two devices using the same Apple Account. Test existing records, edits, deletions, offline changes and relaunch. Check the CloudKit development schema and deploy it to production before submitting a release.
5. If opening the store fails with sync enabled, choose **Use local storage on next launch** on the recovery screen, then reopen the app. Keep a backup of important records before testing migrations or cloud sync.

### Account verification checklist

- Check email creation, verification, password reset, invalid credentials and cancellation.
- Check Apple and Google sign-in, linking, sign-out and sign-in again. Resolve provider conflicts by signing into the existing account and linking the new provider.
- Test account deletion after reauthentication for each provider, including Apple token revocation. Verify local shifts remain available.
- Test an unconfigured build and a device without iCloud. Local tracking must remain usable.
- Verify the production Firebase project, email templates, Apple configuration, CloudKit entitlements and App Store privacy disclosures before release.

Official setup references

- https://firebase.google.com/docs/auth/ios/password-auth
- https://firebase.google.com/docs/auth/ios/apple
- https://firebase.google.com/docs/auth/ios/google-signin
- https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices
- https://firebase.google.com/docs/ios/app-store-data-collection

## Per-shift rate verification

Run the Foundation checks on a Mac using the command in **Verification**. In Xcode, also verify the following with sample shifts.

1. Set the dashboard default to $23. Add a custom shift named “Warehouse” at $20/hour for 8 paid hours, then “Clinic” at $25/hour for 8 paid hours. Expect $360 total.
2. Open the shift-name wheel, scroll to a saved custom name, and tap Done. Check that Cancel leaves the selection unchanged. Add another “Warehouse” shift. Its rate should prefill to $20. Override it to $21 and save. The first Warehouse shift should remain at $20.
3. Edit a rate, relaunch, and compare the dashboard total with the CSV. Verify names containing commas and quotes export correctly.
4. Open an older shift without a saved rate. It should use the dashboard default until you save the shift with a rate. Back up important data before testing a SwiftData or iCloud migration.

## Languages and account preview

The app includes English and translations for Spanish, French, Brazilian Portuguese, German, Russian, Arabic, Hindi, Simplified Chinese, Japanese, Bengali and Nepali. The app follows the language selected in iOS. To try another language, open the app’s language setting in iOS Settings if available, then reopen the app.

The string catalog is at `ShiftHoursTracker/Localizable.xcstrings`. Account, dashboard, shift entry, pay, reminders and purchase screens have translated core labels and guidance. Some dynamic text, third-party error messages, CSV headers and system sign-in dialogs may still appear in English or use the provider’s language. The translations are drafts and should be reviewed by native speakers before release. Currency calculations remain in USD.

Open the person button on the overview to view Account & iCloud. The email form is expandable and Apple and Google sign-in are shown below it. The iCloud switch is independent. Firebase sign-in buttons require the configuration described above. Xcode previews for light and dark appearance are included in `AccountSettingsView.swift`.
