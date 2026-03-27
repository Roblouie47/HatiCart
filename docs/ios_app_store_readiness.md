# HatiCart iOS and App Store Readiness

## Current blockers that were fixed

- Added a real `ios/Podfile` so CocoaPods-based Flutter plugins can be installed on macOS.
- Added iOS AdMob app ID support in `ios/Runner/Info.plist`.
- Switched iOS local notification permission handling from Android-only to iOS-aware request flow.
- Updated the iOS launch screen and main storyboard to match the dark orange brand instead of the default light background.
- Added an app privacy manifest file for the Runner target.
- Restricted the iOS target to iPhone to reduce review and QA surface for the first App Store release.
- Added iOS-friendly page transitions and safer keyboard padding in Flutter shared UI.

## Files changed for iOS support

- `ios/Podfile`
- `ios/Flutter/Debug.xcconfig`
- `ios/Flutter/Release.xcconfig`
- `ios/Flutter/Profile.xcconfig`
- `ios/Runner/Info.plist`
- `ios/Runner/AppDelegate.swift`
- `ios/Runner/PrivacyInfo.xcprivacy`
- `ios/Runner/Base.lproj/LaunchScreen.storyboard`
- `ios/Runner/Base.lproj/Main.storyboard`
- `ios/Runner.xcodeproj/project.pbxproj`
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/*`
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/*`

## AdMob replacement points

Replace these placeholders before App Store release:

- `ios/Runner/Info.plist`
  - Replace `YOUR_IOS_APP_ID_HERE` with your real iOS AdMob app ID.
- `lib/src/core/config/admob_config.dart`
  - Replace `YOUR_IOS_BANNER_AD_UNIT_ID_HERE`
  - Replace `YOUR_IOS_INTERSTITIAL_AD_UNIT_ID_HERE`
  - Replace `YOUR_IOS_REWARDED_AD_UNIT_ID_HERE`
  - Replace `TEST_DEVICE_ID_HERE` with your real iPhone/iPad test device IDs while developing.

The app stays usable if those IDs are missing because banner/rewarded/interstitial loading fails safely.

## Privacy and data guidance

HatiCart is still local-first. Grocery data, groups, balances, and reminders stay on-device unless the user shares a summary manually.

Recommended privacy position for the first iOS release:

- Do not add account creation.
- Do not add analytics SDKs.
- Do not add ATT tracking permission yet.
- Keep AdMob requests non-personalized by default.
- Keep permissions limited to local notifications only, and only ask when the user enables reminder behavior.

### App Privacy / Nutrition Label draft

Conservative drafting guidance for this build:

- App features:
  - No contact data
  - No photo access
  - No camera access
  - No microphone access
  - No precise or coarse location access
  - No health data
  - No account identifiers collected by app features
- Local notifications:
  - Used only for on-device reminder delivery
- AdMob:
  - Review the latest Google disclosure for the exact App Privacy label fields before submission.
  - Because AdMob is included, expect to review identifiers, usage data, and diagnostics disclosures conservatively before publishing.

## Privacy manifest notes

- `ios/Runner/PrivacyInfo.xcprivacy` is included for the app target.
- Flutter plugins in this project such as `shared_preferences_foundation`, `share_plus`, and `flutter_local_notifications` already ship their own privacy manifests.
- `google_mobile_ads` depends on the native Google Mobile Ads SDK. After you run `pod install` on a Mac, verify the generated Pods include the current SDK privacy metadata and review any Xcode privacy report output before archive.

## Required reason API notes

- This app uses Flutter plugins that may access User Defaults through `shared_preferences`.
- The shared preferences plugin already ships its own privacy manifest with a User Defaults required-reason declaration.
- Do not add custom native iOS code that touches required-reason APIs unless you also update the privacy manifest accordingly.

## Permissions justification

| Permission / capability | Needed now | Why |
| --- | --- | --- |
| Notifications | Yes, optional | For local reminders only |
| Tracking (ATT) | No | Not needed for MVP; avoid until you intentionally support personalized ads |
| Camera | No | Receipt scanning is not in this release |
| Photos | No | The app does not require photo import |
| Contacts | No | Household members are entered manually |
| Location | No | Store and grocery logic does not need GPS |
| Microphone | No | No voice feature |

## App Review risk checklist

- Remove all test ad IDs before release and replace them with real iOS production IDs.
- Keep test device IDs out of release builds if not needed.
- Do not ship broken share flows, blank dashboard states, or placeholder privacy text.
- Keep the in-app privacy policy screen accessible from Settings.
- Do not request notification permission on first launch without user action.
- Do not add ATT unless you also add `NSUserTrackingUsageDescription`, a real prompt flow, and updated privacy answers.
- Verify all screenshots match the real product and current UI.

## TestFlight readiness

1. Open `ios/Runner.xcworkspace` on a Mac.
2. Set your Apple Developer team in Signing & Capabilities.
3. Confirm the final bundle identifier.
4. Run `pod install` if CocoaPods has not already been run by Flutter/Xcode.
5. Build and test on at least one smaller iPhone and one larger iPhone.
6. Upload an archive to App Store Connect.
7. Add internal testers first.
8. Use external testers only after the first TestFlight review is approved.
9. Review feedback and crash reports before App Store submission.

## Metadata prep

- App name: HatiCart
- Subtitle idea: Grocery and Shared Bills
- Category: Utilities or Finance
- Privacy policy URL: required
- Support URL: recommended
- Marketing URL: optional
- Keywords: grocery, budget, price tracker, roommate bills, split expenses

## Screenshot prep

- Capture the Home dashboard, Grocery tracker, basket comparison, Group balances, and reminders.
- Use real-looking but non-sensitive data.
- Keep screenshots clean and consistent with the dark orange theme.
- Re-check the currently required iPhone screenshot sizes directly in App Store Connect before upload because Apple can change the accepted set over time.

## Native setup to run on a Mac

Recommended commands once the repo is on macOS:

```bash
flutter pub get
cd ios
pod install
cd ..
flutter run -d "iPhone"
```

For a release archive:

```bash
flutter build ios --release
```

Or archive from Xcode using `ios/Runner.xcworkspace`.

## Final release checks

- Verify `YOUR_IOS_APP_ID_HERE` is replaced.
- Verify all iOS ad unit placeholders are replaced.
- Verify the privacy policy URL is live.
- Verify notifications are opt-in and actually schedule.
- Verify no seeded/demo data appears on first install.
- Verify the launch screen and icon use the current orange-dark branding.
- Verify no layout overflow on iPhone SE sized screens and larger Pro Max screens.
