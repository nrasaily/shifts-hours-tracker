# Shift & Hours Tracker — Release readiness tracker

Branch: development/release-readiness-2026-12-29  
Baseline: feature/on-device-shift-assistant at 853e6de4116cc52d30a3cb22699ae7ec7bd83188

This branch is a **review candidate**, not a production release. The original Shift model, legacy SwiftData store configuration, CloudKit settings, app bundle ID, StoreKit product IDs and original preference keys are preserved. Separate account stores have new sync metadata and scoped preferences.

| Area | Source status | Remaining verification |
|---|---|---|
| Local Mac audit and backup | GitHub baseline identified | Locate actual local project; capture version, branch and diff; make timestamped source backup; back up important device data separately. |
| Account screen | Profile name, optional name capture, editable name, welcome greeting, red Sign Out and session draft clearing implemented | Compile, run, inspect light/dark and large type, check Google/Apple/email/name persistence. |
| Authentication | Firebase provider integration; reauthentication and cloud cleanup path added for deletion | Live providers, email, linking, deletion and signed build verification pending. |
| Data scope | Per-project/UID local stores, scoped settings and copy-only legacy import implemented | Native migration, account switching and two-device verification pending; do not install without backup. |
| Personal synchronization | Owner-scoped Firestore, durable offline changes, version checks, tombstones, conflict review and retirement implemented; legacy guest iCloud preserved | 24 emulator rules scenarios passed; SDK compile, target Firebase deployment, live two-iPhone sync and legacy CloudKit testing pending. |
| Pro access | Annual StoreKit 2 and prior lifetime entitlement preserved; intended US annual price $10.99 | Confirm product type, ID, price, availability and agreement in App Store Connect; use sandbox tests only. |
| Shift Assistant | Existing read-only assistant and offline fallback preserved | Test supported and unsupported iPhones/SDKs; compare all three period totals to Overview; initial assistant responses remain English. |
| Localization | New account and privacy strings added in all 12 supported languages | On Mac compile all language resources; native-speaker review, RTL, VoiceOver, light/dark, dynamic type. |
| Privacy | Draft updated for account sync; manifest includes user content and financial information | Owner approval, public URL, final provider privacy report and App Store disclosures pending. |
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
6. Verify the current local shift history before and after a non-destructive upgrade. Use the explicit Copy original shifts action on the primary device only after verifying account identity and backup. Test failed import recovery and sign-out without deleting the original database.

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

## January 1 — Step 1: Account isolation and safe migration

Implemented per-project/UID local stores and scoped settings. Original Shift model and legacy store remain unchanged; import uses a read-only store, reservation and transactional receipt. After confirmed copy, the legacy database is retained and new signed-out shifts use a distinct guest store. Xcode compile and migration verification remain outstanding.

Cloud checks: seven Python checks passed, including original model identity and account-scope wiring; 286 catalog entries in 12 languages. Native migration tests are still pending.

## January 1 — Step 2: Account sync and cloud security

Implemented opt-in synchronization by Firebase UID, server-only reads, durable local pending metadata, transaction-based revision checks, tombstones, conflict review and local conflict archives. Explicit account deletion uses a retirement marker and purges cloud documents before deleting the Firebase identity. **No production Firebase rules or account changes were performed.**

The local Firestore emulator passed 24 actual rule scenarios: unauthorized read/write, malformed values, stale revisions, owner access, hard deletion denial, tombstones, retirement, owner purge, retired-account write denial and unrelated collection denial. These are rules tests, not native client tests. Live sync, background/foreground behavior, account switch interruptions and archive recovery need Mac/iPhone verification.

Final source configuration run: 8 checks passed; 307 catalog entries validated across 12 languages; all plist settings parsed. Original model SHA verified unchanged. No Swift compile or signed iPhone build was possible in this cloud environment.

## January 1 — Step 3: Release handoff

Prepared the [22-category checklist](MASTER_RELEASE_CHECKLIST.md), [two-iPhone QA walkthrough](TWO_IPHONE_QA.md), and [App Store listing and screenshot plan](APP_STORE_METADATA_DRAFT.md). Existing subscription IDs and $10.99/year intended price preserved. Privacy publication, app support contact, native code signing/compilation, Firebase production configuration, StoreKit sandbox, real screenshots, archive and actual device tests remain release gates. Account deletion intentionally fails closed if the cloud-purge service is unavailable. No app or rules were submitted or deployed.
