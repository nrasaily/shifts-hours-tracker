# Shift & Hours Tracker — Release readiness tracker

Branch: development/release-readiness-2026-12-29  
Baseline: feature/on-device-shift-assistant at 853e6de4116cc52d30a3cb22699ae7ec7bd83188

This branch is a **review candidate**, not a production release. It does not change the Shift model, SwiftData configuration, CloudKit settings, app bundle ID, StoreKit product IDs, or existing preference keys.

| Area | Source status | Remaining verification |
|---|---|---|
| Local Mac audit and backup | GitHub baseline identified | Locate actual local project; capture version, branch and diff; make timestamped source backup; back up important device data separately. |
| Account screen | Profile name, optional name capture, editable name, welcome greeting, red Sign Out and session draft clearing implemented | Compile, run, inspect light/dark and large type, check Google/Apple/email/name persistence. |
| Authentication | Firebase provider integration present; current identity publication hardened | Live email creation/verification/reset, Google/Apple login, linking, cancellation, relaunch and test-account switching; validate production configuration. |
| Data scope | Existing device-local architecture preserved and explicit shared-log acknowledgment added | Not per-account isolation. Make an explicit storage-ownership and migration decision if account-separated logs are required. Do not migrate existing records silently. |
| iCloud | Existing opt-in private CloudKit code preserved | Configure signing/container; verify separate Apple/Firebase identities, production schema and two-device sync with test data. |
| Pro access | Annual StoreKit 2 and prior lifetime entitlement preserved; intended US annual price $10.99 | Confirm product type, ID, price, availability and agreement in App Store Connect; use sandbox tests only. |
| Shift Assistant | Existing read-only assistant and offline fallback preserved | Test supported and unsupported iPhones/SDKs; compare all three period totals to Overview; initial assistant responses remain English. |
| Localization | New account and privacy strings added in all 12 supported languages | On Mac compile all language resources; native-speaker review, RTL, VoiceOver, light/dark, dynamic type. |
| Privacy | Draft policy and configurable in-app HTTPS link included | Confirm data practices, operator and contact; publish approved policy; set URL in both build configurations and App Store Connect. |
| App Store release | Not submitted | Verify app identity, metadata, privacy questionnaire, review information, screenshots, archive validation and TestFlight. |

## Cloud source verification — 2026-12-29

All six Python checks passed on the reviewed source: account wiring, Arabic layout conventions, Assistant configuration, localization (271 entries across 12 languages), release-readiness configuration, and subscription configuration. Both XML plist files parsed successfully.

These are source/configuration checks only. No Swift compilation, Xcode archive, physical-iPhone test, live Firebase authentication, CloudKit sync, real StoreKit transaction or App Store Connect verification was performed in the Linux workspace.

## Mac handoff — protect the actual project first

1. Identify the Xcode project currently used on the Mac. Record its version/build, branch, bundle ID, signing and `git status --short`. Back up the complete local source, including untracked files, to a separate timestamped path. Do not push secrets, credentials, certificates or signing keys.
2. Export important shift history to a safe destination where possible and verify the export. Do not treat a source backup as a backup of the iPhone's app data. Do not uninstall the existing app or change its identifiers.
3. Fetch the remote branch without merging. Compare it with the actual local project. An isolated worktree can be used for a simulator-only review, for example:

   ```sh
   git fetch origin
   git worktree add --detach ../shift-tracker-release-review origin/development/release-readiness-2026-12-29
   ```

   If the path exists, select another path. This does not replace the current project. Do not install on the primary iPhone until the difference, target signing, migrations and backup strategy are reviewed. Do not copy credentials into GitHub.
4. Build the separate candidate in Xcode. Run the Foundation, SwiftData, reminder and Assistant checks documented in README.md, then the Python configuration checks. Check that the app opens with the expected bundle ID and that no migrations are silently required. Use an isolated simulator and disposable records first.
5. When reviewing real authentication, use distinct test accounts with a matching Firebase configuration. Check name and email after each sign-in, edit profile name, sign out, relaunch, switch accounts and ensure no stale name persists. Verify the acknowledgment is visible and correct. Do not use your main account for deletion testing. Test verification failures and profile failures after account creation; a partial setup failure must not be mistaken for an account that was never created.
6. Verify the current local shift history before and after a non-destructive upgrade only after all earlier checks pass. **The Firebase account is not the owner of a separate local shift log.** If identity-scoped data is desired, require an explicit plan for existing data ownership, cloud container separation, local record migration, backups and rollback; stop until the plan is agreed.

## StoreKit and App Store Connect checklist

- [ ] Confirm the registered app matches the signed target's existing bundle identifier.
- [ ] Verify Paid Apps Agreement, tax and banking status.
- [ ] Confirm auto-renewing annual product `com.shiftandhours.tracker.pro.annual` is available with target US storefront price $10.99/year. The app deliberately displays StoreKit's localized price instead of a hard-coded price.
- [ ] Preserve the prior non-consumable entitlement `com.shiftandhours.tracker.pro`.
- [ ] Use a development-signed sandbox or TestFlight sandbox for purchase, cancel, restore, renewal, expiration, and billing/grace-period checks. Confirm the environment is sandbox before initiating purchase. Never make a real purchase to test.
- [ ] Confirm free tracking and saved records remain usable if Pro expires.
- [ ] Confirm live Firebase and Apple setup, iCloud entitlements and private CloudKit schema.
- [ ] Review the draft privacy policy; fill placeholders and confirm actual collection, retention, provider SDKs, deletion and contact information. Publish an approved HTTPS policy. Set `SHIFT_PRIVACY_POLICY_URL` for Debug and Release, verify the links in the account screen and paywall, and enter the same URL in App Store Connect.
- [ ] Review App Store data disclosures against the production app and third-party SDK behavior.
- [ ] Review account deletion using disposable users; verify that account deletion and local shift deletion are clearly distinct.
- [ ] Verify all languages, accessibility, signed release configuration, screenshots and archive validation.
- [ ] Obtain explicit owner approval before any TestFlight upload, submission, or merge to main.

Official references:
- Firebase profile updates: https://firebase.google.com/docs/auth/ios/manage-users
- Firebase Apple sign-in: https://firebase.google.com/docs/auth/ios/apple
- Apple sandbox testing: https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox
- App privacy information: https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/
