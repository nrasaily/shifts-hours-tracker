# Two-iPhone verification checklist — non-destructive

Use only disposable QA identities and synthetic records until the real data backup and upgrade plan are reviewed. Run in an isolated simulator/worktree before installing over a current app. Do not uninstall, reset databases, change the bundle ID, delete personal accounts or use real purchases.

## A. Prepare the Mac
- [ ] Find the actual project, record version/build, branch, signing and local modifications.
- [ ] Create a timestamped full local source backup, and separately export/verify important shift history on the primary phone.
- [ ] Fetch the review branch without merging. Inspect changes; build the isolated candidate first.
- [ ] Build and run the existing Swift Foundation, SwiftData migration, reminders and Assistant checks in README. Run all source checks and the local emulator rules tests.
- [ ] Verify the signed QA build includes the intended Firebase plist, Google callback, Sign in with Apple, correct bundle ID, and any legacy iCloud entitlements. Use the intended disposable Firebase project. Deploy rules there only with explicit configuration approval.

## B. Account isolation
- [ ] On Phone A, record guest sample shifts and a default rate. Sign into QA account A. Confirm the account log opens separately, without other identities' history.
- [ ] Confirm existing guest history remains available before copying; choose Copy original shifts only for the QA guest data. Check every field, effective rate, total, settings and original store backup. Retry after an interrupted import and verify no duplicate records.
- [ ] Sign out. Confirm the original copied records are hidden from the fresh guest log; return to QA account A and verify its entries persist.
- [ ] Sign into QA account B; confirm records, defaults, reminders and name are separate. Return to account A; verify all data. Test app relaunch and offline session restoration.
- [ ] Test email create/verify/reset, Google and Apple, cancellation, linking and account deletion with disposable identities only.

## C. Synchronization
- [ ] With QA A on Phone A, enable Account sync and Sync now. Verify pending count clears; record IDs and total match.
- [ ] With the same QA A account on Phone B, enable sync. Confirm an empty local store downloads data without deleting Phone A's shifts.
- [ ] Add a synthetic shift offline on Phone B; relaunch offline; reconnect and sync. Check it appears once on A.
- [ ] Edit one shift differently on both phones while offline. Sync one, then the other. Confirm conflict review shows both alternatives; choose intentionally. Check resolved data and preserved local conflict archive.
- [ ] Delete a disposable shift on A. Confirm the tombstone propagates to B; an offline stale update must conflict rather than silently resurrect it.
- [ ] Change to QA B during a pending sync. Confirm QA A records never appear in QA B and the callback cannot modify QA B's store.
- [ ] Disable sync, confirm local editing still works; re-enable and reconcile. Test denied server rules, outage and interrupted network; local changes must remain queued.
- [ ] Use separately approved legacy iCloud settings only for original guest store before migration; verify two-device behavior if retained.
- [ ] Reauthenticate and retire a disposable account only; verify its cloud shift docs are gone and subsequent writes fail. Do not delete a personal account.

## D. Release gates
- [ ] Annual product $10.99 US target and prior lifetime ID configured in App Store Connect; test sandbox purchase, restoration, renewal and expiration; confirm free shift log stays accessible after Pro expires.
- [ ] All twelve languages, Arabic RTL, light/dark, Dynamic Type, VoiceOver, keyboard focus, older supported iOS and AI fallback.
- [ ] Verify actual screenshots, privacy report, approved public policy/support URLs, App Store metadata and archive validation.
- [ ] Record exact Xcode version/build, device OS, QA account aliases only, test dates and actual outcomes. Mark failed/unavailable tests explicitly.
- [ ] Do not submit or upload without owner approval.
