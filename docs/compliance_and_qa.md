# HatiCart Compliance, Privacy, Security, QA, and Final Audit

## Privacy policy draft

### Short template
HatiCart helps users track grocery prices, plan grocery shopping, and split shared household expenses. By default, HatiCart stores user-created records locally on the device. HatiCart does not require account registration for the MVP and does not request contacts, precise location, photos, or camera access. If enabled by the user, HatiCart may send local reminder notifications for unpaid balances or planned shopping reminders. HatiCart may show ads through Google AdMob. AdMob may process limited technical data such as device identifiers and diagnostic information according to Google’s policies. HatiCart is not affiliated with any grocery store, supermarket, or brand referenced by users.

### Suggested sections
- What HatiCart does
- Data stored on device
- Optional notifications
- Ads and third-party SDKs
- No store or brand affiliation
- Contact and support details
- Children/general audience note
- How to request deletion of synced data later if cloud sync is added

## Data safety draft guidance

### MVP-safe answers direction
- Personal info: none required by the app itself
- Financial info: user-entered household expense amounts are stored locally
- App activity: none required by the app itself
- Messages: none
- Photos/videos: none in MVP
- Location: none
- Contacts: none
- Device or other IDs: AdMob may use them for advertising and fraud prevention

### Collection model
- The app itself is local-first
- Data is not sent to your own backend in MVP
- Ads are the only likely third-party data-processing path in MVP

## Permissions justification

| Permission | Why it exists | Needed for MVP | Risk level |
|---|---|---|---|
| `INTERNET` | Required by AdMob | Yes if ads are enabled | Low |
| `POST_NOTIFICATIONS` | Optional reminders created by the user | Yes | Medium |
| Camera | Not requested | No | Avoid |
| Photos/media | Not requested | No | Avoid |
| Contacts | Not requested | No | Avoid |
| Location | Not requested | No | Avoid |

## Ad disclosure notes
- Ads are separated from primary action buttons
- No ads on form-heavy or money-sensitive settlement screens
- Rewarded ad is explicit and opt-in
- If ads fail, the app remains functional
- Interstitials are intentionally not enabled in MVP

## Google Play compliance checklist
- App behavior matches store listing
- No fake affiliation with stores or brands
- No deceptive UI around ads
- No unnecessary permissions
- Privacy policy link prepared before release
- Data safety form completed honestly
- Target SDK updated to current Play requirement before submission
- Notification behavior is user-initiated and not spammy
- Ads are labeled by placement context and not hidden inside buttons

## Deceptive behavior risk audit

### Risks reviewed
- Ads near action buttons
- Store names implying endorsement
- Rewarded ads framed as required actions
- Misleading balance or debt wording
- Spammy notification frequency

### Safer decisions used
- No ads on expense forms, balance settlement, or privacy screens
- Rewarded ad placed only in Settings as optional support
- Brand/store content is user-entered comparison data only
- Local notifications are only created from reminder flows

## Security hardening checklist
- Validate all money and quantity fields
- Do not store secrets in code
- Keep release AdMob IDs out of source when possible via `--dart-define`
- Keep database local unless sync is intentionally added
- Add backup/export carefully later with explicit user action
- Review dependencies periodically for updates

## Testing plan

### Unit tests
- Formatter coverage
- Split normalization logic
- Basket estimate calculations
- Reminder scheduling guards

### Widget tests
- Onboarding CTA flow
- Grocery entry validation
- Create group validation
- Add expense validation by split mode
- Settings toggle rendering

### Manual QA
- First launch and seeded data
- Grocery logging and edits
- List creation and estimate flow
- Group creation and member handling
- Expense add/settle flow
- Reminder create/complete flow
- Dark mode
- Ad disabled fallback

### Offline checklist
- App opens without network
- Existing data remains visible offline
- Grocery and expense creation works offline
- Ad spaces collapse safely when no network exists

### Low-end device checklist
- Startup time acceptable
- Tab switching remains smooth
- Charts render without jank
- No huge memory spikes from images because MVP avoids them

### AdMob test checklist
- Debug uses Google sample test App ID from `android/app/src/debug/res/values/strings.xml`
- Banner renders only on browse screens
- Rewarded ad can fail gracefully
- Real release IDs are not committed accidentally

## Release-readiness checklist
- Replace placeholder App ID at [strings.xml](/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/android/app/src/main/res/values/strings.xml)
- Supply release ad unit IDs through [admob_config.dart](/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/lib/src/core/config/admob_config.dart)
- Configure signing
- Create privacy policy page on GitHub Pages, Netlify, or Cloudflare Pages
- Add `app-ads.txt` to your static host root
- Accept Android licenses if needed on the build machine
- Update Play listing assets and screenshots
- Review target SDK before publishing

## app-ads.txt free hosting note
- Cheapest valid option: GitHub Pages or Cloudflare Pages
- Host `app-ads.txt` at the site root
- Add the same domain in AdMob/Play setup later

## Final self-audit

### Problems found during implementation
1. Riverpod accessor mismatch with `AsyncValue`
2. `flutter_local_notifications` API changes
3. Windows Unicode path issues breaking Gradle wrapper and native Android build
4. Android desugaring requirement from `flutter_local_notifications`
5. Repo initially used a hardcoded test AdMob App ID in main resources

### Fixes applied
1. Updated async accessors to `asData?.value`
2. Updated notification initialization and schedule signatures
3. Patched `gradlew.bat`, enabled path override, redirected Android build outputs to `LOCALAPPDATA`, and created a local `build` junction
4. Enabled `isCoreLibraryDesugaringEnabled` and added `desugar_jdk_libs`
5. Moved the sample App ID to debug-only resources and left the main resource as `YOUR_ANDROID_APP_ID_HERE`

### Current verification status
- `flutter analyze`: passed
- `flutter test`: passed
- `flutter build apk --debug`: passed

### Remaining known constraints
- Real release AdMob IDs must still be inserted by you before production
- Play Console Data safety answers must reflect your final SDK set at release time
- Release signing is not configured yet
