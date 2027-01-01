# Shift & Hours Tracker

An iPhone shift log with a pay-period dashboard, daily activity and CSV export. Shifts live in a SwiftData store. Optional Firebase sign-in and opt-in iCloud sync can be configured by the developer. The app does not include ads or Google Analytics.

## Run in Xcode

Open **ShiftHoursTracker.xcodeproj**, choose the **ShiftHoursTracker** scheme and select an iPhone simulator with iOS 17 or later. Press **Command-R**. To run on a physical device, select your development team in Signing & Capabilities. Keep the existing bundle identifier when testing an upgrade with saved shifts.

## Using the app

- Tap the date below **Shift & Hours** to select this week, custom dates or a recurring schedule. For weekly or two-week schedules, set a known period start, then use the arrows to move between periods.
- In **Add Shift** or **Edit Shift**, type any **Shift Name** or tap the arrows to open the scrolling wheel and choose a name. Tap **Done** to confirm or **Cancel** to keep the draft. **Hourly Rate (USD)** appears immediately below. New names start at the dashboard default. A familiar name recalls its most recently saved rate, even if the shift was backdated. Matching ignores case and extra spaces.
- Saving a shift stores its rate in cents. Leaving the field blank uses the current dashboard default, if available. Changing that default only affects shifts without a saved rate. Each shift’s straight-time estimate is rounded to cents before summing. The dashboard and CSV omit the earnings total if any paid time has no rate.
- In **Add Shift** or **Edit Shift**, use **Quick Duration** to choose 4, 6, 8, 10 or 12 hours. **Custom** lets you select 1 minute through 99 hours 59 minutes. Check the proposed end time and pay, then tap **Apply**. The shift is only written when you tap **Save**.
- A duration you choose follows changes to **Start** until you edit **End** directly. It uses elapsed time across midnight and daylight saving changes. A 30-minute unpaid break on an 8-hour shift leaves 7½ paid hours and keeps the same end time.
- **Add Shift** also supports yesterday and copying the last shift. For manual overnight entry, set **End** to the following date.
- Tap a chart bar for the day's paid hours. Longer ranges show up to seven days at a time. The chart uses the same scale throughout a period. Short ranges and large text use labeled rows.
- Tap a shift to edit it. Swipe left or long-press to delete with confirmation. **Export CSV** saves the selected period's timestamps, breaks, paid minutes and totals. Each row includes its effective rate and estimate. The total matches the dashboard when all shifts have a rate.
- **Pro** is an annual subscription for recurring pay periods, Quick Pay and CSV export. Shift logging, this week, custom dates, basic totals and reminders remain free. Use **Pro & purchases** to restore a previous purchase.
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

For reminder scheduling, account wiring and localization checks, run these commands. The reminder checks use fixed sample dates without requesting notification permission or scheduling alerts.

```sh
swiftc ShiftHoursTracker/Reminders/LocalShiftReminder.swift Checks/Reminders/main.swift -o /tmp/shift-reminder-checks
/tmp/shift-reminder-checks
python3 Checks/check_account_configuration.py
python3 Checks/check_subscription_configuration.py
python3 Checks/check_arabic_layout.py
python3 Checks/check_localizations.py
python3 Checks/check_release_readiness.py
python3 Checks/check_account_storage.py
python3 Checks/check_account_sync.py
```

Pass the path to a built `ShiftHoursTracker.app` as an optional argument to `Checks/check_localizations.py` to verify all 12 compiled language resources against the catalog. The Foundation checks also test localized digits and decimal separators. CSV rates and pay retain two decimal places with a period.

### Simulator checks with sample data

1. Set a rate of $20. Open **Add Shift** and choose **Load overnight example** in Debug. Expect 7h 30m and $150 before taxes. Save and select Dec 10–11, 2026 under Custom dates.
2. Reopen the same range after relaunch. Edit the break to 60 minutes. Expect 7h and $140 after saving. Export and confirm 420 paid minutes in the total row.
3. Try an end before the start and a break longer than the shift. Save should stay disabled. Set Through before From and check the dashboard hides invalid totals.
4. In Quick Pay enter 42.5 hours at $20 with weekly overtime. Expect $875. The dashboard should be unchanged.
5. In a new draft, load the overnight example again at $20/hour. Choose 10 hours and verify 10 PM to 8 AM, 9½ paid hours and $190. Select 7 hours 45 minutes in **Custom** and verify 5:45 AM, 7¼ paid hours and $145. Cancel the picker to keep the 10-hour shift. Cancel the draft.
6. Swipe to delete the sample, cancel once, then confirm deletion. Verify it stays deleted after relaunch.

## Source map

- **ContentView.swift** coordinates the query, selected period, sheets and shift actions.
- **Design/** provides adaptive colors, typography, panels and button styles.
- **Dashboard/** contains the earnings card, activity chart and history cards.
- **ShiftEditor.swift** handles new and existing shift drafts, including the rate for each shift.
- **Pay/** contains period settings, rate editing and Quick Pay.
- **Reminders/** handles notification settings and scheduling. **Export/** creates CSV documents.
- **Shift.swift**, **ShiftCalculator.swift** and **ShiftHoursTrackerApp.swift** define persistence, calculations and startup recovery.


## Configure Shift & Hours Pro

The app uses StoreKit 2 for the annual auto-renewable product `com.shiftandhours.tracker.pro.annual`. The target US price is $10.99 per year. StoreKit supplies the localized price shown in the app. Set the price in App Store Connect before testing or release.

1. In App Store Connect, open the app and create a subscription group under **Monetization > Subscriptions**.
2. Create an **Auto-Renewable Subscription** with product ID `com.shiftandhours.tracker.pro.annual` and duration **1 year**. Set the US price to **$10.99** if available, and review prices for other storefronts. Add localized names, descriptions, availability and a review screenshot.
3. Accept the Paid Apps Agreement and complete tax and banking information.
4. Test purchase, restore, cancellation, renewal, expiration and billing grace period with a StoreKit sandbox account or TestFlight. Verify that the app displays the StoreKit price and that Pro tools lock after entitlement ends. Shift records remain accessible.
5. Submit the subscription with the app version for review. Add your published privacy policy link to the app before submission. The paywall links to Apple’s standard Terms of Use. Set the target build setting `SHIFT_PRIVACY_POLICY_URL` to the confirmed public HTTPS policy URL in both Debug and Release. The Account & iCloud screen and paywall show the link when configured. Do not submit a build without a published policy and working link; see [the draft](PRIVACY_POLICY.md) and [release checklist](RELEASE_READINESS.md).

Previously purchased lifetime access under `com.shiftandhours.tracker.pro` is still honored and can be restored. The app no longer offers the lifetime product for sale. Do not reuse that product ID for the subscription.


## Account and iCloud setup

The person button on the overview opens **Account & iCloud**. Email/password, Apple and Google sign-in use Firebase Authentication. Users can link providers, reset a password, verify email, sign out and request account deletion in the app. After reauthentication, account deletion requests retirement, clears synced shifts, removes the Firebase identity and revokes Apple tokens when applicable. Local copies are retained and hidden from other accounts. This requires the reviewed Firestore rules to be deployed to the intended Firebase project.

Sign-in is optional. The account screen now shows the signed-in identity's name and email, permits editing the display name, and offers an optional name when creating an email account. A greeting appears on Overview when a name is available. If post-creation profile setup or verification email delivery fails, the app reports that the account was created and directs the user to account settings.

**Separate local account stores:** each Firebase project and UID has its own SHA-256-namespaced SwiftData store and settings suite. The original device-local schema and default store path are unchanged. When signed out, account records are inaccessible from the guest log. If the account store cannot be opened, the app fails closed rather than showing another account's records. Existing guest shifts may be copied only by explicit confirmation from the account screen; an atomic ownership claim and transactional receipt prevent repeated local imports. The legacy store remains intact; after a successful claim, signed-out users open a fresh guest store. Import from the primary device only, after verifying the original shifts and backup. Legacy iCloud sync remains available for the unclaimed original guest store. StoreKit entitlements continue to follow the purchasing Apple Account.

### Account cloud synchronization

Account & iCloud includes optional **Account sync**. It syncs shift records between devices using the same Firebase account. Local SwiftData is the durable offline store. Firestore is contacted only after opting in (except explicit account deletion); server-only reads and compare-and-set transactions prevent stale or empty local stores from overwriting remote data. Deletions are versioned tombstones; conflicting edits are held for review, and both versions are archived locally when resolved. Pending records remain on the device, including after a failed network request. Settings are scoped locally; this first sync version syncs shifts, not settings or StoreKit entitlements.

Existing users must verify and back up the primary phone, then explicitly copy original shifts from that phone before syncing. The legacy default hourly rate is saved into copied records with no per-shift rate so their prior estimates remain consistent. Do not import independently from the second phone; sign in and sync first.

In a disposable Firebase project, create Cloud Firestore and deploy the reviewed `firestore.rules` after checking project scope. Never replace unrelated production rules. The included `firebase.json` does not specify a project. Use the emulator first: start Firestore with that rules file and run `python3 Checks/check_firestore_emulator.py` against localhost. Verify app SDK behavior on Xcode before any production deployment. Explicit account deletion uses a retirement marker to block writes from other devices while deleting the owner's cloud documents. If purging fails, auth deletion stops so it can be retried.


### Configure Firebase and providers

1. Create or select a Firebase project and register an iOS app with the **exact** bundle identifier used by the signed Xcode target. The repository default is `com.shiftandhours.tracker`.
2. Download `GoogleService-Info.plist` from Firebase. Add it to the app target in Xcode with **Copy items if needed** and target membership enabled. It is ignored by Git. Never commit private keys, certificates or service account credentials.
3. In Firebase Authentication, enable **Email/Password**, **Apple** and **Google**. Configure Apple's Services ID and OAuth code flow for token revocation following the Firebase Apple guide. Configure Apple private email relay for Firebase verification and reset emails if using Hide My Email.
4. Add **Sign in with Apple** under the target's **Signing & Capabilities**. Select your own Apple developer team.
5. In target **Build Settings**, set `GOOGLE_REVERSED_CLIENT_ID` to the `REVERSED_CLIENT_ID` value from the downloaded plist for each configuration. The app's Info.plist uses this setting for the Google callback URL scheme. Confirm the plist also contains `CLIENT_ID`.
6. Rebuild. Without a matching Firebase plist, sign-in remains unavailable and local tracking continues to work. Review Firebase's data disclosures and your privacy policy before release.

### Configure legacy guest private iCloud sync

1. In **Signing & Capabilities**, add **iCloud**, enable **CloudKit**, and create or select a container belonging to your Apple developer team. Add **Background Modes > Remote notifications** for CloudKit updates.
2. Set the target build setting `SHIFT_CLOUDKIT_CONTAINER` to the exact container identifier, such as `iCloud.com.example.shifts`, in each configuration. Leave it empty to keep the app local-only. Verify the signed app has the matching iCloud entitlements.
3. Build on a device signed into iCloud. Open **Account & iCloud**, enable sync, then close and reopen the app. SwiftData uses the existing local store with the private CloudKit database. Sync is asynchronous.
4. For legacy guest sync before import, test with two devices using the same Apple Account. Test existing records, edits, deletions, offline changes and relaunch. Check the CloudKit development schema and deploy it to production before submitting a release.
5. If opening the store fails with sync enabled, choose **Use local storage on next launch** on the recovery screen, then reopen the app. Keep a backup of important records before testing migrations or cloud sync.

### Account verification checklist

- Check email creation, verification, password reset, invalid credentials and cancellation.
- Check Apple and Google sign-in, linking, sign-out and sign-in again. With test accounts, verify the welcome name and email change correctly, name editing persists, drafts are cleared on identity changes, and separate account logs and settings are correctly scoped. Confirm the existing local records have not moved or been deleted. Resolve provider conflicts by signing into the existing account and linking the new provider.
- Test account deletion after reauthentication for each provider, including Apple token revocation. Verify the retained local copy is not exposed to another user.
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


## Shift Assistant (on-device, experimental)

Open **Shift Assistant** on Overview. The assistant answers simple app questions, shows exact recorded paid hours, shift counts and estimated earnings for this week, this month, or the selected pay period. These summaries use the existing shift calculator and never rely on AI arithmetic.

On a supported device with Apple Intelligence enabled, iOS 26 or later, and a build using an SDK that includes Foundation Models, other app-help questions may use Apple's on-device model. Older or unavailable devices retain built-in answers. No external AI API, API key, paid AI service, or AI conversation persistence is required; app help sends only the typed question and static app instructions to the local model, never saved shifts or account information. AI help may be inaccurate. The initial assistant interface and deterministic answers are English; all existing app language resources are unchanged. It does not change records, accounts, subscriptions or the minimum OS version.

### Assistant validation

Static configuration:
```sh
python3 Checks/check_assistant_configuration.py
```

On a Mac, build and run the deterministic Swift checks:
```sh
swiftc ShiftHoursTracker/ShiftCalculator.swift ShiftHoursTracker/Assistant/ShiftAssistant.swift Checks/Assistant/main.swift -o /tmp/shift-assistant-checks
/tmp/shift-assistant-checks
```

In Xcode, test a supported iPhone with Apple Intelligence enabled and an unsupported device/simulator with the model unavailable. Use sample records, verify the three supported date ranges against Overview, verify absent-rate messaging and unsupported dates, test VoiceOver and large text, and confirm no shifts are edited or deleted. Try asking an app-help question while offline; the built-in fallback must work if the model is unavailable. Review the privacy policy before release, and verify in the actual signed build.
