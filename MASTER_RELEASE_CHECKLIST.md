# Shift & Hours Tracker — 22-category release checklist (January 1, 2027)

Green/source: source implementation or static/emulator verification only. Yellow: implemented but native or service validation remains. Pending: owner or release-environment work. No category is represented as fully production-verified until the appropriate live checks pass.

| # | Category | Cloud/source result | Release gate |
|---:|---|---|---|
| 1 | Core shift tracking | Existing implementation preserved | Native regression |
| 2 | Rates and weekly overtime | Existing calculations preserved | Native regression / edge inputs |
| 3 | Dashboard & reports | Existing cobalt design and greeting preserved | Actual light/dark screenshots |
| 4 | CSV and reminders | Existing functionality preserved; account settings scoped | Export totals, notifications |
| 5 | Account interface | Profile name/email, edit, sign out, import, cloud status | Native UI / test identities |
| 6 | Email/password | Existing create, verification, reset source | Live Firebase + reachable inbox |
| 7 | Google sign-in | Existing provider code | Correct OAuth callback and live login |
| 8 | Apple sign-in | Existing provider, nonce and revocation code | Signed entitlement and live login |
| 9 | Linking/deletion | Existing linking; owner retirement and cloud purge added | Disposable account reauth/deletion |
| 10 | Separate storage | Per-project/UID databases; copy-only guest import; original model unchanged | Backup, native migration, switch test |
| 11 | Personal sync | Owner-only Firestore; offline queue, compare-and-set, tombstones, conflict/archive; 24 emulator checks | Deploy to approved QA project, two iPhones |
| 12 | Subscriptions | StoreKit annual + retained lifetime; $10.99 target | App Store Connect and sandbox purchase/restore/expiry |
| 13 | AI Assistant | Existing local totals, read-only fallback; instructions updated | Device/SDK availability and totals tests |
| 14 | Localization & RTL | Existing catalog plus translated account/sync strings | Native-speaker review and compiled resources |
| 15 | Security & data | Source checks and emulator rules; no production changes | Signed SDK, adversarial auth/ownership tests |
| 16 | Privacy policy | Updated draft and configurable in-app link; manifest updated | Owner/contact/retention approval and publish |
| 17 | App Store metadata | Listing draft prepared | Confirm operator, support URL, registration |
| 18 | Screenshots | Capture plan prepared | Real simulator/iPhone captures |
| 19 | Automated QA | Python checks and real rules emulator; existing Swift tests retained | Xcode build and native regression |
| 20 | Two-device QA | Non-destructive step-by-step checklist prepared | Actual two iPhones |
| 21 | TestFlight | No upload | Owner approval and validated archive |
| 22 | Store submission | Not submitted | All gates + owner approval |

See RELEASE_READINESS.md, TWO_IPHONE_QA.md, APP_STORE_METADATA_DRAFT.md and PRIVACY_POLICY.md for detailed handoff. Do not deploy rules, merge or upload without the applicable owner approval.
