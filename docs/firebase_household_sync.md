# HatiCart Firebase Sync

## Implementation Approach

HatiCart stays local-first.

- Local-only in Drift:
  - grocery price entries
  - tracked stores
  - tracked catalog items
  - local-only household groups
- Cloud-backed in Firestore:
  - online households
  - members
  - shared expenses
  - balances derived from shared expenses
  - payment history
  - reminders
  - shared grocery lists
  - invite codes
- Auth:
  - Firebase Authentication with email/password only for the MVP

This avoids a paid backend, keeps the current app fast, and preserves offline usability.

## Firestore Structure

- `users/{uid}`
  - `uid`
  - `email`
  - `displayName`
  - `photoUrl`
  - `createdAt`
  - `updatedAt`
- `households/{householdId}`
  - `name`
  - `description`
  - `ownerUid`
  - `membersCanEditSharedPrices`
  - `membersCanEditSharedLists`
  - `membersCanEditSharedExpenses`
  - `isArchived`
  - `createdAt`
  - `updatedAt`
- `households/{householdId}/members/{uid}`
  - `uid`
  - `displayName`
  - `email`
  - `role` (`owner`, `admin`, `member`)
  - `joinInviteCode` for join-created members
  - `createdAt`
  - `updatedAt`
- `households/{householdId}/activity_events/{eventId}`
  - `type`
  - `actorUid`
  - `actorName`
  - `title`
  - `amount`
  - `occurredAt`
  - `createdAt`
- `households/{householdId}/expenses/{expenseId}`
  - `title`
  - `category`
  - `payerMemberId`
  - `payerName`
  - `totalAmount`
  - `splitType`
  - `notes`
  - `expenseDate`
  - `isSettled`
  - `createdByUid`
  - `createdAt`
  - `updatedAt`
  - `splits` array
- `households/{householdId}/payment_records/{paymentId}`
  - `fromMemberId`
  - `fromMemberName`
  - `toMemberId`
  - `toMemberName`
  - `expenseId`
  - `expenseTitle`
  - `amount`
  - `paidAt`
  - `notes`
- `households/{householdId}/reminders/{reminderId}`
  - `title`
  - `body`
  - `kind`
  - `recurrenceRule`
  - `categoryHint`
  - `amountHint`
  - `payerMemberId`
  - `splitTypeHint`
  - `expenseId`
  - `dueAt`
  - `notificationsEnabled`
  - `isCompleted`
  - `createdAt`
  - `updatedAt`
- `households/{householdId}/grocery_lists/{listId}`
  - `title`
  - `plannedDate`
  - `status`
  - `householdName`
  - `createdByUid`
  - `itemCount`
  - `plannedTotal`
  - `actualTotal`
  - `items` array
  - `createdAt`
  - `updatedAt`
- `household_invites/{inviteCode}`
  - `inviteCode`
  - `householdId`
  - `householdName`
  - `createdBy`
  - `createdByName`
  - `createdAt`
  - `expiresAt`
  - `maxUses`
  - `currentUses`
  - `active`

## Roles And Permissions

- `owner` and `admin` can:
  - update household settings
  - promote or demote members
  - create QR invites
  - edit protected shared prices, lists, and expenses
- `member` can:
  - read household data
  - add and edit shared data only when the household setting allows it

Current household permission toggles:

- `membersCanEditSharedPrices`
- `membersCanEditSharedLists`
- `membersCanEditSharedExpenses`

These checks are enforced in both the Flutter repositories and `firestore.rules`.

## Minimal Footprint Activity

The household footprint screen now combines yearly summaries with a short latest-first activity feed.

Tracked activity types:

- `household_created`
- `member_joined`
- `shared_price_added`
- `shared_price_updated`
- `shared_list_created`
- `expense_added`
- `payment_settled`
- `member_role_changed`
- `household_settings_updated`

Why arrays for splits and list items:

- fewer Firestore reads
- simpler rules for MVP
- cheaper on the free tier
- easier for a solo developer to maintain

## Auth Flow

- User can keep using HatiCart locally without an account.
- Sign-in is required only for online households and QR invites.
- The app now exposes account entry points from:
  - onboarding
  - settings
  - household join flow
- Auth persistence is handled by Firebase Auth automatically.

## QR Invite Flow

- Shared household owner/admin creates an invite.
- App stores the invite in `household_invites/{inviteCode}`.
- QR encodes `haticart://join?code=INVITE_CODE`.
- Another user signs in, scans the QR, previews the household, then joins.
- Join flow increments `currentUses`, creates the membership record, and logs a `member_joined` activity entry in the same transaction.

Security note:

- The app never exposes raw household document IDs as open join tokens.
- Membership creation depends on a valid invite code document.
- Invite use count increments and membership creation are validated together by Firestore rules.

## Packages Added

- `firebase_core`
- `firebase_auth`
- `cloud_firestore`
- `mobile_scanner`
- `qr_flutter`
- `rxdart`

## Flutter / Firebase Setup

1. Create a Firebase project.
2. Enable Email/Password in Firebase Authentication.
3. Create a Firestore database in production mode or locked test mode.
4. Install FlutterFire CLI:
   - `dart pub global activate flutterfire_cli`
5. Configure Firebase for this app:
   - `flutterfire configure`
6. Replace placeholder values in:
   - `/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/lib/firebase_options.dart`
7. Deploy Firestore rules:
   - `firebase deploy --only firestore:rules`

If you prefer the native files too, place them here:

- Android: `android/app/google-services.json`
- iOS: `ios/Runner/GoogleService-Info.plist`

For this implementation, the Flutter app uses explicit `FirebaseOptions`, so the placeholder file is the primary replacement point.

## Local + Cloud Sync Strategy

- Local grocery price tracking remains private and fast.
- Shared grocery lists sync online.
- Shared household grocery prices sync online.
- Shared expenses, balances, reminders, and payments sync online.
- Shared activity events sync online.
- Firestore offline persistence covers cloud household data when the user loses connection.
- If Firebase is not configured yet, the app still works locally and shows clear cloud-setup or sign-in prompts.

## Platform Notes

### Android

- Camera permission added for QR scanning:
  - `/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/android/app/src/main/AndroidManifest.xml`

### iPhone / iOS

- Camera usage description added:
  - `/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/ios/Runner/Info.plist`

## iOS AdMob / Firebase Reminder

Firebase and AdMob are separate.

- Firebase app options live in:
  - `/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/lib/firebase_options.dart`
- iOS AdMob app ID still lives in:
  - `/C:/Users/Rob/OneDrive/ドキュメント/HatiCart/ios/Runner/Info.plist`

## Privacy / Store Disclosure Notes

Minimal user data collected by the new online features:

- email
- display name
- household membership
- shared expenses and grocery list content created by the user

Do not collect for MVP:

- exact location
- contacts
- photos
- microphone
- advertising ID for auth or sync

Likely store disclosures:

- account info: collected
- app activity or user content: shared household expenses and list content
- camera: used only for QR invite scanning, not for background capture

## Testing Checklist

- Sign up with a new email/password.
- Sign in with an existing account.
- Reset password.
- Create a shared household.
- Generate an invite QR.
- Scan the QR with another signed-in account.
- Join household.
- Add shared expense and confirm both accounts see it.
- Mark a split as paid and confirm balances update.
- Create a shared grocery list and confirm it appears on both accounts.
- Toggle list line actual price and purchased state from another device.
- Test invalid invite, expired invite, and already-member flows.
- Test offline read of previously synced household data.

## Release Blockers Before Shipping

- Replace placeholder Firebase options in `lib/firebase_options.dart`.
- Deploy `firestore.rules`.
- Verify Auth and Firestore in both Android and iPhone builds.
- Fill Play Data safety and Apple App Privacy answers based on actual data use.
- Confirm camera permission copy is present in store disclosures.
