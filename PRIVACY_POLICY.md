# Shift & Hours Tracker — Privacy Policy (pre-release draft)

**Status: draft for owner review.** Do not publish or submit this draft with placeholders. Confirm the app's actual production configuration, operator name, contact address, effective date, retention practices and applicable obligations before publication.

Operator: [confirm legal owner]  
Effective date: [confirm before publication]  
Privacy contact: [confirm support email]

## What the app handles

- **Shift log and preferences:** shift names, start/end times, unpaid breaks, hourly rates, and related preferences are stored on your device. The app uses them to calculate working hours and estimated earnings before tax and deductions. Reminders are scheduled locally using your notification preferences.
- **Optional account cloud sync:** if enabled, shift names, start/end times, breaks, rates, update metadata, and deletion markers are stored in Firebase Cloud Firestore under your authenticated account. This supports retrieval on a second device using the same account. Shifts are not sent automatically from the guest log. Settings remain local to each account and device. Conflicting versions can be archived locally.
- **Legacy optional iCloud sync:** when enabled and configured, the shift log is synchronized via your device's Apple Account and its private CloudKit database. Your Firebase sign-in and Apple Account for iCloud are independent.
- **Optional sign-in:** if you create or use an app account, authentication is provided through Firebase Authentication, email and password, Sign in with Apple or Google Sign-In. Account information may include a name, email address, account identifier and authentication/session information needed for sign-in, verification, linking and account management. Passwords and provider credentials are handled by the authentication services; they are not stored in the shift log.
- **Purchases:** Apple processes purchases and subscription payments. The app reads StoreKit product and entitlement information to enable Pro features and restore eligible purchases. The app does not request your payment-card details.
- **Shift Assistant:** exact shift summaries are calculated on the device. Where supported, Apple's on-device model may answer app-help questions using your typed question and static instructions. Saved shifts, rates, account information and credentials are not supplied to that model. No external AI API is used by the assistant. Built-in results are available when the model is unavailable. Avoid entering confidential details into questions.
- **Exports:** when you export a shift report, the operating system lets you choose where the CSV file is saved or shared. The destination may have its own privacy practices.

The reviewed source does not include ads or analytics integrations. Confirm the production SDK configuration and app privacy disclosures before release.

## Storage and account scope

App sign-in is optional. Each signed-in Firebase account has its own local shift log and settings. Signing out or switching accounts hides the previous account's records without erasing them. Original guest shifts remain separate; if you explicitly copy them to your account, the original store is kept as a backup. Legacy guest iCloud sync uses the device's Apple Account independently.

## Choices and deletion

You can use local tracking without signing in, edit or delete individual shifts, change reminder settings, change your display name, sign out, and choose whether to enable account cloud sync or the legacy guest iCloud option. You can export reports when the relevant feature is available.

You can request deletion of your sign-in account in Account & iCloud after reauthentication. The deletion flow reauthenticates you, blocks future cloud writes for that account and removes its synced shift documents before deleting the Firebase identity. A retirement marker is retained to prevent stale devices recreating records; review its retention before publication. Local copies, prior guest backups and legacy iCloud data are retained separately, and other app accounts cannot see the signed-in account's local copy. Delete guest records separately if desired. Before disabling iCloud or changing Apple Accounts, follow the app's instructions and back up important records. Exported copies are managed at their chosen destination. Manage Pro subscription cancellation in your Apple Account settings; deleting an app account does not automatically cancel a subscription.

## Service providers and retention

Firebase, Google and Apple process data for their authentication, cloud or purchase services as applicable. See their privacy information:
- https://firebase.google.com/support/privacy
- https://policies.google.com/privacy
- https://www.apple.com/legal/privacy/

Local shift data remains until the user deletes it or removes the device's app data. The owner must confirm production authentication retention, provider deletion behavior and any support correspondence or other data-handling practices before publishing this policy.

## Contact and updates

For privacy questions or requests, contact [confirm support email]. The owner will provide the effective date and update this policy when the app's data practices change.
