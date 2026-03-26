# Setup, Testing, Release, and Roadmap

## Phase 8: Project Setup

### Flutter create command used
```powershell
C:\flutter\bin\flutter.bat create --org com.haticart --project-name hati_cart --platforms=android,ios .
```

### Dependency installation
```powershell
C:\flutter\bin\flutter.bat pub add flutter_riverpod go_router drift sqlite3_flutter_libs path_provider path intl collection google_fonts shared_preferences fl_chart uuid google_mobile_ads flutter_local_notifications timezone flutter_timezone
C:\flutter\bin\flutter.bat pub add --dev build_runner drift_dev
```

### Code generation
```powershell
C:\flutter\bin\flutter.bat pub run build_runner build --delete-conflicting-outputs
```

### Android-specific setup already applied
- `AndroidManifest.xml` includes `INTERNET`
- `AndroidManifest.xml` includes `POST_NOTIFICATIONS`
- `AndroidManifest.xml` includes the AdMob App ID metadata
- `build.gradle.kts` enables core library desugaring
- `gradle.properties` includes `android.overridePathCheck=true`
- `gradlew.bat` is patched for this Windows Unicode-path workspace
- Android build outputs are redirected to `LOCALAPPDATA\HatiCart-build`

### Free-first setup notes
- No Firebase required for MVP
- No paid backend required
- No paid OCR or barcode services required
- Free fonts via `google_fonts`
- Free local notifications
- Free local SQLite storage

## Phase 9: Implementation Notes

### Core files created
- `lib/main.dart`
- `lib/src/app/app.dart`
- `lib/src/app/router.dart`
- `lib/src/core/database/app_database.dart`
- `lib/src/core/services/ad_service.dart`
- `lib/src/core/services/notification_service.dart`
- Feature screens under `lib/src/features/...`

### Current implementation status
- App shell implemented
- Database schema implemented
- Demo seed data implemented
- Grocery features implemented
- Household expense features implemented
- Insights screen implemented
- Settings and privacy screens implemented
- AdMob wrapper implemented
- Android debug build validated

## Phase 10: Testing and QA

### Automated checks completed
```powershell
C:\flutter\bin\flutter.bat analyze
C:\flutter\bin\flutter.bat test
C:\flutter\bin\flutter.bat build apk --debug
```

### Manual QA checklist
- First-run onboarding appears only once
- Seed data loads on first launch
- Add a new price entry and confirm it appears on Grocery and Comparison screens
- Build a grocery list and confirm the basket estimate updates
- Create a new group and add members
- Add equal, custom, and percentage-split expenses
- Mark a split as paid and confirm balances update
- Create a reminder with notifications enabled and verify permission prompt behavior
- Disable ads and confirm screens remain usable
- Rotate between tabs and confirm navigation state is stable

### Edge cases
- Empty database after clearing app storage
- Decimal quantities and prices
- Zero or invalid form input
- Percentage splits not totaling 100
- Custom splits not matching total
- Reminder dates in the past
- Ads unavailable or disabled

### Low-end Android focus
- Keep lists paged by design later if data volume grows
- Avoid large images in MVP
- Prefer short list cards over heavy animated layouts

## Phase 11: Deployment Preparation

### Release checklist
1. Replace the test AdMob App ID in `android/app/src/main/res/values/strings.xml`
2. Replace the placeholder release ad unit IDs in `lib/src/core/config/admob_config.dart` using `--dart-define`
3. Update `applicationId` and package naming if needed
4. Add release signing config
5. Generate release app icons and splash assets
6. Prepare privacy policy URL
7. Complete Play Console Data safety
8. Upload `app-ads.txt`
9. Build release APK or AAB

### Suggested package naming
- Current placeholder: `com.haticart.hati_cart`
- Recommended production pattern: `com.yourbrand.haticart`

### Versioning
- Start with `1.0.0+1`
- Increment build number on every Play upload
- Use semantic versioning for feature releases

### Release commands
```powershell
C:\flutter\bin\flutter.bat build apk --release
C:\flutter\bin\flutter.bat build appbundle --release
```

### Free hosting options
- Privacy policy: GitHub Pages, Netlify free tier, Cloudflare Pages
- `app-ads.txt`: same static host as privacy policy is enough

### `app-ads.txt` note
- Add your AdMob publisher line after account approval
- Host it at the site root of the domain you list in Play Console

## Phase 12: Post-Launch Plan

### V2 roadmap
- Recurring bills
- Export and backup
- Shared invites
- Optional cloud sync
- Barcode scanning
- Receipt OCR

### Performance roadmap
- Add pagination once lists become large
- Add database indices after real usage patterns are clear
- Cache heavy charts if analytics grows

### Monetization roadmap
- Keep banners conservative
- Measure retention before adding interstitials
- Consider native templates only after UX review

### Retention ideas
- Weekly summary card
- Smart reminders for repeated unpaid balances
- “Best store this week” insight
- “You saved vs latest average” metric

### Feedback loop
- Add in-app feedback link later
- Track common user confusion points from manual testing
- Review Play Store feedback for V2 priorities

### Low-cost cloud sync later
- Optional Firebase Auth + Firestore free tier
- Keep current repository boundaries so local-first remains default

### Barcode and OCR later
- Barcode: free-first scanner package with on-device lookup only if user manually confirms
- OCR: optional V2 with on-device ML first, no paid receipt API by default

