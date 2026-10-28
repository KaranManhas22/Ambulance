# RESQ release preparation

This project is being prepared for a future iOS App Store release. It has not been uploaded, submitted, or deployed by this UI update.

## What this pass delivers

- Embedded patient destination panel; care selection opens separately so account/history navigation is available.
- Stable destination selection, cancellable search/route tasks, location-permission recovery, visible cancellation failures.
- Restrained red/navy theme, full-width ambulance comparison rows, labelled trip progress, consistent typography and controls; adaptive map/panel sizing and light/dark patient screens.
- Retry actions for profile/history, correct MongoDB profile IDs and ISO date decoding, session-expiry messaging.
- Shared HTTPS service configuration in `Ambulance/Info.plist` (`ServiceBaseURL`) for REST and sockets.
- Opaque 1024-pixel ECG app icon, RESQ display name, iOS 26.0 minimum deployment target.
- Read-only simulator previews using `--ui-preview home`, `care`, `search`, `tracking`, `complete`, `login`, `role-selection`, `patient-registration`, `driver-registration`, `driver-home`, `driver-online`, or `driver`. These sample screens are compiled out of Release builds. They verify component layouts, not live dispatch behavior.

## Required before submission

1. Choose actual service regions and establish driver/ambulance operations there. Worldwide App Store availability alone does not provide worldwide ambulance coverage. Current fares are INR and copy is English; configure regional pricing, service coverage, phone formats, and translations before advertising other regions.
2. Deploy the current backend to a confirmed production host and test a complete patient/driver journey on two physical devices, including lost network, background/foreground, denied GPS, cancellation races, and relaunch.
3. Harden server access: socket authentication and booking-room ownership checks, safe profile field allowlists, server-calculated fares, strict coordinate/input validation, request limits, and a single active trip per driver/patient. Remove fallback JWT secrets and use protected secret storage. Current code still needs these changes before a public launch.
4. Add account deletion, privacy policy/support URLs, and accurate App Store privacy declarations. Audit every linked Firebase SDK and its actual data use; remove unused SDKs. Store credentials in Keychain and complete password recovery/verification flows.
5. Set up push notifications, documented location permissions/background behavior, driver verification, and operational handling when no ambulance is available. Do not present unimplemented payments, hospital alerts, siren/traffic control, ratings, or trip PINs as active services.
6. Confirm Apple Developer/App Store Connect access, signing, bundle ID, version/build number, review credentials, screenshots, and device tests. Review iPad and larger-text layouts and the public app icon before uploading a signed archive.

## Repository note

`backend/.env` was already tracked before this work. `.gitignore` prevents newly added environment files from being tracked but does not remove existing files or history. Review whether live credentials were committed; rotate exposed credentials and remove the tracked secrets from source control using an agreed cleanup procedure. Review deployment-specific values in `backend/.env.example` before sharing or using that template; never add real credentials to it.

## UI handoff — September 30, 2026

The redesign includes sign-in, role selection, both account creation forms, patient destination selection, full-width ambulance options, finding-driver status, live tracking, trip completion, driver home, and navigation controls. Final polish improves sign-in field contrast and keeps map attribution above the bottom panels while the panel background extends to the screen edge.

Local screenshots are saved in `.artifacts/ui/` (ignored by Git). These are read-only, labelled sample-data previews, not App Store marketing screenshots or proof of a working live dispatch:

- `home.png`, `care.png`, `search.png`, `complete.png`
- `tracking-dark.png`, `login.png`, `driver.png`, `driver-home.png`, `driver-online.png`, `patient-registration.png`, `driver-registration.png`, `role-selection.png`

The visual checks cover an iPhone 17 simulator at standard text size, including patient light/dark appearances and the driver's missing-route fallback. Physical-device, iPad, larger accessibility text, keyboard interaction, and end-to-end backend checks remain necessary. Launch normally from Xcode without `--ui-preview` to use the real app.

## Verification

Completed on September 30, 2026:

- Debug and Release iOS simulator builds passed with `CODE_SIGNING_ALLOWED=NO`.
- Profile contract checks passed for MongoDB IDs, both ISO date formats, and invalid-date rejection.
- Backend `npm run check`, `Info.plist` validation, and `git diff --check` passed.
- The app icon is 1024 × 1024 pixels with no alpha channel.
- Public DNS and HTTPS checks passed for `ambulance.deployhub.in` → `13.203.212.190`; `/health` returned HTTP 200 and the login endpoint returned a fast HTTP 401 for invalid credentials. Deploy/restart the backend after any environment change.
- The iOS client now opts into cellular/constrained connectivity, bypasses stale HTTP cache, and fails network/DNS failures in 15 seconds with a recovery message.

These are simulator/build checks, not a signed device archive, live-service certification, or App Store approval.

Build the `Ambulance` scheme for an iOS simulator or device. The app now targets iOS 26.0 and later; older-iOS support needs API compatibility work and testing.

Run the profile contract check:

```sh
swiftc Ambulance/Authentication/AppConfiguration.swift 'Ambulance/Data models/patientProfile.swift' 'Ambulance/Data models/DriverProfile.swift' tests/APIJSONChecks.swift -o /tmp/resq-api-checks
/tmp/resq-api-checks
```

Run `npm run check` in `backend` for JavaScript syntax checks. These do not replace an integration test against MongoDB and the deployed service.

Regenerate the app icon with:

```sh
swift scripts/render-app-icon.swift Ambulance/Assets.xcassets/AppIcon.appiconset/AppIcon.png
```

Apple's [App Store availability documentation](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store/) explains selecting territories in App Store Connect. The release owner should select territories that align with actual service availability.
