# App Store listing draft — Shift & Hours Tracker

Draft only. Do not publish or submit. Confirm names, support contact, availability, app privacy responses and in-app purchase registration in App Store Connect after native QA.

- Name: Shift & Hours Tracker
- Subtitle: Shift Log & Pay Estimates
- Category: Productivity (owner to confirm)
- Keywords: shifts,hours,work,time,tracker,overtime,pay,breaks,shift log,work schedule
- Intended Pro pricing: US $10.99/year, auto-renewing; verify actual product price and localization in App Store Connect. Existing lifetime purchase entitlement is retained. Do not create or change live products without approval.
- Support URL: [owner-confirmed public support page]
- Privacy URL: [owner-approved public HTTPS policy; configure target setting and App Store Connect]
- Copyright: [confirm legal operator and year]

## Description

Track your work shifts, hours, unpaid breaks and estimated earnings in one place.

Record shifts with a custom name, start and end times, breaks and hourly rate. Review a pay period, check daily activity, set reminders, and calculate straight-time pay estimates. Quick Pay supports optional weekly overtime estimates. Pay estimates do not replace payroll, tax or wage calculations.

Use local guest tracking or sign in to keep an account-specific shift log. When account sync is available and enabled, retrieve your account's shifts on another device using the same account. Changes can be saved offline and synchronized later. Conflicts can be reviewed rather than silently overwritten.

Pro provides recurring pay periods, Quick Pay and CSV export. Free users keep access to basic shift tracking and their saved records. The app displays the current StoreKit price and supports restoring eligible purchases.

## Screenshot capture plan (actual simulator/device screenshots pending)

1. Overview: sample pay-period hours, daily activity and earnings.
2. Add shift: custom name, rate, overnight duration and break.
3. History: sample records and edit controls.
4. Account: disposable signed-in name and sync status (no personal data).
5. Quick Pay: synthetic hours and overtime estimate.
6. Pro: actual sandbox storefront price, clearly marked if sandbox.

Capture on supported iPhone screen sizes; verify light/dark, localized layout and accessibility. Use fictional test records and names only. No generated screenshots may be presented as device evidence.

## Review notes draft

Explain optional sign-in, free offline tracking, account-specific logs and the opt-in sync flow. Supply a disposable reviewer test account through App Store Connect only if needed, never in source control. Document the annual Pro and legacy lifetime entitlement, sandbox testing, account deletion, and the privacy policy URL. Specify that the Shift Assistant is experimental, uses on-device AI only on supported hardware and falls back to built-in answers.

## Release gates

Verified native archive, valid signing, bundled Firebase configuration, owner-confirmed Firestore rules, two-device sync, sandbox subscription purchase/restore/expiration, all privacy disclosures, support contact, and owner approval. Do not upload to TestFlight, merge to main, or submit for review without explicit approval.
