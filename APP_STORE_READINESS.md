# RESQ release preparation

This project is being prepared for a future iOS App Store release. It has not been uploaded, submitted, or deployed by this UI update.

## What this pass delivers

- Embedded patient destination panel; care selection opens separately so account/history navigation is available.
- Stable destination selection, cancellable search/route tasks, location-permission recovery, visible cancellation failures.
- Larger ambulance cards, accessible selection controls, adaptive map/panel sizing, light/dark appearance support.
- Retry actions for profile/history, correct MongoDB profile IDs and ISO date decoding, session-expiry messaging.
- Shared HTTPS service configuration in `Ambulance/Info.plist` (`ServiceBaseURL`) for REST and sockets.
- Opaque 1024-pixel ECG app icon, RESQ display name, iOS 26.0 minimum deployment target.
- Read-only simulator previews using `--ui-preview home`, `care`, `search`, `tracking`, or `complete`. These sample screens are compiled out of Release builds.

## Required before submission

1. Choose actual service regions and establish driver/ambulance operations there. Worldwide App Store availability alone does not provide worldwide ambulance coverage. Current fares are INR and copy is English; configure regional pricing, service coverage, phone formats, and translations before advertising other regions.
2. Deploy the current backend to a confirmed production host and test a complete patient/driver journey on two physical devices, including lost network, background/foreground, denied GPS, cancellation races, and relaunch.
3. Harden server access: socket authentication and booking-room ownership checks, safe profile field allowlists, server-calculated fares, strict coordinate/input validation, request limits, and a single active trip per driver/patient. Remove fallback JWT secrets and use protected secret storage. Current code still needs these changes before a public launch.
4. Add account deletion, privacy policy/support URLs, and accurate App Store privacy declarations. Audit every linked Firebase SDK and its actual data use; remove unused SDKs. Store credentials in Keychain and complete password recovery/verification flows.
5. Set up push notifications, documented location permissions/background behavior, driver verification, and operational handling when no ambulance is available. Do not present unimplemented payments, hospital alerts, siren/traffic control, ratings, or trip PINs as active services.
6. Confirm Apple Developer/App Store Connect access, signing, bundle ID, version/build number, review credentials, screenshots, and device tests. Review iPad and larger-text layouts and the public app icon before uploading a signed archive.

## Repository note

`backend/.env` was already tracked before this work. `.gitignore` prevents newly added environment files from being tracked but does not remove existing files or history. Review whether live credentials were committed; rotate exposed credentials and remove the tracked secrets from source control using an agreed cleanup procedure. `backend/.env.example` contains placeholders only.

## Verification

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
